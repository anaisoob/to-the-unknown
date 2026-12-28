extends RefCounted
## NavyPlanner (horizons/ai/aiplayer/navyplanner.py, the fork's): how many warships an AI
## player wants. A small home guard (a frigate per settlement that is no feeder island, up
## to HOME_GUARD); a share (THREAT_RATIO) of the warships it has seen near its
## settlements and ships, fully for players at war with it (the pirate), a little
## (PEACE_WEIGHT) for the others; after an attack ALARM_SHIPS more for ALARM_MINUTES
## (ALARM_SHIPS_AFTER_LOSS after losing a warship), while its combat ship and cannon goals
## get their alarm priority; at most one warship per RESIDENCES_PER_SHIP tents (at least
## one) and MAX_SHIPS. It also keeps the map of danger (danger_near) for its towers.
## Saved with the AI (the fork's was not): an AI that was attacked stays alarmed after loading.

const TICK_SECONDS := 30
const HOME_GUARD := 2
const SIGHT := 30.0         # tiles around its warehouses and ships in which it sees warships
const ATTACK_SIGHT := 20.0  # a hostile warship this close when a ship took damage
const DANGER_CELL := 5      # the danger map's cells, in tiles
# personality NavyPlanner
const THREAT_RATIO := 0.8
const PEACE_WEIGHT := 0.25
const FORGET_MINUTES := 10
const ALARM_SHIPS := 1
const ALARM_SHIPS_AFTER_LOSS := 2
const ALARM_MINUTES := 5
const RESIDENCES_PER_SHIP := 15
const MAX_SHIPS := 6
const DANGER_SEEN := 1.0
const DANGER_HIT := 3.0
const DANGER_MINUTES := 20
const DANGER_CELL_CAP := 10.0
const TPS := 16
# the port's (Standard and Hard): a blockade. BLOCKADE_LOSSES own trade ships sunk under fire
# within BLOCKADE_WINDOW minutes: no new trade ships for BLOCKADE_MINUTES, the gold and the
# boat builder free for the frigate's cannons and the frigate. Seed 3: Hard sank 48 of
# Standard's ships, most just built at the same spot; the next one always took the gold and
# the yard, so it never had a frigate
const BLOCKADE_LOSSES := 3
const BLOCKADE_WINDOW := 10
const BLOCKADE_MINUTES := 15

var ai
var _sightings := {}     # player id -> {ship id: tick last seen}
var _alarm_until := -1
var _alarm_ships := 0
var _health := {}        # own ship id -> health at the last tick
var _sunk_under_fire := false
var _warships := {}      # own warship ids at the last tick
var wanted := 0
var _danger := {}        # Vector2i cell -> [weight, tick of the last note]
var _trade_losses := []  # ticks: own trade ships sunk under fire
var _blockade_until := -1


func _init(owner) -> void:
	ai = owner
	ai.sim.combat.sunk.connect(_on_sunk)
	ai.sim.combat.building_hit.connect(_on_building_hit)
	ai.sim.add_call(tick, 1)


var sim:
	get:
		return ai.sim


## Lists, in the order of the dictionaries (it decides the order of the danger notes).
func save_state() -> Dictionary:
	return {"alarm_until": _alarm_until, "alarm_ships": _alarm_ships, "sunk_under_fire": _sunk_under_fire,
		"wanted": wanted, "warships": _warships.keys(),
		"health": _health.keys().map(func(id): return [id, _health[id]]),
		"sightings": _sightings.keys().map(func(o): return [o, _sightings[o].keys().map(
			func(id): return [id, _sightings[o][id]])]),
		"danger": _danger.keys().map(func(c): return [c.x, c.y, _danger[c][0], _danger[c][1]]),
		"trade_losses": _trade_losses, "blockade_until": _blockade_until}


func load_state(d: Dictionary) -> void:
	_alarm_until = int(d.get("alarm_until", -1))
	_alarm_ships = int(d.get("alarm_ships", 0))
	_sunk_under_fire = bool(d.get("sunk_under_fire", false))
	wanted = int(d.get("wanted", 0))
	_warships = {}
	for id in d.get("warships", []):
		_warships[int(id)] = true
	_health = {}
	for e in d.get("health", []):
		_health[int(e[0])] = float(e[1])
	_sightings = {}
	for e in d.get("sightings", []):
		var seen := {}
		for f in e[1]:
			seen[int(f[0])] = int(f[1])
		_sightings[str(e[0])] = seen
	_trade_losses = d.get("trade_losses", []).map(func(t): return int(t))
	_blockade_until = int(d.get("blockade_until", -1))
	_danger = {}
	for e in d.get("danger", []):
		_danger[Vector2i(int(e[0]), int(e[1]))] = [float(e[2]), int(e[3])]


