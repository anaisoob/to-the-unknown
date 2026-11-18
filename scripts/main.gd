extends Node2D
## The converted map: sea, island ground, trees, roads, buildings, a turning camera and
## placing storage tents and trails.

const TILE_W := 64.0
const TILE_H := 32.0
const CHUNK := 16
const ZOOM_MIN := 0.5
const ZOOM_MAX := 2.0
const SCROLL_SPEED := 900.0
const ROTATIONS := [45, 135, 225, 315]
# FIFE camera rotation R turns the map by -R: screen = ((a x + b y) * 32, (c x + d y) * 16)
const BASIS := {45: [1, 1, -1, 1], 135: [-1, 1, -1, -1], 225: [-1, -1, 1, -1], 315: [1, -1, 1, 1]}
# UH BUILDINGS.ACTION.action_offset_dict, sorted by letter (the order matters)
const ROAD_OFFSETS := [["a", Vector2i(0, -1)], ["b", Vector2i(1, 0)], ["c", Vector2i(0, 1)],
	["d", Vector2i(-1, 0)], ["e", Vector2i(1, -1)], ["f", Vector2i(1, 1)],
	["g", Vector2i(-1, 1)], ["h", Vector2i(-1, -1)]]
const OK_TINT := Color(0.75, 1.0, 0.75, 0.8)
const BAD_TINT := Color(1.0, 0.45, 0.45, 0.7)

var world: Dictionary
var pages: Array[Texture2D] = []
var ground := {}        # Vector2i -> ground id
var occupied := {}      # Vector2i -> object dictionary
var objects: Array = [] # {kind, set, origin, rot, sprite}; kind: building name, tree, ambient
var roads := {}         # Vector2i -> road action ("ac", "single", ...)
var trees_at := {}      # Vector2i -> tree object (for the forest litter)
var constructible := {}
var view_rot := 45
var camera: Camera2D
var sea: Node2D
var chunks: Array = []
var fields: Node2D      # forest litter and roads (UH LAYERS.FIELDS)
var objects_layer: Node2D
var preview: Node2D     # road under construction
var ghost: Sprite2D
var build_type := ""
var road_start = null   # Vector2i while dragging a trail
var road_path: Array = []
var dragging := false
var buttons := {}


func to_screen(p: Vector2) -> Vector2:
	var m: Array = BASIS[view_rot]
	return Vector2((m[0] * p.x + m[1] * p.y) * TILE_W / 2, (m[2] * p.x + m[3] * p.y) * TILE_H / 2)


func to_tile(s: Vector2) -> Vector2:
	var m: Array = BASIS[view_rot]
	var a := s.x / (TILE_W / 2)
	var b := s.y / (TILE_H / 2)
	var det: float = m[0] * m[3] - m[1] * m[2]
	return Vector2((m[3] * a - m[1] * b) / det, (-m[2] * a + m[0] * b) / det)


## Draw order: back (top of the screen) first.
func depth(p: Vector2) -> float:
	var m: Array = BASIS[view_rot]
	return (m[2] * p.x + m[3] * p.y) + (m[0] * p.x + m[1] * p.y) * 0.001


## FIFE getIndexByAngle: instance rotation + camera rotation, nearest of the four
## image angles; a tie takes the lower one.
func image_rotation(instance_rot: int) -> int:
	var a := posmod(instance_rot + view_rot, 360)
	if a < 45 or a > 315:
		var up := posmod(45 - a, 360)
		var down := posmod(a - 315, 360)
		return 45 if up < down else 315
	var lower := 45 + int((a - 45) / 90) * 90
	return lower + 90 if (lower + 90 - a) < (a - lower) else lower


