extends RefCounted
## What UH's BuildingTool shows while placing (horizons/gui/mousetools/buildingtool.py):
## the tiles where the building can stand (white), the ranges of related buildings
## (yellow, e.g. other lumberjacks when placing a lumberjack or a tree), the range of the
## preview, related buildings in that range (green, e.g. trees for a lumberjack) and
## see-through objects around the preview.

const Main := preload("res://scripts/main.gd")
const BUILDABLE_COLOR := Color(1.0, 1.0, 1.0, 0.2)      # buildable_color, addColored
const RANGE_COLOR := Color(1.0, 1.0, 0.125, 0.4)        # SelectableComponent.selection_color
const RANGE_TINT := Color(1.0, 1.0, 0.45)
const RELATED_TINT := Color(0.35, 1.0, 0.35)            # related_building_color (0, 192, 0)
const NEARBY_RADIUS := 4                                # nearby_objects_radius
const SEE_THROUGH := 1.0 - 180.0 / 255.0                # BUILDINGS.TRANSPARENCY_VALUE

var main: Main
var kind := ""
var buildable := {}      # Vector2i -> true
var related_range := {}  # Vector2i -> true: ranges of related buildings, all the time
var preview_range := {}  # Vector2i -> true: range of the preview where it stands
var _static_tint := {}   # sprite -> colour from the related ranges
var _dynamic := {}       # sprite -> true: changed by the preview, restored on each move


func _init(view: Main) -> void:
	main = view


## Settlement tiles (constructible or coast) within radius of a rectangle
## (get_tiles_in_radius / get_radius_coordinates).
func range_cells(origin: Vector2i, size: Vector2i, r: int, include_self: bool, everywhere := false) -> Dictionary:
	var out := {}
	for x in range(origin.x - r, origin.x + size.x + r):
		for y in range(origin.y - r, origin.y + size.y + r):
			var c := Vector2i(x, y)
			var inside := c.x >= origin.x and c.y >= origin.y and c.x < origin.x + size.x and c.y < origin.y + size.y
			if inside and not include_self:
				continue
			if not everywhere and (not main.sim.area.has(c) or not (main._land(c) or main._coast(c))):
				continue
			if main.sim.rect_distance2(origin, size, c) <= r * r:
				out[c] = true
	return out


## Kinds whose ranges show while placing this kind: inversely related ones (the lumberjack
## for a tree) and, for kinds with related buildings, the same kind (not for tents).
func _range_kinds(k: String) -> Array:
	var out := []
	for other in main.world.buildings:
		if k in main.world.buildings[other].get("related", []):
			out.append(other)
	if world_has(k) and not main.world.buildings[k].get("related", []).is_empty() and k != "tent":
		out.append(k)
	return out


func world_has(k: String) -> bool:
	return main.world.buildings.has(k)


func start(k: String) -> void:
	stop()
	kind = k
	refresh()


func stop() -> void:
	_restore_dynamic()
	for sprite in _static_tint:
		if is_instance_valid(sprite):
			sprite.modulate = main.plain(sprite)
	_static_tint.clear()
	kind = ""
	buildable.clear()
	related_range.clear()
	preview_range.clear()
	main.area_layer.queue_redraw()


## highlight_buildable and the related ranges; again after something was built.
func refresh() -> void:
	if kind == "" or kind == "demolish":
		return
	_restore_dynamic()
	for sprite in _static_tint:
		if is_instance_valid(sprite):
			sprite.modulate = main.plain(sprite)
	_static_tint.clear()
	buildable.clear()
	related_range.clear()
	_find_buildable()
	for k in _range_kinds(kind):
		var r: int = int(main.world.buildings[k].radius)
		for b in main.sim.buildings:
			if b.kind == k and main.sim.building_owner(b) == main.sim.me:
				related_range.merge(range_cells(b.origin, main.sim.size_of(b), r, true))
	for c in related_range:
		var o = main.occupied.get(c)
		if o != null and o.has("sprite"):
			o.sprite.modulate = main.tinted(o.sprite, RANGE_TINT)
			_static_tint[o.sprite] = o.sprite.modulate
	main.area_layer.queue_redraw()


