extends RefCounted
## Disasters (horizons/world/disaster): the DisasterManager seeds a disaster into the
## settlement now and then; a BuildingInfluencingDisaster starts at one residence, spreads
## to residences nearby and destroys every building it holds for too long, unless a
## DisasterRecoveryCollector (fire service, doctor) picks its resource up first.
## FireDisaster burns a house down; BlackDeathDisaster kills some of its people again and
## again until one is left, then the house is healed for the rest of this disaster.

const CALL_EVERY := 60 * 16            # DisasterManager.CALL_EVERY: once a minute
const TIME_BEFORE_HAVOC := 30 * 16     # BuildingInfluencingDisaster.TIME_BEFORE_HAVOC
const EXPANSION_TIME := TIME_BEFORE_HAVOC / 2 - 1  # tries twice to spread before havoc
# horizons/world/disaster/firedisaster.py
const FIRE := {
	"type": "fire",
	"rescue": "fireservice",       # RESCUE_BUILDING_TYPE
	"seed_chance": 0.005,          # SEED_CHANCE: per minute and also per tile when spreading
	"expansion_radius": 3,
	"res": "99",                   # RES.FIRE, put into the burning building
	"min_tier": 1,                 # MIN_BREAKOUT_TIER = TIER.PIONEERS
	"min_residences": 7,           # MIN_INHABITANTS_FOR_BREAKOUT (residences, more than 7)
	"status": "on_fire",           # FireStatusIcon
	"message": "BUILDING_ON_FIRE",  # NOTIFICATION_TYPE
}
# horizons/world/disaster/blackdeathdisaster.py
const BLACK_DEATH := {
	"type": "black_death",
	"rescue": "doctor",
	"seed_chance": 0.015,
	"expansion_radius": 4,
	"res": "98",                   # RES.BLACKDEATH
	"min_tier": 2,                 # TIER.SETTLERS
	"min_residences": 5,
	"status": "black_death",       # BlackDeathStatusIcon
	"message": "BUILDING_INFECTED_BY_BLACK_DEATH",
}
const KINDS := [FIRE, BLACK_DEATH]  # DisasterManager.disasters, in this order
# The port's: the black death breaks out by the house it would start in: rarely where a
# doctor with medical herbs reaches it, more often where no doctor reaches it at all.
const DOCTOR_WITH_HERBS := 1.0 / 3
const NO_DOCTOR := 2.0
const HERBS := "38"                 # RES.MEDICAL_HERBS

var sim:  # held weakly: the simulation owns this (no reference cycle)
	get:
		return _sim.get_ref()
var _sim: WeakRef
var rng := RandomNumberGenerator.new()  # own stream: disasters do not shift the others
var enabled := true                 # world property disasters_enabled (start option)
var next_run := CALL_EVERY          # tick of the next DisasterManager.run
# DisasterManager._active_disaster: settlement id -> {"st", "kind", "affected",
# "next_expand", "healed" (black death, by building id, not saved as in UH), "epoch"}
var actives := {}
var epoch := 0                      # stops the expansion calls of a disaster that ended
var spread_override := -1.0         # tests: the chance per tile when spreading
## Tests: the first disaster going on, or null.
var active:
	get:
		return actives.values()[0] if not actives.is_empty() else null


func _init(simulation, seed: int) -> void:
	_sim = weakref(simulation)
	rng.seed = seed + 41


func start() -> void:
	sim.add_call(run, next_run - sim.tick)


## DisasterManager.run: per settlement and disaster type one chance, if nothing is going on
## in that settlement.
func run() -> void:
	next_run = sim.tick + CALL_EVERY
	sim.add_call(run, CALL_EVERY)
	if not enabled:
		return
	var homes := _homes()
	for st in sim.settlements:
		for kind in KINDS:
			if actives.has(st.id):
				continue
			if kind.type == "black_death":
				var possible: Array = homes.get(int(st.id), [])  # (can_breakout, with the houses counted once)
				if int(sim.owner_of(st).settler_level) < int(kind.min_tier) or possible.size() <= int(kind.min_residences):
					continue
				var house: Dictionary = possible[rng.randi_range(0, possible.size() - 1)]
				if rng.randf() <= float(kind.seed_chance) * doctor_factor(house):
					breakout(kind, house, st)
			elif rng.randf() <= float(kind.seed_chance) and can_breakout(st, kind):  # (seldom: counted anew)
				breakout(kind, null, st)


