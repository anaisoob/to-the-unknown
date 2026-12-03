extends RefCounted
## Random maps (horizons/util/random_map.py): islands of random size and place, each
## made of random circles and rectangles, then grass, beach, shallow and deep water
## edges around it. With Python's random.Random (Mersenne Twister) step by step, so a
## seed gives the same map as in the fork.

const MIN_ISLAND_SIZE := 20
const MAX_ISLAND_SIDE_COEFFICIENT := 4
const MAP_PADDING := 10       # MAP.PADDING
const MAP_BORDER := 30        # MAP.BORDER
const WATER_TILE := 10
# GROUND ids
const LAND := 3
const SAND := 6
const SHALLOW := 1
const COAST := 5            # sand to shallow water
const BEACH := 4            # grass to sand
const DEEP := 2             # shallow to deep water
# defaults of the fork's settings-template.xml (RandomMap*)
const DEFAULTS := {"map_size": 150, "water_percent": 50, "max_island_size": 70,
	"preferred_island_size": 70, "island_size_deviation": 30}


# --- Python's random.Random -------------------------------------------------------------------

class PyRandom:
	const N := 624
	const M := 397
	var mt := PackedInt64Array()
	var mti := N + 1
	var gauss_next = null

	func _init(seed: int) -> void:
		mt.resize(N)
		# random.seed(int): init_by_array with the 32-bit words of abs(seed)
		var a: int = absi(seed)
		var key := []
		if a == 0:
			key = [0]
		while a > 0:
			key.append(a & 0xffffffff)
			a = a >> 32
		_init_by_array(key)

	func _init_genrand(s: int) -> void:
		mt[0] = s & 0xffffffff
		for i in range(1, N):
			var prev: int = mt[i - 1]
			mt[i] = (1812433253 * (prev ^ (prev >> 30)) + i) & 0xffffffff
		mti = N

	func _init_by_array(key: Array) -> void:
		_init_genrand(19650218)
		var i := 1
		var j := 0
		var k: int = N if N > key.size() else key.size()
		while k > 0:
			var prev: int = mt[i - 1]
			mt[i] = ((mt[i] ^ (((prev ^ (prev >> 30)) * 1664525) & 0xffffffff)) + int(key[j]) + j) & 0xffffffff
			i += 1
			j += 1
			if i >= N:
				mt[0] = mt[N - 1]
				i = 1
			if j >= key.size():
				j = 0
			k -= 1
		k = N - 1
		while k > 0:
			var prev: int = mt[i - 1]
			mt[i] = ((mt[i] ^ (((prev ^ (prev >> 30)) * 1566083941) & 0xffffffff)) - i) & 0xffffffff
			i += 1
			if i >= N:
				mt[0] = mt[N - 1]
				i = 1
			k -= 1
		mt[0] = 0x80000000

	func genrand_uint32() -> int:
		if mti >= N:
			for kk in N:
				var y: int = (mt[kk] & 0x80000000) | (mt[(kk + 1) % N] & 0x7fffffff)
				mt[kk] = mt[(kk + M) % N] ^ (y >> 1) ^ (0x9908b0df if y & 1 else 0)
			mti = 0
		var y: int = mt[mti]
		mti += 1
		y ^= y >> 11
		y ^= (y << 7) & 0x9d2c5680
		y ^= (y << 15) & 0xefc60000
		y ^= y >> 18
		return y & 0xffffffff

	func random() -> float:
		var a: int = genrand_uint32() >> 5
		var b: int = genrand_uint32() >> 6
		return (a * 67108864.0 + b) * (1.0 / 9007199254740992.0)

	func getrandbits(k: int) -> int:
		if k <= 32:
			return genrand_uint32() >> (32 - k)
		var out := 0
		var shift := 0
		while k > 0:
			var r: int = genrand_uint32()
			if k < 32:
				r = r >> (32 - k)
			out |= r << shift
			shift += 32
			k -= 32
		return out

	func _randbelow(n: int) -> int:
		var k := 0
		var t := n
		while t > 0:
			k += 1
			t >>= 1
		var r := getrandbits(k)
		while r >= n:
			r = getrandbits(k)
		return r

	func randint(a: int, b: int) -> int:
		return a + _randbelow(b - a + 1)

	func choice(seq: Array):
		return seq[_randbelow(seq.size())]

	func gauss(mu: float, sigma: float) -> float:
		var z = gauss_next
		gauss_next = null
		if z == null:
			var x2pi := random() * TAU
			var g2rad := sqrt(-2.0 * log(1.0 - random()))
			z = cos(x2pi) * g2rad
			gauss_next = sin(x2pi) * g2rad
		return mu + float(z) * sigma


