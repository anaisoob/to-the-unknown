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
	"seed_chance": 0.015,
	"expansion_radius": 4,
	"res": "98",                   # RES.BLACKDEATH
	"min_tier": 2,                 # TIER.SETTLERS
	"min_residences": 5,
	"status": "black_death",       # BlackDeathStatusIcon
	"message": "BUILDING_INFECTED_BY_BLACK_DEATH",
}
const KINDS := [FIRE, BLACK_DEATH]  # DisasterManager.disasters, in this order

var sim:  # held weakly: the simulation owns this (no reference cycle)
	get:
		return _sim.get_ref()
var _sim: WeakRef
var rng := RandomNumberGenerator.new()  # own stream: disasters do not shift the others
var enabled := true                 # world property disasters_enabled (start option)
var next_run := CALL_EVERY          # tick of the next DisasterManager.run
var active = null                   # the settlement's disaster: {"kind", "affected", "next_expand",
                                    # "healed"} (healed: black death, by building id, not saved as in UH)
var epoch := 0                      # stops the expansion calls of a disaster that ended
var spread_override := -1.0         # tests: the chance per tile when spreading


func _init(simulation, seed: int) -> void:
	_sim = weakref(simulation)
	rng.seed = seed + 41


func start() -> void:
	sim.add_call(run, next_run - sim.tick)


## DisasterManager.run: per settlement and disaster type one chance, if nothing is going on.
func run() -> void:
	next_run = sim.tick + CALL_EVERY
	sim.add_call(run, CALL_EVERY)
	if not enabled:
		return
	for kind in KINDS:
		if active == null and rng.randf() <= float(kind.seed_chance) and can_breakout(kind):
			breakout(kind)


func residences() -> Array:
	return sim.buildings.filter(func(b): return sim.data(b).settler)


## BuildingInfluencingDisaster.can_breakout: the player is pioneer or higher and the
## settlement has more than MIN_INHABITANTS_FOR_BREAKOUT residences.
func can_breakout(kind: Dictionary) -> bool:
	return sim.settler_level >= int(kind.min_tier) and residences().size() > int(kind.min_residences)


## Disaster.breakout + BuildingInfluencingDisaster.breakout: a random residence first.
func breakout(kind: Dictionary, building = null) -> void:
	epoch += 1
	active = {"kind": kind, "affected": [], "next_expand": sim.tick + EXPANSION_TIME, "healed": {}}
	sim.add_call(expand.bind(epoch), EXPANSION_TIME)
	if building == null:
		var possible := residences()
		building = possible[rng.randi_range(0, possible.size() - 1)]
	infect(building)


func burning(b: Dictionary) -> bool:
	return b.has("disaster_ends")


func infect(b: Dictionary, havoc_in := TIME_BEFORE_HAVOC) -> void:
	var kind: Dictionary = active.kind
	if active.healed.has(b.id):
		return  # BlackDeathDisaster.infect: healed ones stay healthy
	b.disaster_ends = sim.tick + havoc_in
	active.affected.append(b)
	sim.alter(b, kind.res, 1)
	sim.add_call(wreak_havoc.bind(b, int(b.disaster_ends)), havoc_in)
	if active.affected.size() == 1:  # IngameGui._on_new_disaster: only for the first one
		sim.message.emit(kind.message, b.origin, {})
	sim.building_changed.emit(b)


## BuildingInfluencingDisaster.expand: from every affected building, each residence tile
## within the radius gets one chance; the first hit catches it and the round ends.
func expand(for_epoch: int) -> void:
	if for_epoch != epoch or active == null:
		return
	if active.affected.is_empty():
		end()
		return
	active.next_expand = sim.tick + EXPANSION_TIME
	sim.add_call(expand.bind(epoch), EXPANSION_TIME)
	var kind: Dictionary = active.kind
	var r: int = int(kind.expansion_radius)
	var at := {}  # tile -> residence
	for s in residences():
		for c in sim.cells_of(s):
			at[c] = s
	for b in active.affected.duplicate():
		var size: Vector2i = sim.size_of(b)
		for y in range(b.origin.y - r, b.origin.y + size.y + r):
			for x in range(b.origin.x - r, b.origin.x + size.x + r):
				var c := Vector2i(x, y)
				var d2: int = sim.rect_distance2(b.origin, size, c)
				# Rect.get_radius_coordinates without its own tiles; only the settlement's ground
				if d2 == 0 or d2 > r * r or not sim.area.has(c):
					continue
				var o = at.get(c)
				if o == null or burning(o):
					continue
				var chance: float = spread_override if spread_override >= 0 else float(kind.seed_chance)
				if rng.randf() <= chance:
					infect(o)
					return


