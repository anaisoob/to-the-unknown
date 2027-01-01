extends RefCounted
## ProductionBuilder (horizons/ai/aiplayer/productionbuilder.py): the plan of the
## production area (purpose per tile). So far only what the village needs: a storage tent
## that extends the settlement towards a spot (extend_settlement_with_storage). The
## production buildings come next.

const Geom := preload("res://scripts/ai/geom.gd")

var sm
var plan := {}  # Vector2i -> purpose ("none", "reserved", "warehouse", "storage", ...)
var version := 0  # counts the plan's changes (the AI's caches)
var last_collector_improvement_storage := 0
var last_collector_improvement_road := 0
var last_yard_try := -(1 << 30)  # production._build_yard: the planned forest was offered then


func _init(settlement_manager, create := true) -> void:
	sm = settlement_manager
	last_collector_improvement_storage = sm.ai.sim.tick
	last_collector_improvement_road = sm.ai.sim.tick
	for c in sm.land_manager.production:
		plan[c] = "none"
	if create:
		var wh = sm.warehouse()
		if wh != null:
			for c in sm.ai.sim.cells_of(wh):
				plan[c] = "reserved"
			plan[wh.origin] = "warehouse"
			_keep_mine_way(wh)


## The port's: the shortest way from the warehouse to an iron mountain on its land stays free of
## forest, fields and workplaces until the first mine has its road (random map 88: Hard's own
## forest shut the mountain off, no tools for two hours; seed 63: fields and pastures did).
const MINE_WAY := "mineway"
const MINE_WAY_LONGEST := 60

func _keep_mine_way(wh: Dictionary) -> void:
	var lm = sm.land_manager
	if lm.feeder_island:
		return
	var main = sm.ai.main
	var coast: Dictionary = lm.coast_cells()
	var nodes := {}
	for c in plan.keys() + lm.roads.keys():
		if (plan.get(c, "") == "none" or lm.roads.has(c)) and not coast.has(c) and main._land(c) \
				and (not main.occupied.has(c) or main._buildable_upon(main.occupied[c])):
			nodes[c] = 1.0
	var size := Vector2i(int(main.world.buildings.mine.size[0]), int(main.world.buildings.mine.size[1]))
	var best := []
	for d in sm.ai.sim.of_kind("mountain"):
		if int(sm.ai.sim.island_of.get(d.origin, -1)) != lm.island or int(d.get("inv", {}).get(sm.ai.RAW_IRON, 0)) <= 0:
			continue
		var rect := Rect2i(d.origin, size)
		var front: Rect2i = sm.loading_area("mine", rect, main.placing_rotation("mine", d.origin))
		var targets := {}
		for c in _surrounding(front.position, front.size):
			if not rect.has_point(c) and nodes.has(c) and Geom.distance_rect_rect(front, Rect2i(c, Vector2i.ONE)) == 1.0:
				targets[c] = true
		var path = road_planner(_surrounding(wh.origin, sm.ai.sim.size_of(wh)), targets,
				Rect2i(front.position - Vector2i.ONE, front.size + Vector2i(2, 2)), nodes, {})
		if path != null and path.size() <= MINE_WAY_LONGEST and (best.is_empty() or path.size() < best.size()):
			best = path
	for c in best:
		if plan.get(c, "") == "none":
			plan[c] = MINE_WAY


## The first mine stands: what its road did not need is free again.
func release_mine_way() -> void:
	for c in plan:
		if plan[c] == MINE_WAY:
			plan[c] = "none"
	version += 1


## A road may lie there: nothing planned, or kept for the road to the mine.
func way_free(c: Vector2i) -> bool:
	return plan.get(c, "") in ["none", MINE_WAY]


## The tiles where a building of that size may stand: free in the plan (or the coast),
## in the settlement, and the port's build rules.
func _spots(kind: String) -> Array:
	var main = sm.ai.main
	var out := []
	var keys := plan.keys()
	keys.sort()
	for c in keys:
		if plan[c] != "none":
			continue
		var s: Array = main.world.buildings[kind].size
		var ok := true
		for dx in int(s[0]):
			for dy in int(s[1]):
				var c2: Vector2i = c + Vector2i(dx, dy)
				if plan.get(c2) != "none" and not sm.land_manager.ai.main._coast(c2):
					ok = false
		if ok and main.can_build(kind, c, 45, false, sm.ai.player.id):
			out.append(c)
	return out