func _ready() -> void:
	var text := FileAccess.get_file_as_string("res://gen/world.json")
	world = JSON.parse_string(text)
	for i in int(world.pages):
		pages.append(load("res://gen/atlas_%d.png" % i))
	for g in world.constructible:
		constructible[int(g)] = true
	var args := _cmdline()
	if args.has("rot"):
		view_rot = int(args.rot)

	_add_sea()
	_add_ground()
	fields = Node2D.new()
	fields.z_index = -1
	fields.draw.connect(_draw_fields)
	add_child(fields)
	objects_layer = Node2D.new()
	objects_layer.y_sort_enabled = true
	add_child(objects_layer)
	preview = Node2D.new()
	preview.z_index = 1
	preview.draw.connect(_draw_preview)
	add_child(preview)

	camera = Camera2D.new()
	add_child(camera)
	var start := _find_spot("warehouse")
	_place("warehouse", start)
	if not (args.has("seed") and args.seed == "none"):
		var seed := int(args.get("seed", "1"))
		preload("res://scripts/nature.gd").generate(ground, world.nature, seed,
				func(kind, set, cell, rot): _add_object(kind, set, cell, rot))
	camera.position = to_screen(Vector2(start) + Vector2(1, 1))
	_add_toolbar()
	_refresh_view()
	_run_cmdline(args)


## One image from an atlas page, placed like UH's place_image: centred on the anchor,
## shifted up so the anchor is the middle of the footprint. HD images count half.
func draw_image(ci: CanvasItem, e: Array, anchor: Vector2, tint := Color.WHITE) -> void:
	var s: float = e[5]
	var w := roundf(e[3] * s)
	var h := roundf(e[4] * s)
	var center := anchor + Vector2(0, int(w) / 4 - int(h) / 2)
	ci.draw_texture_rect_region(pages[int(e[0])], Rect2(center - Vector2(w, h) / 2, Vector2(w, h)),
			Rect2(e[1], e[2], e[3], e[4]), tint)


func _add_sea() -> void:
	sea = Node2D.new()
	sea.z_index = -3
	add_child(sea)
	sea.draw.connect(func():
		var tile: Dictionary = world.tiles["%s+%d" % [world.sea_tile, image_rotation(0)]]
		var blocks: Array = world.sea.duplicate()
		# the 10x10 block starts at (x + 1, y - 9) of its anchor, see World._init_water
		var mid := func(a): return Vector2(a[0] + 1 + 4.5, a[1] - 9 + 4.5)
		blocks.sort_custom(func(a, b): return depth(mid.call(a)) < depth(mid.call(b)))
		for a in blocks:
			draw_image(sea, tile.frames[0], to_screen(mid.call(a))))


func _add_ground() -> void:
	var by_chunk := {}
	for g in world.ground:
		var p := Vector2i(int(g[0]), int(g[1]))
		ground[p] = int(g[2])
		var c := Vector2i(floori(p.x / float(CHUNK)), floori(p.y / float(CHUNK)))
		if not by_chunk.has(c):
			var chunk := preload("res://scripts/ground_chunk.gd").new()
			chunk.main = self
			chunk.z_index = -2
			chunk.set_meta("middle", Vector2(c) * CHUNK + Vector2.ONE * (CHUNK / 2.0))
			by_chunk[c] = chunk
			chunks.append(chunk)
			add_child(chunk)
		var frames: int = world.tiles[g[3] + "+45"].frames.size()
		by_chunk[c].add_tile(p, g[3], int(g[4]), int(g[2]), frames)


## Everything that depends on the view rotation.
func _refresh_view() -> void:
	sea.queue_redraw()
	chunks.sort_custom(func(a, b): return depth(a.get_meta("middle")) < depth(b.get_meta("middle")))
	for i in chunks.size():
		move_child(chunks[i], sea.get_index() + 1 + i)
		chunks[i].rebuild()
	for o in objects:
		_update_sprite(o)
	fields.queue_redraw()
	preview.queue_redraw()
	if ghost:
		ghost.queue_free()
		ghost = null
		if build_type != "" and build_type != "trail":
			ghost = _new_ghost(build_type)
	_update_ghost()


func rotate_view(step: int) -> void:
	var middle := to_tile(camera.position)
	view_rot = ROTATIONS[posmod(ROTATIONS.find(view_rot) + step, 4)]
	camera.position = to_screen(middle)
	_refresh_view()