## Python's round(): halves to the even number.
static func py_round(x: float) -> int:
	var r := roundi(x)
	if absf(x - floorf(x) - 0.5) < 1e-12 and r % 2 != 0:
		r -= 1 if x > 0 else -1
	return r


## _simplify_seed: md5 of the seed text twice, as a number below 1000000007.
static func simplify_seed(seed) -> int:
	var text := str(seed).to_lower().strip_edges()
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_MD5)
	ctx.update((text + text).to_utf8_buffer())
	var hex: String = ctx.finish().hex_encode()
	var v := 0
	for ch in hex:
		v = (v * 16 + ch.hex_to_int()) % 1000000007
	return v


# --- the map -----------------------------------------------------------------------------------

## generate_random_map: the islands as [seed, width, height, x, y].
static func islands(seed, map_size: int, water_percent: int, max_island_size: int,
		preferred_island_size: int, island_size_deviation: int) -> Array:
	max_island_size = mini(max_island_size, map_size)
	var rand := PyRandom.new(simplify_seed(seed))
	var min_separation := 3 + map_size / 100
	var rects := []  # [left, top, right, bottom]
	var estimated_land := 0
	var max_land: int = map_size * map_size * (100 - water_percent) / 100
	var trial := 0
	while trial < 100:
		trial += 1
		var width := maxi(MIN_ISLAND_SIZE, mini(max_island_size,
				int(py_round(rand.gauss(preferred_island_size, island_size_deviation)))))
		var side := minf(1 + absf(rand.gauss(0, 0.2)), MAX_ISLAND_SIDE_COEFFICIENT)
		side = side if rand.randint(0, 1) else 1.0 / side
		var height := maxi(MIN_ISLAND_SIZE, mini(max_island_size, py_round(width * side)))
		var size := width * height
		if estimated_land + size > max_land:
			continue
		for _i in 13:
			var x := rand.randint(0, map_size - width)
			var y := rand.randint(0, map_size - height)
			var r := [x, y, x + width - 1, y + height - 1]
			var blocked := false
			for e in rects:
				if _rect_distance(e, r) < min_separation:
					blocked = true
					break
			if not blocked:
				rects.append(r)
				estimated_land += size
				trial = 0
				break
	# move some of the islands to stretch the map to the right size
	if rects.size() > 1:
		var min_top: int = rects.map(func(r): return r[1]).min()
		var pick = rand.choice(rects.filter(func(r): return r[1] == min_top))
		pick[1] -= min_top
		pick[3] -= min_top
		var max_bottom: int = rects.map(func(r): return r[3]).max()
		pick = rand.choice(rects.filter(func(r): return r[3] == max_bottom))
		var shift: int = map_size - max_bottom - 1
		pick[1] += shift
		pick[3] += shift
		var min_left: int = rects.map(func(r): return r[0]).min()
		pick = rand.choice(rects.filter(func(r): return r[0] == min_left))
		pick[0] -= min_left
		pick[2] -= min_left
		var max_right: int = rects.map(func(r): return r[2]).max()
		pick = rand.choice(rects.filter(func(r): return r[2] == max_right))
		shift = map_size - max_right - 1
		pick[0] += shift
		pick[2] += shift
	var out := []
	for r in rects:
		var island_seed := rand.randint(-2147483648, 2147483647)
		out.append([island_seed, r[2] - r[0] + 1, r[3] - r[1] + 1, r[0], r[1]])
	return out


