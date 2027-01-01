extends RefCounted
## The pirate, as in our fork: horizons/ai/pirate.py (home on a coast, one ship, a new one
## when it is lost, away from the players), the PirateCombatManager of
## horizons/ai/aiplayer/combat/combatmanager.py (whom he chases, when he fights back, when
## he flees home) and the PirateRoutine mission (sail to a random point away from the
## settlements, then home; again and again). His ships are in sim.combat.pirates.
##
## He is at war with every player. Near any warehouse (SAFE_ZONE) ships are safe; he
## chases lone trading ships (no warship of a player within GUARD of it or of him), at
## most CHASE_SECONDS, then spares that ship for SPARE_SECONDS; nobody in the first
## PEACE_SECONDS of a game. A warship he answers only when it attacks him, alone and
## while he is healthy enough (FIGHT_HEALTH); else he flees home and mends there, firing
## back at the warship that chases him (our addition), and answers a warship that broke
## off for ANSWER_SECONDS more (our addition).

const TPS := 16
const TICK_INTERVAL := 32          # Pirate.tick_interval: combat manager, respawn
const TICK_LONG_INTERVAL := 128    # tick_long_interval: strategy (missions)
const SHIP_COUNT := 1
const HOME_RADIUS := 2
const SPAWN_DISTANCE := 30
const SPAWN_TRIES := 50
const COMBAT_RANGE := 18           # CombatManager.combat_range
const SAFE_ZONE := 15
const GUARD := 15
const CHASE_SECONDS := 60
const SPARE_SECONDS := 120
const PEACE_SECONDS := 10 * 60
const START_HEALTH := 0.6
const FIGHT_HEALTH := 0.5
const SETTLEMENT_DISTANCE := 25    # PirateRoutine: its random point lies this far from warehouses
const TARGET_TRIES := 20
const ANSWER_SECONDS := 30         # our addition: he keeps fighting a warship that broke off so long

var sim:  # held weakly: the simulation owns this (no reference cycle)
	get:
		return _sim.get_ref()
var _sim: WeakRef
var rng := RandomNumberGenerator.new()  # own stream (session.random in UH)
var enabled := false                    # a pirate in this game (MapSettingsPirateEnabled)
var home := Vector2i.ZERO
var peace_until := PEACE_SECONDS * TPS
var chases := {}                        # pirate ship id -> [target ship, tick the chase began]
var spared := {}                        # ship id -> tick until which it is spared
var foes := {}                          # pirate ship id -> [warship that attacked him, tick until he answers it]
var epoch := 0                          # stops the ticks of an earlier start (loading)


func _init(simulation, seed: int) -> void:
	_sim = weakref(simulation)
	rng.seed = seed + 71


func combat():
	return sim.combat


## A new game: home on a coast, the first ship, the ticks.
func start() -> void:
	enabled = true
	home = _coastal_position()
	_schedule()
	for i in SHIP_COUNT:
		create_ship()


func _schedule() -> void:
	epoch += 1
	var e := epoch
	sim.add_call(func(): _tick_loop(e), 1)
	sim.add_call(func(): _tick_long_loop(e), 1)


func _tick_loop(e: int) -> void:
	if e != epoch:
		return
	tick()
	sim.add_call(func(): _tick_loop(e), TICK_INTERVAL)


func _tick_long_loop(e: int) -> void:
	if e != epoch:
		return
	tick_long()
	sim.add_call(func(): _tick_long_loop(e), TICK_LONG_INTERVAL)


func ships() -> Array:
	return combat().pirates


func tick() -> void:
	lookout()
	if ships().size() < SHIP_COUNT:  # maintain_ship_count
		create_ship()


## StrategyManager.handle_strategy: an idle ship goes on a PirateRoutine.
func tick_long() -> void:
	for ship in ships():
		if ship.get("pstate", "idle") == "idle" and ship.get("mission") == null:
			_start_mission(ship)
			return  # idle_ships[:1]


