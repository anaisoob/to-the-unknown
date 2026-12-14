extends CanvasLayer
## The game's own tooltips, in place of Godot's. Godot shows a tooltip in a popup window, and the
## exported (release) build prints two "Attempt to disconnect a nonexistent connection" errors
## each time one closes. Godot's are switched off (gui/timers/tooltip_delay_sec in
## project.godot); this draws the same text, in the hovered control's TooltipPanel and
## TooltipLabel theme items, on a layer above everything.

const DELAY := 0.5             # seconds the mouse rests before the tooltip shows (Godot's default)
const OFFSET := Vector2(10, 18)  # from the mouse (below and right of the cursor)

var panel: PanelContainer
var label: Label
var _owner: Control = null     # the control whose text waits or shows
var _text := ""
var _rest := 0.0


func _ready() -> void:
	layer = 128
	process_mode = Node.PROCESS_MODE_ALWAYS
	panel = PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.visible = false
	add_child(panel)
	label = Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED  # (translated from its control)
	panel.add_child(label)


func _process(delta: float) -> void:
	var vp := get_viewport()
	var c := vp.gui_get_hovered_control()
	var text := ""
	var from: Control = null
	while c != null and is_instance_valid(c):  # as Godot: the nearest control up the tree with a text
		text = c.get_tooltip(c.get_local_mouse_position())
		if text != "":
			from = c
			break
		if c.top_level or not c.get_parent() is Control:
			break
		c = c.get_parent()
	if from != _owner or text != _text:
		_owner = from
		_text = text
		_rest = 0.0
		panel.visible = false
	if _owner == null or _text == "":
		return
	if not panel.visible:
		_rest += delta
		if _rest < DELAY:
			return
		_show()
	_place()


## A click closes it until the mouse goes to another control (as Godot's).
func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and panel.visible:
		panel.visible = false
		_rest = -INF


func _show() -> void:
	panel.add_theme_stylebox_override("panel", _owner.get_theme_stylebox("panel", "TooltipPanel"))
	label.add_theme_font_override("font", _owner.get_theme_font("font", "TooltipLabel"))
	label.add_theme_font_size_override("font_size", _owner.get_theme_font_size("font_size", "TooltipLabel"))
	label.add_theme_color_override("font_color", _owner.get_theme_color("font_color", "TooltipLabel"))
	label.text = _owner.atr(_text)
	panel.size = Vector2.ZERO  # shrink to the new text
	panel.visible = true


## Below and right of the mouse, kept inside the window.
func _place() -> void:
	var view := get_viewport().get_visible_rect().size
	var at := get_viewport().get_mouse_position() + OFFSET
	var s := panel.get_combined_minimum_size()
	if at.x + s.x > view.x:
		at.x = maxf(view.x - s.x, 0.0)
	if at.y + s.y > view.y:
		at.y = maxf(get_viewport().get_mouse_position().y - s.y - 4.0, 0.0)
	panel.position = at


## --tooltipcycle (menu) / --hudtips (game): the mouse rests on each control with a tooltip
## (to look for console errors and at the tooltips), then the game quits.
func cycle() -> void:
	await get_tree().create_timer(1.5).timeout
	var with_tip: Array = []
	var stack: Array = [get_tree().root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if n is Control and n.is_visible_in_tree() and n.tooltip_text != "":
			with_tip.append(n)
	print("tooltipcycle: %d controls with a tooltip" % with_tip.size())
	for c in with_tip:
		if not is_instance_valid(c) or not c.is_visible_in_tree():  # (a panel built again meanwhile)
			continue
		get_viewport().warp_mouse(c.get_global_rect().get_center())
		await get_tree().create_timer(1.2).timeout
		if not is_instance_valid(c):
			continue
		var shots := ""
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--tipshots="):  # a picture of each tooltip into that folder
				shots = a.trim_prefix("--tipshots=")
		if shots != "" and panel.visible:
			get_viewport().get_texture().get_image().save_png("%s/tip-%02d.png" % [shots, with_tip.find(c)])
		print("tooltipcycle: %s shows \"%s\"" % [c.name, label.text if panel.visible else "(nothing)"])
		get_viewport().warp_mouse(Vector2(2, 2))
		await get_tree().create_timer(0.4).timeout
	print("tooltipcycle: done")
	get_tree().quit()
