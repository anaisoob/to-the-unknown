extends RefCounted
## Trees and ambient objects on a new map, ported from UH worldutils.add_nature_objects
## (without animals, fish and resource deposits). Godot's RNG, so the forests differ
## from the FIFE version, but one seed always gives the same map.

const DEFAULT_LAND := 3   # GROUND.DEFAULT_LAND
const NEIGHBOURS := [Vector2i(-1, -1), Vector2i(-1, 0), Vector2i(-1, 1), Vector2i(0, -1),
	Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, -1), Vector2i(1, 0), Vector2i(1, 1)]


## UH tile_suitable_for_tree: default land, and so are the tiles within radius 1.
static func suitable(ground: Dictionary, p: Vector2i) -> bool:
	for d in [Vector2i.ZERO, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		if ground.get(p + d, -1) != DEFAULT_LAND:
			return false
	return true


static func weighted(rng: RandomNumberGenerator, weights: Dictionary) -> String:
	var total := 0.0
	for w in weights.values():
		total += float(w)
	var r := rng.randf() * total
	for name in weights:
		r -= float(weights[name])
		if r < 0:
			return name
	return weights.keys()[-1]


## Calls place(kind, set, cell, rotation) for every object, in UH's order.
## coastline(cell) tells coast tiles, fish_ok(cell) whether a fish deposit fits there.
static func generate(ground: Dictionary, nature: Dictionary, seed: int, place: Callable,
		coastline: Callable, fish_ok: Callable, fish_weights: Dictionary, multiplier := 1.0) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var cells: Array = ground.keys()
	cells.sort_custom(func(a, b): return a.x < b.x or (a.x == b.x and a.y < b.y))
	var trees := {}
	var taken := {}
	for p in cells:
		_trees(rng, ground, nature, p, trees, taken, place)
		# fish: from a coast tile go in a random direction twice; more often with a higher
		# resource density (natural_resource_multiplier)
		if coastline.call(p) and rng.randf() < multiplier / 4.0:
			var dirs := NEIGHBOURS.duplicate()
			for k in 2:  # random.sample(fish_directions, 2)
				var d: Vector2i = dirs.pop_at(rng.randi_range(0, dirs.size() - 1))
				var f: Vector2i = p + Vector2i(d.x * rng.randi_range(3, 9), d.y * rng.randi_range(3, 9))
				var rot := 45 + rng.randi_range(0, 3) * 90
				if fish_ok.call(f):
					place.call("fishdeposit", weighted(rng, fish_weights), f, rot)


static func _trees(rng: RandomNumberGenerator, ground: Dictionary, nature: Dictionary, p: Vector2i,
		trees: Dictionary, taken: Dictionary, place: Callable) -> void:
	if not suitable(ground, p):
		return
	var should := rng.randi_range(0, 20) == 0
	if not should:
		for d in NEIGHBOURS:
			if trees.has(p + d) and rng.randi_range(0, 2) == 0:
				should = true
				break
	var rot := 45 + rng.randi_range(0, 3) * 90
	if should and not taken.has(p):
		trees[p] = true
		taken[p] = true
		place.call("tree", weighted(rng, nature.tree.weights), p, rot)
	elif rng.randi_range(0, 20) == 0 and not taken.has(p):
		taken[p] = true
		place.call("ambient", weighted(rng, nature.ambient.weights), p, rot)

