extends RefCounted
## The production goals of an AI settlement so far, with their building evaluators:
## BoardsGoal (lumberjacks, horizons/ai/aiplayer/building/lumberjack.py), FoodGoal
## (fishermen, building/fisher.py with its FisherSimulator), SignalFireGoal
## (building/signalfire.py). ProductionChain reduced to what these chains need: the
## required production per tick against the capacity of the buildings there are.

const Geom := preload("res://scripts/ai/geom.gd")

# personality/default.py
const BOARDS_GOAL := ["BoardsGoal", 950, 0, 0]
const FOOD_GOAL := ["FoodGoal", 800, 0, 0]
const SIGNAL_FIRE_GOAL := ["SignalFireGoal", 750, 0, 0]
const PRODUCTION_LEVEL_MULTIPLIER := 1.1
const DUMMY_BOARDS_REQUIREMENT := 0.01
const LJ_ALIGNMENT_IMPORTANCE := 0.5
const LJ_NEW_TREE := 3
const LJ_SHARED_TREE := 1
const LJ_MIN_FOREST_VALUE := 30
const LJ_MAX_FOREST_VALUE := 100
const SF_ALIGNMENT_IMPORTANCE := 1.5
const FISHER_MAX_OPTIONS := 30
# BuildingEvaluator alignment
const ALIGNMENT_ROAD := 3
const ALIGNMENT_PRODUCTION_BUILDING := 1
const ALIGNMENT_OTHER_BUILDING := 1
const ALIGNMENT_EDGE := 1
# FisherSimulator / FisherEvaluator
const REFILL_CYCLE_IN_TILES := 12
const MOVE_TIME := 12
const FISH_RESPAWN_TIME := 480
const SIMULATION_TIME := 4800
const WORK_DURATION := 16
const WAIT_TICKS := 32
const TPS := 16

const BOARDS := "4"
const FOOD := "5"
const MOVES := [Vector2i(-1, 0), Vector2i(0, -1), Vector2i(0, 1), Vector2i(1, 0)]

var sm


func _init(settlement_manager) -> void:
	sm = settlement_manager


func world() -> Dictionary:
	return sm.ai.main.world


func data(kind: String) -> Dictionary:
	return world().buildings[kind]


func size_of(kind: String) -> Vector2i:
	var s: Array = data(kind).size
	return Vector2i(int(s[0]), int(s[1]))


## AbstractBuilding.get_expected_production_level: one building's goods per tick.
func expected_production(kind: String, res: String) -> float:
	for line in data(kind).get("productions", []):
		if line.produces.has(res):
			return float(line.produces[res]) / float(line.time) / TPS
	return 0.0


func own_buildings(kind: String) -> Array:
	return sm.ai.sim.buildings.filter(func(b): return b.kind == kind and is_same(sm.ai.sim.settlement_of(b), sm.settlement))


## get_resource_production_requirement: boards a dummy amount, food what the tents eat.
func requirement(res: String) -> float:
	if res == BOARDS:
		return DUMMY_BOARDS_REQUIREMENT
	var total := 0.0
	for tent in own_buildings("tent"):
		for p in tent.get("lines", []):
			if p.line.consumes.has(res):
				total += float(p.line.consumes[res]) / float(p.line.time) / TPS
	return total


## The capacity there is: lumberjacks at their expected level, fishermen times their
## utilisation (AbstractFisher.get_production_level).
func production(res: String) -> float:
	if res == BOARDS:
		return own_buildings("lumberjack").size() * expected_production("lumberjack", BOARDS)
	var total := 0.0
	for f in own_buildings("fisherman"):
		total += expected_production("fisherman", FOOD) * sm.ai.sim.utilization(f)
	return total


func add_goals(goals: Array, tents: int) -> void:
	for g in [BOARDS_GOAL, FOOD_GOAL, SIGNAL_FIRE_GOAL]:
		if int(sm.ai.player.settler_level) < int(g[3]) or int(g[2]) > tents:
			continue
		var active := false
		match g[0]:
			"BoardsGoal":
				active = production(BOARDS) + 1e-7 <= requirement(BOARDS) * PRODUCTION_LEVEL_MULTIPLIER
			"FoodGoal":
				active = production(FOOD) + 1e-7 <= requirement(FOOD) * PRODUCTION_LEVEL_MULTIPLIER
			"SignalFireGoal":
				active = own_buildings("signalfire").is_empty()
		if active:
			goals.append([int(g[1]), goals.size(), sm, str(g[0])])


