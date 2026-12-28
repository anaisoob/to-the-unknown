extends RefCounted
## Tearing buildings that are not needed any more (the port's own, Standard and Hard; the
## fork's AI never does). One building every INTERVAL while broke, or on Hard when its
## goods are in surplus. A workshop must have made nothing for IDLE, have another of its
## kind in the settlement, and the remaining production must suffice for all demand.

const KINDS := ["weaver", "distillery", "tobacconist", "saltponds", "brickyard", "charcoalburner", "smeltery",
	"toolmaker", "butchery", "brewery", "windmill", "bakery", "pastryshop"]
const IDLE := 10 * 60 * 16
const INTERVAL := 5 * 60 * 16

var ai
var idle_since := {}  # building id -> tick
var last := -INTERVAL


func _init(owner) -> void:
	ai = owner


func tick() -> void:
	if not ai.difficulty.closes_idle_buildings():
		return
	var now: int = ai.sim.tick
	var idle := {}
	var best = null  # [running cost, idle ticks, id, building]
	var may: bool = now - last >= INTERVAL
	var broke: bool = ai.difficulty.broke()
	for sm in ai.settlement_managers:
		if sm.land_manager.feeder_island:
			continue  # its quotas only hold during its own tick
		for kind in KINDS:
			var own: Array = sm.production.own_buildings(kind)
			for b in own:
				if b.lines.any(func(p): return ai.sim.produced_lately(p)):
					continue
				var id := int(b.id)
				idle[id] = int(idle_since.get(id, now))
				if not may or own.size() < 2 or ai.sim.running_cost(b) == 0 or now - int(idle[id]) < IDLE:
					continue
				if not broke and (not ai.difficulty.closes_surplus() or not surplus(sm, b)):
					continue
				if not spare(sm, b):
					continue
				var e := [ai.sim.running_cost(b), now - int(idle[id]), id, b]
				if best == null or e[0] > best[0] or (e[0] == best[0] and (e[1] > best[1] or (e[1] == best[1] and id > best[2]))):
					best = e
	idle_since = idle
	if best != null:
		last = now
		idle_since.erase(best[2])
		ai.tear(best[3])


## Hard can free land and running costs even while solvent when the unused goods fill storage.
func surplus(sm, b: Dictionary) -> bool:
	for line in ai.sim.data(b).productions:
		for res in line.produces:
			if int(sm.settlement.inventory.get(res, 0)) < maxi(30, int(sm.settlement.limit) / 2) \
					or sm.production.player_lacking().has(res):
				return false
	return true


## Whether the others make all the settlement needs (and its other settlements asked for).
## Not by the plans' quotas: those of a goal that is not looked at any more (too few tents)
## stay reserved.
func spare(sm, b: Dictionary) -> bool:
	var production = sm.production
	for line in ai.sim.data(b).productions:
		for res in line.produces:
			var mine: float = production.expected_production(b.kind, res)
			var left: float
			var need := 0.0
			if res == production.FOOD:  # several kinds make it
				left = production.chains.choice_final(production.chains.chain(res)) - mine * production._butchery_share(b)
				need = production.requirement(res)
			else:
				left = production.production_of(b.kind, res) - mine
				for root in [production.TEXTILE, production.GET_TOGETHER, production.SALT, production.TOBACCO_PRODUCTS, production.BEER,
						production.MEAT, production.BREAD, production.CANDLES,
						production.TOOLS, production.BRICKS, production.CANNON]:
					need += production.requirement(root) * production.chains.get_ratio(res, production.chains.chain(root))
					need += production.for_others(root) / production.PRODUCTION_LEVEL_MULTIPLIER \
						* production.chains.get_ratio(res, production.chains.chain(root))
			need *= production.PRODUCTION_LEVEL_MULTIPLIER
			var d = sm.resource_manager.data.get("%s|%s" % [res, b.kind])
			if d != null:
				need += float(d.low_priority)  # exports
			if left + 1e-7 < need:
				return false
	return true


func save_state() -> Dictionary:
	return {"idle": idle_since.keys().map(func(id): return [id, idle_since[id]]), "last": last}


func load_state(d: Dictionary) -> void:
	last = int(d.get("last", -INTERVAL))
	idle_since = {}
	for e in d.get("idle", []):
		idle_since[int(e[0])] = int(e[1])
