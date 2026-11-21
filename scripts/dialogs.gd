extends RefCounted
## Dialogs of the main menu and the pause menu: load a game (SavegameManager list),
## a yes/no question, a save name, and "save before quitting?" (quitsession.py).
## Each is a modal panel over the window, in the main menu's colours and fonts.

const SaveGame := preload("res://scripts/savegame.gd")
const ENTRY_FONT := "res://gen/menu/LinLibertineC.ttf"
const TEXT_FONT := "res://gen/menu/LinLibertine.ttf"
const TEXT_COLOR := Color8(238, 229, 208)          # mainmenu_entry
const HOVER_COLOR := Color8(198, 160, 92, 90)       # MainMenu.ENTRY_BACKGROUND_COLOR hover
const PANEL_COLOR := Color(0.07, 0.06, 0.05, 0.94)
const DIM_COLOR := Color8(0, 0, 0, 120)              # Background.DIM_COLOR


static func font(path: String) -> Font:
	return load(path)


## A flat entry like the main menu's: text only, a warm bar under the mouse.
static func entry(text: String, size := 22) -> Button:
	var b := Button.new()
	b.text = text
	b.flat = false
	b.focus_mode = Control.FOCUS_NONE
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_override("font", font(ENTRY_FONT))
	b.add_theme_font_size_override("font_size", size)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(state, TEXT_COLOR)
	b.add_theme_color_override("font_disabled_color", Color(TEXT_COLOR, 0.35))
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0, 0, 0, 0)
	normal.content_margin_left = 20
	normal.content_margin_right = 20
	normal.content_margin_top = 6
	normal.content_margin_bottom = 6
	var hover := normal.duplicate()
	hover.bg_color = HOVER_COLOR
	for state in ["normal", "focus", "disabled"]:
		b.add_theme_stylebox_override(state, normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", hover)
	return b


static func label(text: String, size := 18) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font(TEXT_FONT))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", TEXT_COLOR)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	return l


## A dimmed full-window layer with a centred panel; returns [layer, content box].
static func modal(parent: Node, title: String, width := 460) -> Array:
	var layer := CanvasLayer.new()
	layer.layer = 20
	parent.add_child(layer)
	var dim := ColorRect.new()
	dim.color = DIM_COLOR
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(center)
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL_COLOR
	style.set_content_margin_all(24)
	style.set_corner_radius_all(4)
	panel.add_theme_stylebox_override("panel", style)
	panel.custom_minimum_size = Vector2(width, 0)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	box.add_child(label(title, 26))
	return [layer, box]


static func _buttons(box: VBoxContainer) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	box.add_child(row)
	return row


## open_popup with a cancel button: on_yes runs only for "Yes".
static func confirm(parent: Node, title: String, text: String, on_yes: Callable) -> void:
	var m := modal(parent, title)
	var box: VBoxContainer = m[1]
	box.add_child(label(text))
	var row := _buttons(box)
	var no := entry("Cancel", 20)
	no.pressed.connect(func(): m[0].queue_free())
	row.add_child(no)
	var yes := entry("OK", 20)
	yes.pressed.connect(func():
		m[0].queue_free()
		on_yes.call())
	row.add_child(yes)


## The load dialog: the saved games, newest first; on_load gets the chosen path.
static func load_game(parent: Node, on_load: Callable) -> void:
	var m := modal(parent, "Load game", 520)
	var box: VBoxContainer = m[1]
	var saves := SaveGame.list_saves()
	var list := ItemList.new()
	list.custom_minimum_size = Vector2(0, 280)
	list.add_theme_font_override("font", font(TEXT_FONT))
	list.add_theme_font_size_override("font_size", 18)
	for s in saves:
		var when := Time.get_datetime_string_from_unix_time(int(s.time) + _utc_offset(), true)
		list.add_item("%s   %s" % [s.name, when])
	if saves.is_empty():
		box.add_child(label("There are no saved games yet."))
	else:
		list.select(0)
		box.add_child(list)
	var row := _buttons(box)
	var cancel := entry("Cancel", 20)
	cancel.pressed.connect(func(): m[0].queue_free())
	row.add_child(cancel)
	var ok := entry("Load", 20)
	ok.disabled = saves.is_empty()
	var choose := func():
		var picked := list.get_selected_items()
		if picked.is_empty():
			return
		m[0].queue_free()
		on_load.call(saves[picked[0]].path)
	ok.pressed.connect(choose)
	list.item_activated.connect(func(_i): choose.call())
	row.add_child(ok)