static func _rect_distance(a: Array, b: Array) -> float:
	var dx := maxi(0, maxi(a[0] - b[2], b[0] - a[2]))
	var dy := maxi(0, maxi(a[1] - b[3], b[1] - a[3]))
	return sqrt(dx * dx + dy * dy)


## create_random_island: tile -> [ground id, action, rotation] of one island.
static func island_tiles(island: Array, tiles: Dictionary) -> void:
	var seed: int = island[0]
	var width: int = island[1]
	var height: int = island[2]
	var ox: int = island[3]
	var oy: int = island[4]
	var rand := PyRandom.new(seed)
	var map_set := {}
	for _i in range(15 + width * height / 45):
		var add := true
		var shape_id := rand.randint(2, 8)
		var rect_chance := 29
		if rand.randint(0, 4) == 0:
			rect_chance = 13
			add = false
		var cells := []
		if rand.randint(1, rect_chance) == 1:
			var x: int
			var y: int
			if add:
				x = rand.randint(8, width - 7)
				y = rand.randint(8, height - 7)
			else:
				x = rand.randint(0, width)
				y = rand.randint(0, height)
			var w := rand.randint(2, 8)
			var h := rand.randint(2, 8)
			for cx in range(x - 5, x - 5 + w):
				for cy in range(y - 5, y - 5 + h):
					cells.append(Vector2i(cx, cy))
		else:
			var radius := shape_id
			var centre = null
			if not add and rand.randint(0, 6) < 5:
				var cx := rand.randint(_pydiv(-radius * 3, 2), width + radius * 3 / 2)
				var cy := rand.randint(_pydiv(-radius * 3, 2), height + radius * 3 / 2)
				centre = Vector2i(cx, cy)
			elif width - radius - 4 >= radius + 3 and height - radius - 4 >= radius + 3:
				var cx := rand.randint(radius + 3, width - radius - 4)
				var cy := rand.randint(radius + 3, height - radius - 4)
				centre = Vector2i(cx, cy)
			if centre != null:
				for x in range(centre.x - radius, centre.x + radius + 1):
					for y in range(centre.y - radius, centre.y + radius + 1):
						if (centre.x - x) * (centre.x - x) + (centre.y - y) * (centre.y - y) <= radius * radius:
							cells.append(Vector2i(x, y))
		for c in cells:
			if add:
				map_set[c] = true
			else:
				map_set.erase(c)
	for c in map_set:
		tiles[c + Vector2i(ox, oy)] = [LAND, "straight", 45]
	var ring := func(fill_ground: int, kind: int):
		_fill_tiny_spaces(map_set, tiles, Vector2i(ox, oy), [fill_ground, "straight", 45])
		var outline := _outline(map_set)
		for c in outline:
			tiles[c + Vector2i(ox, oy)] = _edge(map_set, c, kind)
		for c in outline:
			map_set[c] = true
	ring.call(LAND, BEACH)       # grass to sand
	ring.call(SAND, COAST)       # sand to shallow water
	_fill_tiny_spaces(map_set, tiles, Vector2i(ox, oy), [SHALLOW, "straight", 45])
	for c in _outline(map_set):  # shallow to deep water
		tiles[c + Vector2i(ox, oy)] = _edge(map_set, c, DEEP)


const ALL_MOVES := {"sw": Vector2i(-1, -1), "w": Vector2i(-1, 0), "nw": Vector2i(-1, 1), "s": Vector2i(0, -1),
	"n": Vector2i(0, 1), "se": Vector2i(1, -1), "e": Vector2i(1, 0), "ne": Vector2i(1, 1)}
const DIRS_SORTED := ["e", "n", "ne", "nw", "s", "se", "sw", "w"]


static func _outline(map_set: Dictionary) -> Array:
	var out := {}
	for c in map_set:
		for d in ALL_MOVES.values():
			if not map_set.has(c + d):
				out[c + d] = true
	return out.keys()


