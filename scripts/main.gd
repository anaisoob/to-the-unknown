extends Node2D
## The converted map: sea, island ground, buildings, a camera and placing storage tents.

const TILE_W := 64.0
const TILE_H := 32.0
const CHUNK := 16
const ZOOM_MIN := 0.5
const ZOOM_MAX := 2.0
const SCROLL_SPEED := 900.0

var world: Dictionary
var pages: Array[Texture2D] = []
var ground := {}        # Vector2i -> ground id
var occupied := {}      # Vector2i -> Sprite2D of the building on it
var constructible := {}
var camera: Camera2D
var buildings_layer: Node2D
var ghost: Sprite2D
var build_type := ""
var dragging := false


static func to_screen(p: Vector2) -> Vector2:
	# FIFE camera at rotation 45: x runs to the upper right, y to the lower right
	return Vector2((p.x + p.y) * TILE_W / 2, (p.y - p.x) * TILE_H / 2)


static func to_tile(s: Vector2) -> Vector2:
	var a := s.x / (TILE_W / 2)  # x + y
	var b := s.y / (TILE_H / 2)  # y - x
	return Vector2((a - b) / 2, (a + b) / 2)


func _ready() -> void:
	var text := FileAccess.get_file_as_string("res://gen/world.json")
	world = JSON.parse_string(text)
	for i in int(world.pages):
		pages.append(load("res://gen/atlas_%d.png" % i))
	for g in world.constructible:
		constructible[int(g)] = true

	_add_sea()
	_add_ground()
	buildings_layer = Node2D.new()
	buildings_layer.y_sort_enabled = true
	add_child(buildings_layer)

	camera = Camera2D.new()
	add_child(camera)
	var start := _find_spot("warehouse")
	_place("warehouse", start)
	camera.position = to_screen(Vector2(start) + Vector2(1, 1))
	_add_toolbar()
	_run_cmdline()


## One image from an atlas page, placed like UH's place_image: centred on the anchor,
## shifted up so the anchor is the middle of the footprint. HD images count half.
func draw_image(ci: CanvasItem, e: Array, anchor: Vector2) -> void:
	var s: float = e[5]
	var w := roundf(e[3] * s)
	var h := roundf(e[4] * s)
	var center := anchor + Vector2(0, int(w) / 4 - int(h) / 2)
	ci.draw_texture_rect_region(pages[int(e[0])], Rect2(center - Vector2(w, h) / 2, Vector2(w, h)),
			Rect2(e[1], e[2], e[3], e[4]))


func _add_sea() -> void:
	var sea := Node2D.new()
	sea.z_index = -2
	add_child(sea)
	var tile: Dictionary = world.tiles[world.sea_tile]
	sea.draw.connect(func():
		for a in world.sea:
			# the 10x10 block starts at (x + 1, y - 9) of its anchor, see World._init_water
			var middle := Vector2(a[0] + 1 + 4.5, a[1] - 9 + 4.5)
			draw_image(sea, tile.frames[0], to_screen(middle)))
	sea.queue_redraw()


func _add_ground() -> void:
	var chunks := {}
	var rows: Array = world.ground
	# back to front (top of the screen first), so overhanging images cover the tiles behind
	rows.sort_custom(func(a, b): return a[1] - a[0] < b[1] - b[0])
	for g in rows:
		var p := Vector2i(int(g[0]), int(g[1]))
		ground[p] = int(g[2])
		var c := Vector2i(p.x / CHUNK, p.y / CHUNK)
		if not chunks.has(c):
			var chunk := preload("res://scripts/ground_chunk.gd").new()
			chunk.main = self
			chunk.z_index = -1
			chunks[c] = chunk
		chunks[c].add_tile(p, world.tiles[g[3]])
	var keys := chunks.keys()
	keys.sort_custom(func(a, b): return a.y - a.x < b.y - b.x)
	for c in keys:
		add_child(chunks[c])


func _footprint(type: String, origin: Vector2i) -> Array[Vector2i]:
	var size: Array = world.buildings[type].size
	var cells: Array[Vector2i] = []
	for dx in int(size[0]):
		for dy in int(size[1]):
			cells.append(origin + Vector2i(dx, dy))
	return cells


func can_build(type: String, origin: Vector2i) -> bool:
	for cell in _footprint(type, origin):
		if occupied.has(cell) or not constructible.has(ground.get(cell, -1)):
			return false
	return true


## Nearest free spot to the middle of the island.
func _find_spot(type: String) -> Vector2i:
	var b: Array = world.bounds
	var mid := Vector2i((int(b[0]) + int(b[2])) / 2, (int(b[1]) + int(b[3])) / 2)
	for r in 60:
		for dx in range(-r, r + 1):
			for dy in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) == r and can_build(type, mid + Vector2i(dx, dy)):
					return mid + Vector2i(dx, dy)
	return mid


