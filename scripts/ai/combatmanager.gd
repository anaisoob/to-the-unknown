extends RefCounted
## The AI's ships in combat (horizons/ai/aiplayer/combat/combatmanager.py, fleet.py,
## unitmanager.py, strategy/mission/surpriseattack.py, chaseshipsandattack.py and the
## combat actions of behavior/behaviorcomponents.py).
##
## Every AI tick the CombatManager looks around its warships (COMBAT_RANGE tiles):
## fleets in a combat phase fight what is hostile near them (or go on with their
## mission when nothing is), fleets on the way stop for hostile ships near them, and
## warships of no fleet react to warships, pirates and working ships near them. What
## they do is a behaviour of the AI's profile, at random by weight times certainty:
## Regular (attack when at war; against warships only when the balance is in its favour,
## the fork's inverted check fixed), Aggressive (attack the weakest when at war and not much
## weaker). The StrategyManager starts missions with fleets of idle warships:
## SurpriseAttack (sail to a warehouse, declare war, fight, sail back) and
## ChaseShipsAndAttack (follow a ship and fight it until it sinks).

const COMBAT_RANGE := 18.0
const FLEET_CIRCLE := 10.0      # Fleet._get_circle_size
const RETRY_BLOCKED_TICKS := 16
const CHASE_TARGET_RANGE := 5.0
const REGULAR_THRESHOLD := 1.0  # BehaviorRegular.power_balance_threshold
const AGGRESSIVE_THRESHOLD := 0.8
const HELP_RANGE := 25.0  # the port's: own idle warships this near a fight join it
const HELP_RETRY := 30 * 16  # ticks before a helper is called against the same ship again
const ATTACK_PAUSE := 10 * 60 * 16  # the port's: ticks after an attack before the next on the same player
var _joined := {}  # helper ship id -> [target id, tick]: it gave up (no way, fled): not at once again
# BehaviorProfile actions[offensive]: [behaviour, weight]
const ACTIONS := {
	"aggressive": [["regular", 0.35], ["aggressive", 0.65]],
	"balanced": [["regular", 0.8], ["aggressive", 0.2]],
	"cautious": [["regular", 0.8]],
}
# combatIntermissions: state -> [continue, abort]
const INTERMISSIONS := {
	"surprise_attack": {"sailing_to_target": ["sail_to_target", "flee_home"], "in_combat": ["go_back", "flee_home"],
		"going_back": ["go_back", "flee_home"], "breaking_diplomacy": ["break_diplomacy", "flee_home"],
		"fleeing_home": ["flee_home", "flee_home"]},
	"chase": {"sailing_to_target": ["sail_to_target", "flee_home"], "in_combat": ["check_ship_alive", "flee_home"],
		"going_back": ["go_back", "flee_home"],
		"fleeing_home": ["flee_home", "flee_home"]},
}

var ai
var missions: Array = []  # {"type", "id", "state", "combat_phase", "fleet", ... see the missions}
var locks := {}           # condition identifier -> mission id (conditions_being_resolved)
var next_id := 1
var _rests := {}          # the port's: player id -> tick from which it may be attacked again


func _init(owner) -> void:
	ai = owner
	ai.sim.combat.sunk.connect(_on_sunk)


var sim:
	get:
		return ai.sim


# --- UnitManager -------------------------------------------------------------------------

func ship_pos(s: Dictionary) -> Vector2:
	return Vector2(sim.ship_cell(s))


func is_fighter(s: Dictionary) -> bool:  # FightingShip, not PirateShip
	return sim.combat.is_warship(s) and str(s.get("owner", "")) != "pirate"


static func is_pirate(s: Dictionary) -> bool:
	return str(s.get("owner", "")) == "pirate"


static func is_worker(s: Dictionary) -> bool:  # ship.name == "Huker"
	return str(s.get("unit", "")) == "HUKER_SHIP" and not s.get("trader", false)


