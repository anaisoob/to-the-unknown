extends Node2D
## The yellow outline of a selected building (SelectableBuildingComponent.set_selection_outline):
## a child of its sprite, drawn behind it, the silhouette of its image moved every way.
const PerfLog := preload("res://scripts/perflog.gd")

const WIDTH := 2.0  # GFX.BUILDING_OUTLINE_WIDTH
const SHADER := preload("res://scripts/outline.gdshader")
const WAYS := [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1),
	Vector2(0.7, 0.7), Vector2(0.7, -0.7), Vector2(-0.7, 0.7), Vector2(-0.7, -0.7)]

var _shown: Texture2D
var _offset := Vector2.ZERO


func _init() -> void:
	show_behind_parent = true
	var m := ShaderMaterial.new()
	m.shader = SHADER
	material = m


func _enter_tree() -> void:
	if get_parent().has_meta(&"bands"):
		z_index = -1  # a main square's parts are sorted one by one: under all objects


func _process(_delta: float) -> void:  # (timed for the slow frame log)
	var t := Time.get_ticks_usec()
	_process_timed(_delta)
	PerfLog.timed("outline", t)


func _process_timed(_delta: float) -> void:
	var sprite: Sprite2D = get_parent()
	if sprite.texture != _shown or sprite.offset != _offset or sprite.has_meta(&"bands"):
		queue_redraw()


func _draw() -> void:  # (timed for the slow frame log)
	var t := Time.get_ticks_usec()
	_draw_timed()
	PerfLog.timed("outline drawn", t)


func _draw_timed() -> void:
	var sprite: Sprite2D = get_parent()
	_shown = sprite.texture
	_offset = sprite.offset
	if _shown == null:
		return
	var at := _offset - _shown.get_size() / 2
	for w in WAYS:
		draw_texture(_shown, at + w * WIDTH / sprite.scale.x)
	for part in sprite.get_meta(&"bands", []):  # a main square's upright parts (main.gd _set_bands)
		if part.visible:
			var p: Sprite2D = part
			for w in WAYS:
				draw_texture(p.texture, p.position + p.offset - p.texture.get_size() / 2 + w * WIDTH / sprite.scale.x)
