extends Node2D
## A block of ground tiles drawn in one canvas item; redrawn only when a wave frame changes
## or the view turns.

var main: Node2D
var cells: Array = []      # [Vector2i, tile key without rotation, map rotation, ground id, phase ms]
var tiles: Array = []      # for the current view: [anchor, tile dict, phase ms, corners, translucent]
var opaque: Node2D         # the opaque parts (dry sand) of translucent water tiles, see _draw
var animated := false
var _frame_ms := 0         # the shortest frame of its animated tiles: they change only then
var _bounds := Rect2()     # where its images are (view rotation), to skip it off screen
var _drawn_step := -1      # the animation step its images show


func add_tile(p: Vector2i, key: String, rotation: int, gid: int, frames: int) -> void:
	var offset := 0
	if frames > 1:
		animated = true
		# UH ground.py: a coordinate-stable phase, so neighbours do not move in step; the
		# surf follows the sea's clock (water.py)
		if not main.is_water_synced(key):
			offset = ((p.x * 73856093) ^ (p.y * 19349663)) % 4
	cells.append([p, key, rotation, gid, offset])


## Resolve images and draw order for the current view rotation.
func rebuild() -> void:
	tiles.clear()
	var order := cells.duplicate()
	order.sort_custom(func(a, b): return main.depth(a[0]) < main.depth(b[0]))
	for c in order:
		# the HD habitat tiles (3, 4) have instance rotation 0 in UH; the rest use the map's
		var rot: int = 0 if c[3] in [3, 4] else c[2]
		var tile: Dictionary = main.world.tiles["%s+%d" % [c[1], main.image_rotation(rot)]]
		var offset := 0
		var ends: Array = tile.ends
		if ends.size() > 1:
			for i in ends.size():
				var ms: int = int(ends[i]) - (int(ends[i - 1]) if i > 0 else 0)
				if ms > 0 and (_frame_ms == 0 or ms < _frame_ms):
					_frame_ms = ms
			var first: int = c[4] * ends.size() / 4
			offset = int(ends[first - 1]) if first > 0 else 0
		var p := Vector2(c[0])
		var anchor: Vector2 = main.to_screen(p)
		var r := Rect2(anchor - Vector2(80, 112), Vector2(160, 160))  # a tile's image and its overhangs
		_bounds = r if tiles.is_empty() else _bounds.merge(r)
		tiles.append([anchor, tile, offset,
			main.ground_diamond(p - Vector2(0.5, 0.5), p + Vector2(0.5, 0.5)), main.is_translucent_ground(c[1])])
	_drawn_step = -1
	queue_redraw()
	if opaque != null:
		opaque.queue_redraw()


func _ready() -> void:
	# fork FIFE patch 0016: translucent tiles are only their diamond, then their opaque
	# pixels (dry sand reaching over the edge) in the whole image
	opaque = Node2D.new()
	var m := ShaderMaterial.new()
	m.shader = OPAQUE_ONLY
	opaque.material = m
	opaque.draw.connect(_draw_opaque)
	add_child(opaque)


const OPAQUE_ONLY := preload("res://scripts/opaque_only.gdshader")


## Every tile as its cell's diamond (no seams), the opaque ones also as the whole image
## (what reaches over the cell's edge, e.g. the coast's sand).
func _draw() -> void:
	var t := Time.get_ticks_msec()
	for entry in tiles:
		var e: Array = main.ground_frame(entry[1], t + entry[2])
		main.draw_diamond(self, e, entry[3])
		if not entry[4]:
			main.draw_image(self, e, entry[0])


func _draw_opaque() -> void:
	var t := Time.get_ticks_msec()
	for entry in tiles:
		if entry[4]:
			main.draw_image(opaque, main.ground_frame(entry[1], t + entry[2]), entry[0])


func _process(_delta: float) -> void:
	if not animated:
		set_process(false)
		return
	# a frame boundary: the phases start at frame ends, so they share the frames' steps
	var step := Time.get_ticks_msec() / maxi(1, _frame_ms if _frame_ms > 0 else 40)
	if step == _drawn_step:
		return
	# only on screen: off screen it is redrawn when it comes into view
	var view := get_viewport().get_canvas_transform().affine_inverse() * get_viewport_rect()
	if not view.intersects(_bounds):
		return
	_drawn_step = step
	queue_redraw()
	opaque.queue_redraw()