func in_fleet(s: Dictionary) -> bool:
	for m in missions:
		if m.fleet.ships.has(int(s.id)):
			return true
	return false


## find_ships_near_group: other players' ships (with health) near any ship of the group.
func ships_near_group(group: Array, radius: float) -> Array:
	var out := []
	var seen := {}
	for ship in group:
		for s in sim.combat.all_ships():
			if s.get("removed", false) or str(s.get("owner", "")) == str(ai.player.id) or seen.has(int(s.id)):
				continue
			if ship_pos(s).distance_to(ship_pos(ship)) <= radius:
				seen[int(s.id)] = true
				out.append(s)
	out.sort_custom(func(a, b): return int(a.id) < int(b.id))
	return out


func hostile(s: Dictionary) -> bool:
	return sim.are_enemies(ai.player.id, str(s.get("owner", "")))


## The port's: a trade ship under the guns of a warehouse of its owner is left alone. Two of three
## trade ships were sunk in their own bay, and nothing ever came to a player besieged so.
func sheltered(s: Dictionary) -> bool:
	if sim.combat.is_warship(s):
		return false
	for w in sim.warehouses(str(s.get("owner", ""))):
		if (Vector2(w.origin) + Vector2(1, 1)).distance_to(ship_pos(s)) <= sim.combat.BATTERY_RANGE:
			return true
	return false


## Whom a fleet fights where it is; on its way home no trade ships any more.
func _around(m: Dictionary, group: Array) -> Array:
	return ships_near_group(group, COMBAT_RANGE).filter(func(s): return hostile(s) \
		and not (is_worker(s) and (m.state == "going_back" or sheltered(s))))


## The port's: an attack on this player is under way or not long over (the fork went after its next
## ship within seconds, and so on until it had none).
func resting(player_id: String) -> bool:
	return sim.tick < int(_rests.get(player_id, 0)) or missions.any(func(m): return str(m.get("enemy", "")) == player_id)


static func power_balance(group: Array, enemies: Array) -> float:
	var hp := 0.0
	var enemy_hp := 0.0
	for s in group:
		hp += float(s.get("health", 0))
	for s in enemies:
		enemy_hp += float(s.get("health", 0))
	if enemy_hp <= 0.0:
		return 1000.0
	return (hp / enemy_hp) * (float(group.size()) / enemies.size())


func closest_for_each(group: Array, enemies: Array) -> Array:
	var out := []
	for ship in group:
		var best = null
		for e in enemies:
			if best == null or ship_pos(ship).distance_to(ship_pos(e)) < ship_pos(ship).distance_to(ship_pos(best)):
				best = e
		out.append([ship, best])
	return out


func warehouse_point(st: Dictionary) -> Vector2:  # get_warehouse_point: its middle tile
	var w = ai._warehouse_of(st)
	return Vector2(w.origin) + Vector2(1, 1) if w != null else Vector2.ZERO


# --- the behaviours' combat actions (BehaviorManager.request_action) ---------------------

func request_action(action: String, env: Dictionary) -> void:
	var options := []
	for e in ACTIONS[ai.strategy.profile]:
		var b: String = e[0]
		var has: bool = action in ["pirate_ships_in_sight", "fighting_ships_in_sight", "working_ships_in_sight"] \
			if b == "regular" else action == "fighting_ships_in_sight"
		if not has:
			continue
		var certainty := 1.0
		if action in ["pirate_ships_in_sight", "fighting_ships_in_sight"] and b == "regular":
			certainty = float(env.power_balance) ** 2  # certainty_power_balance_exp
		options.append([b, float(e[1]) * certainty])
	var sum := 0.0
	for o in options:
		sum += o[1]
	if absf(sum) < 1e-7:
		return
	var value: float = ai.strategy.rng.randf() * sum
	var total := 0.0
	for o in options:
		if total + o[1] > value:
			_act(o[0], action, env)
			return
		total += o[1]