# --- where -----------------------------------------------------------------------------

## worldutils.get_random_possible_coastal_ship_position: water next to an island.
func _coastal_position() -> Vector2i:
	var b: Array = sim.world.bounds
	for attempt in 5000:
		var p := Vector2i(rng.randi_range(int(b[0]) + 2, int(b[2]) - 2), rng.randi_range(int(b[1]) + 2, int(b[3]) - 2))
		if not sim.sea.call(p):
			continue
		for dx in [-1, 0, 1]:
			for dy in [-1, 0, 1]:
				if sim.island_of.has(p + Vector2i(dx, dy)):  # an island's ground: its shallow ring too
					return p
	return _random_ship_position()


## get_random_possible_ship_position: water, not at the border, no island within 2 tiles.
func _random_ship_position() -> Vector2i:
	var b: Array = sim.world.bounds
	for attempt in 1000:
		var p := Vector2i(rng.randi_range(int(b[0]) + 2, int(b[2]) - 3), rng.randi_range(int(b[1]) + 2, int(b[3]) - 3))
		var ok: bool = sim.sea.call(p)
		for sx in [-1, 0, 1]:
			for sy in [-1, 0, 1]:
				if ok and sim.island_of.has(p + Vector2i(sx * 2, sy * 2)):
					ok = false
		if ok:
			return p
	return Vector2i(int(b[0]) + 2, int(b[1]) + 2)


## Distance to the nearest ship or warehouse of a player (null: none).
func _distance_to_players(p: Vector2i):
	var best = null
	for s in sim.ships:
		var d := Vector2(p).distance_to(Vector2(sim.ship_cell(s)))
		best = d if best == null else minf(best, d)
	for w in sim.warehouses():
		var d2 := sqrt(sim.rect_distance2(w.origin, sim.size_of(w), p))
		best = d2 if best == null else minf(best, d2)
	return best


func _spawn_position() -> Vector2i:
	var best := Vector2i.ZERO
	var best_d := -1.0
	for i in SPAWN_TRIES:
		var p := _random_ship_position()
		var d = _distance_to_players(p)
		if d == null or d >= SPAWN_DISTANCE:
			return p
		if d > best_d:
			best = p
			best_d = d
	return best


func create_ship() -> Dictionary:
	var ship: Dictionary = combat().add_pirate(_spawn_position())
	ship.pstate = "idle"
	return ship


# --- what the pirate sees (PirateCombatManager) ----------------------------------------

func _health_share(ship: Dictionary) -> float:
	return combat().health_share(ship)


func _warships_near(at: Vector2, radius: float) -> Array:
	return sim.ships.filter(func(s): return combat().is_warship(s) and combat().pos(s).distance_to(at) <= radius)


func in_peace_time() -> bool:
	return PEACE_SECONDS > 0 and sim.tick < peace_until


func in_safe_zone(at: Vector2) -> bool:
	var w = sim.nearest_warehouse(Vector2i(roundi(at.x), roundi(at.y)))
	return w != null and sqrt(sim.rect_distance2(w.origin, sim.size_of(w), Vector2i(roundi(at.x), roundi(at.y)))) <= SAFE_ZONE


## Whether he would begin to chase this ship now (warships, the trader and fishers never).
func is_prey(pirate: Dictionary, ship: Dictionary) -> bool:
	if combat().is_warship(ship) or not ship.has("health") or ship.get("trader", false) \
			or not combat().enemies(ship.get("owner", ""), pirate.owner):
		return false
	if int(spared.get(ship.id, -1)) > sim.tick:
		return false
	var c = combat()
	if in_safe_zone(c.pos(ship)) or in_safe_zone(c.pos(pirate)):
		return false
	return _warships_near(c.pos(ship), GUARD).is_empty() and _warships_near(c.pos(pirate), GUARD).is_empty()


