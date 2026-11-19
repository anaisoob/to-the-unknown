extends RefCounted
## Clay deposits on a new map (UH worldutils.add_resource_deposits, clay only).

const Main := preload("res://scripts/main.gd")

var main: Main  # the view this belongs to


func _init(view: Main) -> void:
	main = view


## Islands: groups of island tiles touching each other.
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
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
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


func place_clay_deposits(seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed + 7
	var kind := "claydeposit"
	var size := main._size(kind)
	var all := []
	var islands := find_islands()
	var moves := [Vector2i(-1, 0), Vector2i(0, -1), Vector2i(0, 1), Vector2i(1, 0)]
	for island in islands:
		var on_island := {}
		for c in island:
			on_island[c] = true
		# manhattan distance to the sea, tiles further inland are worth more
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
		var base := 0.3 + pow(locations.size(), 0.7) / 60.0
		var n := int(maxf(0, minf(3, base + absf(rng.randfn(0, 0.7)))))
		place_deposits(rng, locations, n, kind)
	var extra_base := pow(all.size(), 0.8) / 400.0
	var extra := roundi(maxf(1, minf(minf(7, islands.size() + 2), extra_base + absf(rng.randfn(0, 1)))))
	place_deposits(rng, all, extra, kind)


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