# --- objects ---------------------------------------------------------------------

func _size(kind: String) -> Vector2i:
	if world.buildings.has(kind):
		var s: Array = world.buildings[kind].size
		return Vector2i(int(s[0]), int(s[1]))
	return Vector2i.ONE


func _rotations(o: Dictionary) -> Dictionary:
	if world.buildings.has(o.kind):
		return world.buildings[o.kind].rotations
	return world.nature[o.kind].sets[o.set]


func _footprint(kind: String, origin: Vector2i) -> Array[Vector2i]:
	var size := _size(kind)
	var cells: Array[Vector2i] = []
	for dx in size.x:
		for dy in size.y:
			cells.append(origin + Vector2i(dx, dy))
	return cells


func _middle(kind: String, origin: Vector2i) -> Vector2:
	# UH Building.getInstance: origin + size / 2 - 0.5
	return Vector2(origin) + Vector2(_size(kind)) / 2 - Vector2(0.5, 0.5)


static func _buildable_upon(o) -> bool:
	return o != null and o.kind in ["tree", "ambient"]


func _land(cell: Vector2i) -> bool:
	return constructible.has(ground.get(cell, -1))


func can_build(kind: String, origin: Vector2i) -> bool:
	for cell in _footprint(kind, origin):
		if not _land(cell) or roads.has(cell):
			return false
		if occupied.has(cell) and not _buildable_upon(occupied[cell]):
			return false
	return true


## Nearest free spot to the middle of the island.
func _find_spot(kind: String) -> Vector2i:
	var b: Array = world.bounds
	var mid := Vector2i((int(b[0]) + int(b[2])) / 2, (int(b[1]) + int(b[3])) / 2)
	for r in 60:
		for dx in range(-r, r + 1):
			for dy in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) == r and can_build(kind, mid + Vector2i(dx, dy)):
					return mid + Vector2i(dx, dy)
	return mid


func _image(o: Dictionary) -> Array:
	return _rotations(o)[str(image_rotation(o.rot))]


func _sprite_for(e: Array) -> Sprite2D:
	var sprite := Sprite2D.new()
	_set_sprite_image(sprite, e)
	return sprite


func _set_sprite_image(sprite: Sprite2D, e: Array) -> void:
	var tex := AtlasTexture.new()
	tex.atlas = pages[int(e[0])]
	tex.region = Rect2(e[1], e[2], e[3], e[4])
	var s: float = e[5]
	var w := roundf(e[3] * s)
	var h := roundf(e[4] * s)
	sprite.texture = tex
	sprite.scale = Vector2(s, s)
	sprite.offset = Vector2(0, int(w) / 4 - int(h) / 2) / s


func _update_sprite(o: Dictionary) -> void:
	_set_sprite_image(o.sprite, _image(o))
	o.sprite.position = to_screen(_middle(o.kind, o.origin))


func _add_object(kind: String, set: String, origin: Vector2i, rot: int) -> Dictionary:
	var o := {"kind": kind, "set": set, "origin": origin, "rot": rot}
	o.sprite = _sprite_for(_image(o))
	o.sprite.position = to_screen(_middle(kind, origin))
	objects_layer.add_child(o.sprite)
	objects.append(o)
	for cell in _footprint(kind, origin):
		occupied[cell] = o
	if kind == "tree":
		trees_at[origin] = o
		fields.queue_redraw()
	return o


func _remove_object(o: Dictionary) -> void:
	o.sprite.queue_free()
	objects.erase(o)
	for cell in _footprint(o.kind, o.origin):
		occupied.erase(cell)
	if o.kind == "tree":
		trees_at.erase(o.origin)
		fields.queue_redraw()


## A building; trees and ambient objects under it go away, as in UH.
func _place(kind: String, origin: Vector2i) -> void:
	for cell in _footprint(kind, origin):
		if occupied.has(cell):
			_remove_object(occupied[cell])
	_add_object(kind, "", origin, 45)


# --- fields layer: forest litter and roads -----------------------------------------

