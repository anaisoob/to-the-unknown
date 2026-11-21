extends RefCounted
## The sound parts of our fork's settings dialog (horizons/gui/modules/settings.py,
## content/gui/xml/mainmenu/settings.xml): the "Sound" box of its graphics page (music
## and effects volume, enable sound, mute UI sounds) and its "Music" page (a check box per
## track, ticked tracks are played). Default, Cancel and OK as there; OK applies and saves.
## The other pages of the fork's dialog (graphics, hotkeys, game) are not ported.

const Dialogs := preload("res://scripts/dialogs.gd")
const MenuTheme := preload("res://scripts/menutheme.gd")
# _on_slider_changed: what the slider values are shown as
const MUSIC_MAX := 0.2      # settings.xml scale_end of volume_music
const EFFECTS_MAX := 0.5    # of volume_effects


static func open(parent: Node) -> void:
	var m := Dialogs.modal(parent, "", 760, "book")
	var layer: CanvasLayer = m[0]
	var box: VBoxContainer = m[1]
	# settings.xml: the sections in a column at the left, a line, the page
	var main_row := HBoxContainer.new()
	main_row.add_theme_constant_override("separation", 14)
	box.add_child(main_row)
	var belts := VBoxContainer.new()
	belts.custom_minimum_size = Vector2(120, 0)
	main_row.add_child(belts)
	var line := ColorRect.new()
	line.custom_minimum_size = Vector2(1, 0)
	line.color = Color(MenuTheme.colour("headline"), 0.5)
	main_row.add_child(line)
	MenuTheme.on_change(func():
		if is_instance_valid(line):
			line.color = Color(MenuTheme.colour("headline"), 0.5))
	var pages := Control.new()
	pages.custom_minimum_size = Vector2(580, 420)
	main_row.add_child(pages)
	# the graphics page (settings.xml graphics_settings): Graphics left, the Sound box right
	var graphics_page := HBoxContainer.new()
	graphics_page.add_theme_constant_override("separation", 30)
	graphics_page.set_anchors_preset(Control.PRESET_FULL_RECT)
	pages.add_child(graphics_page)
	var graphics := VBoxContainer.new()
	graphics.add_theme_constant_override("separation", 10)
	graphics.custom_minimum_size = Vector2(280, 0)
	graphics_page.add_child(graphics)
	var sound := VBoxContainer.new()
	sound.add_theme_constant_override("separation", 10)
	graphics_page.add_child(sound)
	var game := VBoxContainer.new()  # settings.xml game_settings: the Saving box
	game.add_theme_constant_override("separation", 10)
	game.set_anchors_preset(Control.PRESET_FULL_RECT)
	pages.add_child(game)
	var music := HBoxContainer.new()
	music.add_theme_constant_override("separation", 20)
	music.set_anchors_preset(Control.PRESET_FULL_RECT)
	pages.add_child(music)
	var all_pages := [graphics_page, game, music]
	var group := ButtonGroup.new()
	for e in [["Graphics", graphics_page], ["Game", game], ["Music", music]]:
		var b := Button.new()
		b.text = e[0]
		b.toggle_mode = true
		b.button_group = group
		b.focus_mode = Control.FOCUS_NONE
		b.button_pressed = e[0] == "Graphics"
		var page: Control = e[1]
		b.pressed.connect(func():
			for p in all_pages:
				p.visible = p == page)
		belts.add_child(b)
	game.visible = false
	music.visible = false

	# --- Game: Saving (AutosaveInterval 0..60 minutes in steps of 2, 0 = no autosave;
	# AutosaveMaxCount 1..30; the fork's quicksave count is left out: the port keeps one)
	game.add_child(Dialogs.label("Saving", 22))
	var cfg := ConfigFile.new()
	cfg.load(Audio.SETTINGS)
	var interval := _steps(game, "Autosave interval in minutes:", 0.0, 60.0, 2.0,
			float(cfg.get_value("uh", "AutosaveInterval", DEFAULT_AUTOSAVE_INTERVAL)),
			func(v): return "off" if v < 1.0 else "%d" % int(v))
	var count := _steps(game, "Number of autosaves:", 1.0, 30.0, 1.0,
			float(cfg.get_value("uh", "AutosaveMaxCount", DEFAULT_AUTOSAVE_COUNT)),
			func(v): return "%d" % int(v))
	# Miscellaneous: the loading screen's quotes (QuotesType: tips, quotes, mixed)
	game.add_child(Dialogs.label("Miscellaneous", 22))
	var ql := Dialogs.label("Choose a quote type:")
	ql.tooltip_text = "What kind of quote to display while loading a game"
	ql.mouse_filter = Control.MOUSE_FILTER_PASS
	game.add_child(ql)
	var quotes := ItemList.new()
	for q in ["Gameplay Tips", "Quotes", "Mixed"]:
		quotes.add_item(q)
	quotes.auto_height = true
	quotes.custom_minimum_size = Vector2(200, 0)
	quotes.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	quotes.focus_mode = Control.FOCUS_NONE
	quotes.select(clampi(int(cfg.get_value("uh", "QuotesType", 0)), 0, 2))
	game.add_child(quotes)

	# --- Graphics (only the full screen of the fork's page) ------------------------------
	graphics.add_child(Dialogs.label("Graphics", 22))
	var old_full := is_fullscreen()
	var full := _check(graphics, "Full screen:", old_full, "")
	# at once (the fork needs a restart for it); the map scrolls at the screen's edge only
	# in full screen (the user's wish)
	full.toggled.connect(func(on): set_fullscreen(on))
	# Appearance: Menu theme (Light / Dark), shown at once, kept with OK
	graphics.add_child(Dialogs.label("Appearance", 22))
	graphics.add_child(Dialogs.label("Menu theme:"))
	var themes := ItemList.new()
	themes.add_item("Light")
	themes.add_item("Dark")
	themes.auto_height = true
	themes.custom_minimum_size = Vector2(200, 0)
	themes.focus_mode = Control.FOCUS_NONE
	themes.tooltip_text = "The look of the menus and dialogs"
	var old_theme := MenuTheme.current()
	themes.select(1 if old_theme == "dark" else 0)
	themes.item_selected.connect(func(i): MenuTheme.preview("dark" if i == 1 else "light"))
	graphics.add_child(themes)

	# --- Sound -------------------------------------------------------------------------
	sound.add_child(Dialogs.label("Sound", 22))
	var old_music: float = Audio.volume_music
	var old_effects: float = Audio.volume_effects
	var music_slider := _slider(sound, "Music volume:", MUSIC_MAX, Audio.volume_music, 500.0)
	var effects_slider := _slider(sound, "Effects volume:", EFFECTS_MAX, Audio.volume_effects, 200.0)
	# heard while dragging (the port's addition): the music at once, the effects from the next one
	var preview := func(_v): Audio.preview_volume(music_slider.value, effects_slider.value)
	music_slider.value_changed.connect(preview)
	effects_slider.value_changed.connect(preview)
	var restore := func(): Audio.preview_volume(old_music, old_effects)
	# how loud the effects are now: the ship's bell at gain 1 (a click plays at gain 10, at
	# full volume whatever the slider)
	effects_slider.drag_ended.connect(func(_changed): Audio.special("message", 1.0))
	var old_play: bool = Audio.play_sounds
	var old_mute: bool = Audio.mute_ui
	var enable := _check(sound, "Enable sound:", Audio.play_sounds, "")
	var mute := _check(sound, "Mute UI sounds:", Audio.mute_ui,
			"Mute interface hover and click sounds while keeping other sound effects")
	# at once, as the volumes (the port's addition)
	var switch := func(_on): Audio.preview_switches(enable.button_pressed, mute.button_pressed)
	enable.toggled.connect(switch)
	mute.toggled.connect(switch)

	# --- Music -------------------------------------------------------------------------
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(330, 0)
	music.add_child(left)
	left.add_child(Dialogs.label("Music tracks", 22))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(330, 300)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(scroll)
	var list := VBoxContainer.new()
	scroll.add_child(list)
	var boxes := []  # [track name, CheckBox]
	for t in Audio.all_tracks():
		var c := CheckBox.new()
		c.text = t[1]
		c.button_pressed = not Audio.disabled_music.has(t[0])
		c.focus_mode = Control.FOCUS_NONE
		list.add_child(c)
		boxes.append([t[0], c])
	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(280, 0)
	music.add_child(right)
	right.add_child(Dialogs.label("Your selection", 22))
	right.add_child(Dialogs.label(
			"In the game and in the menu, M plays the next track and N switches off the playing track.", 17))

	# --- reset (left), Cancel, OK ------------------------------------------------------
	var row := Dialogs._buttons(box)
	var defaults := MenuTheme.action_button("reset", "Reset to default settings")
	Dialogs.add_left(row, defaults)
	defaults.pressed.connect(func():
		Dialogs.confirm(parent, "Restore default settings",
				"Restoring the default settings will delete all changes to the settings you made so far. Do you want to continue?",
				func():
					Audio.apply(Audio.DEFAULT_MUSIC, Audio.DEFAULT_EFFECTS, true, false, {})
					set_fullscreen(false)  # settings-template.xml FullScreen False
					save_fullscreen(false)
					save_autosave(DEFAULT_AUTOSAVE_INTERVAL, DEFAULT_AUTOSAVE_COUNT)
					MenuTheme.save("light")  # settings-template.xml MenuTheme
					layer.queue_free()))
	Dialogs.cancel_button(row, "Cancel", func():
		restore.call()  # what was heard while dragging goes back
		set_fullscreen(old_full)
		Audio.preview_switches(old_play, old_mute)
		MenuTheme.preview("")  # the theme that was saved
		layer.queue_free())
	Dialogs.ok_button(row, "OK", func():
		MenuTheme.save("dark" if themes.is_selected(1) else "light")
		var disabled := {}
		for b in boxes:
			if not b[1].button_pressed:
				disabled[b[0]] = true
		Audio.apply(music_slider.value, effects_slider.value, enable.button_pressed, mute.button_pressed, disabled)
		save_fullscreen(full.button_pressed)
		save_autosave(interval.value, count.value)
		var c2 := ConfigFile.new()
		c2.load(Audio.SETTINGS)
		c2.set_value("uh", "QuotesType", quotes.get_selected_items()[0] if quotes.is_anything_selected() else 0)
		c2.save(Audio.SETTINGS)
		layer.queue_free())