## The edge tile (GROUND.<kind>_<direction>): the fork looks at (x + move[1], y + move[0]).
static func _edge(map_set: Dictionary, c: Vector2i, kind: int) -> Array:
	var filled := []
	for dir in DIRS_SORTED:
		var m: Vector2i = ALL_MOVES[dir]
		if map_set.has(c + Vector2i(m.y, m.x)):
			filled.append(dir)
	var key := ",".join(filled)
	match key:
		"s,se,sw", "s", "s,sw", "s,se":
			return [kind, "straight", 225]   # _NORTH
		"e,ne,se", "e", "e,se", "e,ne":
			return [kind, "straight", 315]   # _WEST
		"n,ne,nw", "n", "n,ne", "n,nw":
			return [kind, "straight", 45]    # _SOUTH
		"nw,sw,w", "w", "nw,w", "sw,w":
			return [kind, "straight", 135]   # _EAST
		"se":
			return [kind, "curve_out", 315]  # _NORTHWEST1
		"ne":
			return [kind, "curve_out", 45]   # _SOUTHWEST1
		"nw":
			return [kind, "curve_out", 135]  # _SOUTHEAST1
		"sw":
			return [kind, "curve_out", 225]  # _NORTHEAST1
	if filled.size() >= 3 and filled.size() <= 5:
		if "e" in filled and "se" in filled and "s" in filled:
			return [kind, "curve_in", 315]   # _NORTHEAST3
		if "s" in filled and "sw" in filled and "w" in filled:
			return [kind, "curve_in", 225]   # _NORTHWEST3
		if "w" in filled and "nw" in filled and "n" in filled:
			return [kind, "curve_in", 135]   # _SOUTHWEST3
		if "n" in filled and "ne" in filled and "e" in filled:
			return [kind, "curve_in", 45]    # _SOUTHEAST3
	push_warning("random map: no edge tile for %s" % key)
	return [kind, "straight", 45]


## fill_tiny_spaces: 1 tile gulfs and straits are filled with `tile`.
static func _fill_tiny_spaces(map_set: Dictionary, tiles: Dictionary, offset: Vector2i, tile: Array) -> void:
	var all_neighbors := [Vector2i(-1, -1), Vector2i(-1, 0), Vector2i(-1, 1), Vector2i(0, -1),
		Vector2i(0, 1), Vector2i(1, -1), Vector2i(1, 0), Vector2i(1, 1)]
	var neighbors := [Vector2i(-1, 0), Vector2i(0, -1), Vector2i(0, 1), Vector2i(1, 0)]
	var corners := [Vector2i(-1, -1), Vector2i(-1, 1)]
	var knight := [Vector2i(-2, -1), Vector2i(-2, 1), Vector2i(-1, -2), Vector2i(-1, 2),
		Vector2i(1, -2), Vector2i(1, 2), Vector2i(2, -1), Vector2i(2, 1)]
	var bad := {0: true, 1: true, 2: true, 4: true, 8: true, 9: true, 6: true}
	var edge_set := map_set.duplicate()
	var reduce := true
	while true:
		var to_fill := {}
		var to_ignore := {}
		for c in edge_set:
			if reduce:
				var is_edge := false
				for d in all_neighbors:
					if not map_set.has(c + d):
						is_edge = true
						break
				if not is_edge:
					to_ignore[c] = true
					continue
			for d in neighbors:
				var c2: Vector2i = c + d
				if map_set.has(c2):
					continue
				var dirs := 0
				for i in neighbors.size():
					if not map_set.has(c2 + neighbors[i]):
						dirs |= 1 << i
				if bad.has(dirs):
					to_fill[c2] = true  # a straight 1 tile gulf
				else:
					for o in corners:
						if map_set.has(c2 + o) and map_set.has(c2 - o):
							to_fill[c2] = true  # a diagonal 1 tile gulf
							break
			for o in knight:  # 1 tile straits
				var c2: Vector2i = c + o
				if not map_set.has(c2):
					continue
				if absi(o.x) == 1:
					var y2: int = c.y + _pydiv(o.y, 2)
					if map_set.has(Vector2i(c2.x, y2)) or map_set.has(Vector2i(c.x, y2)):
						continue
					to_fill[Vector2i(c2.x, y2)] = true
				else:
					var x2: int = c.x + _pydiv(o.x, 2)
					if map_set.has(Vector2i(x2, c2.y)) or map_set.has(Vector2i(x2, c.y)):
						continue
					to_fill[Vector2i(x2, c2.y)] = true
			for o in corners:  # diagonal 1 tile straits
				var c2: Vector2i = c + o
				var c3: Vector2i = c + o * 2
				if not map_set.has(c2) and map_set.has(c3):
					to_fill[c2] = true
				elif map_set.has(c2) and not map_set.has(Vector2i(c2.x, c.y)) and not map_set.has(Vector2i(c.x, c2.y)):
					to_fill[Vector2i(c2.x, c.y)] = true
		if to_fill.is_empty():
			break
		for c in to_fill:
			map_set[c] = true
			tiles[c + offset] = tile.duplicate()
		var old_size := edge_set.size()
		for c in to_ignore:
			edge_set.erase(c)
		for c in to_fill:
			edge_set[c] = true
		reduce = old_size - edge_set.size() > 50