## UH grass.add_tree_litter: only where the 7x7 tiles around the tree are all habitat.
func _has_litter(p: Vector2i) -> bool:
	for dx in range(-3, 4):
		for dy in range(-3, 4):
			if ground.get(p + Vector2i(dx, dy), -1) != 3:
				return false
	return true


func _draw_fields() -> void:
	var litter: Array = world.litter[str(image_rotation(0))]
	var spots: Array = []
	for p in trees_at:
		if _has_litter(p):
			spots.append(p)
	spots.sort_custom(func(a, b): return depth(a) < depth(b))
	for p in spots:
		draw_image(fields, litter, to_screen(Vector2(p)))
	var cells: Array = roads.keys()
	cells.sort_custom(func(a, b): return depth(a) < depth(b))
	for p in cells:
		draw_image(fields, _road_image(roads[p]), to_screen(Vector2(p)))


func _road_image(action: String) -> Array:
	return world.road[action][str(image_rotation(45))]


## UH tile_orientation.get_tile_alignment_action.
static func road_action(p: Vector2i, is_road: Callable) -> String:
	var action := ""
	for entry in ROAD_OFFSETS:
		var part: String = entry[0]
		if not is_road.call(p + entry[1]):
			continue
		if part in "abcd":
			action += part
		else:
			var left := char(part.unicode_at(0) - 4)
			var right := char(part.unicode_at(0) - 3 - (4 if part == "h" else 0))
			if left in action and right in action:
				action += part
	return action if action != "" else "single"


func _recalc_road(p: Vector2i) -> void:
	if roads.has(p):
		roads[p] = road_action(p, func(q): return roads.has(q))


func _place_road(p: Vector2i) -> void:
	if occupied.has(p):
		_remove_object(occupied[p])
	roads[p] = "single"
	for d in [Vector2i.ZERO] + ROAD_OFFSETS.map(func(e): return e[1]):
		_recalc_road(p + d)
	fields.queue_redraw()


func _road_ok(p: Vector2i) -> bool:
	return _land(p) and (roads.has(p) or not occupied.has(p) or _buildable_upon(occupied[p]))


## UH a_star_find_path for trails: shortest, then fewest turns.
func road_path_between(a: Vector2i, b: Vector2i) -> Array:
	if not _road_ok(a) or not _road_ok(b):
		return []
	if a == b:
		return [a]
	var moves := [Vector2i(-1, 0), Vector2i(0, -1), Vector2i(0, 1), Vector2i(1, 0)]
	var best := {}      # [cell, axis] -> [cost, previous key]
	var heap := []      # [estimate, cost, key]
	for axis in 2:
		var key := [a, axis]
		best[key] = [0, null]
		_heap_push(heap, [Vector2(a).distance_to(Vector2(b)) * 100, 0, key])
	var last = null
	while not heap.is_empty():
		var item: Array = _heap_pop(heap)
		var key: Array = item[2]
		if best[key][0] < item[1]:
			continue
		if key[0] == b:
			last = key
			break
		for m in moves:
			var cell: Vector2i = key[0] + m
			if not _road_ok(cell) or absi(cell.x - a.x) + absi(cell.y - a.y) > 200:
				continue
			var axis := 0 if m.x != 0 else 1
			var cost: int = item[1] + 100 + (1 if axis != key[1] else 0)
			var next := [cell, axis]
			if not best.has(next) or best[next][0] > cost:
				best[next] = [cost, key]
				_heap_push(heap, [cost + Vector2(cell).distance_to(Vector2(b)) * 100, cost, next])
	if last == null:
		return []
	var path := []
	while last != null:
		if path.is_empty() or path[-1] != last[0]:
			path.append(last[0])
		last = best[last][1]
	path.reverse()
	return path


static func _heap_push(heap: Array, item: Array) -> void:
	heap.append(item)
	var i := heap.size() - 1
	while i > 0:
		var parent := (i - 1) / 2
		if heap[parent][0] <= heap[i][0]:
			break
		var t = heap[parent]
		heap[parent] = heap[i]
		heap[i] = t
		i = parent