## How much likelier the black death breaks out in this house: DOCTOR_WITH_HERBS when a doctor
## of its owner with medical herbs reaches it, 1 when one reaches it without herbs, NO_DOCTOR
## when none does.
func doctor_factor(house: Dictionary) -> float:
	var owner = sim.building_owner(house)
	var reached := false
	for doc in sim.of_kind("doctor"):
		if sim.building_owner(doc) != owner or doc.get("removed", false):
			continue
		var r: int = int(sim.data(doc).radius)
		if sim.rect_distance2(doc.origin, sim.size_of(doc), house.origin) > r * r:
			continue
		if int(doc.inv.get(HERBS, 0)) > 0 or doc.lines.any(func(p): return p.state == "producing" and p.line.consumes.has(HERBS)):
			return DOCTOR_WITH_HERBS
		reached = true
	return 1.0 if reached else NO_DOCTOR


## The residences of every settlement, by its id (one look at each house: for each settlement and
## disaster through all buildings took 35 ms once a minute in a big game).
func _homes() -> Dictionary:
	var out := {}
	for kind in sim.by_kind:
		if not sim.world.buildings[kind].get("settler", false):
			continue
		for b in sim.by_kind[kind]:
			var st = sim.settlement_of(b)
			if st == null:
				continue
			if not out.has(int(st.id)):
				out[int(st.id)] = []
			out[int(st.id)].append(b)
	return out


## The residences of a settlement (all of them without one: tests).
func residences(st = null) -> Array:
	return sim.buildings.filter(func(b): return sim.data(b).settler and (st == null or is_same(sim.settlement_of(b), st)))


## BuildingInfluencingDisaster.can_breakout: the settlement's owner is pioneer or higher
## (settlement.owner.settler_level: an AI's tier for its settlements) and the settlement
## has more than MIN_INHABITANTS_FOR_BREAKOUT residences.
func can_breakout(st: Dictionary, kind: Dictionary) -> bool:
	return int(sim.owner_of(st).settler_level) >= int(kind.min_tier) and residences(st).size() > int(kind.min_residences)


## Disaster.breakout + BuildingInfluencingDisaster.breakout: a random residence first.
func breakout(kind: Dictionary, building = null, st = null) -> void:
	if st == null:
		st = sim.settlement_of(building)
	epoch += 1
	var d := {"st": st, "kind": kind, "affected": [], "next_expand": sim.tick + EXPANSION_TIME,
		"healed": {}, "epoch": epoch}
	actives[st.id] = d
	sim.add_call(expand.bind(d, epoch), EXPANSION_TIME)
	if building == null:
		var possible := residences(st)
		building = possible[rng.randi_range(0, possible.size() - 1)]
	infect(d, building)


func burning(b: Dictionary) -> bool:
	return b.has("disaster_ends")


## The disaster going on where the building is, or null.
func _of(b: Dictionary):
	for d in actives.values():  # not by its settlement: its land may be gone already
		for o in d.affected:
			if is_same(o, b):
				return d
	return null


func infect(d: Dictionary, b: Dictionary, havoc_in := TIME_BEFORE_HAVOC) -> void:
	var kind: Dictionary = d.kind
	if d.healed.has(b.id):
		return  # BlackDeathDisaster.infect: healed ones stay healthy
	b.disaster_ends = sim.tick + havoc_in
	d.affected.append(b)
	sim.alter(b, kind.res, 1)
	sim.add_call(wreak_havoc.bind(b, int(b.disaster_ends)), havoc_in)
	sim.new_disaster.emit(b, kind)
	if d.affected.size() == 1:  # IngameGui._on_new_disaster: only for the first one
		sim.notify(kind.message, b.origin, {})
	sim.building_changed.emit(b)


## BuildingInfluencingDisaster.expand: from every affected building, each residence tile
## within the radius gets one chance; the first hit catches it and the round ends.
func expand(d: Dictionary, for_epoch: int) -> void:
	if for_epoch != int(d.epoch) or not is_same(actives.get(d.st.id), d):
		return
	if d.affected.is_empty():
		end(d)
		return
	d.next_expand = sim.tick + EXPANSION_TIME
	sim.add_call(expand.bind(d, for_epoch), EXPANSION_TIME)
	var kind: Dictionary = d.kind
	var r: int = int(kind.expansion_radius)
	var at := {}  # tile -> residence
	for s in residences(d.st):
		for c in sim.cells_of(s):
			at[c] = s
	for b in d.affected.duplicate():
		var size: Vector2i = sim.size_of(b)
		for y in range(b.origin.y - r, b.origin.y + size.y + r):
			for x in range(b.origin.x - r, b.origin.x + size.x + r):
				var c := Vector2i(x, y)
				var d2: int = sim.rect_distance2(b.origin, size, c)
				# Rect.get_radius_coordinates without its own tiles; only the settlement's ground
				if d2 == 0 or d2 > r * r or not d.st.area.has(c):
					continue
				var o = at.get(c)
				if o == null or burning(o):
					continue
				var chance: float = spread_override if spread_override >= 0 else float(kind.seed_chance)
				if rng.randf() <= chance:
					infect(d, o)
					return