func _give_up(pirate: Dictionary, spare := true) -> void:
	var chase = chases.get(pirate.id)
	chases.erase(pirate.id)
	if chase != null and spare:
		spared[chase[0].id] = sim.tick + SPARE_SECONDS * TPS
	combat().stop_attack(pirate)
	sim.stop_ship(pirate)


## What the pirate ship does now: ["free" | "chase" | "fight" | "flee", target].
func decide(pirate: Dictionary) -> Array:
	var c = combat()
	for id in spared.keys():
		if int(spared[id]) <= sim.tick:
			spared.erase(id)
	var health := _health_share(pirate)
	var attackers := _warships_near(c.pos(pirate), COMBAT_RANGE).filter(
			func(s): return int(s.get("attack_target", -1)) == int(pirate.id))
	if not attackers.is_empty():
		if chases.has(pirate.id):
			_give_up(pirate, false)
		foes[pirate.id] = [attackers[0], sim.tick + ANSWER_SECONDS * TPS]
		if health >= FIGHT_HEALTH and attackers.size() == 1:
			return ["fight", attackers[0]]
		return ["flee", null]
	# our addition: a warship that attacked him and broke off is answered a while longer
	# (it could leave a lost fight with a click and come back to a pirate that only flees)
	var foe = foes.get(pirate.id)
	if foe != null:
		var ship: Dictionary = foe[0]
		if int(foe[1]) > sim.tick and not ship.get("removed", false) and health >= FIGHT_HEALTH \
				and c.pos(ship).distance_to(c.pos(pirate)) <= COMBAT_RANGE \
				and _warships_near(c.pos(pirate), COMBAT_RANGE).size() <= 1:  # alone, as an attack
			return ["fight", ship]
		foes.erase(pirate.id)
	if not chases.has(pirate.id) and pirate.has("attack_target"):
		c.stop_attack(pirate)  # answered an attack that stopped, or a loaded game: let it go
	if chases.has(pirate.id):
		var target: Dictionary = chases[pirate.id][0]
		var began: int = chases[pirate.id][1]
		var alive: bool = not target.get("removed", false)
		if alive and sim.tick - began <= CHASE_SECONDS * TPS and not in_safe_zone(c.pos(target)) \
				and health >= FIGHT_HEALTH and _warships_near(c.pos(target), GUARD).is_empty() \
				and _warships_near(c.pos(pirate), GUARD).is_empty():
			return ["chase", target]
		_give_up(pirate, alive)
		return ["free", null]
	if health < START_HEALTH or in_peace_time():
		return ["free", null]
	var best = null
	for s in c.all_ships():
		if c.pos(s).distance_to(c.pos(pirate)) <= COMBAT_RANGE and is_prey(pirate, s):
			if best == null or c.pos(s).distance_to(c.pos(pirate)) < c.pos(best).distance_to(c.pos(pirate)) \
					or (c.pos(s).distance_to(c.pos(pirate)) == c.pos(best).distance_to(c.pos(pirate)) and int(s.id) < int(best.id)):
				best = s
	if best == null:
		return ["free", null]
	return ["chase", best]


func _act(pirate: Dictionary, action: String, target) -> void:
	if action == "chase":
		if not chases.has(pirate.id):
			chases[pirate.id] = [target, sim.tick]
		if int(pirate.get("attack_target", -1)) != int(target.id):
			combat().attack(pirate, target)
	elif action == "fight":
		if int(pirate.get("attack_target", -1)) != int(target.id):
			combat().attack(pirate, target)


