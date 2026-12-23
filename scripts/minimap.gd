extends Control
## UH Minimap (horizons/gui/widgets/minimap.py): the map turned like the camera, islands,
## the settlement in the player's colour, the warehouse, ships and the camera's view.
## Left click or drag: look there; right click: the selected ship sails there.

const Main := preload("res://scripts/main.gd")
const SIZE := Vector2i(160, 120)          # minimap.xml
const ISLAND := Color8(137, 117, 87)      # Minimap.COLORS
const WATER := Color8(198, 188, 165)
const UPDATE_SECONDS := 0.5               # SHIP_DOT_UPDATE_INTERVAL
const UNKNOWN := Color8(196, 170, 122)    # the unexplored map: not seen yet, an old map's yellowed paper
const UNKNOWN_RIM := Color8(112, 80, 48)  # its edge, as if burnt
const FOG_SECONDS := 1.0                  # newly seen cells are drawn at most this often

var main: Main
var image := Image.create(SIZE.x, SIZE.y, false, Image.FORMAT_RGBA8)
var texture: ImageTexture
var _drawn_for := []  # [view rotation, settlement size] the image was made for
var _timer := 0.0
var _fog_timer := 0.0
var _fog_drawn := -1  # how many cells were known when the image was made
var _dragging := false
var dirty := false  # the map changed (the editor): drawn anew at the next update
# _MinimapTransform
var _center := Vector2.ZERO
var _sin := 0.0
var _cos := 1.0
var _ratio := Vector2.ONE


func _init(view: Main) -> void:
	main = view
	custom_minimum_size = Vector2(SIZE)
	mouse_filter = Control.MOUSE_FILTER_STOP
	tooltip_text = "Left click: look there. Right click: the selected ship sails there."
	texture = ImageTexture.create_from_image(image)


func _process(delta: float) -> void:
	_timer += delta
	if _timer >= UPDATE_SECONDS or _drawn_for.is_empty():
		_timer = 0.0
		var key := [main.view_rot, main.sim.area.size(), main.sim.claimed.size()]  # every player's land
		_fog_timer += UPDATE_SECONDS
		var seen := int(main.sim.explore.count.get(main.sim.me, -1)) if main.fog != null else -1
		var fog_new := seen != _fog_drawn and _fog_timer >= FOG_SECONDS
		if key != _drawn_for or dirty or fog_new:
			dirty = false
			_fog_timer = 0.0
			_fog_drawn = seen
			_recalculate()
			_drawn_for = key
	queue_redraw()  # camera and ships move every frame


func _update_parameters() -> void:
	var b: Array = main.world.bounds
	var dims := Vector2(float(b[2]) - float(b[0]), float(b[3]) - float(b[1]))
	_center = Vector2(float(b[0]), float(b[1])) + dims / 2
	var a := -main.view_rot / 180.0 * PI
	_sin = sin(a)
	_cos = cos(a)
	var correction := maxf(absf(_sin), absf(_cos))
	_ratio = Vector2(SIZE) / dims * correction


func world_to_minimap(p: Vector2) -> Vector2:
	var c := p - _center
	var r := Vector2(c.x * _cos - c.y * _sin, c.x * _sin + c.y * _cos)
	return r * _ratio + Vector2(SIZE) / 2


func minimap_to_world(m: Vector2) -> Vector2i:
	var c := (m - Vector2(SIZE) / 2) / _ratio
	var r := Vector2(c.x * _cos + c.y * _sin, -c.x * _sin + c.y * _cos) + _center
	return Vector2i(int(r.x), int(r.y))  # python int(): towards zero


## get_minimap_color for every pixel of the diamond (iter_points with rotation).
func _recalculate() -> void:
	_update_parameters()
	var c: Array = main.world.player_color
	var own := Color(c[0], c[1], c[2])
	image.fill(Color(0, 0, 0, 0))
	var hidden := PackedByteArray()  # the unexplored map: 0 off the map, 1 not seen, 2 seen
	hidden.resize(SIZE.x * SIZE.y)
	for x in SIZE.x:
		var min_y := int(absf(float(x) / SIZE.x - 0.5) * SIZE.y)
		for y in range(min_y, SIZE.y - min_y):
			var p := minimap_to_world(Vector2(x, y))
			var color := WATER
			var seen: bool = main.fog == null or main.fog.known(p)
			hidden[y * SIZE.x + x] = 2 if seen else 1
			if not seen:
				color = _paper(x, y)
			elif main.ground.has(p):
				if main.sim.area.has(p):
					color = own
				elif main.sim.claimed.has(p):  # another player's land in his colour
					color = main.owner_color(str(main.sim.settlement_at(p).owner))
				else:
					color = ISLAND
			image.set_pixel(x, y, color)
	if main.fog != null:
		_paper_rim(hidden)
	texture.update(image)