func _act(behaviour: String, action: String, env: Dictionary) -> void:
	var enemies: Array = env.enemies
	var group: Array = env.ship_group
	match [behaviour, action]:
		["regular", "pirate_ships_in_sight"]:
			if hostile(enemies[0]):
				for pair in closest_for_each(group, enemies):
					sim.combat.attack(pair[0], enemies[0])  # (the fork: every ship at the first pirate)
		["regular", "fighting_ships_in_sight"]:
			# too weak when the balance is against it (the fork had the check inverted)
			if float(env.power_balance) < REGULAR_THRESHOLD:
				return
			if hostile(enemies[0]):
				for pair in closest_for_each(group, enemies):
					sim.combat.attack(pair[0], pair[1])
		["regular", "working_ships_in_sight"]:
			if hostile(enemies[0]):
				for ship in group:
					sim.combat.attack(ship, enemies[0])
		["aggressive", "fighting_ships_in_sight"]:
			if float(env.power_balance) < AGGRESSIVE_THRESHOLD:
				return
			var target = enemies[0]  # get_lowest_hp_ship
			for e in enemies:
				if float(e.get("health", 0)) < float(target.get("health", 0)):
					target = e
			if hostile(target):
				for ship in group:
					sim.combat.attack(ship, target)


func _react(group: Array, around: Array, mission = null) -> bool:
	var pirates := around.filter(func(s): return is_pirate(s))
	var fighting := around.filter(func(s): return is_fighter(s))
	var working := around.filter(func(s): return is_worker(s))
	var env := {"ship_group": group}
	var strength: Array = group + _helpers(group) if not fighting.is_empty() or not pirates.is_empty() else group
	if not fighting.is_empty():
		env.enemies = fighting
		env.power_balance = power_balance(strength, fighting)
		request_action("fighting_ships_in_sight", env)
	elif not pirates.is_empty():
		env.enemies = pirates
		env.power_balance = power_balance(strength, pirates)
		request_action("pirate_ships_in_sight", env)
	elif not working.is_empty():
		env.enemies = working
		request_action("working_ships_in_sight", env)
	else:
		return false
	_call_helpers(group)
	return true


## The port's (Standard and Hard): own idle warships of no fleet near the group, not
## fighting yet. They count in its strength and join the fight it starts.
func _helpers(group: Array) -> Array:
	if not ai.difficulty.calls_helpers():
		return []
	var ids := group.map(func(g): return int(g.id))
	return ai.own_ships().filter(func(s): return is_fighter(s) and not ids.has(int(s.id)) \
		and not sim.combat.is_attacking(s) and ai.ship_states.get(s.id, "") == "idle" and not in_fleet(s) \
		and group.any(func(g): return ship_pos(g).distance_to(ship_pos(s)) <= HELP_RANGE))


func _call_helpers(group: Array) -> void:
	var target = null
	for g in group:
		var t = sim.combat.target_of(g)
		if t != null and t.has("ticks") and (is_fighter(t) or is_pirate(t)):
			target = t
			break
	if target == null:
		return
	for h in _helpers(group):
		var last: Array = _joined.get(int(h.id), [-1, -HELP_RETRY])
		if int(last[0]) == int(target.id) and sim.tick - int(last[1]) < HELP_RETRY:
			continue
		_joined[int(h.id)] = [int(target.id), sim.tick]
		sim.combat.attack(h, target)


# --- CombatManager.lookout -----------------------------------------------------------------

func tick() -> void:
	for m in missions.duplicate():
		if missions.has(m) and m.combat_phase:
			_mission_combat(m)
	for m in missions.duplicate():
		if missions.has(m) and not m.combat_phase:
			_uncertain_combat(m)
	_casual_combat()


func _fleet_ships(m: Dictionary) -> Array:
	var out := []
	for id in m.fleet.ships:
		var s = ai.sim_ship(id)
		if s != null:
			out.append(s)
	return out


