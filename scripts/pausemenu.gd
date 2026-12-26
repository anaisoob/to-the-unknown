extends RefCounted
## The pause menu on Esc (ingamemenu.xml): the game pauses; return to it, save it under a
## name, load a game, or cancel it ("save before quitting?") and go back to the main menu.
## Settings and Help as there.

const Main := preload("res://scripts/main.gd")
const Dialogs := preload("res://scripts/dialogs.gd")
const MenuTheme := preload("res://scripts/menutheme.gd")
const Menu := preload("res://scripts/menu.gd")
const MENU_SCENE := "res://scenes/menu.tscn"

var main: Main
var layer: CanvasLayer = null
var _speed := 16


func _init(view: Main) -> void:
	main = view


func is_open() -> bool:
	return layer != null and is_instance_valid(layer)


func open() -> void:
	if is_open():
		return
	if main.build_type != "" or main.pipette:
		main._cancel_tool()  # IngameGui.toggle_pause: the default cursor
	main.saves.take_screen()
	_speed = main.tick_rate  # 0: paused before (Session._pause_stack), and afterwards too
	main.suggest_speed(0)  # PauseCommand(suggestion=True)
	layer = CanvasLayer.new()
	layer.layer = 20
	main.add_child(layer)
	var block := ColorRect.new()
	block.color = Color8(5, 10, 15, 125)  # _shade
	block.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(block)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(center)
	# ingamemenu.xml: a 380 x 558 card, pause_frame (123, 104, 70) around pause_surface
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(380, 0)
	MenuTheme.apply(panel)
	center.add_child(panel)
	var style := func():
		var st := StyleBoxFlat.new()
		st.bg_color = (Color8(17, 24, 29) if MenuTheme.dark() else Color8(238, 233, 221))
		st.border_color = Color8(123, 104, 70)
		st.set_border_width_all(1)
		st.shadow_color = Color(0, 0, 0, 0.31)
		st.shadow_size = 6
		st.shadow_offset = Vector2(6, 8)
		st.content_margin_left = 32
		st.content_margin_right = 32
		st.content_margin_top = 22
		st.content_margin_bottom = 20
		panel.add_theme_stylebox_override("panel", st)
	style.call()
	MenuTheme.on_change(panel, style)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	panel.add_child(box)
	var brand := Label.new()
	brand.text = "TO THE UNKNOWN"
	brand.theme_type_variation = "Small"
	box.add_child(brand)
	var title := Label.new()
	title.text = "Editor paused" if main.editor != null else "Game paused"
	title.theme_type_variation = "Headline"
	title.add_theme_font_size_override("font_size", 34)  # pause_title
	box.add_child(title)
	var accent := ColorRect.new()  # the short gold line under the title
	accent.color = MenuTheme.MENU_GOLD
	accent.custom_minimum_size = Vector2(40, 2)
	accent.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	box.add_child(accent)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 14)
	box.add_child(gap)
	# the rows (icon + text; under the mouse: a warm bar with a gold accent at the left)
	var rows := [["compass", "Return to game", close], ["save", "Save game", _save], ["load", "Load game", _load],
			["-", "", null], ["gears", "Settings", func(): preload("res://scripts/settings.gd").open(main)],
			["help", "Help", func(): main.toggle_help()],
			["-", "", null], ["door", "Cancel game", _cancel]]
	if main.editor != null:  # editor_pause_menu.xml
		rows = [["compass", "Return to editor", close], ["save", "Save map", func(): main.editor.save_dialog(close)],
			["load", "Load map", _load_map],
			["-", "", null], ["gears", "Settings", func(): preload("res://scripts/settings.gd").open(main)],
			["help", "Help", func(): main.toggle_help()],
			["-", "", null], ["door", "Exit editor", _exit_editor]]
	for e in rows:
		if e[0] == "-":
			var sep := ColorRect.new()
			sep.color = Color(MenuTheme.MENU_GOLD, 44.0 / 255.0)
			sep.custom_minimum_size = Vector2(316, 1)
			box.add_child(sep)
			continue
		box.add_child(_row(e[0], e[1], e[2]))
	var hint := Label.new()
	hint.text = "Esc  /  " + Lang.t("Return to editor" if main.editor != null else "Return to game")
	hint.theme_type_variation = "Small"
	box.add_child(hint)