## Whether a storage tent at r takes in all those tiles.
static func _reaches(r: Rect2i, tiles: Array, radius: int) -> bool:
	for c in tiles:
		if Geom.distance_rect_rect_sq(r, Rect2i(c, Vector2i.ONE)) > radius * radius:
			return false
	return true


## extend_settlement_with_storage: the storage tent nearest to the spot, preferring ones
## aligned with the coast and other buildings.
func extend_settlement_with_storage(target: Rect2i) -> String:
	if not sm.have_resources("storagetent"):
		return "need_resources"
	var s: Array = sm.ai.main.world.buildings.storagetent.size
	var size := Vector2i(int(s[0]), int(s[1]))
	var best = null
	var best_value := 0.0
	var radius := int(sm.ai.main.world.buildings.storagetent.radius)
	var outside := Geom.cells(target).filter(func(t): return not sm.in_settlement(t))
	for c in _spots("storagetent"):
		if not _reaches(Rect2i(c, size), outside, radius):
			continue  # the port's: one that does not reach it only spends boards (triple: 41
			# storage tents 50-60 tiles away for one house spot, the next try took the next spot)
		var alignment := 1
		for o in _surrounding(c, size):
			if sm.land_manager.ai.main._coast(o) or plan.get(o, "") != "none":
				alignment += 1
		var value := -(Geom.distance_rect_rect(target, Rect2i(c, size)) - alignment * 0.7)
		if best == null or value > best_value:  # build_best_option: the first highest
			best = c
			best_value = value
	if best == null:
		return "impossible"
	if not sm.build("storagetent", best):
		return "unknown_error"
	for c in Geom.cells(Rect2i(best, size)):
		plan[c] = "reserved"
	plan[best] = "storage"
	version += 1
	return "ok"


# personality/default.py AreaBuilder (the path penalties) and RoadPlanner
const PATH_ROAD_PENALTY_THRESHOLD := 9
const PATH_DISTANT_ROAD_PENALTY := 0.5
const PATH_NEAR_ROAD_CONSTANT_PENALTY := 0.7
const PATH_NEAR_ROAD_LINEAR_PENALTY := 0.15
const PATH_UNREACHABLE_ROAD_PENALTY := 0.1
const PATH_BOUNDARY_PENALTY_THRESHOLD := 10
const PATH_NEAR_BOUNDARY_CONSTANT_PENALTY := 0.3
const PATH_NEAR_BOUNDARY_LINEAR_PENALTY := 0.03
const PATH_UNREACHABLE_BOUNDARY_PENALTY := 0.1
const TURN_PENALTY := 1.0
const MOVES := [Vector2i(-1, 0), Vector2i(0, -1), Vector2i(0, 1), Vector2i(1, 0)]
const MOVES8 := [Vector2i(-1, -1), Vector2i(-1, 0), Vector2i(-1, 1), Vector2i(0, -1), Vector2i(0, 1),
	Vector2i(1, -1), Vector2i(1, 0), Vector2i(1, 1)]


## handle_lost_area: the lost tiles leave the plan, and planned fields not wholly in the
## production area any more are given up.
const FIELD_KINDS := ["potatofield", "pasture", "sugarfield", "tobaccofield", "hopfield", "herbary", "pigsty", "cattlerun", "chickenrun", "cornfield", "alvearies"]
func handle_lost_area(coords_list: Array) -> void:
	if coords_list.any(func(c): return plan.get(c, "") == MINE_WAY):
		release_mine_way()  # cut off by another player's land
	for c in coords_list:
		if plan.has(c):
			plan[c] = "none"
	var fs: Array = sm.ai.main.world.buildings.potatofield.size
	var removed := []
	for c in plan:
		if plan[c] in FIELD_KINDS:
			for dx in int(fs[0]):
				for dy in int(fs[1]):
					if not sm.land_manager.production.has(c + Vector2i(dx, dy)) and not removed.has(c):
						removed.append(c)
	for c in removed:
		for dx in int(fs[0]):
			for dy in int(fs[1]):
				if plan.has(c + Vector2i(dx, dy)):
					plan[c + Vector2i(dx, dy)] = "none"
	for c in coords_list:  # AreaBuilder.handle_lost_area
		plan.erase(c)
	version += 1


