extends RefCounted
## Dialogs of the main menu and the game, on the fork's cards in its menu theme
## (menutheme.gd): a question (popup), load and save (select_savegame.xml), "save before
## quitting?" (quit_session.xml), change name (change_name.xml) and chat (chat.xml).
## Headline with a line under it, the action buttons ✕ / ✓ (and the bin) at the bottom.

const SaveGame := preload("res://scripts/savegame.gd")
const MenuTheme := preload("res://scripts/menutheme.gd")
const ENTRY_FONT := "res://gen/menu/LinLibertineC.ttf"
const TEXT_FONT := "res://gen/gui/LinLibertineI.ttf"
const TEXT_COLOR := Color8(238, 229, 208)          # mainmenu_entry (the main menu's own look)
const HOVER_COLOR := Color8(198, 160, 92, 90)       # MainMenu.ENTRY_BACKGROUND_COLOR hover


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


## A text in a themed dialog: from size 20 on a headline (small caps), else the body text.
static func label(text: String, size := 16) -> Label:
	var l := Label.new()
	l.text = text
	if size >= 20:
		l.theme_type_variation = "Headline"
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	return l


## A section headline with the line under it (Label font headline + <hr />).
static func headline(text: String, parent: Control) -> Label:
	var h := label(text, 22)
	h.autowrap_mode = TextServer.AUTOWRAP_OFF
	parent.add_child(h)
	hr(parent)
	return h


static func hr(parent: Control) -> void:
	var t := TextureRect.new()
	t.texture = preload("res://scripts/guitex.gd").load_gui("hr.png")
	t.stretch_mode = TextureRect.STRETCH_KEEP
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(t)


## A centred card over everything (it blocks the mouse); returns [layer, content box].
## card: the fork's card size ("230", "290", "350", "book").
static func modal(parent: Node, title: String, width := 460, card := "") -> Array:
	if card == "":
		card = "230" if width <= 380 else ("290" if width <= 480 else ("350" if width <= 580 else "book"))
	var layer := CanvasLayer.new()
	layer.layer = 20
	parent.add_child(layer)
	var block := ColorRect.new()
	# in the main menu the picture behind is dimmed (Background.DIM_COLOR)
	block.color = Color8(0, 0, 0, 120) if parent is Control else Color(0, 0, 0, 0)
	block.set_anchors_preset(Control.PRESET_FULL_RECT)
	block.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(block)
	var center := CenterContainer.new()
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(width, 0)
	MenuTheme.apply(panel, card)
	center.add_child(panel)
	# a window too small for the card (1024x768, or a large interface size): it shrinks to fit
	var fit := func(): _fit(center, panel)
	center.ready.connect(func():
		center.get_viewport().size_changed.connect(fit)
		center.tree_exiting.connect(func(): center.get_viewport().size_changed.disconnect(fit))
		panel.minimum_size_changed.connect(fit)
		fit.call())
	layer.add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	if title != "":
		headline(title, box)
	return [layer, box]


## An item list as high as a whole number of its rows, at most height (no row cut in half
## at the bottom); the rows are measured once the list has drawn them.
static func whole_rows(list: ItemList, height: float) -> void:
	list.draw.connect(func():
		if list.item_count < 2:
			return
		var first := list.get_item_rect(0)
		var pitch := list.get_item_rect(1).position.y - first.position.y
		if pitch <= 0.0:
			return
		var panel := list.get_theme_stylebox("panel")
		var pad := panel.get_margin(SIDE_TOP) + panel.get_margin(SIDE_BOTTOM) if panel != null else 0.0
		var gap := pitch - first.size.y
		var n := maxi(1, floori((height - pad + gap) / pitch))
		var h := n * pitch - gap + pad
		if absf(list.custom_minimum_size.y - h) > 0.5:
			list.custom_minimum_size.y = h)


## The card in the middle of the window, made smaller if the window has no room for it.
static func _fit(center: CenterContainer, panel: Control) -> void:
	var view := center.get_viewport_rect().size
	var need := panel.get_combined_minimum_size() + Vector2(16, 16)
	var s := minf(1.0, minf(view.x / need.x, view.y / need.y))
	center.position = Vector2.ZERO
	center.scale = Vector2.ONE * s
	center.size = view / s