## The unexplored map: the paper's colour with irregular stains (no lines), the same on every
## drawing.
func _paper(x: int, y: int) -> Color:
	if _paper_image == null:
		_paper_image = paper_image(SIZE)
	return _paper_image.get_pixel(x, y)


var _paper_image: Image = null
static var _papers := {}  # size -> Image: the stains are made once


## Old paper of the given size: UNKNOWN darkened by smooth noise of three sizes.
static func paper_image(size: Vector2i) -> Image:
	if _papers.has(size):
		return _papers[size]
	var noise := FastNoiseLite.new()
	noise.seed = 7
	noise.noise_type = FastNoiseLite.TYPE_VALUE_CUBIC
	noise.frequency = 0.12
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = 3
	var grey := noise.get_image(size.x, size.y, false, false, true)
	var img := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	for y in size.y:
		for x in size.x:
			img.set_pixel(x, y, UNKNOWN.darkened(0.08 + 0.22 * (grey.get_pixel(x, y).r - 0.5)))
	_papers[size] = img
	return img


## A brown rim on the paper where it meets the seen part (hidden: 1 where not seen yet).
func _paper_rim(hidden: PackedByteArray) -> void:
	for y in SIZE.y:
		for x in SIZE.x:
			var i := y * SIZE.x + x
			if hidden[i] != 1:
				continue
			if (x > 0 and hidden[i - 1] == 2) or (x < SIZE.x - 1 and hidden[i + 1] == 2) \
					or (y > 0 and hidden[i - SIZE.x] == 2) or (y < SIZE.y - 1 and hidden[i + SIZE.x] == 2):
				image.set_pixel(x, y, image.get_pixel(x, y).lerp(UNKNOWN_RIM, 0.75))


var _selected_at = null  # where the selected ship is on the minimap (this drawing)


func _draw() -> void:
	draw_texture(texture, Vector2.ZERO)
	for wh in main.sim.warehouses():
		if not _seen(wh.origin):
			continue
		_draw_icon("minimap_warehouse", world_to_minimap(Vector2(wh.origin) + Vector2(main.sim.size_of(wh)) / 2))
	var c: Array = main.world.player_color
	var own := Color(c[0], c[1], c[2])
	for ship in main.sim.ships:
		if not _seen(ship.cell):
			continue
		var m := world_to_minimap(Vector2(ship.cell))
		_draw_icon("minimap_ship", m)
		# the owner's flag over the ship
		var flag: Color = main.owner_color(str(ship.get("owner", "player")))
		for row in [[-5, -5], [-6, -6], [-4, -4]]:
			draw_line(m + Vector2(row[0], row[1]), m + Vector2(0, row[1]), flag)
		draw_line(m + Vector2(-6, -7), m + Vector2(0, -7), Color.BLACK)
		draw_line(m + Vector2(-4, -3), m + Vector2(0, -4), Color.BLACK)
		draw_line(m + Vector2(-6, -7), m + Vector2(-4, -3), Color.BLACK)
		if main.multi.has(ship):
			draw_rect(Rect2(m, Vector2.ONE), WATER)
			for o in [Vector2(-2, 0), Vector2(2, 0), Vector2(0, -2), Vector2(0, 2)]:
				draw_rect(Rect2(m + o, Vector2.ONE), own)
			_selected_at = m
	for ship in main.sim.trader.ships:  # the free trader: the ship, no flag
		if not _seen(ship.cell):
			continue
		_draw_icon("minimap_ship", world_to_minimap(Vector2(ship.cell)))
	for ship in main.sim.combat.pirates:  # SHIP_PIRATE, no flag (not a regular player)
		if not _seen(ship.cell):
			continue
		_draw_icon("minimap_pirate", world_to_minimap(Vector2(ship.cell)))
	# the selected ship: a pulsing ring over everything (the port's own, user's wish)
	if _selected_at != null:
		var r := 7.0 + 2.0 * sin(Time.get_ticks_msec() / 200.0)
		draw_arc(_selected_at, r + 1.0, 0, TAU, 24, Color.BLACK, 1.0)
		draw_arc(_selected_at, r, 0, TAU, 24, Color.WHITE, 2.0)
		_selected_at = null
	_draw_marks()
	# update_cam: the corners of the screen
	var view := main.get_viewport_rect().size
	var corners := []
	for s in [Vector2.ZERO, Vector2(view.x, 0), view, Vector2(0, view.y)]:
		var screen: Vector2 = main.camera.position + (s - view / 2) / main.camera.zoom
		corners.append(world_to_minimap(main.to_tile(screen)))
	corners.append(corners[0])
	draw_polyline(PackedVector2Array(corners), Color.WHITE, 1.0)


