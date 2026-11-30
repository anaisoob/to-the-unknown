extends RefCounted
## The port's half of the proof (see README.md): run in a copy of the project by run.sh.
## What the AI works out from one saved game, written as JSON.

const Geom := preload("res://scripts/ai/geom.gd")
const LandManager := preload("res://scripts/ai/landmanager.gd")
const VillageBuilder := preload("res://scripts/ai/villagebuilder.gd")
const ResourceManager := preload("res://scripts/ai/resourcemanager.gd")
const Chain := preload("res://scripts/ai/chain.gd")
const CHAINS := ["4", "5", "3", "27", "7", "6", "32", "29", "40"]


static func bounds(main) -> Array:
	return main.world.bounds


static func xy(list) -> Array:
	var out := []
	for c in list:
		out.append([c.x, c.y])
	out.sort()
	return out


static func run(main, out_path: String) -> void:
	var out := {"tick": main.sim.tick, "ais": []}
	var key := []
	for i in main.islands.size():
		key.append(xy(main.islands[i])[0])
	out.island_keys = key
	out.bounds = bounds(main)
	out.utilization = []
	for b in main.sim.of_kind("fisherman"):
		out.utilization.append([[b.origin.x, b.origin.y], main.sim.utilization(b)])
	for ai in main.ais:
		out.ais.append(_ai(main, ai))
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	f.store_string(JSON.stringify(out, "", true, true))
	f.close()


static func _ai(main, ai) -> Dictionary:
	var a := {"player": ai.player.id, "islands": {}, "settlements": []}
	ai._island_values = {}
	for i in main.islands.size():
		var lm = LandManager.new(ai, i)
		a.islands[str(i)] = {"value": ai.evaluate_island(i), "village": xy(lm.village), "production": xy(lm.production),
			"coast": xy(lm.coast_cells())}
	for sm in ai.settlement_managers:
		a.settlements.append(_settlement(main, ai, sm))
	return a


static func _options(list: Array) -> Array:
	var out := []
	for o in list:
		out.append([o[1].x, o[1].y, o[3] if o.size() > 3 else 0, o[0]])
	out.sort()
	return out


static func _settlement(main, ai, sm) -> Dictionary:
	var p = sm.production
	var pb = sm.production_builder
	var lm = sm.land_manager
	var s := {"island": lm.island, "feeder": lm.feeder_island}
	s.coast = xy(lm.coast_cells())
	s.collector_area = xy(p.collector_area())
	s.squares = p.count_available_squares(3, 1000000)
	var nodes: Dictionary = pb.path_nodes()
	var nl := []
	for c in nodes:
		nl.append([c.x, c.y, nodes[c]])
	nl.sort()
	s.nodes = nl
	var opts := {}
	var fns := {"lumberjack": p._lumberjack_options, "fisherman": p._fisher_options, "claypit": p._clay_pit_options,
		"brickyard": p._brickyard_options, "weaver": p._weaver_options, "distillery": p._distillery_options,
		"tobacconist": p._tobacconist_options, "mine": func(): return p._pit_options("mine", "24"),
		"stonepit": func(): return p._pit_options("stonepit", "51"), "charcoalburner": p._charcoal_burner_options,
		"smeltery": p._smeltery_options, "toolmaker": p._toolmaker_options, "cannonfoundry": p._cannon_foundry_options,
		"stonemason": p._stonemason_options, "saltponds": p._salt_ponds_options, "signalfire": p._signal_fire_options,
		"boatbuilder": p._boat_builder_options, "woodentower": p._tower_options}
	s.roads = {}
	for kind in fns:
		var list: Array = fns[kind].call()
		opts[kind] = _options(list)
		if list.is_empty() or not list[0][2]:
			continue
		# the road to the twelve best (by value, then place)
		list.sort_custom(func(x, y): return x[0] > y[0] if absf(x[0] - y[0]) > 1e-9 else [x[1].x, x[1].y, x[3] if x.size() > 3 else 0] < [y[1].x, y[1].y, y[3] if y.size() > 3 else 0])
		var roads := []
		for o in list.slice(0, 12):
			var orientation: int = o[3] if o.size() > 3 else 0
			var size: Vector2i = p.size_of(kind)
			if orientation == 1:
				size = Vector2i(size.y, size.x)
			var rect := Rect2i(o[1], size)
			var area: Rect2i = sm.loading_area(kind, rect, main.placing_rotation(kind, o[1])) if kind == "mine" else rect
			var path = pb.road_to(area, rect)
			roads.append([o[1].x, o[1].y, orientation, null if path == null else path.map(func(c): return [c.x, c.y])])
		s.roads[kind] = roads
	s.options = opts
	# farms
	var cache: Dictionary = p._farm_cache()
	var raw := []
	for o in cache.raw:
		raw.append([o[0], o[1].x, o[1].y, o[2]])
	raw.sort()
	s.farm_raw = raw
	s.farm_spots = xy(cache.farm)
	s.field_spots = xy(cache.field)
	s.road_spots = xy(cache.road)
	var ev := []
	var positive: Dictionary = p._positive_alignment()
	for o in cache.raw:
		var e = p._farm_evaluator(o[1], p.ROAD_CONFIGS[o[2]], int(cache.max_fields), "potatofield", cache, positive)
		if e != null:
			ev.append([o[1].x, o[1].y, o[2], e[0]])
	ev.sort()
	s.farm_evaluators = ev
	s.unused = {}
	for k in ["potatofield", "pasture", "sugarfield", "tobaccofield"]:
		s.unused[k] = xy(p.unused_fields(k))
	# the chains, from no quotas at all, in the goals' order
	s.requirement = {}
	for r in CHAINS:
		s.requirement[r] = p.requirement(r)
	sm.resource_manager = ResourceManager.new(sm)
	sm.trade_manager = sm.trade_manager.get_script().new(sm)
	p.chains = Chain.new(p)
	s.chain = {}
	for r in CHAINS:
		if lm.feeder_island:
			break
		var need: float = p.requirement(r) * p.PRODUCTION_LEVEL_MULTIPLIER
		p.chains.reserve(r, need, false)
		sm.resource_manager.refresh()
		s.chain[r] = {"got": p.chains.reserve(r, need, false), "more": p.chains.need_to_build_more(r, need),
			"final": p.chains.choice_final(p.chains.chain(r)), "cost": _cost(p, r, need)}
	# the problems and the village last (it changes the land)
	s.village = null
	if not lm.feeder_island:
		var fresh = LandManager.new(ai, lm.island)
		fresh.settlement = lm.settlement
		var keep = sm.land_manager
		sm.land_manager = fresh
		var vb = VillageBuilder.new(sm, true)
		var plan := []
		for c in vb.plan:
			plan.append([c.x, c.y, vb.plan[c][0], vb.plan[c][1], vb.plan[c][2]])
		plan.sort_custom(func(x, y): return [x[0], x[1]] < [y[0], y[1]])
		var assigned := {}
		for purpose in vb.special_building_assignments:
			var l := []
			for c in vb.special_building_assignments[purpose]:
				l.append([c.x, c.y, xy(vb.special_building_assignments[purpose][c])])
			l.sort()
			assigned[purpose] = l
		s.village = {"plan": plan, "sections": vb.num_sections, "queue": vb.tent_queue.map(func(c): return [c.x, c.y]),
			"assigned": assigned, "left": xy(fresh.village)}
		sm.land_manager = keep
	return s


static func _cost(p, r: String, need: float):
	return p.chains.chain(r).options.map(func(o): return p.chains.subtree_cost(o, need * 2.0))