## The row of action buttons at the bottom; the first child (a spacer) pushes the
## following buttons to the right, add_left() puts one at the left edge.
static func _buttons(box: VBoxContainer) -> HBoxContainer:
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 6)
	box.add_child(gap)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	return row


static func add_left(row: HBoxContainer, b: Control) -> void:
	row.add_child(b)
	row.move_child(b, 0)


## OkButton / CancelButton / DeleteButton of the theme.
static func ok_button(row: HBoxContainer, tip: String, action: Callable) -> TextureButton:
	var b := MenuTheme.action_button("ok", tip)
	b.pressed.connect(action)
	_keys(b, [KEY_ENTER, KEY_KP_ENTER])  # WindowManager.on_return
	row.add_child(b)
	return b


static func _keys(b: BaseButton, codes: Array) -> void:
	var s := Shortcut.new()
	s.events = codes.map(func(code):
		var e := InputEventKey.new()
		e.keycode = code
		return e)
	b.shortcut = s
	b.shortcut_in_tooltip = false


static func cancel_button(row: HBoxContainer, tip: String, action: Callable) -> TextureButton:
	var b := MenuTheme.action_button("close", tip)
	b.set_meta("cancel", true)  # GuiCancelAction: another sound
	b.pressed.connect(action)
	_keys(b, [KEY_ESCAPE])  # WindowManager.on_escape
	row.add_child(b)
	return b


static func delete_button(row: HBoxContainer, tip: String, action: Callable) -> TextureButton:
	var b := MenuTheme.action_button("delete", tip)
	b.pressed.connect(action)
	add_left(row, b)
	return b


## open_popup with a cancel button: on_yes runs only for ✓.
static func confirm(parent: Node, title: String, text: String, on_yes: Callable, show_cancel := true,
		on_no := Callable()) -> void:
	var m := modal(parent, title, 472, "290")
	var box: VBoxContainer = m[1]
	var t := label(text)
	t.custom_minimum_size = Vector2(400, 90)
	box.add_child(t)
	var row := _buttons(box)
	if show_cancel:
		cancel_button(row, "Cancel", func():
			m[0].queue_free()
			if on_no.is_valid():
				on_no.call())
	var ok := ok_button(row, "OK", func():
		m[0].queue_free()
		on_yes.call())
	if not show_cancel:
		_keys(ok, [KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE])


## open_popup: a message with ✓ only.
static func popup(parent: Node, title: String, text: String) -> void:
	confirm(parent, title, text, func(): pass, false)


## The saved games on the left (select_savegame.xml "Your saved games:").
static func _save_list(box: Control, saves: Array) -> ItemList:
	box.add_child(label("Your saved games:", 20))
	var list := ItemList.new()
	list.custom_minimum_size = Vector2(320, 300)
	whole_rows(list, 300.0)
	list.focus_mode = Control.FOCUS_NONE
	for s in saves:
		list.add_item(str(s.name))
	box.add_child(list)
	return list


static func _when(s: Dictionary) -> String:
	return SaveGame.time_text(int(s.time))


## _create_show_savegame_details: the picture, when and how often saved, the version.
## Returns what shows a save (null: none).
static func _details(box: Control) -> Callable:
	var picture := TextureRect.new()
	picture.stretch_mode = TextureRect.STRETCH_KEEP
	box.add_child(picture)
	var head := label("Details:", 20)
	box.add_child(head)
	var text := label("")
	box.add_child(text)
	return func(s) -> void:
		head.visible = s != null
		text.visible = s != null
		picture.texture = null
		picture.visible = false
		if s == null:
			return
		var d: Dictionary = SaveGame.details(str(s.path))
		if d.screen != null:
			picture.texture = ImageTexture.create_from_image(d.screen)
			picture.visible = true
		var lines := [Lang.t("Saved at {time}", {"time": _when(s)})]
		if int(d.counter) >= 0:
			lines.append(Lang.tn("Saved {amount} time", "Saved {amount} times", int(d.counter), {"amount": int(d.counter)}))
		lines.append(Lang.t("Savegame version {version}", {"version": int(d.version)})
				+ ("" if int(d.version) > 0 and int(d.version) <= SaveGame.SAVE_VERSION else " " + Lang.t("(probably incompatible)")))
		text.text = "\n".join(lines)


