extends Node2D
## A block of ground tiles drawn in one canvas item; redrawn only when a wave frame changes
## or the view turns.

var main: Node2D
var cells: Array = []      # [Vector2i, tile key without rotation, map rotation, ground id, phase ms]
var tiles: Array = []      # for the current view: [anchor, tile dict, phase ms], back to front
var animated := false
var _last_step := -1


func add_tile(p: Vector2i, key: String, rotation: int, gid: int, frames: int) -> void:
	var offset := 0
	if frames > 1:
		animated = true
		# UH ground.py: a coordinate-stable phase, so neighbours do not move in step
		var phase := ((p.x * 73856093) ^ (p.y * 19349663)) % 4
		offset = phase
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
			var first: int = c[4] * ends.size() / 4
			offset = int(ends[first - 1]) if first > 0 else 0
		tiles.append([main.to_screen(Vector2(c[0])), tile, offset])
	queue_redraw()


func _frame(tile: Dictionary, t: int) -> Array:
	var ends: Array = tile.ends
	if ends.size() <= 1:
		return tile.frames[0]
	var at := t % int(ends[-1])
	for i in ends.size():
		if at < int(ends[i]):
			return tile.frames[i]
	return tile.frames[-1]


func _draw() -> void:
	var t := Time.get_ticks_msec()
	for entry in tiles:
		main.draw_image(self, _frame(entry[1], t + entry[2]), entry[0])


func _process(_delta: float) -> void:
	if not animated:
		set_process(false)
		return
	var step := Time.get_ticks_msec() / 40
	if step != _last_step:
		_last_step = step
		queue_redraw()