## is_tile_buildable: in the settlement, terrain fits, nothing in the way; coast, ship and
## deposit buildings (irregular conditions) need one buildable position over the tile.
func _find_buildable() -> void:
	if kind == "trail":
		for c in main.sim.area:
			if main._road_ok(c) and main._road_buildable(c):
				buildable[c] = true
		return
	if kind == "tree":
		for c in main.sim.area:
			if main._tree_ok(c):
				buildable[c] = true
		return
	var d: Dictionary = main.world.buildings[kind]
	var cells: Array = main.sim.area.keys()
	if d.from_ship:  # BuildingTool from a ship: the tiles around the ship
		cells = []
		for ship in main.sim.ships:
			if ship.get("owner") != main.sim.me:
				continue
			var r := int(main.world.ship_build_distance) + 3
			for x in range(ship.cell.x - r, ship.cell.x + r + 1):
				for y in range(ship.cell.y - r, ship.cell.y + r + 1):
					if main.ground.has(Vector2i(x, y)):
						cells.append(Vector2i(x, y))
	var irregular: bool = d.coast or d.from_ship or d.mine_for != null
	var size: Vector2i = main._size(kind, main.build_rot)
	for c in cells:
		var o = main.occupied.get(c)
		if main.roads.has(c) or (o != null and not main._buildable_upon(o) and o.kind != d.mine_for):
			continue
		if irregular:
			var ok := false
			for dx in size.x:
				for dy in size.y:
					var at: Vector2i = c - Vector2i(dx, dy)
					if not ok and main.can_build(kind, at, main.placing_rotation(kind, at)):
						ok = true
			if ok:
				buildable[c] = true
		elif main._land(c):
			buildable[c] = true


## The preview moved: see-through surroundings, its range, related buildings in range.
func update(origin: Vector2i, rot: int, ok: bool) -> void:
	if kind == "" or not world_has(kind):
		return
	_restore_dynamic()
	preview_range.clear()
	var size: Vector2i = main._size(kind, rot)
	var d: Dictionary = main.world.buildings[kind]
	# _make_surrounding_transparent; what would be built over is hidden (tearset)
	var own := {}
	for c in main._footprint(kind, origin, rot):
		own[c] = true
	for x in range(origin.x - NEARBY_RADIUS, origin.x + size.x + NEARBY_RADIUS):
		for y in range(origin.y - NEARBY_RADIUS, origin.y + size.y + NEARBY_RADIUS):
			var c := Vector2i(x, y)
			var o = main.occupied.get(c)
			if o == null or not main._buildable_upon(o) or not o.has("sprite"):
				continue
			if own.has(c):
				_mark(o.sprite, 0.0)
			elif main.sim.rect_distance2(origin, size, c) <= NEARBY_RADIUS * NEARBY_RADIUS:
				_mark(o.sprite, SEE_THROUGH)
	var r: int = int(d.radius)
	if ok and r > 0:  # _draw_preview_building_range
		preview_range = range_cells(origin, size, r, false, bool(d.get("range_everywhere", false)))
	# _highlight_related_buildings_in_range (include_self)
	var related: Array = d.get("related", [])
	if not related.is_empty():
		for c in range_cells(origin, size, r, true):
			var o = main.occupied.get(c)
			if o != null and o.kind in related and o.has("sprite"):
				_mark(o.sprite, -1.0, RELATED_TINT)
	# _highlight_inversely_related_buildings: those whose range reaches the preview
	for k in main.sim.by_kind:  # (the kinds that use this one, not all buildings)
		if not kind in main.world.buildings[k].get("related", []):
			continue
		var br: int = int(main.world.buildings[k].radius)
		for b in main.sim.by_kind[k]:
			if b.has("sprite") and main.sim.building_owner(b) == main.sim.me \
					and main.sim.rect_distance2(b.origin, main.sim.size_of(b), origin) <= br * br:
				_mark(b.sprite, -1.0, RELATED_TINT)
	_preview_layer().queue_redraw()  # only the preview's range: the buildable tiles stay drawn


## alpha < 0 keeps the alpha; colour null keeps the colour.
func _mark(sprite: Sprite2D, alpha: float, color = null) -> void:
	var m: Color = sprite.modulate
	if color != null:
		m = Color(color.r, color.g, color.b, m.a)
	if alpha >= 0.0:
		m.a = alpha
	sprite.modulate = m
	_dynamic[sprite] = true


func _restore_dynamic() -> void:
	for sprite in _dynamic:
		if is_instance_valid(sprite):
			sprite.modulate = _static_tint.get(sprite, main.plain(sprite))
	_dynamic.clear()


func draw(ci: CanvasItem) -> void:
	for c in buildable:
		main._draw_tile(ci, c, BUILDABLE_COLOR)
	for c in related_range:
		main._draw_tile(ci, c, RANGE_COLOR)
	_preview_layer().queue_redraw()


## The preview's range over the buildable tiles: redrawn on each move of the preview alone
## (all the settlement's tiles again each frame cost 16 ms on a big island).
var _preview_node: Node2D = null


func _preview_layer() -> Node2D:
	if not is_instance_valid(_preview_node):
		_preview_node = Node2D.new()
		_preview_node.draw.connect(func():
			for c in preview_range:
				main._draw_tile(_preview_node, c, RANGE_COLOR))
		main.area_layer.add_child(_preview_node)
	return _preview_node