const DEFAULT_AUTOSAVE_INTERVAL := 10.0  # settings-template.xml AutosaveInterval
const DEFAULT_AUTOSAVE_COUNT := 10.0     # AutosaveMaxCount


static var _autosave := []  # the saved values, read once


static func save_autosave(interval: float, count: float) -> void:
	var cfg := ConfigFile.new()
	cfg.load(Audio.SETTINGS)
	cfg.set_value("uh", "AutosaveInterval", interval)
	cfg.set_value("uh", "AutosaveMaxCount", count)
	cfg.save(Audio.SETTINGS)
	_autosave = [interval, int(count)]


## [minutes between autosaves (0: none), autosaves kept].
static func autosave_settings() -> Array:
	if _autosave.is_empty():
		var cfg := ConfigFile.new()
		cfg.load(Audio.SETTINGS)
		_autosave = [float(cfg.get_value("uh", "AutosaveInterval", DEFAULT_AUTOSAVE_INTERVAL)),
			int(cfg.get_value("uh", "AutosaveMaxCount", DEFAULT_AUTOSAVE_COUNT))]
	return _autosave


## A label with the value as shown(value) and a slider in steps under it.
static func _steps(parent: Control, text: String, lo: float, hi: float, step: float, value: float,
		shown: Callable) -> HSlider:
	var head := HBoxContainer.new()
	var l := Dialogs.label(text, 18)
	l.custom_minimum_size = Vector2(275, 0)
	head.add_child(l)
	var v := Dialogs.label("", 18)
	head.add_child(v)
	parent.add_child(head)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = value
	s.custom_minimum_size = Vector2(300, 20)
	s.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	s.focus_mode = Control.FOCUS_NONE
	var show := func(x: float): v.text = shown.call(x)
	show.call(value)
	s.value_changed.connect(show)
	parent.add_child(s)
	return s


