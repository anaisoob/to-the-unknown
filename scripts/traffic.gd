extends RefCounted
## Ships see each other (Ship._claim / _release, ShipPather, FisherShipPather): a ship is
## registered on the tile it is on and the one it moves to. Courses keep one tile clear of
## the other ships where they can, else they only go around their tiles; when the next tile is
## taken a new way is searched, and where there is none the ship waits. After PATIENCE
## seconds before the same tile it sails through (two ships in a channel one tile wide).

const PATIENCE := 6       # ShipPather.patience, seconds
const RETRY := 2          # MovingObject._move_tick: blocked, again in 2 seconds
const DETOUR := 3000      # tiles a fishing boat looks at for a way around

var sim:
	get:
		return _sim.get_ref()
var _sim: WeakRef
var _map := {}            # tile -> the ship or boat on it or coming to it


func _init(simulation) -> void:
	_sim = weakref(simulation)


func is_boat(u: Dictionary) -> bool:
	return not u.has("unit") and u.get("type", "") == "Fisher"


func sails(u: Dictionary) -> bool:
	return u.has("unit") or u.get("type", "") == "Fisher"


## The ship on a tile, not `me`; null: free. (An entry its ship has left is dropped here.)
func on(p: Vector2i, me = null):
	var s = _map.get(p)
	if s == null:
		return null
	if not _stands(s, p):
		_map.erase(p)
		return null
	return null if me != null and is_same(s, me) else s


func _stands(s: Dictionary, p: Vector2i) -> bool:
	if s.get("removed", false) or not s.get("visible", true):  # a boat in its house
		return false
	if s.seg != null:
		return s.seg[0] == p or s.seg[1] == p
	return s.cell == p


## _claim: unless another ship is there (one that passes through must not take its tile).
func claim(u: Dictionary) -> void:
	for p in ([u.seg[0], u.seg[1]] if u.seg != null else [u.cell]):
		if on(p) == null:
			_map[p] = u


## The tiles of all other ships, for a search.
func _taken(me: Dictionary) -> Dictionary:
	var out := {}
	for p in _map.keys():
		if on(p, me) != null:
			out[p] = true
	return out


## _crowded_coords: within the clearance of another ship.
func _is_crowded(p: Vector2i, me: Dictionary) -> bool:
	for dx in [-1, 0, 1]:
		for dy in [-1, 0, 1]:
			if on(p + Vector2i(dx, dy), me) != null:
				return true
	return false


## ShipPather._find_path on the way found without looking at the ships.
## Sets u.keeps_clear: whether it keeps the gap all the way.
func clear_course(u: Dictionary, path: Array) -> Array:
	u.keeps_clear = true
	var blocked := _blocked(u, path[0], path[-1], true)
	if blocked.is_empty() or not path.any(func(p): return blocked.has(p)):
		return path
	var around := _around(u, path[0], path[-1], true)
	if not around.is_empty():
		return around
	u.keeps_clear = false
	around = _around(u, path[0], path[-1], false)
	return path if around.is_empty() else around


func _blocked(u: Dictionary, a: Vector2i, b: Vector2i, gap: bool) -> Dictionary:
	var taken := _taken(u)
	var out := {}
	if gap:
		for p in taken:
			for dx in [-1, 0, 1]:
				for dy in [-1, 0, 1]:
					out[p + Vector2i(dx, dy)] = true
		if out.has(a):  # lying next to another ship: the first step away is allowed
			for dx in [-1, 0, 1]:
				for dy in [-1, 0, 1]:
					out.erase(a + Vector2i(dx, dy))
	out.merge(taken)
	out.erase(a)
	out.erase(b)
	return out


## A way over the sea from a to b around the other ships' tiles (gap: and the tiles next to
## them, but not where it starts and ends); [] if there is none.
func _around(u: Dictionary, a: Vector2i, b: Vector2i, gap: bool) -> Array:
	var g: AStarGrid2D = sim._sea_grid
	if on(b, u) != null or g == null or not g.is_in_boundsv(a) or not g.is_in_boundsv(b) \
			or g.is_point_solid(a) or g.is_point_solid(b):
		return []
	var blocked := _blocked(u, a, b, gap)
	var closed := []
	for p in blocked:
		if g.is_in_boundsv(p) and not g.is_point_solid(p):
			g.set_point_solid(p, true)
			closed.append(p)
	if not gap:  # in a tight place past the corner of a ship (or of land)
		g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_AT_LEAST_ONE_WALKABLE
	var path := Array(g.get_id_path(a, b))
	g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	for p in closed:
		g.set_point_solid(p, false)
	return path