## The load dialog: the saved games (newest first), their details; the bin deletes one.
static func load_game(parent: Node, on_load: Callable) -> void:
	var m := modal(parent, "Load game", 760, "book")
	var box: VBoxContainer = m[1]
	var saves := SaveGame.list_saves()
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 30)
	box.add_child(cols)
	var left := VBoxContainer.new()
	cols.add_child(left)
	var list := _save_list(left, saves)
	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(300, 0)
	cols.add_child(right)
	var details := _details(right)
	var none := label("There are no saved games yet.")
	right.add_child(none)
	var show := func(i: int):
		none.visible = saves.is_empty()
		details.call(saves[i] if i >= 0 and i < saves.size() else null)
	list.item_selected.connect(show)
	if not saves.is_empty():
		list.select(0)
	show.call(0 if not saves.is_empty() else -1)
	var row := _buttons(box)
	var choose := func():
		var picked := list.get_selected_items()
		if picked.is_empty():
			return
		m[0].queue_free()
		on_load.call(saves[picked[0]].path)
	delete_button(row, "Delete selected savegame", func():
		var picked := list.get_selected_items()
		if picked.is_empty():
			return
		var s: Dictionary = saves[picked[0]]
		confirm(parent, "Confirm deletion", Lang.t("Do you really want to delete the savegame '{name}'?", {"name": s.name}), func():
			DirAccess.remove_absolute(s.path)
			saves.remove_at(picked[0])
			list.remove_item(picked[0])
			if not saves.is_empty():
				list.select(0)
			show.call(0 if not saves.is_empty() else -1)))
	cancel_button(row, "Cancel", func(): m[0].queue_free())
	ok_button(row, "Load", choose)
	list.item_activated.connect(func(_i): choose.call())


## Save under a name (the pause menu's "Save game"): the saved games on the left (a
## click takes the name), "Enter filename:" on the right; on_save gets the path.
## current: the game's own named save, chosen at the start and overwritten without asking
## (the port's: the player saves the game he plays without looking for it in the list).
static func save_name(parent: Node, on_save: Callable, current := "", on_cancel := Callable()) -> void:
	var m := modal(parent, "Save game", 760, "book")
	var box: VBoxContainer = m[1]
	var saves := SaveGame.list_saves().filter(func(s): return str(s.path).begins_with(SaveGame.SAVE_DIR))
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 30)
	box.add_child(cols)
	var left := VBoxContainer.new()
	cols.add_child(left)
	var list := _save_list(left, saves)
	var right := VBoxContainer.new()
	cols.add_child(right)
	right.add_child(label("Enter filename:"))
	var edit := LineEdit.new()
	edit.custom_minimum_size = Vector2(260, 0)
	edit.text = Time.get_datetime_string_from_system().replace("T", " ").replace(":", "-")
	right.add_child(edit)
	var details := _details(right)
	details.call(null)
	list.item_selected.connect(func(i):
		edit.text = str(saves[i].name)
		details.call(saves[i]))
	for i in saves.size():
		if str(saves[i].path) == current:
			list.select(i)
			list.ensure_current_is_visible()
			edit.text = str(saves[i].name)
			details.call(saves[i])
	var cancelled := func():
		m[0].queue_free()
		if on_cancel.is_valid():
			on_cancel.call()
	var row := _buttons(box)
	var save := func():
		var name := edit.text.strip_edges().validate_filename()
		if name == "":
			popup(parent, "No filename given", "Please enter a valid filename.")
			return
		var path := SaveGame.SAVE_DIR.path_join(name + ".json")
		var go := func():
			m[0].queue_free()
			DirAccess.make_dir_recursive_absolute(SaveGame.SAVE_DIR)
			on_save.call(path)
		if FileAccess.file_exists(path) and path != current:  # the fork asks before overwriting
			confirm(parent, "Confirmation for overwriting",
					Lang.t("A savegame with the name '{name}' already exists. Overwrite it?", {"name": name}), go)
		else:
			go.call()
	delete_button(row, "Delete selected savegame", func():
		var picked := list.get_selected_items()
		if picked.is_empty():
			return
		var s: Dictionary = saves[picked[0]]
		confirm(parent, "Confirm deletion", Lang.t("Do you really want to delete the savegame '{name}'?", {"name": s.name}), func():
			DirAccess.remove_absolute(s.path)
			saves.remove_at(picked[0])
			list.remove_item(picked[0])
			details.call(null)))
	cancel_button(row, "Cancel", cancelled)
	ok_button(row, "Save", save)
	edit.text_submitted.connect(func(_t): save.call())
	edit.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventKey and ev.pressed and ev.keycode == KEY_ESCAPE:
			edit.accept_event()
			cancelled.call())
	edit.grab_focus.call_deferred()


