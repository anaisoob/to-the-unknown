extends RefCounted
## Ships see each other (Ship._claim / _release, ShipPather, FisherShipPather): a ship is
## registered on the tile it is on and the one it moves to. Courses keep one tile clear of
## the other ships where they can, else they only go around their tiles; when the next tile is
## taken a new way is searched, and where there is none the ship waits. After PATIENCE
## seconds before the same tile it sails through (two ships in a channel one tile wide).

const PATIENCE := 6       # ShipPather.patience, seconds
const RETRY := 2          # MovingObject._move_tick: blocked, again in 2 seconds
const WINDOW := 8         # tiles around a ship in which it looks for a way past another
const BACK_AFTER := 4     # it comes back onto its course so many tiles ahead,
const BACK_WITHIN := 8    # at most so many
const NEAR_END := 25      # tiles before the end: look for another place to end
const GOAL_TILES := 1500  # and so many tiles for it
const NEAR_TARGET := 3    # a ship sent to a tile another lies on (or beside) ends within so many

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
func is_crowded(p: Vector2i, me: Dictionary) -> bool:
	for dx in [-1, 0, 1]:
		for dy in [-1, 0, 1]:
			var q := p + Vector2i(dx, dy)
			if _map.has(q) and on(q, me) != null:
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
	return is_crowded(next, u) and not is_crowded(path[i], u)


## get_next_step: the way to go on with: `path` itself, or a new one from path[i]; [] when it
## is blocked and there is no other.
func way_on(u: Dictionary, path: Array, i: int) -> Array:
	var last := path.size() - 1
	var b: Vector2i = path[last]
	# its end taken by a ship lying there or beside it: another end near it, looked for once
	if not is_boat(u) and last - i <= NEAR_END and u.get("end_checked") != b and (on(b, u) != null or is_crowded(b, u)):
		u.end_checked = b
		var moved := _other_end(u, path, i)
		if not moved.is_empty():
			return moved
	if not _obstacle(u, path, i):
		return path
	var a: Vector2i = path[i]
	if last - i <= NEAR_END and (on(b, u) != null or (not is_boat(u) and is_crowded(b, u))):
		var moved := _other_end(u, path, i)
		if not moved.is_empty():
			return moved
	# around what is in the way and back onto the course (a search over the whole sea that
	# finds no way took up to 100 ms)
	for gap in ([false] if is_boat(u) else [true, false]):
		var to := -1
		for k in range(mini(i + BACK_AFTER, last), mini(i + BACK_WITHIN, last) + 1):
			if on(path[k], u) == null and not (gap and k < last and is_crowded(path[k], u)):
				to = k
				break
		if to < 0:
			continue
		var around := _local(u, path, i, to, gap)
		if around.size() > 1:
			u.keeps_clear = gap
			u.erase("blocked_since")
			return around + path.slice(to + 1)
	if on(path[i + 1], u) == null:
		return path  # only too near: better than waiting
	return []


## A way from path[i] to path[to] near path[i], clear of the other ships (gap: one tile).
## Another place to end that is as good (its goal, or near the tile it was sent to), clear of
## the other ships; [] when there is none.
func _other_end(u: Dictionary, path: Array, i: int) -> Array:
	var b: Vector2i = path[-1]
	var goal = u.get("goal")
	if goal == null:
		if is_boat(u):
			return []
		goal = func(p: Vector2i) -> bool: return maxi(absi(p.x - b.x), absi(p.y - b.y)) <= NEAR_TARGET
	var other: Array = sim.sea_path_to(path[i], goal, GOAL_TILES)
	if other.size() == 1 or (other.size() > 1 and on(other[-1], u) == null and on(other[1], u) == null):
		u.target = other[-1]
		u.erase("blocked_since")
		return other
	return []


func _local(u: Dictionary, path: Array, i: int, to: int, gap: bool) -> Array:
	var a: Vector2i = path[i]
	var b: Vector2i = path[to]
	var boat := is_boat(u)
	var own := {}  # a boat's way leads into its house and to the fish: also open
	if boat:
		for k in range(i, path.size()):
			own[path[k]] = true
	var known := {}
	var open := {}
	var is_open := func(n: Vector2i) -> bool:
		var k = open.get(n)
		if k == null:
			k = (own.has(n) or sim._passable(n, "water", known)) if boat else sim.sea.call(n)
			open[n] = k
		return k
	var near_a := gap and is_crowded(a, u)
	var cost := {a: 0}
	var prev := {a: null}
	var heap := []
	sim._heap_push(heap, [0, a, 0])
	while not heap.is_empty():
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
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
				Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]:
			var n: Vector2i = c + d
			if absi(n.x - a.x) > WINDOW or absi(n.y - a.y) > WINDOW or not is_open.call(n):
				continue
			if n != b:
				var beside: bool = absi(n.x - a.x) <= 1 and absi(n.y - a.y) <= 1
				if on(n, u) != null or (gap and not (near_a and beside) and is_crowded(n, u)):
					continue
			if d.x != 0 and d.y != 0:
				var open_x: bool = is_open.call(c + Vector2i(d.x, 0))
				var open_y: bool = is_open.call(c + Vector2i(0, d.y))
				if not (open_x and open_y) and (gap or boat or not (open_x or open_y)):
					continue  # no squeezing past corners, but in a tight place
			var step: int = sim.DIAGONAL_TICKS if d.x != 0 and d.y != 0 else sim.STRAIGHT_TICKS
			if boat and sim.beach_edge.call(n):
				step *= sim.BEACH_EDGE_COST
			var nc: int = item[2] + step
			if not cost.has(n) or cost[n] > nc:
				cost[n] = nc
				prev[n] = c
				sim._heap_push(heap, [nc + int(Vector2(n).distance_to(Vector2(b)) * sim.STRAIGHT_TICKS), n, nc])
	return []
