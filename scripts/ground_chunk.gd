extends Node2D
## A block of ground tiles drawn in one canvas item; redrawn only when a wave frame changes.

var main: Node2D
var tiles: Array = []      # [anchor, tile dict, phase offset in ms]
var animated := false
var _last_ms := -1


func add_tile(p: Vector2i, tile: Dictionary) -> void:
	var offset := 0
	var ends: Array = tile.ends
	if ends.size() > 1:
		animated = true
		# UH ground.py: a coordinate-stable phase, so neighbours do not move in step
		var phase := ((p.x * 73856093) ^ (p.y * 19349663)) % 4
		var first := phase * ends.size() / 4
		offset = int(ends[first - 1]) if first > 0 else 0
	tiles.append([main.to_screen(Vector2(p)), tile, offset])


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
	if step != _last_ms:
		_last_ms = step
		queue_redraw()