## FullScreen (fife): the window covers the screen.
static func is_fullscreen() -> bool:
	var mode := DisplayServer.window_get_mode()
	return mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN


static func set_fullscreen(on: bool) -> void:
	if DisplayServer.get_name() == "headless" or on == is_fullscreen():
		return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if on else DisplayServer.WINDOW_MODE_WINDOWED)
	if OS.has_environment("UH_AUDIO_LOG"):  # tests
		print("display full screen ", is_fullscreen())


static func save_fullscreen(on: bool) -> void:
	var cfg := ConfigFile.new()
	cfg.load(Audio.SETTINGS)
	cfg.set_value("fife", "FullScreen", on)
	cfg.save(Audio.SETTINGS)


## At the start (menu, or a game started with options): the saved window mode.
static func apply_display() -> void:
	var cfg := ConfigFile.new()
	cfg.load(Audio.SETTINGS)
	set_fullscreen(bool(cfg.get_value("fife", "FullScreen", false)))


## A label with the value shown as a percentage and a slider under it.
static func _slider(parent: Control, text: String, top: float, value: float, percent: float) -> HSlider:
	var head := HBoxContainer.new()
	var l := Dialogs.label(text, 18)
	l.custom_minimum_size = Vector2(250, 0)
	head.add_child(l)
	var shown := Dialogs.label("", 18)
	head.add_child(shown)
	parent.add_child(head)
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = top
	s.step = top / 100.0
	s.value = value
	s.custom_minimum_size = Vector2(300, 20)
	s.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	s.focus_mode = Control.FOCUS_NONE
	var show := func(v: float): shown.text = "%d%%" % int(percent * v + 0.001)
	show.call(value)
	s.value_changed.connect(show)
	parent.add_child(s)
	return s


## The check boxes look comes from the menu theme now (kept for older callers).
static func style_check(_c: CheckBox) -> void:
	pass


static func _check(parent: Control, text: String, on: bool, tip: String) -> CheckBox:
	var row := HBoxContainer.new()
	var l := Dialogs.label(text, 18)
	l.custom_minimum_size = Vector2(256, 0)
	l.tooltip_text = tip
	l.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(l)
	var c := CheckBox.new()
	c.button_pressed = on
	c.focus_mode = Control.FOCUS_NONE
	style_check(c)
	row.add_child(c)
	parent.add_child(row)
	return c