func alarmed() -> bool:
	return sim.tick < _alarm_until


## Standard and Hard: too many trade ships lost lately, no new ones for a while.
func blockaded() -> bool:
	return sim.tick < _blockade_until


## At war with another player (the pirate alone does not count), or alarmed.
func at_war() -> bool:
	if alarmed():
		return true
	for p in sim.players:
		if p.id != ai.player.id and sim.are_enemies(ai.player.id, p.id):
			return true
	return false


func note_danger(at: Vector2, weight: float) -> void:
	var cell := Vector2i(floori(at.x / DANGER_CELL), floori(at.y / DANGER_CELL))
	_danger[cell] = [minf(DANGER_CELL_CAP, _danger_weight(cell, sim.tick) + weight), sim.tick]


func _danger_weight(cell: Vector2i, now: int) -> float:
	if not _danger.has(cell):
		return 0.0
	var fade := float(DANGER_MINUTES * 60 * TPS)
	return float(_danger[cell][0]) * maxf(0.0, 1.0 - (now - int(_danger[cell][1])) / fade)


## The danger within radius of a point (cell centres), without the cells guarded(x, y).
func danger_near(point: Vector2, radius: float, guarded := Callable()) -> float:
	var total := 0.0
	for cell in _danger:
		var cx: float = cell.x * DANGER_CELL + DANGER_CELL / 2.0
		var cy: float = cell.y * DANGER_CELL + DANGER_CELL / 2.0
		if (cx - point.x) ** 2 + (cy - point.y) ** 2 <= radius * radius \
				and (not guarded.is_valid() or not guarded.call(cx, cy)):
			total += _danger_weight(cell, sim.tick)
	return total


func _forget_danger(now: int) -> void:
	for cell in _danger.keys():
		if _danger_weight(cell, now) <= 0.0:
			_danger.erase(cell)


func warships() -> Array:
	return ai.own_ships().filter(func(s): return sim.combat.is_warship(s))


func tick() -> void:
	sim.add_call(tick, TICK_SECONDS * TPS)
	update()


func update() -> void:
	var now: int = sim.tick
	_look_around(now)
	_notice_attacks(now)
	wanted = _wanted(now)
	var have: int = warships().size() + ai.num_combat_ships_being_built()
	ai.need_more_combat_ships = have < wanted


func _is_hostile(id: String) -> bool:
	return sim.are_enemies(ai.player.id, id)


func _weight(id: String) -> float:
	if _is_hostile(id):
		return 1.0
	if sim.are_allies(ai.player.id, id):
		return 0.0
	return PEACE_WEIGHT


func _settlement_points() -> Array:
	var out := []
	for sm in ai.settlement_managers:
		var w = sm.warehouse()
		if w != null:
			out.append(Vector2(w.origin) + Vector2(sim.size_of(w) - Vector2i.ONE) / 2.0)
	return out


func _lookout_points() -> Array:
	var out := []
	for s in ai.own_ships():
		out.append(Vector2(sim.ship_cell(s)))
	out.append_array(_settlement_points())
	return out


func _near_any(at: Vector2, points: Array, radius: float) -> bool:
	for p in points:
		if p.distance_to(at) <= radius:
			return true
	return false


func _look_around(now: int) -> void:
	var points := _lookout_points()
	var seen := {}  # player id -> [ships]
	for s in sim.combat.all_ships():
		var owner := str(s.get("owner", ""))
		if owner == str(ai.player.id) or owner == "" or s.get("removed", false) or not sim.combat.is_warship(s):
			continue
		if _near_any(Vector2(sim.ship_cell(s)), points, SIGHT):
			if not seen.has(owner):
				seen[owner] = []
			seen[owner].append(s)
	var home := _settlement_points()
	for owner in seen:
		if not _sightings.has(owner):
			_sightings[owner] = {}
		for s in seen[owner]:
			_sightings[owner][int(s.id)] = now
		if _is_hostile(owner):
			var ships: Array = seen[owner].duplicate()
			ships.sort_custom(func(a, b): return int(a.id) < int(b.id))
			for s in ships:
				if _near_any(Vector2(sim.ship_cell(s)), home, SIGHT):
					note_danger(Vector2(sim.ship_cell(s)), DANGER_SEEN)
	_forget_danger(now)
	var forget := FORGET_MINUTES * 60 * TPS
	var alive := {}
	for s in sim.combat.all_ships():
		if not s.get("removed", false):
			alive[int(s.id)] = true
	for owner in _sightings.keys():
		for id in _sightings[owner].keys():
			if now - int(_sightings[owner][id]) > forget or not alive.has(id):
				_sightings[owner].erase(id)
		if _sightings[owner].is_empty():
			_sightings.erase(owner)