## Called when a building of the area goes (it still stands during the call): its land is
## free again, a farm's fields and a lumberjack's forest that serve no other one are given up.
func remove_building(b: Dictionary) -> void:
	if b.kind in FIELD_KINDS:
		return  # the spot stays planned
	for c in sm.ai.sim.cells_of(b):
		if plan.has(c):
			plan[c] = "none"
	version += 1
	if b.kind == "farm":
		_handle_farm_removal(b)
	elif b.kind == "lumberjack":
		_handle_lumberjack_removal(b)


func _handle_farm_removal(farm: Dictionary) -> void:
	var sim = sm.ai.sim
	var main = sm.ai.main
	var radius := int(main.world.buildings.farm.radius)
	var farms: Array = sm.production.own_buildings("farm").filter(func(f): return not is_same(f, farm))
	var served := func(r: Rect2i, f: Dictionary) -> bool:
		return Geom.distance_rect_rect_sq(r, Rect2i(f.origin, sim.size_of(f))) <= radius * radius
	var fs: Array = main.world.buildings.potatofield.size
	for c in plan.keys():
		if not plan[c] in FIELD_KINDS:
			continue
		var r := Rect2i(c, Vector2i(int(fs[0]), int(fs[1])))
		if not served.call(r, farm) or farms.any(func(f): return served.call(r, f)):
			continue
		for t in Geom.cells(r):
			if plan.has(t):
				plan[t] = "none"
		var o = main.occupied.get(c)
		if o != null and o.kind in FIELD_KINDS and o.origin == c:
			sim.add_call(sm.ai.tear.bind(o), 1)


func _handle_lumberjack_removal(b: Dictionary) -> void:
	var sim = sm.ai.sim
	var radius := int(sm.ai.main.world.buildings.lumberjack.radius)
	var others: Array = sm.production.own_buildings("lumberjack").filter(func(l): return not is_same(l, b))
	var near := func(c: Vector2i, l: Dictionary) -> bool:
		return Geom.distance_rect_rect_sq(Rect2i(c, Vector2i.ONE), Rect2i(l.origin, sim.size_of(l))) <= radius * radius
	for c in plan:
		if plan[c] == "tree" and near.call(c, b) and not others.any(func(l): return near.call(c, l)):
			plan[c] = "none"


## handle_new_area: production land not in the plan yet (given up by the village) joins it.
func handle_new_area() -> void:
	for c in sm.land_manager.production:
		if not plan.has(c):
			plan[c] = "none"
	version += 1


## Free for a new building: nothing planned there, or the coast.
func is_free(c: Vector2i) -> bool:
	return plan.get(c, "") == "none" or (plan.has(c) and sm.land_manager.coast_cells().has(c))


func register(cells: Array, purpose: String) -> void:
	version += 1
	for c in cells:
		if plan.has(c):
			plan[c] = purpose
			if purpose == "road":
				sm.land_manager.roads[c] = true


## collector_buildings: the warehouse and storage tents of the settlement.
var _collectors = null  # [sim.change_id, buildings]


func collector_buildings() -> Array:
	var sim = sm.ai.sim
	if _collectors != null and _collectors[0] == sim.island_change(sm.land_manager.island):
		return _collectors[1]
	var st: Dictionary = sm.settlement
	# (by kind, not by filtering every building of the map: ~3 ms on a big map at each change)
	var list: Array = (sim.of_kind("warehouse") + sim.of_kind("storagetent")).filter(
			func(b): return is_same(sim.settlement_of(b), st))
	list.sort_custom(func(x, y): return int(x.bseq) < int(y.bseq))  # the order of sim.buildings
	var boxes := PackedInt32Array()
	for b in list:
		var size: Vector2i = sim.size_of(b)
		var radius := int(sm.ai.main.world.buildings[b.kind].radius)
		boxes.append_array([b.origin.x, b.origin.y, b.origin.x + size.x - 1, b.origin.y + size.y - 1, radius * radius])
	_collectors = [sim.island_change(sm.land_manager.island), list, boxes]
	return list