var _marks: Array = []   # highlight: [map point, start ms, colour, factor]
var _paths: Array = []   # show_unit_path: [tiles, until ms, colour]


## Minimap.highlight: a circle grows and shrinks around a place.
func highlight(p: Vector2, color := Color.BLACK, factor := 1.0) -> void:
	_marks.append([p, Time.get_ticks_msec(), color, factor])


## Minimap.show_unit_path: the way a ship sails, for a moment.
func show_path(ship: Dictionary) -> void:
	var path := [main.sim.ship_cell(ship)]
	if ship.get("walk_path") != null:
		path = ship.walk_path.slice(int(ship.get("walk_i", 0)))
	if path.is_empty():
		return
	var color: Color = main.owner_color(str(ship.get("owner", "player")))
	_paths.append([path, Time.get_ticks_msec() + 1500, color])
	highlight(Vector2(path[-1]), color, 0.4)


func _draw_marks() -> void:
	var now := Time.get_ticks_msec()
	_paths = _paths.filter(func(e): return int(e[1]) > now)
	for e in _paths:
		var last := Vector2(-99, -99)
		for c in e[0]:
			var m := world_to_minimap(Vector2(c)).floor()
			if absf(m.x - last.x) + absf(m.y - last.y) >= 2:
				draw_rect(Rect2(m, Vector2.ONE), e[2])
				last = m
	var alive := []
	for e in _marks:
		var length: float = 20 * 1000.0 * PI / 16.0 * float(e[3]) * float(e[3])  # STEPS x INTERVAL
		var t: float = (now - int(e[1])) / length
		if t >= 1.0:
			continue
		alive.append(e)
		var grow := 1.0 - absf(t * 2.0 - 1.0)
		draw_arc(world_to_minimap(e[0]), (3.0 + 9.0 * grow) * float(e[3]), 0, TAU, 24, e[2], 1.0)
	_marks = alive


## Whether this computer's player has seen the cell (always, without the unexplored map).
func _seen(cell: Vector2i) -> bool:
	return main.fog == null or main.fog.known(cell)


## Over a settlement: its name.
func _get_tooltip(at: Vector2) -> String:
	var st = main.sim.settlement_at(minimap_to_world(at)) if _on_map(at) and _seen(minimap_to_world(at)) else null
	return str(st.name) if st != null else tooltip_text


## A converted UH icon; a small square when the converter has not packed it yet.
func _draw_icon(icon: String, at: Vector2) -> void:
	if not main.world.icons.has(icon):
		draw_rect(Rect2(at - Vector2(2, 2), Vector2(5, 5)), Color.WHITE)
		return
	var tex: AtlasTexture = main._tex(main.world.icons[icon])
	draw_texture(tex, (at - tex.get_size() / 2).floor())


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_dragging = event.pressed and _on_map(event.position)
			if event.pressed:
				_look_at(event.position)
		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed and _on_map(event.position):
			if not main.multi.ships().is_empty():
				var cell: Vector2i = minimap_to_world(event.position)
				if not main.multi.sail(cell):
					main.ui.add_message(main.move_failed_message(cell), cell)
		accept_event()
	elif event is InputEventMouseMotion and _dragging:
		_look_at(event.position)
		accept_event()


## The diamond with the map (_recalculate's pixels): in the corners beside it there is none.
func _on_map(at: Vector2) -> bool:
	return absf(at.x / SIZE.x - 0.5) + absf(at.y / SIZE.y - 0.5) <= 0.5


## view.center: the camera moves to the clicked map point.
func _look_at(at: Vector2) -> void:
	if not _on_map(at):
		return
	main.camera.position = main.to_screen(Vector2(minimap_to_world(at)))
	main._update_ghost()
