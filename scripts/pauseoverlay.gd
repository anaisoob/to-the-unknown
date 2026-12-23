extends Control
## While the player paused the game (P or the pause button; on every computer of a game of
## several players): the map dims and "Paused" stands in the middle. Under the panels, which
## stay usable; not for the pauses of the pause menu or the logbook, which show themselves.

var main
var by_player := false  # main.toggle_pause paused it


func _init(main_node) -> void:
	main = main_node
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.25)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)


func _build_text() -> void:
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	for t in [[Lang.t("Paused"), 56], [Lang.t("P: continue"), 20]]:
		var l: Label = main.ui.hud.label(t[0], "LinLibertineC", t[1], Color(0.98, 0.94, 0.84))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_color_override("font_outline_color", Color(0.12, 0.08, 0.04, 0.9))
		l.add_theme_constant_override("outline_size", 8 if t[1] > 30 else 5)
		box.add_child(l)


func update() -> void:
	if main.tick_rate > 0:
		by_player = false
	var show: bool = by_player and main.tick_rate == 0
	if show and get_child_count() == 1:
		_build_text()
	visible = show
