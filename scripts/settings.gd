extends RefCounted
## The sound parts of our fork's settings dialog (horizons/gui/modules/settings.py,
## content/gui/xml/mainmenu/settings.xml): the "Sound" box of its graphics page (music
## and effects volume, enable sound, mute UI sounds) and its "Music" page (a check box per
## track, ticked tracks are played). Default, Cancel and OK as there; OK applies and saves.
## The other pages of the fork's dialog (graphics, hotkeys, game) are not ported.

const Dialogs := preload("res://scripts/dialogs.gd")
# _on_slider_changed: what the slider values are shown as
const MUSIC_MAX := 0.2      # settings.xml scale_end of volume_music
const EFFECTS_MAX := 0.5    # of volume_effects


static func open(parent: Node) -> void:
	var m := Dialogs.modal(parent, "Settings", 700)
	var layer: CanvasLayer = m[0]
	var box: VBoxContainer = m[1]
	# the pickbelts: one button per page
	var belts := HBoxContainer.new()
	box.add_child(belts)
	var pages := Control.new()
	pages.custom_minimum_size = Vector2(640, 360)
	box.add_child(pages)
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
	for e in [["Graphics", graphics_page], ["Game", game], ["Music", music]]:
		var b := Dialogs.entry(e[0], 22)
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

	# --- Graphics (only the full screen of the fork's page) ------------------------------
	graphics.add_child(Dialogs.label("Graphics", 22))
	var old_full := is_fullscreen()
	var full := _check(graphics, "Full screen:", old_full, "")
	# at once (the fork needs a restart for it); the map scrolls at the screen's edge only
	# in full screen (the user's wish)
	full.toggled.connect(func(on): set_fullscreen(on))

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
		style_check(c)
		c.add_theme_font_override("font", Dialogs.font(Dialogs.TEXT_FONT))
		c.add_theme_font_size_override("font_size", 17)
		c.add_theme_color_override("font_color", Dialogs.TEXT_COLOR)
		c.add_theme_color_override("font_hover_color", Dialogs.TEXT_COLOR)
		c.add_theme_color_override("font_pressed_color", Dialogs.TEXT_COLOR)
		list.add_child(c)
		boxes.append([t[0], c])
	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(280, 0)
	music.add_child(right)
	right.add_child(Dialogs.label("Your selection", 22))
	right.add_child(Dialogs.label(
			"In the game and in the menu, M plays the next track and N switches off the playing track.", 17))

	# --- Default, Cancel, OK -----------------------------------------------------------
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	box.add_child(row)
	var defaults := Dialogs.entry("Default", 20)
	defaults.pressed.connect(func():
		Dialogs.confirm(parent, "Restore default settings",
				"Restoring the default settings will delete all changes to the settings you made so far. Do you want to continue?",
				func():
					Audio.apply(Audio.DEFAULT_MUSIC, Audio.DEFAULT_EFFECTS, true, false, {})
					set_fullscreen(false)  # settings-template.xml FullScreen False
					save_fullscreen(false)
					save_autosave(DEFAULT_AUTOSAVE_INTERVAL, DEFAULT_AUTOSAVE_COUNT)
					layer.queue_free()))
	row.add_child(defaults)
	var cancel := Dialogs.entry("Cancel", 20)
	cancel.pressed.connect(func():
		restore.call()  # what was heard while dragging goes back
		set_fullscreen(old_full)
		Audio.preview_switches(old_play, old_mute)
		layer.queue_free())
	row.add_child(cancel)
	var ok := Dialogs.entry("OK", 20)
	ok.pressed.connect(func():
		var disabled := {}
		for b in boxes:
			if not b[1].button_pressed:
				disabled[b[0]] = true
		Audio.apply(music_slider.value, effects_slider.value, enable.button_pressed, mute.button_pressed, disabled)
		save_fullscreen(full.button_pressed)
		save_autosave(interval.value, count.value)
		layer.queue_free())
	row.add_child(ok)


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


## Check box icons that show on the dark panel: a light frame, filled when ticked.
static func style_check(c: CheckBox) -> void:
	var size := 18
	for ticked in [false, true]:
		var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
		for x in size:
			for y in size:
				var edge := x < 2 or y < 2 or x >= size - 2 or y >= size - 2
				var inner := x >= 5 and y >= 5 and x < size - 5 and y < size - 5
				if edge or (ticked and inner):
					img.set_pixel(x, y, Dialogs.TEXT_COLOR)
		var tex := ImageTexture.create_from_image(img)
		for name in (["checked", "checked_disabled"] if ticked else ["unchecked", "unchecked_disabled"]):
			c.add_theme_icon_override(name, tex)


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