func _sprite(type: String) -> Sprite2D:
	var e: Array = world.buildings[type].rotations[str(int(world.view_rotation))]
	var tex := AtlasTexture.new()
	tex.atlas = pages[int(e[0])]
	tex.region = Rect2(e[1], e[2], e[3], e[4])
	var s: float = e[5]
	var w := roundf(e[3] * s)
	var h := roundf(e[4] * s)
	var sprite := Sprite2D.new()
	sprite.texture = tex
	sprite.scale = Vector2(s, s)
	sprite.offset = Vector2(0, int(w) / 4 - int(h) / 2) / s
	return sprite


func _middle(type: String, origin: Vector2i) -> Vector2:
	var size: Array = world.buildings[type].size
	# UH Building.getInstance: origin + size / 2 - 0.5
	return Vector2(origin) + Vector2(size[0], size[1]) / 2 - Vector2(0.5, 0.5)


func _place(type: String, origin: Vector2i) -> void:
	var sprite := _sprite(type)
	sprite.position = to_screen(_middle(type, origin))
	buildings_layer.add_child(sprite)
	for cell in _footprint(type, origin):
		occupied[cell] = sprite


func _origin_under_mouse(type: String) -> Vector2i:
	var size: Array = world.buildings[type].size
	var t := to_tile(get_global_mouse_position()) - Vector2(size[0] - 1, size[1] - 1) / 2
	return Vector2i(roundi(t.x), roundi(t.y))


func start_building(type: String) -> void:
	stop_building()
	build_type = type
	ghost = _sprite(type)
	ghost.z_index = 1
	add_child(ghost)
	_update_ghost()


func stop_building() -> void:
	build_type = ""
	if ghost:
		ghost.queue_free()
		ghost = null


func _update_ghost() -> void:
	if not ghost:
		return
	var origin := _origin_under_mouse(build_type)
	ghost.position = to_screen(_middle(build_type, origin))
	var ok := can_build(build_type, origin)
	ghost.modulate = Color(0.75, 1.0, 0.75, 0.8) if ok else Color(1.0, 0.45, 0.45, 0.7)


func _add_toolbar() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var panel := PanelContainer.new()
	panel.position = Vector2(12, 12)
	layer.add_child(panel)
	var button := Button.new()
	button.toggle_mode = true
	button.tooltip_text = "Storage tent"
	button.focus_mode = Control.FOCUS_NONE
	var icon: AtlasTexture = _sprite("storagetent").texture
	button.icon = icon
	button.expand_icon = true
	button.custom_minimum_size = Vector2(72, 72)
	button.toggled.connect(func(on): start_building("storagetent") if on else stop_building())
	panel.add_child(button)
	set_meta("tent_button", button)


func _set_zoom(z: float, around: Vector2) -> void:
	var before := get_global_mouse_position()
	camera.zoom = Vector2.ONE * clampf(z, ZOOM_MIN, ZOOM_MAX)
	# keep the map point under the cursor where it was
	camera.position += before - (camera.position + (around - get_viewport_rect().size / 2) / camera.zoom)


func _unhandled_input(event: InputEvent) -> void:
	var button: Button = get_meta("tent_button")
	if event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				_set_zoom(camera.zoom.x * 1.25, event.position)
			MOUSE_BUTTON_WHEEL_DOWN:
				_set_zoom(camera.zoom.x / 1.25, event.position)
			MOUSE_BUTTON_LEFT:
				if build_type != "":
					var origin := _origin_under_mouse(build_type)
					if can_build(build_type, origin):
						_place(build_type, origin)
						_update_ghost()
			MOUSE_BUTTON_RIGHT:
				button.button_pressed = false
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_MIDDLE:
		dragging = event.pressed
	elif event is InputEventMouseMotion:
		if dragging:
			camera.position -= event.relative / camera.zoom
		_update_ghost()
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			button.button_pressed = false
		elif event.keycode == KEY_B:
			button.button_pressed = not button.button_pressed


func _process(delta: float) -> void:
	var dir := Vector2(
		Input.get_axis("ui_left", "ui_right") + float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		Input.get_axis("ui_up", "ui_down") + float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	if dir != Vector2.ZERO:
		camera.position += dir.normalized() * SCROLL_SPEED * delta / camera.zoom.x
		_update_ghost()


## For previews: -- --zoom=2 --at=x,y --tents=x,y;x,y --ghost=x,y --shot=/path.png
func _run_cmdline() -> void:
	var args: Dictionary[String, String] = {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else ""
	if args.has("zoom"):
		camera.zoom = Vector2.ONE * float(args.zoom)
	if args.has("at"):
		var p := args.at.split(",")
		camera.position = to_screen(Vector2(float(p[0]), float(p[1])))
	if args.has("tents"):
		for t in args.tents.split(";"):
			var p := t.split(",")
			var o := Vector2i(int(p[0]), int(p[1]))
			if can_build("storagetent", o):
				_place("storagetent", o)
	if args.has("ghost"):
		var p := args.ghost.split(",")
		start_building("storagetent")
		var o := Vector2i(int(p[0]), int(p[1]))
		ghost.position = to_screen(_middle("storagetent", o))
		ghost.modulate = Color(0.75, 1.0, 0.75, 0.8) if can_build("storagetent", o) else Color(1.0, 0.45, 0.45, 0.7)
		set_process_unhandled_input(false)
	if args.has("shot"):
		for i in 10:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(args.shot)
		get_tree().quit()