## handle_mission_combat: fight the hostile ships near the fleet, else go on.
func _mission_combat(m: Dictionary) -> void:
	var group := _fleet_ships(m)
	if group.is_empty():
		abort_mission(m)  # (the fork calls it without its message and goes on)
		return
	var around := _around(m, group)
	if _too_weak(group, around):
		# the port's: flee home (the fork's fleet stopped and was sunk); a fleet already
		# fleeing that stopped to fight goes on fleeing
		if m.state != "fleeing_home":
			abort_mission(m)
		else:
			m.combat_phase = false
			if group.any(func(s): return s.get("target") == null or sim.combat.is_attacking(s)):
				for s in group:
					sim.combat.stop_attack(s)
				flee_home(m)
		return
	if not _react(group, around, m):
		continue_mission(m)


## The port's: hostile warships (or pirates) so much stronger that no behaviour would
## attack them (AGGRESSIVE_THRESHOLD); the fork's fleet then stopped where it was and
## was shot until it sank (seed of his save: a frigate with 12 of 200 health chased
## two of his frigates and stayed beside them).
func _too_weak(group: Array, around: Array) -> bool:
	var armed := around.filter(func(s): return is_fighter(s) or is_pirate(s))
	if armed.is_empty():
		return false
	# the port's: own idle warships near it would join (his remark: together they are stronger)
	return power_balance(group + _helpers(group), armed) < AGGRESSIVE_THRESHOLD


## handle_uncertain_combat: hostile ships near a fleet on its way stop it.
func _uncertain_combat(m: Dictionary) -> void:
	var group := _fleet_ships(m)
	var around := _around(m, group)
	if m.state == "fleeing_home" and _too_weak(group, around):
		return  # it keeps fleeing
	if around.any(func(s): return is_pirate(s) or is_fighter(s) or is_worker(s)):
		pause_mission(m)  # StrategyManager.request_to_pause_mission: always
		_mission_combat(m)


## handle_casual_combat: warships of no fleet (also those trading) react on their own.
func _casual_combat() -> void:
	for ship in ai.own_ships():
		if not is_fighter(ship) or in_fleet(ship):
			continue
		var around := ships_near_group([ship], COMBAT_RANGE).filter(func(s): return not sheltered(s))
		var target = sim.combat.target_of(ship)
		if target != null and target.has("ticks") and sheltered(target):
			sim.combat.stop_attack(ship)  # it got away into its bay
		if _too_weak([ship], around.filter(func(s): return hostile(s))):
			if not ai.sails_on(ship):
				_retreat_home(ship)  # the port's, as a fleet's flee_home
			_fire_back(ship, around)
			continue
		_react([ship], around)  # nothing around: no_one_in_sight (BehaviorDoNothing)


## A warship that sails home or lies there fires at the one that attacks it, without going
## after it (it was shot at its own warehouse until it sank, its guns loaded).
func _fire_back(ship: Dictionary, around: Array) -> void:
	var best = null
	for s in around:
		var t = sim.combat.target_of(s)
		if t != null and t.has("ticks") and int(t.id) == int(ship.id) \
				and (best == null or ship_pos(ship).distance_to(ship_pos(s)) < ship_pos(ship).distance_to(ship_pos(best))):
			best = s
	if best != null:
		sim.combat.fire_all_weapons(ship, sim.combat.aim_at(ship, best))


## A warship of no fleet, too weak where it is: to its first settlement's warehouse
## area (once: a ship already on its way there sails on).
func _retreat_home(ship: Dictionary) -> void:
	var sts: Array = sim.settlements.filter(func(st): return str(st.owner) == str(ai.player.id))
	if sts.is_empty():
		return
	var home := warehouse_point(sts[0])
	if ship.get("target") != null and Vector2(ship.target).distance_to(home) <= 10.0:
		return
	if ship_pos(ship).distance_to(home) <= 10.0:
		return
	sim.combat.stop_attack(ship)
	if sim.move_ship_to(ship, func(p: Vector2i) -> bool: return Vector2(p).distance_to(home) <= 10.0, Callable(),
			sim.circle_bound(home, 10.0)):
		ai.warship_turned_back(ship)