## QuitSessionDialog: ✓ save and quit ("save"), the bin: quit without saving ("discard"),
## ✕ back to the game (""); on_choice gets one of them.
static func quit_session(parent: Node, title: String, on_choice: Callable, loading := false) -> void:
	var m := modal(parent, title, 472, "290")
	var box: VBoxContainer = m[1]
	var t := label("Save the game before loading another one? You can continue it later from the main menu." if loading
			else "Save the game before quitting? You can continue it later from the main menu.")
	t.custom_minimum_size = Vector2(400, 90)
	box.add_child(t)
	var row := HBoxContainer.new()  # ✕ at the left, the bin in the middle, ✓ at the right
	box.add_child(row)
	var close := func(choice: String):  # "" = back to the game
		m[0].queue_free()
		on_choice.call(choice)
	cancel_button(row, "Return to game", close.bind(""))
	var s1 := Control.new()
	s1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(s1)
	var bin := MenuTheme.action_button("delete", "Load without saving" if loading else "Quit without saving")
	bin.pressed.connect(close.bind("discard"))
	row.add_child(bin)
	var s2 := Control.new()
	s2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(s2)
	ok_button(row, "Save and load" if loading else "Save and quit", close.bind("save"))


## A text line with ✕ / ✓: on_ok gets the text (Enter is ✓, Esc is ✕).
static func _text_dialog(parent: Node, title: String, lines: Array, prompt: String, on_ok: Callable,
		card := "290") -> LineEdit:
	var m := modal(parent, title, 374 if card == "230" else 472, card)
	var box: VBoxContainer = m[1]
	for l in lines:
		box.add_child(label(l))
	box.add_child(label(prompt))
	var field := LineEdit.new()
	box.add_child(field)
	var row := _buttons(box)
	var done := func(_t = ""):
		m[0].queue_free()
		on_ok.call(field.text)
	cancel_button(row, "Cancel", func(): m[0].queue_free())
	ok_button(row, "OK", done)
	field.text_submitted.connect(done)
	field.gui_input.connect(func(ev: InputEvent):  # Esc: Cancel (not the game's Esc)
		if ev is InputEventKey and ev.pressed and ev.keycode == KEY_ESCAPE:
			field.accept_event()
			m[0].queue_free())
	field.grab_focus.call_deferred()
	return field


## ChangeNameDialog: a name made only of spaces (or none) changes nothing.
static func change_name(parent: Node, old_name: String, on_rename: Callable) -> void:
	var f := _text_dialog(parent, "Change name", [Lang.t("Old name:") + " " + old_name], "Enter new name:",
			func(text: String):
				if text.strip_edges() != "":
					on_rename.call(text.strip_edges()), "230")
	f.tooltip_text = "Apply the new name"


## ChatDialog (C): the message goes to everybody (only the player in single player).
static func chat(parent: Node, on_send: Callable) -> void:
	_text_dialog(parent, "Chat", [], "Enter your message:", func(text: String):
		if text.strip_edges() != "":
			on_send.call(text.strip_edges()))
