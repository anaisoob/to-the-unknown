extends Node2D
## A block of ground tiles drawn in one canvas item; redrawn when the view turns. The surf
## moves by itself (waves.gdshader); other animated tiles, if a map has any, are redrawn
## when their frame changes.
const PerfLog := preload("res://scripts/perflog.gd")

var main: Node2D
var cells: Array = []      # [Vector2i, tile key without rotation, map rotation, ground id, phase ms]
var tiles: Array = []      # for the current view: [anchor, tile dict, phase ms, corners, translucent]
var opaque: Node2D         # the opaque parts (dry sand) of translucent water tiles, see _draw
var waves: Node2D          # the surf, animated by the graphics card
var animated := false
var _frame_ms := 0         # the shortest frame of its animated tiles: they change only then
var _bounds := Rect2()     # where its images are (view rotation), to skip it off screen
var _drawn_step := -1      # the animation step its images show
var _views := {}           # view rotation -> [tiles, bounds, frame ms]: worked out once
var _dirty := false        # turned while off screen: drawn when it comes into view


func add_tile(p: Vector2i, key: String, rotation: int, gid: int, frames: int) -> void:
	var offset := 0
	if frames > 1:
		animated = animated or not main.is_water_synced(key)
		# UH ground.py: a coordinate-stable phase, so neighbours do not move in step; the
		# surf follows the sea's clock (water.py)
		if not main.is_water_synced(key):
			offset = ((p.x * 73856093) ^ (p.y * 19349663)) % 4
	cells.append([p, key, rotation, gid, offset])
	_views.clear()


## The map editor: the tile of a place changes (key "": none, the open sea shows); rebuild()
## after the changes.
func set_cell(p: Vector2i, key: String, rotation: int, gid: int, frames: int) -> void:
	for i in cells.size():
		if cells[i][0] == p:
			cells.remove_at(i)
			break
	if key != "":
		add_tile(p, key, rotation, gid, frames)
	_views.clear()
	set_process(animated)


## Images and draw order for the current view rotation; drawn at once when on screen,
## else when it comes into view (turning a big map redraws only what is seen).
func rebuild() -> void:
	if _views.has(main.view_rot):
		_use_view()
	else:  # worked out only once it comes into view (a turn before prepare() got to it)
		_bounds = _bounds_of(_cells_at())
	_drawn_step = -1
	_dirty = true
	visible = false  # its old images must not show where the other view had them
	set_process(true)
	_draw_if_seen()


func _use_view() -> void:
	var view: Array = _views[main.view_rot]
	tiles = view[0]
	_bounds = view[1]
	if view[2] > 0 and (_frame_ms == 0 or view[2] < _frame_ms):
		_frame_ms = view[2]


func _cells_at() -> Array:
	return cells.map(func(c): return main.to_screen(Vector2(c[0])))


## Where a tile's image and its overhangs can be, around its anchors.
static func _bounds_of(anchors: Array) -> Rect2:
	var bounds := Rect2()
	for i in anchors.size():
		var r := Rect2(anchors[i] - Vector2(80, 112), Vector2(160, 160))
		bounds = r if i == 0 else bounds.merge(r)
	return bounds


## Works out another view rotation ahead of time (main.prepare_turns), so that turning
## the view finds it ready.
func prepare(rot: int) -> void:
	if _views.has(rot):
		return
	var keep: int = main.view_rot
	main.view_rot = rot
	_views[rot] = _work_out()
	main.view_rot = keep