# --- Fleet ----------------------------------------------------------------------------------

func _new_fleet(ships: Array) -> Dictionary:
	var f := {"ships": {}, "state": "idle", "ratio": 1.0, "dest": [0.0, 0.0, 0.0], "callback": "", "seq": 0}
	for s in ships:
		f.ships[int(s.id)] = "idle"
		ai.ship_states[s.id] = "on_a_mission"
	return f


## Fleet.move: every ship to the destination (a point; a circle of 10 for several ships),
## the callback once the ratio of them got there (or is blocked).
func _fleet_move(m: Dictionary, at: Vector2, radius: float, callback: String, ratio := 1.0) -> void:
	var f: Dictionary = m.fleet
	if radius <= 0.0 and f.ships.size() > 1:
		radius = FLEET_CIRCLE
	f.dest = [at.x, at.y, radius]
	f.state = "moving"
	f.ratio = ratio
	f.callback = callback
	f.seq = int(f.seq) + 1
	for id in f.ships.keys():
		_move_fleet_ship(m, id)


func _goal(f: Dictionary) -> Callable:
	var c := Vector2(float(f.dest[0]), float(f.dest[1]))
	var r := float(f.dest[2])
	if r <= 0.0:
		var cell := Vector2i(c)
		return func(p: Vector2i): return p == cell
	return func(p: Vector2i): return Vector2(p).distance_to(c) <= r


## The rect outside which _goal never holds (move_ship_to searches towards it).
func _goal_rect(f: Dictionary) -> Rect2i:
	var r := float(f.dest[2])
	if r <= 0.0:
		return Rect2i(Vector2i(Vector2(float(f.dest[0]), float(f.dest[1]))), Vector2i.ONE)
	return sim.circle_bound(Vector2(float(f.dest[0]), float(f.dest[1])), r)


func _move_fleet_ship(m: Dictionary, id: int) -> void:
	var f: Dictionary = m.fleet
	var ship = ai.sim_ship(id)
	if ship == null:
		return
	var seq := int(f.seq)
	if sim.move_ship_to(ship, _goal(f), func(): _ship_reached(m, id, seq), _goal_rect(f)):
		f.ships[id] = "moving"
	else:
		f.ships[id] = "blocked"
		if not _target_reached(f):
			sim.add_call(func(): _retry_blocked(m, seq), RETRY_BLOCKED_TICKS)


func _retry_blocked(m: Dictionary, seq: int) -> void:
	var f: Dictionary = m.fleet
	if not missions.has(m) or f.state != "moving" or int(f.seq) != seq:
		return
	for id in f.ships.keys():
		if f.ships[id] == "blocked":
			_move_fleet_ship(m, id)


func _target_reached(f: Dictionary) -> bool:
	var n := 0
	for id in f.ships:
		if f.ships[id] in ["reached", "blocked"]:
			n += 1
	return f.ships.size() > 0 and float(f.ratio) <= float(n) / f.ships.size()


func _ship_reached(m: Dictionary, id: int, seq: int) -> void:
	var f: Dictionary = m.fleet
	if not missions.has(m) or int(f.seq) != seq or not f.ships.has(id):
		return
	f.ships[id] = "reached"
	if _target_reached(f):
		_fleet_reached(m)


func _fleet_reached(m: Dictionary) -> void:
	var f: Dictionary = m.fleet
	f.state = "idle"
	for id in f.ships.keys():
		f.ships[id] = "idle"
	var cb: String = f.callback
	f.callback = ""
	if cb != "":
		call(cb, m)