## Disaster.recover: put out (fire service) or torn down; takes the resource back out.
func recover(b: Dictionary) -> void:
	if not burning(b):
		return
	b.erase("disaster_ends")
	var d = _of(b)
	if d == null:
		return
	var res: String = d.kind.res
	if int(b.inv.get(res, 0)) > 0:
		b.inv[res] = 0
	sim.erase_same(d.affected, b)
	if d.kind.type == "black_death":
		d.healed[b.id] = true  # BlackDeathDisaster.recover
	sim.building_changed.emit(b)


func wreak_havoc(b: Dictionary, ends: int) -> void:
	if b.get("removed", false) or int(b.get("disaster_ends", -1)) != ends:
		return  # put out, torn down or caught it again since
	var d = _of(b)
	if d == null:
		return
	if d.kind.type == "black_death":
		# BlackDeathDisaster.wreak_havoc: 1..all of them die (randint), again in 30 s;
		# with one left the house counts as healed. It stays affected meanwhile.
		if int(b.inhabitants) > 1:
			b.inhabitants = int(b.inhabitants) - rng.randi_range(1, int(b.inhabitants))
			b.plague_deaths_at = sim.tick  # its move down for too few people names the plague
			b.disaster_ends = sim.tick + TIME_BEFORE_HAVOC
			sim.add_call(wreak_havoc.bind(b, int(b.disaster_ends)), TIME_BEFORE_HAVOC)
			sim.building_changed.emit(b)
			sim.inventory_changed.emit()
		else:
			recover(b)
		return
	# FireDisaster.wreak_havoc: the building burns down to a ruin
	b.erase("disaster_ends")
	sim.erase_same(d.affected, b)
	sim.settler_ruined.emit(b)  # Settler.make_ruin


## DisasterManager.end_disaster
func end(d: Dictionary) -> void:
	epoch += 1
	actives.erase(d.st.id)


## Fire, black death: only a DisasterRecoveryCollector may take them out of a house.
func is_disaster_res(r: String) -> bool:
	for kind in KINDS:
		if kind.res == r:
			return true
	return false


## DisasterManager.is_affected
func affects_settlement(st) -> bool:
	return st != null and actives.has(st.id)


func has_plague(st) -> bool:
	return affects_settlement(st) and actives[st.id].kind.type == BLACK_DEATH.type


func status_of(b: Dictionary) -> String:
	var d = _of(b)
	return str(d.kind.status) if d != null and burning(b) else ""


# --- saving (DisasterManager.save / Disaster.save / building_influencing_disaster) ----------

func save_state() -> Dictionary:
	var out := {"rng": str(rng.state), "enabled": enabled, "next_run": next_run, "actives": []}
	for d in actives.values():
		out.actives.append({"settlement": d.st.id, "type": d.kind.type, "next_expand": d.next_expand,
			"affected": d.affected.map(func(b): return [b.id, int(b.disaster_ends)])})
	return out


## After the buildings; an older save without disasters starts the clock now.
func load_state(data: Dictionary, by_id: Dictionary) -> void:
	actives = {}
	epoch += 1
	if data.is_empty():
		next_run = sim.tick + CALL_EVERY
		start()
		return
	rng.state = int(data.rng)
	enabled = bool(data.get("enabled", true))
	next_run = int(data.next_run)
	start()
	var saved: Array = data.get("actives", [])
	if data.has("active"):  # a save from before several settlements: the first one's
		var a: Dictionary = data.active.duplicate()
		if not sim.settlements.is_empty():
			a.settlement = sim.settlements[0].id
			saved = [a]
	for a in saved:
		var st = sim.settlement_by_id(int(a.settlement))
		if st == null:
			continue
		var kind: Dictionary = KINDS.filter(func(k): return k.type == a.type)[0]
		epoch += 1
		var d := {"st": st, "kind": kind, "affected": [], "next_expand": int(a.next_expand),
			"healed": {}, "epoch": epoch}
		actives[st.id] = d
		sim.add_call(expand.bind(d, epoch), int(a.next_expand) - sim.tick)
		for e in a.affected:
			var b: Dictionary = by_id[int(e[0])]
			# Disaster.infect with load: the resource came back with the storage
			b.disaster_ends = int(e[1])
			d.affected.append(b)
			sim.add_call(wreak_havoc.bind(b, int(b.disaster_ends)), int(b.disaster_ends) - sim.tick)
