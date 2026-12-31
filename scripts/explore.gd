extends RefCounted
## The unexplored map (the port's own, not the fork's): what each human player has seen.
## Off unless the new game asks for it (--hidden, the new game window). At the start only the
## sea round a player's ship is known; his ships uncover a circle round them as they sail, his
## buildings their range; what was seen stays known. The computer players know the whole map
## (their AI is slowed instead). The known cells follow the ships, so every computer of a
## network game has the same; they are saved with the game.

signal revealed(owner: String, rect: Rect2i)  # cells newly known (the view darkens the rest)

## How far a ship sees (cells): the yaml's radius is its size, not its sight.
const SHIP_SIGHT := {"HUKER_SHIP": 10, "FRIGATE": 12}
const DEFAULT_SHIP_SIGHT := 10
## How far a building sees, where it is not its range (radius); others see 4 cells.
const BUILDING_SIGHT := {"lookout": 20}

var sim
var enabled := false
var origin := Vector2i.ZERO    # the map's top left cell (world.bounds)
var size := Vector2i.ZERO      # cells across, down
var known := {}                # owner -> PackedByteArray, one byte a cell (1: known)
var count := {}                # owner -> number of known cells
var _discs := {}               # radius -> [Vector2i offsets]


func _init(simulation) -> void:
	sim = simulation
	var b: Array = sim.world.bounds
	origin = Vector2i(int(b[0]), int(b[1]))
	size = Vector2i(int(b[2]) - origin.x + 1, int(b[3]) - origin.y + 1)


## Turned on for a new game (before its ships are added).
func enable() -> void:
	enabled = true


## Whether this player sees the map in full (the option off, an AI, the pirate, the trader).
func sees_all(owner: String) -> bool:
	return not enabled or not sim.is_human(owner)


func is_known(owner: String, cell: Vector2i) -> bool:
	if sees_all(owner):
		return true
	var m = known.get(owner)
	var i := _index(cell)
	return m != null and i >= 0 and m[i] != 0


func _index(cell: Vector2i) -> int:
	var x := cell.x - origin.x
	var y := cell.y - origin.y
	if x < 0 or y < 0 or x >= size.x or y >= size.y:
		return -1
	return y * size.x + x


func _map(owner: String) -> PackedByteArray:
	if not known.has(owner):
		var m := PackedByteArray()
		m.resize(size.x * size.y)
		known[owner] = m
		count[owner] = 0
	return known[owner]


func _disc(radius: int) -> Array:
	if not _discs.has(radius):
		var cells := []
		for dy in range(-radius, radius + 1):
			for dx in range(-radius, radius + 1):
				if dx * dx + dy * dy <= radius * radius + radius:
					cells.append(Vector2i(dx, dy))
		_discs[radius] = cells
	return _discs[radius]


## Uncovers the circle round center for owner; signals the rectangle that changed, if any.
func reveal(owner: String, center: Vector2i, radius: int) -> void:
	_reveal_cells(owner, center, _disc(radius))


func _reveal_cells(owner: String, center: Vector2i, offsets: Array) -> void:
	if sees_all(owner):
		return
	var m := _map(owner)
	var lo := Vector2i(1 << 30, 1 << 30)
	var hi := Vector2i(-(1 << 30), -(1 << 30))
	var added := 0
	for d in offsets:
		var c: Vector2i = center + d
		var i := _index(c)
		if i < 0 or m[i] != 0:
			continue
		m[i] = 1
		added += 1
		lo = Vector2i(mini(lo.x, c.x), mini(lo.y, c.y))
		hi = Vector2i(maxi(hi.x, c.x), maxi(hi.y, c.y))
	if added > 0:
		known[owner] = m  # PackedByteArray is a value: write it back
		count[owner] = int(count[owner]) + added
		revealed.emit(owner, Rect2i(lo, hi - lo + Vector2i.ONE))


## A ship stands on a new cell (sim._walk_step) or was added.
func ship_at(ship: Dictionary, cell: Vector2i) -> void:
	if not enabled or ship.get("seen_from") == cell:
		return
	ship.seen_from = cell
	reveal(str(ship.get("owner", "")), cell, int(SHIP_SIGHT.get(ship.get("unit", ""), DEFAULT_SHIP_SIGHT)))


## A building of a human player was placed: its range is known.
func building_added(b: Dictionary, owner: String) -> void:
	if not enabled or owner == "":
		return
	var radius := int(BUILDING_SIGHT.get(b.kind, sim.data(b).get("radius", 0)))
	if radius <= 0:
		radius = 4
	# from its tiles, not its middle: the land it claims (sim._building_reach) reaches further
	# than a circle round the middle, and its outer row stayed dark and could not be built on
	var tiles: Vector2i = sim.size_of(b)
	var cells := []
	for dy in range(-radius, tiles.y + radius):
		for dx in range(-radius, tiles.x + radius):
			var d := Vector2i(dx, dy)
			if sim.rect_distance2(Vector2i.ZERO, tiles, d) <= radius * radius + radius:
				cells.append(d)
	_reveal_cells(owner, b.origin, cells)


## A settlement's new land: a mountain or clay deposit belongs to it as a whole, also where it
## reaches out of the building's range (its dark tiles kept the mine from being built).
func land_claimed(cells: Array, owner: String) -> void:
	if enabled and owner != "":
		_reveal_cells(owner, Vector2i.ZERO, cells)


# --- saving: each map as runs of unknown and known cells ---------------------------------

func save_state() -> Dictionary:
	var maps := {}
	for owner in known:
		var m: PackedByteArray = known[owner]
		var runs := []
		var value := 0
		var run := 0
		for v in m:
			if int(v) == value:
				run += 1
			else:
				runs.append(run)
				value = int(v)
				run = 1
		runs.append(run)
		maps[owner] = runs
	return {"enabled": enabled, "origin": [origin.x, origin.y], "size": [size.x, size.y], "known": maps}


func load_state(d: Dictionary) -> void:
	enabled = bool(d.get("enabled", false))
	known.clear()
	count.clear()
	if not enabled:
		return
	var o: Array = d.get("origin", [origin.x, origin.y])
	var s: Array = d.get("size", [size.x, size.y])
	var saved_origin := Vector2i(int(o[0]), int(o[1]))
	var saved_size := Vector2i(int(s[0]), int(s[1]))
	for owner in d.get("known", {}):
		var m := _map(str(owner))
		var value := 0
		var i := 0
		var n := 0
		for run in d.known[owner]:
			for k in int(run):
				if value != 0:
					var c := saved_origin + Vector2i(i % saved_size.x, i / saved_size.x)
					var j := _index(c)
					if j >= 0:
						m[j] = 1
						n += 1
				i += 1
			value = 1 - value
		known[str(owner)] = m
		count[str(owner)] = n