## Fleet._lost_ship / ShipDestroyed.
func _on_sunk(ship: Dictionary) -> void:
	var id := int(ship.id)
	for m in missions.duplicate():
		if not missions.has(m):
			continue
		if m.type == "chase" and int(m.target_ship) == id:
			check_ship_alive(m, id)
		var f: Dictionary = m.fleet
		if not f.ships.has(id):
			continue
		f.ships.erase(id)
		if f.ships.is_empty():
			report_failure(m)  # Fleet.destroy -> cancel 'All ships were destroyed'
		elif f.state == "moving" and _target_reached(f):
			_fleet_reached(m)


# --- FleetMission ------------------------------------------------------------------------------

func start_mission(m: Dictionary, lock: String) -> void:
	m.id = next_id
	next_id += 1
	missions.append(m)
	if lock != "":
		locks[lock] = int(m.id)
	if m.type == "surprise_attack":
		sail_to_target(m)
	else:
		sail_to_target(m)


func _stop(ship: Dictionary) -> void:
	sim.combat.stop_attack(ship)
	sim.stop_ship(ship)


func _end(m: Dictionary) -> void:
	missions.erase(m)
	if m.has("enemy"):
		_rests[str(m.enemy)] = sim.tick + ATTACK_PAUSE
	for k in locks.keys():  # unlock_condition
		if int(locks[k]) == int(m.id):
			locks.erase(k)
			break
	for id in m.fleet.ships:  # _dismiss_fleet
		if ai.ship_states.has(id):
			ai.ship_states[id] = "idle"
		var s = ai.sim_ship(id)
		if s != null:
			_stop(s)


func report_success(m: Dictionary) -> void:
	_end(m)


func report_failure(m: Dictionary) -> void:
	_end(m)


func pause_mission(m: Dictionary) -> void:
	m.combat_phase = true
	m.fleet.seq = int(m.fleet.seq) + 1  # ship.stop(): their move callbacks are off
	for s in _fleet_ships(m):
		_stop(s)


func continue_mission(m: Dictionary) -> void:
	m.combat_phase = false
	var steps: Dictionary = INTERMISSIONS[m.type]
	if steps.has(m.state):
		call(steps[m.state][0], m)


func abort_mission(m: Dictionary) -> void:
	m.combat_phase = false
	var steps: Dictionary = INTERMISSIONS[m.type]
	if steps.has(m.state):
		call(steps[m.state][1], m)


## SurpriseAttack.create / ChaseShipsAndAttack.create
func surprise_attack(ships: Array, target: Vector2, radius: float, back: Vector2, back_radius: float, enemy: String) -> Dictionary:
	return {"type": "surprise_attack", "state": "created", "combat_phase": false, "fleet": _new_fleet(ships),
		"target": [target.x, target.y, radius], "back": [back.x, back.y, back_radius], "enemy": enemy}


func chase(ships: Array, target_ship: Dictionary) -> Dictionary:
	return {"type": "chase", "state": "created", "combat_phase": false, "fleet": _new_fleet(ships),
		"target_ship": int(target_ship.id), "enemy": str(target_ship.owner)}


func sail_to_target(m: Dictionary) -> void:
	m.state = "sailing_to_target"
	if m.type == "surprise_attack":
		_fleet_move(m, Vector2(float(m.target[0]), float(m.target[1])), float(m.target[2]), "break_diplomacy")
	else:
		var t = ai.sim_ship(m.target_ship)
		if t == null or sheltered(t):
			go_back(m)
			return
		_fleet_move(m, ship_pos(t), CHASE_TARGET_RANGE, "was_reached")


func break_diplomacy(m: Dictionary) -> void:
	m.state = "breaking_diplomacy"
	if not sim.are_enemies(ai.player.id, str(m.enemy)):
		sim.set_diplomacy(ai.player.id, str(m.enemy), "enemy")  # AddEnemyPair
	m.combat_phase = true  # in_combat
	m.state = "in_combat"