## _check_for_obstacles before the step from path[i] to path[i + 1].
func _obstacle(u: Dictionary, path: Array, i: int) -> bool:
	var next: Vector2i = path[i + 1]
	if on(next, u) != null:
		var since = u.get("blocked_since")
		if since == null or since[0] != next:
			u.blocked_since = [next, sim.tick]
		elif sim.tick - int(since[1]) >= PATIENCE * sim.TICKS_PER_SECOND:
			u.erase("blocked_since")
			return false
		return true
	u.erase("blocked_since")
	if is_boat(u) or not u.get("keeps_clear", false) or i < 1 or i + 2 >= path.size():
		return false  # the destination may lie next to another ship
	return _is_crowded(next, u) and not _is_crowded(path[i], u)


## get_next_step: the way to go on with: `path` itself, or a new one from path[i]; [] when it
## is blocked and there is no other.
func way_on(u: Dictionary, path: Array, i: int) -> Array:
	if not _obstacle(u, path, i):
		return path
	var a: Vector2i = path[i]
	var b: Vector2i = path[-1]
	var around := []
	if is_boat(u):
		around = _boat_around(u, path, i)
	else:
		u.keeps_clear = true
		around = _around(u, a, b, true)
		if around.is_empty():
			u.keeps_clear = false
			around = _around(u, a, b, false)
	if around.size() > 1:
		u.erase("blocked_since")
		return around
	if u.get("goal") != null and on(b, u) != null:  # another place that is as good
		around = sim.sea_path_to(a, u.goal)
		if around.size() == 1 or (around.size() > 1 and on(around[-1], u) == null and on(around[1], u) == null):
			u.target = around[-1]
			u.erase("blocked_since")
			return around
	if on(path[i + 1], u) == null:
		return path  # only too near: better than waiting
	return []


## The same for a fishing boat, which may also sail over the shallows; its way ends in the
## house or at the fish.
func _boat_around(u: Dictionary, path: Array, i: int) -> Array:
	var a: Vector2i = path[i]
	var b: Vector2i = path[-1]
	if on(b, u) != null:
		return []
	var own := {}  # the tiles of its way are open to it also where they are a building's
	for k in range(i, path.size()):
		own[path[k]] = true
	var known := {}
	var cost := {a: 0}
	var prev := {a: null}
	var heap := []
	sim._heap_push(heap, [0, a, 0])
	var seen := 0
	while not heap.is_empty() and seen < DETOUR:
		var item: Array = sim._heap_pop(heap)
		var c: Vector2i = item[1]
		if item[2] > cost[c]:
			continue
		if c == b:
			var out := []
			var p = b
			while p != null:
				out.append(p)
				p = prev[p]
			out.reverse()
			return out
		seen += 1
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
				Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]:
			var n: Vector2i = c + d
			if not (own.has(n) or sim._passable(n, "water", known)) or on(n, u) != null:
				continue
			if d.x != 0 and d.y != 0:  # no squeezing past corners
				var sa: Vector2i = c + Vector2i(d.x, 0)
				var sb: Vector2i = c + Vector2i(0, d.y)
				if not (own.has(sa) or sim._passable(sa, "water", known)) or not (own.has(sb) or sim._passable(sb, "water", known)):
					continue
			var step: int = sim.DIAGONAL_TICKS if d.x != 0 and d.y != 0 else sim.STRAIGHT_TICKS
			if sim.beach_edge.call(n):
				step *= sim.BEACH_EDGE_COST
			var nc: int = item[2] + step
			if not cost.has(n) or cost[n] > nc:
				cost[n] = nc
				prev[n] = c
				sim._heap_push(heap, [nc + int(Vector2(n).distance_to(Vector2(b)) * sim.STRAIGHT_TICKS), n, nc])
	return []
