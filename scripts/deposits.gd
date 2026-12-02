extends RefCounted
## Clay deposits, mountains and stone deposits on a new map (UH
## worldutils.add_resource_deposits).

const Main := preload("res://scripts/main.gd")

var main: Main  # the view this belongs to
const NEIGHBOURS := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
	Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]


func _init(view: Main) -> void:
	main = view


## Islands: groups of island tiles touching each other, also at a corner (as the fork's
## editor numbers them, WorldEditor._iter_islands; the game's maps and random ones are the same
## with four or eight neighbours).
func find_islands() -> Array:
	var seen := {}
	var out := []
	for start in main.ground:
		if seen.has(start):
			continue
		var island := []
		var todo := [start]
		seen[start] = true
		while not todo.is_empty():
			var c: Vector2i = todo.pop_back()
			island.append(c)
			for d in NEIGHBOURS:
				var n: Vector2i = c + d
				if main.ground.has(n) and not seen.has(n):
					seen[n] = true
					todo.append(n)
		out.append(island)
	return out


func deposit_fits(kind: String, origin: Vector2i) -> bool:
	for c in main._footprint(kind, origin):
		if not main._land(c) or main.occupied.has(c):
			return false
	return true


## Per kind (add_resource_deposits): own random stream (seed + offset, so adding mountains
## left the clay deposits where they were), local count = min(local_max, base(locations)
## + |gauss(0, local_sd)|), extra count = min(extra_max(islands), base + |gauss(0, extra_sd)|).
const KINDS := {
	"claydeposit": {"seed": 7, "local": [0.3, 0.7, 60.0, 3, 0.7], "extra": [0.8, 400.0, 7, 1.0, 2, 1.0]},
	"mountain": {"seed": 11, "local": [0.1, 0.5, 120.0, 2, 0.8], "extra": [0.8, 700.0, 4, 0.5, 2, 0.7]},
	# placed last, so the clay deposits and mountains stay where they were before it came
	"stonedeposit": {"seed": 17, "local": [0.3, 0.7, 60.0, 3, 0.7], "extra": [0.8, 400.0, 7, 1.0, 2, 1.0]},
}


## UH worldutils.add_resource_deposits: clay deposits, mountains, stone deposits;
## multiplier = the new game's resource density (MapResourceDensity) scales their numbers.
func place_resource_deposits(seed: int, multiplier := 1.0) -> void:
	var islands := find_islands()
	var values := []  # per island: tile -> value
	for island in islands:
		values.append(_tile_values(island))
	for kind in KINDS:
		if main.world.buildings.has(kind):
			_place_kind(kind, seed, islands, values, multiplier)


## Manhattan distance to the sea; tiles further inland are worth more ((d + 5)^2).
func _tile_values(island: Array) -> Dictionary:
	var moves := [Vector2i(-1, 0), Vector2i(0, -1), Vector2i(0, 1), Vector2i(1, 0)]
	var on_island := {}
	for c in island:
		on_island[c] = true
	var distance := {}
	var queue := []
	for c in island:
		for m in moves:
			if main.sea_cells.has(c + m):
				distance[c] = 1
				queue.append(c)
				break
	var i := 0
	while i < queue.size():
		var c: Vector2i = queue[i]
		i += 1
		for m in moves:
			var n: Vector2i = c + m
			if on_island.has(n) and not distance.has(n):
				distance[n] = int(distance[c]) + 1
				queue.append(n)
	var usable := {}
	for c in distance:
		if main._land(c):
			usable[c] = pow(int(distance[c]) + 5, 2)
	return usable


func _place_kind(kind: String, seed: int, islands: Array, values: Array, multiplier: float) -> void:
	var k: Dictionary = KINDS[kind]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed + int(k.seed)
	var size := main._size(kind)
	var all := []
	for index in islands.size():
		var usable: Dictionary = values[index]
		# a location is worth the least of the tiles it covers
		var locations := []
		var cells: Array = usable.keys()
		cells.sort_custom(func(a, b): return a.x < b.x or (a.x == b.x and a.y < b.y))
		for c in cells:
			var value := INF
			for dx in size.x:
				for dy in size.y:
					var t: Vector2i = c + Vector2i(dx, dy)
					value = minf(value, usable[t]) if usable.has(t) else -1.0
					if value < 0:
						break
				if value < 0:
					break
			if value > 0:
				locations.append([1.0 / value, c])
		all.append_array(locations)
		var l: Array = k.local
		var base: float = l[0] + pow(locations.size(), l[1]) / l[2]
		var n := int(maxf(0, multiplier * minf(l[3], base + absf(rng.randfn(0, l[4])))))
		place_deposits(rng, locations, n, kind)
	var e: Array = k.extra
	var extra_base: float = pow(all.size(), e[0]) / e[1]
	var extra := round_half_even(maxf(1, multiplier * minf(minf(e[2], islands.size() * e[3] + e[4]),
			extra_base + absf(rng.randfn(0, e[5])))))
	place_deposits(rng, all, extra, kind)


## Python's round(): a half goes to the even number (0.5 * 5 islands = 2.5 -> 2).
static func round_half_even(x: float) -> int:
	var r := roundi(x)
	if absf(x - floorf(x) - 0.5) < 1e-9 and r % 2 != 0:
		r -= 1 if x > 0 else -1
	return r


## Weighted by value, up to 7 tries per deposit (place_objects).
func place_deposits(rng: RandomNumberGenerator, locations: Array, count: int, kind: String) -> void:
	if locations.is_empty():
		return
	var total := 0.0
	for l in locations:
		total += float(l[0])
	for k in count:
		for attempt in 7:
			var x := rng.randf() * total
			var pick: Vector2i = locations[-1][1]
			for l in locations:
				x -= float(l[0])
				if x <= 0:
					pick = l[1]
					break
			if deposit_fits(kind, pick):
				var o := main._add_object(kind, "", pick, 45 + rng.randi_range(0, 3) * 90)
				main.sim.add_building(o)
				for r in main.world.buildings[kind].deposit:
					var amounts: Array = main.world.buildings[kind].deposit[r]
					o.inv[r] = rng.randi_range(int(amounts[0]), int(amounts[1]))
				break