func go_back(m: Dictionary) -> void:
	m.state = "going_back"
	if m.type == "chase":  # the port's: home (the fork's fleet stayed and sank whatever came by)
		m.combat_phase = false
		for s in _fleet_ships(m):
			sim.combat.stop_attack(s)
		_sail_home(m, "report_success")
		return
	_fleet_move(m, Vector2(float(m.back[0]), float(m.back[1])), float(m.back[2]), "report_success")


func flee_home(m: Dictionary) -> void:
	if m.fleet.ships.is_empty():
		report_failure(m)  # 'all ships were wiped out'
		return
	m.state = "fleeing_home"
	if m.type == "surprise_attack":
		_fleet_move(m, Vector2(float(m.back[0]), float(m.back[1])), float(m.back[2]), "report_failure")
	else:
		_sail_home(m, "report_failure")


## Its first settlement's warehouse area, 10 tiles.
func _sail_home(m: Dictionary, callback: String) -> void:
	var sts: Array = sim.settlements.filter(func(st): return str(st.owner) == str(ai.player.id))
	if sts.is_empty():
		report_failure(m)
		return
	_fleet_move(m, warehouse_point(sts[0]), 10.0, callback)


func was_reached(m: Dictionary) -> void:
	var t = ai.sim_ship(m.target_ship)
	if t == null or sheltered(t):
		go_back(m)  # 'Ship was destroyed'
		return
	for s in _fleet_ships(m):
		if ship_pos(s).distance_to(ship_pos(t)) <= CHASE_TARGET_RANGE + 1:
			m.state = "in_combat"
			if not hostile(t):
				report_failure(m)  # 'Target ship was not hostile'
				return
			m.combat_phase = true
			return
	sail_to_target(m)


func check_ship_alive(m: Dictionary, sunk_id := -1) -> void:
	var t = ai.sim_ship(m.target_ship)
	if t == null or int(m.target_ship) == sunk_id:
		go_back(m)  # 'Target ship was eliminated'
	else:
		was_reached(m)


# --- saving ----------------------------------------------------------------------------------

func save_state() -> Dictionary:
	var out := []
	for m in missions:
		var e: Dictionary = m.duplicate(true)
		e.voyages = {}
		for id in m.fleet.ships:
			var s = ai.sim_ship(id)
			if s != null and m.fleet.ships[id] == "moving":
				var v = sim.save_voyage(s)
				if v != null:
					e.voyages[str(id)] = v
		out.append(e)
	var joined := {}
	for id in _joined:
		joined[str(id)] = _joined[id].duplicate()
	return {"missions": out, "locks": locks.duplicate(), "next_id": next_id, "joined": joined, "rests": _rests.duplicate()}


func load_state(d: Dictionary) -> void:
	next_id = int(d.get("next_id", 1))
	for k in d.get("joined", {}):
		_joined[int(k)] = [int(d.joined[k][0]), int(d.joined[k][1])]
	for k in d.get("rests", {}):
		_rests[str(k)] = int(d.rests[k])
	for k in d.get("locks", {}):
		locks[str(k)] = int(d.locks[k])
	for e in d.get("missions", []):
		var m: Dictionary = e.duplicate(true)
		var voyages: Dictionary = m.get("voyages", {})
		m.erase("voyages")
		m.id = int(m.id)
		var ships := {}
		for id in m.fleet.ships:
			ships[int(id)] = str(m.fleet.ships[id])
		m.fleet.ships = ships
		missions.append(m)
		var seq := int(m.fleet.seq)
		for id in ships:
			var s = ai.sim_ship(id)
			if s == null:
				continue
			ai.ship_states[s.id] = "on_a_mission"
			if ships[id] == "moving" and voyages.has(str(id)):
				var ship_id: int = id
				sim.load_voyage(s, voyages[str(id)], func(): _ship_reached(m, ship_id, seq))
		if m.fleet.state == "moving":
			for id in ships:
				if ships[id] == "blocked":
					sim.add_call(func(): _retry_blocked(m, seq), RETRY_BLOCKED_TICKS)
					break