func execute(name: String) -> String:
	match name:
		"BoardsGoal":
			return build_best("lumberjack", _lumberjack_options())
		"FoodGoal":
			return build_best("fisherman", _fisher_options())
		"SignalFireGoal":
			return build_best("signalfire", _signal_fire_options())
	return "skip"


# --- AbstractBuilding.build --------------------------------------------------------------

## The evaluators from best to worst value; the first that is not impossible decides.
func build_best(kind: String, options: Array) -> String:
	if not sm.have_resources(kind):
		return "need_resources"
	options.sort_custom(func(a, b): return a[0] > b[0])
	for o in options:
		var result := _execute(kind, o)
		if result != "impossible":
			return result
	return "impossible"


## BuildingEvaluator.execute: goods for the building and its road, the road, the building.
func _execute(kind: String, option: Array) -> String:
	var origin: Vector2i = option[1]
	var pb = sm.production_builder
	var path = []
	if option[2]:  # need_collector_connection
		path = pb.road_to(Rect2i(origin, size_of(kind)))
		if path == null:
			return "impossible"
		var costs: Dictionary = data(kind).costs.duplicate()
		var new_tiles: int = path.filter(func(c): return not sm.ai.main.roads.has(c)).size()
		for r in world().trail_costs:
			costs[r] = int(costs.get(r, 0)) + int(world().trail_costs[r]) * new_tiles
		if not sm.ai.sim.can_afford(costs, 1, sm.settlement):
			return "need_resources"
		if not pb.build_road(path):
			return "impossible"
	if not sm.build(kind, origin):
		return "unknown_error"
	pb.register(Geom.cells(Rect2i(origin, size_of(kind))), "reserved")
	pb.register([origin], kind)
	if kind == "lumberjack":
		_plant_forest(origin)
	return "ok"


# --- candidate spots ---------------------------------------------------------------------

## _get_buildability_intersection: free in the production plan (or the coast), in the
## settlement, buildable; with a collector connection also in a collector's reach.
func _spots(kind: String, need_collector := true) -> Array:
	var pb = sm.production_builder
	var size := size_of(kind)
	var out := []
	var keys: Array = pb.plan.keys()
	keys.sort()
	for c in keys:
		if not pb.is_free(c):
			continue
		var ok := true
		for c2 in Geom.cells(Rect2i(c, size)):
			if not pb.is_free(c2) or not sm.in_settlement(c2):
				ok = false
				break
		if not ok or not sm.ai.main.can_build(kind, c, 45, false, sm.ai.player.id):
			continue
		if need_collector and not pb.in_collector_reach(Rect2i(c, size)):
			continue
		out.append(c)
	return out


func alignment(outline: Array) -> int:
	var pb = sm.production_builder
	var a := 0
	for c in outline:
		if sm.land_manager.roads.has(c) or sm.ai.main.roads.has(c):
			a += ALIGNMENT_ROAD
		elif pb.plan.has(c):
			if pb.plan[c] != "none":
				a += ALIGNMENT_PRODUCTION_BUILDING
		elif sm.in_settlement(c):
			var o = sm.ai.main.occupied.get(c)
			if o != null and not sm.ai.main._buildable_upon(o):
				a += ALIGNMENT_OTHER_BUILDING
		else:
			a += ALIGNMENT_EDGE
	return a


## The tiles around a set of tiles (sharing a side).
static func outline_of(cells: Array) -> Array:
	var inside := {}
	for c in cells:
		inside[c] = true
	var out := {}
	for c in cells:
		for m in MOVES:
			if not inside.has(c + m):
				out[c + m] = true
	return out.keys()


## Rect.get_radius_coordinates: the tiles within the radius of the rectangle (not itself
## unless include_self).
static func radius_cells(r: Rect2i, radius: int, include_self := false) -> Array:
	var out := []
	for x in range(r.position.x - radius, r.end.x + radius):
		for y in range(r.position.y - radius, r.end.y + radius):
			var p := Vector2i(x, y)
			if not include_self and r.has_point(p):
				continue
			if Geom.distance_rect_rect_sq(r, Rect2i(p, Vector2i.ONE)) <= radius * radius:
				out.append(p)
	return out


# --- LumberjackEvaluator -----------------------------------------------------------------