## The collector buildings' rectangles, flat: left, top, right, bottom (inclusive) and their
## radius squared, five numbers each (the AI's spot scoring asks this for every spot).
func collector_boxes() -> PackedInt32Array:
	collector_buildings()
	return _collectors[2]


## The smallest distance squared from r to a collector building, only those within limit_sq if
## that is >= 0; -1: none.
func nearest_collector_sq(r: Rect2i, limit_sq := -1) -> int:
	var boxes := collector_boxes()
	var l := r.position.x
	var t := r.position.y
	var rr := l + r.size.x - 1
	var rb := t + r.size.y - 1
	var best := -1
	for i in range(0, boxes.size(), 5):
		var dx := maxi(0, maxi(l - boxes[i + 2], boxes[i] - rr))
		var dy := maxi(0, maxi(t - boxes[i + 3], boxes[i + 1] - rb))
		var sq := dx * dx + dy * dy
		if limit_sq >= 0 and sq > limit_sq:
			continue
		if best < 0 or sq < best:
			best = sq
	return best


## SimpleCollectorAreaCache: within the reach of a collector building.
func in_collector_reach(r: Rect2i) -> bool:
	var boxes := collector_boxes()
	var l := r.position.x
	var t := r.position.y
	var rr := l + r.size.x - 1
	var rb := t + r.size.y - 1
	for i in range(0, boxes.size(), 5):
		var dx := maxi(0, maxi(l - boxes[i + 2], boxes[i] - rr))
		var dy := maxi(0, maxi(t - boxes[i + 3], boxes[i + 1] - rb))
		if dx * dx + dy * dy <= boxes[i + 4]:
			return true
	return false


## _road_tile_available: own settlement land a road may lie on.
func _road_tile_available(c: Vector2i) -> bool:
	var main = sm.ai.main
	if not sm.in_settlement(c) or not main._land(c):
		return false
	if main.roads.has(c):
		return true
	var o = main.occupied.get(c)
	return o == null or main._buildable_upon(o)


## iter_possible_road_coords: the tiles beside the rectangle, outside the blocked one.
func _possible_road_cells(r: Rect2i, blocked: Rect2i) -> Array:
	var coast: Dictionary = sm.land_manager.coast_cells()
	var out := []
	var seen := {}
	for c in Geom.cells(r):
		for m in MOVES:
			var t: Vector2i = c + m
			if r.has_point(t) or blocked.has_point(t) or seen.has(t):
				continue
			seen[t] = true
			if coast.has(t) or not _road_tile_available(t):
				continue
			if sm.land_manager.roads.has(t) or way_free(t):
				out.append(t)
	return out


## get_path_nodes: the tiles a road may use and what they cost (dearer near roads that
## are not reached and near the boundary of the production area).
var _path_nodes = null  # [sim.change_id, version, nodes]


func path_nodes() -> Dictionary:
	if _path_nodes != null and _path_nodes[0] == sm.ai.sim.island_change(sm.land_manager.island) and _path_nodes[1] == version:
		return _path_nodes[2]
	var nodes := _make_path_nodes()
	_path_nodes = [sm.ai.sim.island_change(sm.land_manager.island), version, nodes]
	return nodes