static func _heap_pop(heap: Array) -> Array:
	var top: Array = heap[0]
	var end: Array = heap.pop_back()
	if heap.is_empty():
		return top
	heap[0] = end
	var i := 0
	while true:
		var smallest := i
		for c in [2 * i + 1, 2 * i + 2]:
			if c < heap.size() and heap[c][0] < heap[smallest][0]:
				smallest = c
		if smallest == i:
			break
		var t = heap[smallest]
		heap[smallest] = heap[i]
		heap[i] = t
		i = smallest
	return top


func _draw_preview() -> void:
	if build_type != "trail":
		return
	var cells := road_path.duplicate()
	if cells.is_empty():
		var p := _tile_under_mouse()
		var image := _road_image(road_action(p, func(q): return roads.has(q)))
		draw_image(preview, image, to_screen(Vector2(p)), OK_TINT if _road_ok(p) else BAD_TINT)
		return
	var in_path := {}
	for p in cells:
		in_path[p] = true
	cells.sort_custom(func(a, b): return depth(a) < depth(b))
	for p in cells:
		var action := road_action(p, func(q): return in_path.has(q) or roads.has(q))
		draw_image(preview, _road_image(action), to_screen(Vector2(p)), OK_TINT)


# --- building tools ------------------------------------------------------------------

func _tile_under_mouse() -> Vector2i:
	var t := to_tile(get_global_mouse_position())
	return Vector2i(roundi(t.x), roundi(t.y))


func _origin_under_mouse(kind: String) -> Vector2i:
	var size := _size(kind)
	var t := to_tile(get_global_mouse_position()) - Vector2(size - Vector2i.ONE) / 2
	return Vector2i(roundi(t.x), roundi(t.y))


func _new_ghost(kind: String) -> Sprite2D:
	var g := _sprite_for(world.buildings[kind].rotations[str(image_rotation(45))])
	g.z_index = 1
	add_child(g)
	return g


func start_building(kind: String) -> void:
	stop_building()
	build_type = kind
	for k in buttons:
		buttons[k].set_pressed_no_signal(k == kind)
	if kind != "trail":
		ghost = _new_ghost(kind)
	_update_ghost()


func stop_building() -> void:
	build_type = ""
	road_start = null
	road_path = []
	for k in buttons:
		buttons[k].set_pressed_no_signal(false)
	if ghost:
		ghost.queue_free()
		ghost = null
	preview.queue_redraw()


func _update_ghost() -> void:
	if build_type == "trail":
		if road_start != null:
			road_path = road_path_between(road_start, _tile_under_mouse())
		preview.queue_redraw()
		return
	if not ghost:
		return
	var origin := _origin_under_mouse(build_type)
	ghost.position = to_screen(_middle(build_type, origin))
	ghost.modulate = OK_TINT if can_build(build_type, origin) else BAD_TINT


func _finish_road() -> void:
	for p in road_path:
		if not roads.has(p):
			_place_road(p)
	road_start = null
	road_path = []
	preview.queue_redraw()


func _tool_button(kind: String, tip: String, icon: Texture2D) -> Button:
	var button := Button.new()
	button.toggle_mode = true
	button.tooltip_text = tip
	button.focus_mode = Control.FOCUS_NONE
	button.icon = icon
	button.expand_icon = true
	button.custom_minimum_size = Vector2(72, 72)
	button.toggled.connect(func(on): start_building(kind) if on else stop_building())
	buttons[kind] = button
	return button


func _icon(e: Array) -> AtlasTexture:
	var tex := AtlasTexture.new()
	tex.atlas = pages[int(e[0])]
	tex.region = Rect2(e[1], e[2], e[3], e[4])
	return tex