func _lumberjack_options() -> Array:
	var pb = sm.production_builder
	var radius := int(data("lumberjack").radius)
	var size := size_of("lumberjack")
	var coast: Dictionary = sm.land_manager.coast_cells()
	var options := []
	for c in _spots("lumberjack"):
		var r := Rect2i(c, size)
		var area := 0
		for t in radius_cells(r, radius):
			if pb.plan.has(t) and not coast.has(t):
				if pb.plan[t] == "none":
					area += LJ_NEW_TREE
				elif pb.plan[t] == "tree":
					area += LJ_SHARED_TREE
		area = mini(area, LJ_MAX_FOREST_VALUE)
		if area < LJ_MIN_FOREST_VALUE:
			continue
		var outline := outline_of(radius_cells(r, radius, true))
		options.append([area + alignment(outline) * LJ_ALIGNMENT_IMPORTANCE, c, true])
	return options


## LumberjackEvaluator.execute: the free tiles in its reach become forest - the trees
## there are kept, the empty settlement tiles get young trees while the gold lasts.
func _plant_forest(origin: Vector2i) -> void:
	var pb = sm.production_builder
	var main = sm.ai.main
	var coast: Dictionary = sm.land_manager.coast_cells()
	var forest := []
	for t in radius_cells(Rect2i(origin, size_of("lumberjack")), int(data("lumberjack").radius)):
		if not pb.plan.has(t) or pb.plan[t] != "none" or coast.has(t):
			continue
		var o = main.occupied.get(t)
		if o != null and o.kind == "tree":
			forest.append(t)
		elif sm.in_settlement(t) and o == null and not main.roads.has(t):
			if not sm.ai.sim.can_afford(data("tree").costs, 1, sm.settlement):
				break
			if main._plant_tree(t, sm.ai.player.id):  # it pays from the settlement there
				forest.append(t)
	pb.register(forest, "tree")


# --- FisherEvaluator ---------------------------------------------------------------------

func fish_near(c: Vector2i) -> Array:
	var radius := int(data("fisherman").radius)
	var out := []
	for o in sm.ai.main.objects:
		if o.kind == "fishdeposit" and Geom.distance_rect_rect_sq(Rect2i(c, size_of("fisherman")),
				Rect2i(o.origin, Vector2i(int(o.get("w", 1)), int(o.get("h", 1))))) <= radius * radius:
			out.append(o)
	return out


func _fisher_options() -> Array:
	var spots := _spots("fisherman")
	var pool := spots.duplicate()
	var sample := []
	for i in mini(pool.size(), FISHER_MAX_OPTIONS):
		var j: int = sm.ai.rng.randi_range(0, pool.size() - 1)
		sample.append(pool[j])
		pool.remove_at(j)
	var options := []
	var r_size := size_of("fisherman")
	for c in sample:
		var tiles_used := 0.0
		var value := 0.0
		var fish := fish_near(c)
		fish.sort_custom(func(a, b): return Geom.distance_rect_rect(Rect2i(c, r_size), Rect2i(a.origin, Vector2i.ONE)) \
				< Geom.distance_rect_rect(Rect2i(c, r_size), Rect2i(b.origin, Vector2i.ONE)))
		var last_usable: int = sm.ai.sim.tick - 60 * TPS
		for f in fish:
			if int(f.get("last_usage_tick", -1000000)) > last_usable:
				continue  # the fish deposit seems to be in use already
			var d := Geom.distance_rect_rect(Rect2i(c, r_size), Rect2i(f.origin, Vector2i.ONE)) + 1.0
			if tiles_used >= REFILL_CYCLE_IN_TILES:
				value += minf(1.0, (3 * REFILL_CYCLE_IN_TILES - tiles_used) / d) / 10.0
			else:
				value += minf(1.0, (REFILL_CYCLE_IN_TILES - tiles_used) / d)
			tiles_used += d
			if tiles_used >= 3 * REFILL_CYCLE_IN_TILES:
				break
		if value < 1.5:
			continue
		options.append([value, c, true])
	return options


# --- SignalFireEvaluator -----------------------------------------------------------------

func _signal_fire_options() -> Array:
	var wh = sm.warehouse()
	if wh == null:
		return []
	var radius := int(data("signalfire").radius)
	var in_reach := {}
	for t in radius_cells(Rect2i(wh.origin, sm.ai.sim.size_of(wh)), radius):
		in_reach[t] = true
	var options := []
	for c in _spots("signalfire", false):
		if not in_reach.has(c):
			continue
		var sea := 0
		for t in radius_cells(Rect2i(c, Vector2i.ONE), radius):
			if sm.ai.main.sea_cells.has(t):
				sea += 1
		var outline := outline_of([c])
		options.append([sea + alignment(outline) * SF_ALIGNMENT_IMPORTANCE, c, false])
	return options