func _work_out() -> Array:
	var out: Array = []
	var frame_ms := 0
	var order := cells.duplicate()
	var depth := {}
	for c in order:
		depth[c[0]] = main.depth(c[0])
	order.sort_custom(func(a, b): return depth[a[0]] < depth[b[0]])
	for c in order:
		# the HD habitat tiles (3, 4) have instance rotation 0 in UH; the rest use the map's
		var rot: int = 0 if c[3] in [3, 4] else c[2]
		var tile: Dictionary = main.world.tiles["%s+%d" % [c[1], main.image_rotation(rot)]]
		var offset := 0
		var ends: Array = tile.ends
		if ends.size() > 1:
			for i in ends.size():
				var ms: int = int(ends[i]) - (int(ends[i - 1]) if i > 0 else 0)
				if ms > 0 and (frame_ms == 0 or ms < frame_ms):
					frame_ms = ms
			var first: int = c[4] * ends.size() / 4
			offset = int(ends[first - 1]) if first > 0 else 0
		var p := Vector2(c[0])
		var anchor: Vector2 = main.to_screen(p)
		out.append([anchor, tile, offset,
			main.ground_diamond(p - Vector2(0.5, 0.5), p + Vector2(0.5, 0.5)), main.is_translucent_ground(c[1]),
			main.wave_kind(tile)])
	return [out, _bounds_of(out.map(func(e): return e[0])), frame_ms]


func _seen(margin := 0.0) -> bool:
	if not is_inside_tree():
		return false
	# from the camera itself: right after a turn the viewport has not followed it yet
	var size: Vector2 = get_viewport_rect().size / main.camera.zoom
	var view := Rect2(main.camera.position - size / 2, size)
	return view.grow(margin).intersects(_bounds)


func _draw_if_seen() -> void:
	if not _dirty or not _seen(256):
		return
	if not _views.has(main.view_rot):
		_views[main.view_rot] = _work_out()
		_use_view()
	_dirty = false
	visible = true
	queue_redraw()
	if opaque != null:
		opaque.queue_redraw()
		waves.queue_redraw()


func _ready() -> void:
	# the surf's diamonds (they do not overlap other tiles, so their own canvas item)
	waves = Node2D.new()
	waves.material = main.waves_material()
	waves.draw.connect(_draw_waves)
	add_child(waves)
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
func _draw() -> void:  # (timed for the slow frame log)
	var t := Time.get_ticks_usec()
	_draw_timed()
	PerfLog.timed("ground drawn", t)


func _draw_timed() -> void:
	var t := Time.get_ticks_msec()
	for entry in tiles:
		if entry[5] >= 0:
			continue  # the surf: _draw_waves
		var e: Array = main.ground_frame(entry[1], t + entry[2])
		main.draw_diamond(self, e, entry[3])
		if not entry[4]:
			main.draw_image(self, e, entry[0])


## The surf with its first frame; the shader shows the frame of the moment.
func _draw_waves() -> void:  # (timed for the slow frame log)
	var t := Time.get_ticks_usec()
	_draw_waves_timed()
	PerfLog.timed("ground waves drawn", t)


func _draw_waves_timed() -> void:
	for entry in tiles:
		if entry[5] >= 0:
			main.draw_diamond(waves, entry[1].frames[0], entry[3], Color(entry[5] / 255.0, 1, 1, 1))


## Their dry sand does not move: the first frame's.
func _draw_opaque() -> void:  # (timed for the slow frame log)
	var t := Time.get_ticks_usec()
	_draw_opaque_timed()
	PerfLog.timed("ground drawn", t)


func _draw_opaque_timed() -> void:
	var t := Time.get_ticks_msec()
	for entry in tiles:
		if entry[4]:
			var e: Array = entry[1].frames[0] if entry[5] >= 0 else main.ground_frame(entry[1], t + entry[2])
			main.draw_image(opaque, e, entry[0])


func _process(_delta: float) -> void:  # (timed for the slow frame log)
	var t := Time.get_ticks_usec()
	_process_timed(_delta)
	PerfLog.timed("ground chunks", t)


func _process_timed(_delta: float) -> void:
	if _dirty:
		_draw_if_seen()
		return
	if not animated:  # only the surf: the graphics card moves it
		set_process(false)
		return
	# a frame boundary: the phases start at frame ends, so they share the frames' steps
	var step := Time.get_ticks_msec() / maxi(1, _frame_ms if _frame_ms > 0 else 40)
	if step == _drawn_step:
		return
	# only on screen: off screen it is redrawn when it comes into view
	if not _seen():
		return
	_drawn_step = step
	queue_redraw()
	opaque.queue_redraw()