func _make_path_nodes() -> Dictionary:
	var coast: Dictionary = sm.land_manager.coast_cells()
	var nodes := {}
	var to_road := {}
	var to_boundary := {}
	for c in plan:
		if coast.has(c) or not _road_tile_available(c):
			continue
		if way_free(c):
			nodes[c] = 1.0
		elif plan[c] == "road":
			nodes[c] = 1.0
			to_road[c] = 0
		for m in MOVES8:
			if not sm.land_manager.production.has(c + m):
				to_boundary[c] = 1
				break
	for c in sm.land_manager.village:
		if sm.land_manager.roads.has(c) and _road_tile_available(c):
			nodes[c] = 1.0
			to_road[c] = 0
			for m in MOVES8:
				if not sm.land_manager.production.has(c + m):
					to_boundary[c] = 1
					break
	var walkable := {}  # (both floods ask the same tiles)
	_fill_distance(to_road, walkable)
	_fill_distance(to_boundary, walkable)
	for c in nodes:
		if to_road.has(c):
			var d: int = to_road[c]
			if d > PATH_ROAD_PENALTY_THRESHOLD:
				nodes[c] += PATH_DISTANT_ROAD_PENALTY
			elif d > 0:
				nodes[c] += PATH_NEAR_ROAD_CONSTANT_PENALTY + (PATH_ROAD_PENALTY_THRESHOLD - d + 1) * PATH_NEAR_ROAD_LINEAR_PENALTY
		else:
			nodes[c] += PATH_UNREACHABLE_ROAD_PENALTY
		if to_boundary.has(c):
			var d: int = to_boundary[c]
			if 1 < d and d <= PATH_BOUNDARY_PENALTY_THRESHOLD:
				nodes[c] += PATH_NEAR_BOUNDARY_CONSTANT_PENALTY + (PATH_BOUNDARY_PENALTY_THRESHOLD - d + 1) * PATH_NEAR_BOUNDARY_LINEAR_PENALTY
		else:
			nodes[c] += PATH_UNREACHABLE_BOUNDARY_PENALTY
	return nodes


## __fill_distance over the island's walkable tiles (island.path_nodes).
func _fill_distance(distance: Dictionary, walkable := {}) -> void:
	var main = sm.ai.main
	var queue := distance.keys()
	var i := 0
	while i < queue.size():
		var c: Vector2i = queue[i]
		i += 1
		var next := int(distance[c]) + 1
		for m in MOVES:
			var t: Vector2i = c + m
			if distance.has(t):
				continue
			var w = walkable.get(t)
			if w == null:
				w = main._walkable(t)
				walkable[t] = w
			if w:
				distance[t] = next
				queue.append(t)


## _get_road_to_builder: [] if a collector building is next to it, a road from one in
## reach, or null if there is none.
## r: the loading area, at: the building's rectangle.
func road_to(r: Rect2i, at: Rect2i):
	var collector_cells := {}
	for b in collector_buildings():
		var br := Rect2i(b.origin, sm.ai.sim.size_of(b))
		var d := Geom.distance_rect_rect(r, br)
		if d == 1.0:
			return []
		if d > float(sm.ai.main.world.buildings[b.kind].radius):
			continue
		for c in _possible_road_cells(br, br):
			collector_cells[c] = true
	var targets := {}
	for c in _possible_road_cells(r, at):
		targets[c] = true
	var blocked := {}
	for c in Geom.cells(at):
		blocked[c] = true
	for c in sm.land_manager.coast_cells():
		blocked[c] = true
	return road_planner(collector_cells.keys(), targets, Rect2i(r.position - Vector2i.ONE, r.size + Vector2i(2, 2)),
			path_nodes(), blocked)


## RoadPlanner: A* that prefers straight roads (a bend costs TURN_PENALTY); the key is
## the tile and whether it was reached along x (0) or y (1), as one number that sorts as the
## fork's (x, y, dir) tuples (arrays as keys made a road search of a big island ~40 ms).
const _KEY_OFFSET := 1 << 20
const _KEY_X := 1 << 22


static func _key(x: int, y: int, dir: int) -> int:
	return (x + _KEY_OFFSET) * _KEY_X + (y + _KEY_OFFSET) * 2 + dir