## Disaster.recover: put out (fire service) or torn down; takes the resource back out.
func recover(b: Dictionary) -> void:
	if not burning(b):
		return
	b.erase("disaster_ends")
	var res: String = active.kind.res
	if int(b.inv.get(res, 0)) > 0:
		b.inv[res] = 0
	sim.erase_same(active.affected, b)
	if active.kind.type == "black_death":
		active.healed[b.id] = true  # BlackDeathDisaster.recover
	sim.building_changed.emit(b)


func wreak_havoc(b: Dictionary, ends: int) -> void:
	if b.get("removed", false) or int(b.get("disaster_ends", -1)) != ends:
		return  # put out, torn down or caught it again since
	if active.kind.type == "black_death":
		# BlackDeathDisaster.wreak_havoc: 1..all of them die (randint), again in 30 s;
		# with one left the house counts as healed. It stays affected meanwhile.
		if int(b.inhabitants) > 1:
			b.inhabitants = int(b.inhabitants) - rng.randi_range(1, int(b.inhabitants))
			b.disaster_ends = sim.tick + TIME_BEFORE_HAVOC
			sim.add_call(wreak_havoc.bind(b, int(b.disaster_ends)), TIME_BEFORE_HAVOC)
			sim.building_changed.emit(b)
			sim.inventory_changed.emit()
		else:
			recover(b)
		return
	# FireDisaster.wreak_havoc: the building burns down to a ruin
	b.erase("disaster_ends")
	sim.erase_same(active.affected, b)
	sim.settler_ruined.emit(b)  # Settler.make_ruin


## DisasterManager.end_disaster
func end() -> void:
	epoch += 1
	active = null


## Fire, black death: only a DisasterRecoveryCollector may take them out of a house.
func is_disaster_res(r: String) -> bool:
	for kind in KINDS:
		if kind.res == r:
			return true
	return false


func affects_settlement() -> bool:
	return active != null


func status_of(b: Dictionary) -> String:
	return str(active.kind.status) if active != null and burning(b) else ""


# --- saving (DisasterManager.save / Disaster.save / building_influencing_disaster) ----------

func save_state() -> Dictionary:
	var out := {"rng": str(rng.state), "enabled": enabled, "next_run": next_run}
	if active != null:
		out.active = {"type": active.kind.type, "next_expand": active.next_expand,
			"affected": active.affected.map(func(b): return [b.id, int(b.disaster_ends)])}
	return out


## After the buildings; an older save without disasters starts the clock now.
func load_state(d: Dictionary, by_id: Dictionary) -> void:
	active = null
	epoch += 1
	if d.is_empty():
		next_run = sim.tick + CALL_EVERY
		start()
		return
	rng.state = int(d.rng)
	enabled = bool(d.get("enabled", true))
	next_run = int(d.next_run)
	start()
	if d.has("active"):
		var a: Dictionary = d.active
		var kind: Dictionary = KINDS.filter(func(k): return k.type == a.type)[0]
		active = {"kind": kind, "affected": [], "next_expand": int(a.next_expand), "healed": {}}
		sim.add_call(expand.bind(epoch), int(a.next_expand) - sim.tick)
		for e in a.affected:
			var b: Dictionary = by_id[int(e[0])]
			# Disaster.infect with load: the resource came back with the storage
			b.disaster_ends = int(e[1])
			active.affected.append(b)
			sim.add_call(wreak_havoc.bind(b, int(b.disaster_ends)), int(b.disaster_ends) - sim.tick)