## Our addition: a warship attacking him that he does not fight (he flees, or he is at home
## with nowhere left to go) gets his broadside when it is within his cannons' range, so a
## beaten pirate is not a sitting duck: chasing him costs health too.
func _return_fire(pirate: Dictionary) -> void:
	var c = combat()
	if pirate.get("removed", false) or c.is_attacking(pirate):
		return
	var best = null
	for s in _warships_near(c.pos(pirate), c.max_range(pirate)):
		if int(s.get("attack_target", -1)) == int(pirate.id) and not s.get("removed", false) \
				and (best == null or c.pos(s).distance_to(c.pos(pirate)) < c.pos(best).distance_to(c.pos(pirate))):
			best = s
	if best != null:
		c.fire_all_weapons(pirate, c.aim_at(pirate, best))


func _flee_home(pirate: Dictionary) -> void:
	combat().stop_attack(pirate)
	var h := Vector2(home)
	sim.move_ship_to(pirate, func(p: Vector2i): return Vector2(p).distance_to(h) <= HOME_RADIUS, Callable(),
			sim.circle_bound(h, HOME_RADIUS))


## CombatManager.lookout: missions in combat, missions that may want to be, idle ships.
func lookout() -> void:
	for ship in ships().duplicate():  # our addition: fleeing, he still fires back
		_return_fire(ship)
	for ship in ships().duplicate():
		var m = ship.get("mission")
		if m == null:
			continue
		if m.combat:
			_mission_combat(ship)
		else:
			_uncertain_combat(ship)
	for ship in ships().duplicate():  # handle_casual_combat
		if ship.get("mission") != null or ship.get("pstate", "idle") != "idle":
			continue
		var d := decide(ship)
		if d[0] == "flee":
			_flee_home(ship)
		elif d[0] == "free":
			pass  # BehaviorDoNothing (the pirate profile's idle action)
		else:
			_act(ship, d[0], d[1])


## handle_mission_combat: the mission was paused for a chase or a fight.
func _mission_combat(ship: Dictionary) -> void:
	var d := decide(ship)
	if d[0] == "flee":
		chases.erase(ship.id)
		combat().stop_attack(ship)
		_abort(ship)
	elif d[0] == "free":
		_continue(ship)
	else:
		_act(ship, d[0], d[1])


## handle_uncertain_combat: the mission goes on unless he found prey or is attacked.
func _uncertain_combat(ship: Dictionary) -> void:
	var d := decide(ship)
	if d[0] == "free":
		return
	_pause(ship)
	if d[0] == "flee":
		combat().stop_attack(ship)
		_abort(ship)
		return
	combat().stop_attack(ship)  # pausing stopped the ship, and with it an attack begun off the mission
	_act(ship, d[0], d[1])


# --- the PirateRoutine mission ---------------------------------------------------------

## A random point at sea, away from the settlements.
func _random_target() -> Vector2i:
	var p := _random_ship_position()
	for i in TARGET_TRIES:
		p = _random_ship_position()
		var w = sim.nearest_warehouse(p)
		if w == null or sqrt(sim.rect_distance2(w.origin, sim.size_of(w), p)) > SETTLEMENT_DISTANCE:
			break
	return p


func _start_mission(ship: Dictionary) -> void:
	ship.mission = {"state": "created", "target": _random_target(), "combat": false}
	ship.pstate = "on_a_mission"
	_sail_to_target(ship)


func _mission_move(ship: Dictionary, to: Vector2i, state: String, arrived: Callable) -> void:
	var m: Dictionary = ship.mission
	var id := int(m.get("move_id", 0)) + 1
	m.move_id = id
	var done := func():
		if ship.get("mission") != null and is_same(ship.mission, m) and int(m.move_id) == id:
			arrived.call()
	# round the players' warehouses and towers (the port's own)
	if sim.move_ship(ship, _clear_tile(ship, to), done, false, combat().shore_guns(str(ship.owner))):
		m.state = state
	else:
		_report(ship)


## The port's: `to`, or with a ship lying there or beside it the nearest tile clear of ships
## (move_ship refuses such a tile, and he gave the voyage up).
const CLEAR_WITHIN := 5