func _hostile_warship_near(at: Vector2) -> bool:
	for s in sim.combat.all_ships():
		if s.get("removed", false) or not sim.combat.is_warship(s):
			continue
		var owner := str(s.get("owner", ""))
		if owner != "" and _is_hostile(owner) and Vector2(sim.ship_cell(s)).distance_to(at) <= ATTACK_SIGHT:
			return true
	return false


func _notice_attacks(now: int) -> void:
	var damaged := false
	var health := {}
	for s in ai.own_ships():
		if not s.has("health"):
			continue
		var h := float(s.health)
		health[int(s.id)] = h
		if h < float(_health.get(int(s.id), h)) and _hostile_warship_near(Vector2(sim.ship_cell(s))):
			damaged = true
			note_danger(Vector2(sim.ship_cell(s)), DANGER_HIT)
	_health = health
	if _sunk_under_fire:
		damaged = true
		_sunk_under_fire = false
	var ships := {}
	for s in warships():
		ships[int(s.id)] = true
	var lost := false
	for id in _warships:
		if not ships.has(id):
			lost = true
	_warships = ships
	var more := 0
	if lost:
		more = ALARM_SHIPS_AFTER_LOSS
	elif damaged:
		more = ALARM_SHIPS
	if more > 0:
		if not alarmed():
			_alarm_ships = 0
		_alarm_ships = maxi(_alarm_ships, more)
		_alarm_until = now + ALARM_MINUTES * 60 * TPS


## AIPlayer.remove_unit: a ship sunk since the last tick, near a hostile warship.
func _on_sunk(ship: Dictionary) -> void:
	if str(ship.get("owner", "")) == str(ai.player.id) and _hostile_warship_near(Vector2(sim.ship_cell(ship))):
		_sunk_under_fire = true
		if not sim.combat.is_warship(ship) and ai.difficulty.pauses_trade_under_blockade():
			var now: int = sim.tick
			_trade_losses = _trade_losses.filter(func(t): return now - int(t) < BLOCKADE_WINDOW * 60 * TPS)
			_trade_losses.append(now)
			if _trade_losses.size() >= BLOCKADE_LOSSES:
				_blockade_until = now + BLOCKADE_MINUTES * 60 * TPS
				_trade_losses = []


## Building.start_repairs: a hit on one of its buildings is danger there (once in 30 s).
const DANGER_HIT_SECONDS := 30
func _on_building_hit(b: Dictionary) -> void:
	if sim.building_owner(b) != str(ai.player.id):
		return
	var last = b.get("danger_noted")
	if last != null and sim.tick - int(last) < DANGER_HIT_SECONDS * TPS:
		return
	b.danger_noted = sim.tick
	var s: Vector2i = sim.size_of(b)
	note_danger(Vector2((2 * b.origin.x + s.x - 1) / 2.0, (2 * b.origin.y + s.y - 1) / 2.0), DANGER_HIT)


## Cannons to keep in stock: those of the warships still wanted, or of one.
func cannons_wanted() -> int:
	var missing: int = wanted - warships().size() - ai.num_combat_ships_being_built()
	return ai.FRIGATE_CANNONS * maxi(1, missing)


func threat() -> float:
	var total := 0.0
	for owner in _sightings:
		total += _weight(owner) * _sightings[owner].size()
	return total


func _wanted(_now: int) -> int:
	var settlements := 0
	var residences := 0
	for sm in ai.settlement_managers:
		if not sm.land_manager.feeder_island:
			settlements += 1
		residences += sm.count_buildings("tent")
	var n := mini(HOME_GUARD, settlements)
	n += ceili(THREAT_RATIO * threat() - 1e-9)
	if alarmed():
		n += _alarm_ships
	var cap := mini(MAX_SHIPS, maxi(1, residences / RESIDENCES_PER_SHIP))
	return mini(n, cap)
