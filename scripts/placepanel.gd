extends RefCounted
## What is being built (BuildingTool.draw_gui, place_building.xml): its name, its running
## costs, its picture and the buttons that turn it, in the parchment panel.

const Main := preload("res://scripts/main.gd")
const MAX_WIDTH := 211.0

var main: Main
var content: VBoxContainer
var _head: Label
var _costs: Label
var _picture: TextureRect


func _init(view: Main) -> void:
	main = view


func _build() -> void:
	content = VBoxContainer.new()
	content.custom_minimum_size = Vector2(MAX_WIDTH, 0)
	content.add_theme_constant_override("separation", 6)
	_head = main.ui.hud.label("", "LinLibertineC", 18)
	_head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(_head)
	content.add_child(main.ui.tabs._hr())
	var row := HBoxContainer.new()
	content.add_child(row)
	for left in [true, false]:
		var b := TextureButton.new()
		var name := "rotate_left" if left else "rotate_right"
		b.texture_normal = main.ui.hud.tex(name + ".png")
		b.texture_hover = main.ui.hud.tex(name + "_h.png")
		b.focus_mode = Control.FOCUS_NONE
		b.tooltip_text = "Rotate counterclockwise (,)" if left else "Rotate clockwise (.)"
		b.pressed.connect(func(): main._rotate(not left))
		if left:
			row.add_child(b)
			_costs = Label.new()
			_costs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_costs.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			row.add_child(_costs)
		else:
			row.add_child(b)
	_picture = TextureRect.new()
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_picture.custom_minimum_size = Vector2(MAX_WIDTH, 200)
	content.add_child(_picture)


func open(kind: String) -> void:
	if content == null:
		_build()
	var w: Dictionary = main.world
	var name: String
	var costs := 0
	if kind == "trail":
		name = str(w.trail_names[mini(main.sim.settler_level, w.trail_names.size() - 1)])
	else:
		var d: Dictionary = w.buildings[kind]
		var level := 0 if d.settler else mini(main.sim.settler_level, d.names.size() - 1)
		name = str(d.names[level])
		costs = int(d.get("running_cost", 0))
	_head.text = Lang.t("Build {building}", {"building": name})
	_costs.text = Lang.t("Running costs:") + " %d" % costs
	main.ui.hud.show_panel(content, [], func(_i): pass)
	update(kind)


func update(kind: String) -> void:
	if content == null or content.get_parent() == null:
		return
	var e: Array
	if kind == "trail":
		e = main._road_image("bd")
	elif kind == "tree":
		e = main.world.nature.tree.sets[main.world.nature.tree.weights.keys()[0]].idle_full["45"].frames[0]
	else:
		e = main._ghost_image(kind, main.build_rot)
	_picture.texture = main._tex(e)
	var height := float(e[4]) * float(e[5])  # no larger than it is on the map
	_picture.custom_minimum_size.y = clampf(height, 60.0, 200.0)


func close() -> void:
	if content == null or content.get_parent() == null:
		return
	main.ui.hud.hide_panel(content)
	if main.selected != null:  # a ship stays selected while its warehouse is placed
		main.ui.reshow_tab()


func free_content() -> void:
	if content != null and is_instance_valid(content) and content.get_parent() == null:
		content.free()