static func _utc_offset() -> int:
	return int(Time.get_time_zone_from_system().bias) * 60


## Save under a name (the pause menu's "Save game"); on_save gets the path.
static func save_name(parent: Node, on_save: Callable) -> void:
	var m := modal(parent, "Save game")
	var box: VBoxContainer = m[1]
	box.add_child(label("Name of the saved game:"))
	var edit := LineEdit.new()
	edit.text = Time.get_datetime_string_from_system().replace("T", " ").replace(":", "-")
	edit.add_theme_font_override("font", font(TEXT_FONT))
	edit.add_theme_font_size_override("font_size", 18)
	box.add_child(edit)
	var row := _buttons(box)
	var cancel := entry("Cancel", 20)
	cancel.pressed.connect(func(): m[0].queue_free())
	row.add_child(cancel)
	var ok := entry("Save", 20)
	var save := func():
		var name := edit.text.strip_edges().validate_filename()
		if name == "":
			return
		m[0].queue_free()
		DirAccess.make_dir_recursive_absolute(SaveGame.SAVE_DIR)
		on_save.call(SaveGame.SAVE_DIR.path_join(name + ".json"))
	ok.pressed.connect(save)
	edit.text_submitted.connect(func(_t): save.call())
	row.add_child(ok)
	edit.grab_focus.call_deferred()


## QuitSessionDialog: "save", "discard" or nothing (back to the game).
static func quit_session(parent: Node, title: String, on_choice: Callable) -> void:
	var m := modal(parent, title)
	var box: VBoxContainer = m[1]
	box.add_child(label("Save the game before quitting? You can continue it later from the main menu."))
	var row := _buttons(box)
	for choice in [["Return to game", ""], ["Quit without saving", "discard"], ["Save and quit", "save"]]:
		var b := entry(choice[0], 20)
		b.pressed.connect(func():
			m[0].queue_free()
			if choice[1] != "":
				on_choice.call(choice[1]))
		row.add_child(b)


## A text line with Cancel / OK: on_ok gets the text (Enter is OK).
static func _text_dialog(parent: Node, title: String, lines: Array, prompt: String, on_ok: Callable) -> LineEdit:
	var m := modal(parent, title, 420)
	var box: VBoxContainer = m[1]
	for l in lines:
		box.add_child(label(l))
	box.add_child(label(prompt))
	var field := LineEdit.new()
	field.add_theme_font_override("font", font(TEXT_FONT))
	field.add_theme_font_size_override("font_size", 18)
	box.add_child(field)
	var row := _buttons(box)
	var cancel := entry("Cancel", 20)
	cancel.pressed.connect(func(): m[0].queue_free())
	row.add_child(cancel)
	var ok := entry("OK", 20)
	var done := func(_t = ""):
		m[0].queue_free()
		on_ok.call(field.text)
	ok.pressed.connect(done)
	field.text_submitted.connect(done)
	field.gui_input.connect(func(ev: InputEvent):  # Esc: Cancel (not the game's Esc)
		if ev is InputEventKey and ev.pressed and ev.keycode == KEY_ESCAPE:
			field.accept_event()
			m[0].queue_free())
	row.add_child(ok)
	field.grab_focus.call_deferred()
	return field


## ChangeNameDialog: a name made only of spaces (or none) changes nothing.
static func change_name(parent: Node, old_name: String, on_rename: Callable) -> void:
	var f := _text_dialog(parent, "Change name", ["Old name: %s" % old_name], "Enter new name:",
			func(text: String):
				if text.strip_edges() != "":
					on_rename.call(text.strip_edges()))
	f.tooltip_text = "Apply the new name"


## ChatDialog (C): the message goes to everybody (only the player in single player).
static func chat(parent: Node, on_send: Callable) -> void:
	_text_dialog(parent, "Chat", [], "Enter your message:", func(text: String):
		if text.strip_edges() != "":
			on_send.call(text.strip_edges()))