## One pause entry: the icon (MainmenuButton: greyscale, coloured under the mouse) and the
## text in pause_entry (LinLibertineC 22).
func _row(icon: String, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = "  " + Lang.t(text)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(316, 50)
	b.add_theme_font_size_override("font_size", 22)
	b.add_theme_constant_override("icon_max_width", 32)
	var bw: Texture2D = preload("res://scripts/guitex.gd").load_gui("icons/mainmenu/%s_bw.png" % icon)
	var colour: Texture2D = preload("res://scripts/guitex.gd").load_gui("icons/mainmenu/%s.png" % icon)
	b.icon = bw
	var hover := func():
		var st := StyleBoxFlat.new()
		st.bg_color = Color8(45, 42, 34) if MenuTheme.dark() else Color8(226, 208, 170)
		st.border_color = MenuTheme.MENU_GOLD
		st.border_width_left = 2
		st.set_content_margin_all(8)
		b.add_theme_stylebox_override("hover", st)
		b.add_theme_stylebox_override("pressed", st)
		var normal := StyleBoxEmpty.new()
		normal.set_content_margin_all(8)
		b.add_theme_stylebox_override("normal", normal)
	hover.call()
	MenuTheme.on_change(b, hover)
	b.mouse_entered.connect(func(): b.icon = colour)
	b.mouse_exited.connect(func(): b.icon = bw)
	b.pressed.connect(action)
	return b


## The speed the game had before the menu paused it (saved games keep running).
func speed_before() -> int:
	return _speed


func close() -> void:
	if is_open():
		layer.queue_free()
	layer = null
	main.suggest_speed(_speed)


func _save() -> void:
	Dialogs.save_name(main, func(path):
		if main.saves.save_game(path, "SAVED_GAME"):
			close()
		else:
			Dialogs.popup(main, "Error", "Failed to save."), main.saves.named_path)


## The port's: "save" in the question before leaving the game is the save dialog, the
## game's own save chosen (the fork wrote a quicksave, newer than the player's own save);
## then() runs once it is saved.
## `loading`: the game about to be loaded, which this save must not overwrite.
func save_then(then: Callable, on_cancel := Callable(), loading := "") -> void:
	Dialogs.save_name(main, func(path):
		if loading != "" and path.simplify_path() == loading.simplify_path():
			Dialogs.popup(main, "Save game", "This is the game you are loading. Save under another name.")
			if on_cancel.is_valid():
				on_cancel.call()
			return
		if main.saves.save_game(path, "SAVED_GAME"):
			then.call()
		else:
			Dialogs.popup(main, "Error", "Failed to save.")
			if on_cancel.is_valid():
				on_cancel.call(), main.saves.named_path, on_cancel)


func _load() -> void:
	if main.mp_load_refused():
		return
	Dialogs.load_game(main, func(path):
		if not main.saves.can_load(main, path):
			return
		# the port's: the fork loads at once, the game played since its last save is lost
		load_asking(path))


## F9 too: the question about the game played since its last save first.
func load_asking(path: String) -> void:
	if not main.saves.unsaved():
		_load_now(path)
		return
	Dialogs.quit_session(main, "Load game", func(choice):
		if choice == "save":
			save_then(_load_now.bind(path), Callable(), path)
		elif choice == "discard":
			_load_now(path), true)


func _load_now(path: String) -> void:
	Main.pending_load = path
	main.get_tree().reload_current_scene()


## The editor's "Load map": its start menu again (a new map, a map, a saved game's map).
func _load_map() -> void:
	main.editor.ask_leave(func():
		preload("res://scripts/editorstart.gd").open(main, func(id: String):
			Main.next_game = {"editor": id}
			main.get_tree().reload_current_scene(), true))


## PauseMenu._do_quit in the editor: asked, then the main menu.
func _exit_editor() -> void:
	main.editor.ask_leave(func(): main.get_tree().change_scene_to_file(MENU_SCENE), true)


## confirm_quit_session: asked only when the game went on since it was saved or loaded;
## saved with the save dialog (save_then), the newest save, so "Continue" picks it up.
func _cancel() -> void:
	var leave := func(): main.get_tree().change_scene_to_file(MENU_SCENE)
	if not main.saves.unsaved():
		leave.call()
		return
	Dialogs.quit_session(main, "Cancel game", func(choice):
		if choice == "save":
			save_then(func():
				Menu.notice = "Your game has been saved."  # SAVED_GAME, shown in the main menu
				leave.call())
		elif choice == "discard":
			leave.call())
