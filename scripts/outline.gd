extends Node2D
## The yellow outline of a selected building (SelectableBuildingComponent.set_selection_outline):
## a child of its sprite, drawn behind it, the silhouette of its image moved every way.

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


func _process(_delta: float) -> void:
	var sprite: Sprite2D = get_parent()
	if sprite.texture != _shown or sprite.offset != _offset:
		queue_redraw()


func _draw() -> void:
	var sprite: Sprite2D = get_parent()
	_shown = sprite.texture
	_offset = sprite.offset
	if _shown == null:
		return
	var at := _offset - _shown.get_size() / 2
	for w in WAYS:
		draw_texture(_shown, at + w * WIDTH / sprite.scale.x)