## Python's floor division for the small offsets.
static func _pydiv(a: int, b: int) -> int:
	return floori(float(a) / b)


## The map id kept in saved games: everything needed to make it again.
static func map_id(seed, p: Dictionary) -> String:
	return "random:%s:%d:%d:%d:%d:%d" % [str(seed).uri_encode(), p.map_size, p.water_percent,
		p.max_island_size, p.preferred_island_size, p.island_size_deviation]


## The id may come from another player's saved game: missing parts take the defaults and the
## numbers are kept within what the new game window offers (a huge map would not fit in memory).
static func parse_id(id: String) -> Array:
	var parts := id.split(":")
	var n := func(i: int, fallback: int, lo: int, hi: int) -> int:
		return clampi(int(parts[i]) if parts.size() > i and parts[i].is_valid_int() else fallback, lo, hi)
	return [parts[1].uri_decode() if parts.size() > 1 else "", n.call(2, 150, 20, 300), n.call(3, 50, 0, 95),
		n.call(4, 50, 10, 150), n.call(5, 50, 10, 150), n.call(6, 20, 0, 100)]


## A world map like gen/maps/<name>.json: {"map", "ground" [[x, y, gid, tile key, rotation]],
## "sea", "bounds"}; sets: ground id -> its tile set (habitat grounds per tile).
static func make(id: String, sets: Dictionary) -> Dictionary:
	var p := parse_id(id)
	var tiles := {}
	for island in islands(p[0], p[1], p[2], p[3], p[4], p[5]):
		island_tiles(island, tiles)
	var cells: Array = tiles.keys()
	cells.sort_custom(func(a, b): return a.x < b.x or (a.x == b.x and a.y < b.y))
	var ground := []
	var min_x := 1 << 30
	var min_y := 1 << 30
	var max_x := -(1 << 30)
	var max_y := -(1 << 30)
	for c in cells:
		var t: Array = tiles[c]
		var gid: int = t[0]
		var set_id: String
		if gid == LAND:
			set_id = "ts_habitat%d" % (posmod(c.x, 12) * 12 + posmod(c.y, 12))
		elif gid == BEACH:
			set_id = "ts_habitatcoast%d_r%d" % [posmod(c.x, 12) * 12 + posmod(c.y, 12), int(t[2])]
		else:
			set_id = str(sets[str(gid)])
		ground.append([c.x, c.y, gid, "%s+%s" % [set_id, t[1]], t[2]])
		min_x = mini(min_x, c.x)
		min_y = mini(min_y, c.y)
		max_x = maxi(max_x, c.x + 1)
		max_y = maxi(max_y, c.y + 1)
	min_x -= MAP_PADDING
	min_y -= MAP_PADDING
	max_x += MAP_PADDING
	max_y += MAP_PADDING
	var sea := []
	for x in range(min_x - MAP_BORDER, max_x + MAP_BORDER, WATER_TILE):
		for y in range(min_y - MAP_BORDER, max_y + MAP_BORDER, WATER_TILE):
			sea.append([x - 1, y + WATER_TILE - 1])
	return {"map": id, "ground": ground, "sea": sea, "bounds": [min_x, min_y, max_x, max_y]}