static func road_planner(sources: Array, targets: Dictionary, beacon: Rect2i, nodes: Dictionary, blocked: Dictionary):
	var reachable := false
	for c in targets:
		if not blocked.has(c) and nodes.has(c):
			reachable = true
			break
	if not reachable:
		return null
	var dist := {}  # key -> real distance
	var prev := {}  # key -> previous key (-1: a source)
	var heap := []
	for c in sources:
		if blocked.has(c) or not nodes.has(c):
			continue
		for dir in 2:
			var key := _key(c.x, c.y, dir)
			var real: float = nodes[c]
			dist[key] = real
			prev[key] = -1
			_push(heap, [Geom.distance_rect_tuple(beacon, Vector2(c)), real, key])
	var final_key := -1
	while not heap.is_empty():
		var e: Array = _pop(heap)
		var key: int = e[2]
		var so_far: float = e[1]
		if float(dist[key]) < so_far:
			continue
		var dir: int = key % 2
		var y: int = (key / 2) % (_KEY_X / 2) - _KEY_OFFSET
		var x: int = key / _KEY_X - _KEY_OFFSET
		var here := Vector2i(x, y)
		if targets.has(here):
			final_key = key
			break
		for i in 4:
			var t: Vector2i = here + MOVES[i]
			if not nodes.has(t) or blocked.has(t):
				continue
			var reduced := 0 if MOVES[i].x != 0 else 1
			var next := _key(t.x, t.y, reduced)
			var real: float = so_far + float(nodes[t]) + (0.0 if reduced == dir else TURN_PENALTY)
			if not dist.has(next) or float(dist[next]) > real:
				dist[next] = real
				prev[next] = key
				_push(heap, [real + Geom.distance_rect_tuple(beacon, Vector2(t)), real, next])
	if final_key < 0:
		return null
	var path := []
	var k := final_key
	while k >= 0:
		path.append(Vector2i(k / _KEY_X - _KEY_OFFSET, (k / 2) % (_KEY_X / 2) - _KEY_OFFSET))
		k = prev[k]
	return path


## heapq on [expected, real, key] (the keys compare as Python tuples).
static func _less(a: Array, b: Array) -> bool:
	if a[0] != b[0]:
		return a[0] < b[0]
	if a[1] != b[1]:
		return a[1] < b[1]
	return a[2] < b[2]


static func _push(heap: Array, item: Array) -> void:
	heap.append(item)
	var i := heap.size() - 1
	while i > 0:
		var parent := (i - 1) / 2
		if not _less(heap[i], heap[parent]):
			break
		var t = heap[parent]
		heap[parent] = heap[i]
		heap[i] = t
		i = parent


static func _pop(heap: Array) -> Array:
	var top: Array = heap[0]
	var last: Array = heap.pop_back()
	if heap.is_empty():
		return top
	heap[0] = last
	var i := 0
	while true:
		var l := 2 * i + 1
		var r := l + 1
		var s := i
		if l < heap.size() and _less(heap[l], heap[s]):
			s = l
		if r < heap.size() and _less(heap[r], heap[s]):
			s = r
		if s == i:
			break
		var t = heap[s]
		heap[s] = heap[i]
		heap[i] = t
		i = s
	return top


## build_road: the whole path checked first, then the new tiles built and planned as road.
func build_road(path: Array) -> bool:
	version += 1
	for c in path:
		if not _road_tile_available(c):
			return false
	for c in path:
		if not sm.ai.main.roads.has(c):
			sm.build_road(c)
	register(path, "road")
	return true


## Rect.get_surrounding_offsets: the tiles around a rectangle (corners too).
static func _surrounding(c: Vector2i, size: Vector2i) -> Array:
	var out := []
	for x in range(c.x - 1, c.x + size.x + 1):
		for y in range(c.y - 1, c.y + size.y + 1):
			var p := Vector2i(x, y)
			if not Rect2i(c, size).has_point(p):
				out.append(p)
	return out


func save_state() -> Dictionary:
	var used := []
	for c in plan:
		if plan[c] != "none":
			used.append([c.x, c.y, plan[c]])
	return {"plan": used, "last_storage": last_collector_improvement_storage,
		"last_road": last_collector_improvement_road, "last_yard": last_yard_try}


func load_state(d: Dictionary) -> void:
	for c in sm.land_manager.production:
		plan[c] = "none"
	for e in d.get("plan", []):
		var c := Vector2i(int(e[0]), int(e[1]))
		if str(e[2]) == "road":
			# older saves: also the village's roads and farm strips without a road
			if not plan.has(c) or not sm.ai.main.roads.has(c):
				continue
			sm.land_manager.roads[c] = true
		plan[c] = str(e[2])
	last_collector_improvement_storage = int(d.get("last_storage", 0))
	last_collector_improvement_road = int(d.get("last_road", 0))
	last_yard_try = int(d.get("last_yard", -(1 << 30)))