func _add_toolbar() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var panel := PanelContainer.new()
	panel.position = Vector2(12, 12)
	layer.add_child(panel)
	var row := HBoxContainer.new()
	panel.add_child(row)
	row.add_child(_tool_button("storagetent", "Storage tent (B)",
			_icon(world.buildings.storagetent.rotations["45"])))
	row.add_child(_tool_button("trail", "Trail (R)", _icon(world.road["bd"]["45"])))
	for step in [1, -1]:
		var b := Button.new()
		b.text = "⟲" if step == 1 else "⟳"
		b.tooltip_text = "Rotate left (,)" if step == 1 else "Rotate right (.)"
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(48, 72)
		b.add_theme_font_size_override("font_size", 28)
		b.pressed.connect(rotate_view.bind(step))
		row.add_child(b)


func _set_zoom(z: float, around: Vector2) -> void:
	var before := get_global_mouse_position()
	camera.zoom = Vector2.ONE * clampf(z, ZOOM_MIN, ZOOM_MAX)
	# keep the map point under the cursor where it was
	camera.position += before - (camera.position + (around - get_viewport_rect().size / 2) / camera.zoom)


func _toggle(kind: String) -> void:
	if build_type == kind:
		stop_building()
	else:
		start_building(kind)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.pressed:
			match event.button_index:
				MOUSE_BUTTON_WHEEL_UP:
					_set_zoom(camera.zoom.x * 1.25, event.position)
				MOUSE_BUTTON_WHEEL_DOWN:
					_set_zoom(camera.zoom.x / 1.25, event.position)
				MOUSE_BUTTON_LEFT:
					if build_type == "trail":
						road_start = _tile_under_mouse()
						_update_ghost()
					elif build_type != "":
						var origin := _origin_under_mouse(build_type)
						if can_build(build_type, origin):
							_place(build_type, origin)
							_update_ghost()
				MOUSE_BUTTON_RIGHT:
					stop_building()
		elif event.button_index == MOUSE_BUTTON_LEFT and road_start != null:
			_update_ghost()
			_finish_road()
		if event.button_index == MOUSE_BUTTON_MIDDLE:
			dragging = event.pressed
	elif event is InputEventMouseMotion:
		if dragging:
			camera.position -= event.relative / camera.zoom
		_update_ghost()
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE:
				stop_building()
			KEY_B:
				_toggle("storagetent")
			KEY_R:
				_toggle("trail")
			KEY_COMMA:
				rotate_view(1)
			KEY_PERIOD:
				rotate_view(-1)


func _process(delta: float) -> void:
	var dir := Vector2(
		Input.get_axis("ui_left", "ui_right") + float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		Input.get_axis("ui_up", "ui_down") + float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	if dir != Vector2.ZERO:
		camera.position += dir.normalized() * SCROLL_SPEED * delta / camera.zoom.x
		_update_ghost()


# --- previews from the command line ---------------------------------------------------

func _cmdline() -> Dictionary:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else ""
	return args


static func _point(s: String) -> Vector2i:
	var p := s.split(",")
	return Vector2i(int(p[0]), int(p[1]))


## -- --rot=135 --seed=1|none --zoom=2 --at=x,y --tents=x,y;x,y --roads=x,y-x,y;...
##    --ghost=x,y --shot=/path.png
func _run_cmdline(args: Dictionary) -> void:
	if args.has("zoom"):
		camera.zoom = Vector2.ONE * float(args.zoom)
	if args.has("at"):
		camera.position = to_screen(Vector2(_point(args.at)))
	if args.has("tents"):
		for t in args.tents.split(";"):
			if can_build("storagetent", _point(t)):
				_place("storagetent", _point(t))
	if args.has("roads"):
		for r in args.roads.split(";"):
			var ends: PackedStringArray = r.split("-")
			road_path = road_path_between(_point(ends[0]), _point(ends[-1]))
			_finish_road()
	if args.has("ghost"):
		var o := _point(args.ghost)
		start_building("storagetent")
		ghost.position = to_screen(_middle("storagetent", o))
		ghost.modulate = OK_TINT if can_build("storagetent", o) else BAD_TINT
		set_process_unhandled_input(false)
	if args.has("shot"):
		for i in 10:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(args.shot)
		get_tree().quit()