func _clear_tile(ship: Dictionary, to: Vector2i) -> Vector2i:
	var best := to
	var best_d := 1 << 30
	for dy in range(-CLEAR_WITHIN, CLEAR_WITHIN + 1):
		for dx in range(-CLEAR_WITHIN, CLEAR_WITHIN + 1):
			var c := to + Vector2i(dx, dy)
			var d := dx * dx + dy * dy
			if d < best_d and sim.sea.call(c) and sim.traffic.on(c, ship) == null and not sim.traffic.is_crowded(c, ship):
				best = c
				best_d = d
	return best


func _sail_to_target(ship: Dictionary) -> void:
	_mission_move(ship, ship.mission.target, "sailing_to_target", func(): _go_home(ship))


func _go_home(ship: Dictionary) -> void:
	_mission_move(ship, home, "going_home", func(): _report(ship))


func _flee_mission(ship: Dictionary) -> void:
	_mission_move(ship, home, "fleeing_home", func(): _report(ship))


## report_success / report_failure: the fleet is dismissed, the ship idle again.
func _report(ship: Dictionary) -> void:
	ship.mission = null
	ship.pstate = "idle"
	sim.stop_ship(ship)


## pause_mission: combat phase, the ship stops.
func _pause(ship: Dictionary) -> void:
	ship.mission.combat = true
	sim.stop_ship(ship)


## continue_mission: what the state did before the combat.
func _continue(ship: Dictionary) -> void:
	ship.mission.combat = false
	match str(ship.mission.state):
		"sailing_to_target":
			_sail_to_target(ship)
		"going_home":
			_go_home(ship)
		"fleeing_home":
			_flee_mission(ship)
		# chasing_ship: nothing (PirateRoutine.chase_ship)


## abort_mission: flee home (every state's lost-function).
func _abort(ship: Dictionary) -> void:
	ship.mission.combat = false
	_flee_mission(ship)


## A pirate ship was sunk (Pirate.remove_unit).
func on_sunk(ship: Dictionary) -> void:
	chases.erase(ship.id)
	foes.erase(ship.id)


# --- saving ------------------------------------------------------------------------------

func save_state() -> Dictionary:
	if not enabled:
		return {}
	return {"rng": str(rng.state), "home": [home.x, home.y],
		"peace_remaining": maxi(0, peace_until - sim.tick),
		"foes": foes.keys().map(func(k): return [int(k), int(foes[k][0].id), maxi(0, int(foes[k][1]) - sim.tick)]),
		"ships": ships().map(func(s): return {"id": s.id, "pstate": s.get("pstate", "idle"),
				"mission": null if s.get("mission") == null else {"state": s.mission.state,
					"target": [s.mission.target.x, s.mission.target.y], "combat": s.mission.combat}})}


## After the pirate's ships are loaded (combat.load_state). Chases are not saved: he looks
## around again; the warships he still answers are (they decide whether he fights).
func load_state(d: Dictionary) -> void:
	if d.is_empty():
		return
	enabled = true
	rng.state = int(d.rng)
	home = Vector2i(int(d.home[0]), int(d.home[1]))
	peace_until = sim.tick + int(d.peace_remaining)
	var by_id := {}
	for s in ships():
		by_id[int(s.id)] = s
	foes = {}
	for f in d.get("foes", []):
		var pirate = by_id.get(int(f[0]))
		for w in combat().all_ships():
			if pirate != null and int(w.id) == int(f[1]):
				foes[pirate.id] = [w, sim.tick + int(f[2])]
	for e in d.ships:
		var ship = by_id.get(int(e.id))
		if ship == null:
			continue
		ship.pstate = str(e.pstate)
		if e.mission != null:
			ship.mission = {"state": str(e.mission.state), "combat": bool(e.mission.combat),
				"target": Vector2i(int(e.mission.target[0]), int(e.mission.target[1]))}
			if not ship.mission.combat:
				_continue(ship)  # the move of its state again, with its callback
	_schedule()
