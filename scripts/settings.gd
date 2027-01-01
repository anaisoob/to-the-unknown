extends RefCounted
## Our fork's settings dialog (horizons/gui/modules/settings.py, settings.xml,
## hotkeys_settings.py): Graphics (window size, full screen, menu theme; sound; mouse),
## Hotkeys, Game (saving; uninterrupted building, auto-unload, scroll delay, quotes) and
## Music. Default, Cancel and OK as there; OK applies and saves. Left out (not in the port):
## frame limit, mouse sensitivity, language, logging, network port.

const Dialogs := preload("res://scripts/dialogs.gd")
const Hotkeys := preload("res://scripts/hotkeys.gd")
const MenuTheme := preload("res://scripts/menutheme.gd")
# _on_slider_changed: what the slider values are shown as
const MUSIC_MAX := 0.2      # settings.xml scale_end of volume_music
const EFFECTS_MAX := 0.5    # of volume_effects


## page: the section shown first (0 Graphics, 1 Hotkeys, 2 Game, 3 Music).
static func open(parent: Node, first_page := 0) -> void:
	# settings.xml: a book card as wide as the fork's (1000), the sections in a column at the
	# left, a line, the page
	var m := Dialogs.modal(parent, "", 1000, "book")
	var layer: CanvasLayer = m[0]
	var box: VBoxContainer = m[1]
	var main_row := HBoxContainer.new()
	main_row.add_theme_constant_override("separation", 14)
	box.add_child(main_row)
	var belts := VBoxContainer.new()
	belts.custom_minimum_size = Vector2(140, 0)
	belts.alignment = BoxContainer.ALIGNMENT_CENTER
	main_row.add_child(belts)
	var line := ColorRect.new()
	line.custom_minimum_size = Vector2(1, 0)
	line.color = Color(MenuTheme.colour("headline"), 0.5)
	main_row.add_child(line)
	MenuTheme.on_change(line, func():
		line.color = Color(MenuTheme.colour("headline"), 0.5))
	var pages := Control.new()
	pages.custom_minimum_size = Vector2(PAGE_WIDTH, 440)
	main_row.add_child(pages)
	var graphics_page := _page_columns(pages)
	var hotkeys_page := VBoxContainer.new()
	hotkeys_page.set_anchors_preset(Control.PRESET_FULL_RECT)
	pages.add_child(hotkeys_page)
	var game_page := _page_columns(pages)
	var music := HBoxContainer.new()
	music.add_theme_constant_override("separation", 30)
	music.set_anchors_preset(Control.PRESET_FULL_RECT)
	pages.add_child(music)
	var all_pages := [graphics_page[0], hotkeys_page, game_page[0], music]
	var group := ButtonGroup.new()
	var names := ["Graphics", "Hotkeys", "Game", "Music"]
	for i in names.size():
		var b := Button.new()
		b.text = names[i]
		b.toggle_mode = true
		b.button_group = group
		b.focus_mode = Control.FOCUS_NONE
		b.button_pressed = i == first_page
		var page: Control = all_pages[i]
		b.pressed.connect(func():
			for p in all_pages:
				p.visible = p == page)
		belts.add_child(b)
		page.visible = i == first_page
	var cfg := ConfigFile.new()
	cfg.load(Audio.SETTINGS)

	# --- Graphics: resolution, full screen, appearance | sound, mouse ----------------------
	var graphics: VBoxContainer = graphics_page[1]
	var right: VBoxContainer = graphics_page[2]
	Dialogs.headline("Graphics", graphics)
	graphics.add_child(Dialogs.label("Screen resolution:"))
	var resolutions := ItemList.new()
	var sizes := window_sizes()
	var old_size := resolution()
	for s in sizes:
		resolutions.add_item("%dx%d" % [s.x, s.y])
	resolutions.custom_minimum_size = Vector2(COLUMN, 110)
	Dialogs.whole_rows(resolutions, 110.0)
	resolutions.focus_mode = Control.FOCUS_NONE
	resolutions.select(maxi(0, sizes.find(old_size)))
	resolutions.ensure_current_is_visible()
	graphics.add_child(resolutions)
	var old_full := is_fullscreen()
	var full := _check(graphics, "Full screen:", old_full, "")
	# at once (the fork needs a restart for both); the map scrolls at the screen's edge only
	# in full screen (the user's wish)
	full.toggled.connect(func(on): set_fullscreen(on))
	# the port's own: frames per second and frame times, shown at once (OK keeps it)
	var fps := _check(graphics, "Show FPS:", option("ShowFPS"),
			"Frames per second and frame times at the top of the screen; slow frames are also written to perf/slow-frames.log in the game's data folder")
	fps.toggled.connect(func(on): _options["ShowFPS"] = on)
	resolutions.item_selected.connect(func(i): set_window_size(sizes[i]))
	# fps_rate, shown at once; without a limit the screen's own rate is the limit (VSync)
	var limit_row := HBoxContainer.new()
	var limit_label := Dialogs.label("Frame limit:")
	limit_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	limit_row.add_child(limit_label)
	graphics.add_child(limit_row)
	var limits := OptionButton.new()
	limits.focus_mode = Control.FOCUS_NONE
	limits.tooltip_text = "Fewer frames per second keep the computer cooler and quieter and spare the battery"
	for n in FRAME_LIMITS:
		limits.add_item("Screen refresh rate" if n == 0 else "%d" % n)
	limits.select(maxi(0, FRAME_LIMITS.find(int(option("FrameLimit")))))
	limits.item_selected.connect(func(i): apply_frame_limit(FRAME_LIMITS[i]))
	limit_row.add_child(limits)
	# the port's own: the size of the interface (menus, panels, text), shown at once; hidden
	# until more of the interface is drawn at 2x (UI_SCALE_SHOWN)
	var scale_row := HBoxContainer.new()
	scale_row.visible = UI_SCALE_SHOWN
	var scale_label := Dialogs.label("Interface size:")
	scale_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scale_row.add_child(scale_label)
	graphics.add_child(scale_row)
	var scales := OptionButton.new()
	scales.focus_mode = Control.FOCUS_NONE
	scales.tooltip_text = "Larger menus, panels and text for big or sharp screens"
	for n in UI_SCALES:
		scales.add_item("")
	# the sizes the window has room for, again when it changes (another resolution, full screen)
	var root := parent.get_tree().root
	var offer := func():
		var window := Vector2i(root.size)
		for i in UI_SCALES.size():
			var n: int = UI_SCALES[i]
			scales.set_item_text(i, Lang.t("Automatic ({percent} %)", {"percent": roundi(auto_ui_scale(window) * 100)}) if n == 0 else "%d %%" % n)
			scales.set_item_disabled(i, n > 0 and n / 100.0 > largest_ui_scale(window))
	offer.call()
	root.size_changed.connect(offer)
	scales.tree_exiting.connect(func():
		if root.size_changed.is_connected(offer):
			root.size_changed.disconnect(offer))
	var old_scale := int(option("UIScale"))
	scales.select(maxi(0, UI_SCALES.find(old_scale)))
	scales.item_selected.connect(func(i): apply_ui_scale(UI_SCALES[i]))
	scale_row.add_child(scales)
	Dialogs.headline("Appearance", graphics)
	graphics.add_child(Dialogs.label("Menu theme:"))
	var themes := ItemList.new()
	themes.add_item("Light")
	themes.add_item("Dark")
	themes.auto_height = true
	themes.custom_minimum_size = Vector2(200, 0)
	themes.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	themes.focus_mode = Control.FOCUS_NONE
	themes.tooltip_text = "The look of the menus and dialogs"
	var old_theme := MenuTheme.current()
	themes.select(1 if old_theme == "dark" else 0)
	themes.item_selected.connect(func(i): MenuTheme.preview("dark" if i == 1 else "light"))
	graphics.add_child(themes)

	Dialogs.headline("Sound", right)
	var old_music: float = Audio.volume_music
	var old_effects: float = Audio.volume_effects
	var music_slider := _slider(right, "Music volume:", MUSIC_MAX, Audio.volume_music, 500.0)
	var effects_slider := _slider(right, "Effects volume:", EFFECTS_MAX, Audio.volume_effects, 200.0)
	# heard while dragging (the port's addition): the music at once, the effects from the next one
	var preview := func(_v): Audio.preview_volume(music_slider.value, effects_slider.value)
	music_slider.value_changed.connect(preview)
	effects_slider.value_changed.connect(preview)
	var restore := func(): Audio.preview_volume(old_music, old_effects)
	# how loud the effects are now: the ship's bell at gain 1
	effects_slider.drag_ended.connect(func(_changed): Audio.special("message", 1.0))
	var old_play: bool = Audio.play_sounds
	var old_mute: bool = Audio.mute_ui
	var enable := _check(right, "Enable sound:", Audio.play_sounds, "")
	var mute := _check(right, "Mute UI sounds:", Audio.mute_ui,
			"Mute interface hover and click sounds while keeping other sound effects")
	var switch := func(_on): Audio.preview_switches(enable.button_pressed, mute.button_pressed)
	enable.toggled.connect(switch)
	mute.toggled.connect(switch)
	Dialogs.headline("Mouse", right)
	var edge := _check(right, "Scroll at map edge:", option("EdgeScrolling"),
			"Whether to move the viewport when the mouse pointer is close to map edges")
	var centered := _check(right, "Cursor centered zoom:", option("CursorCenteredZoom"),
			"When enabled, mouse wheel zoom will use the cursor position as new viewport center. When disabled, always zoom to current viewport center.")
	var pan := _check(right, "Middle mouse button pan:", option("MiddleMousePan"),
			"When enabled, dragging the middle mouse button will pan the camera")

	# --- Hotkeys: an action, its primary and secondary key; a click waits for a key -------
	var keys := Hotkeys.bindings().duplicate(true)
	var key_buttons := {}  # action -> [primary Button, secondary Button]
	var head := HBoxContainer.new()
	for t in [["Actions", 200], ["Primary", 130], ["Secondary", 130]]:
		var l := Dialogs.label(t[0])
		l.custom_minimum_size = Vector2(t[1], 0)
		head.add_child(l)
	hotkeys_page.add_child(head)
	var key_scroll := ScrollContainer.new()
	key_scroll.custom_minimum_size = Vector2(500, 400)
	key_scroll.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	key_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	hotkeys_page.add_child(key_scroll)
	var key_rows := VBoxContainer.new()
	key_rows.add_theme_constant_override("separation", 6)
	key_scroll.add_child(key_rows)
	_whole_rows(key_scroll, key_rows, 400.0)
	var waiting := []  # [action, column] while a key is awaited
	var catcher := Control.new()  # takes the key that is pressed after a click
	catcher.focus_mode = Control.FOCUS_ALL
	hotkeys_page.add_child(catcher)
	var show_keys := func():
		for action in key_buttons:
			for col in 2:
				key_buttons[action][col].text = Hotkeys.key_name(keys[action][col])
	for a in Hotkeys.ACTIONS:
		var action: String = a[0]
		var row := HBoxContainer.new()
		var l := Dialogs.label(Hotkeys.LABELS.get(action, action))
		l.custom_minimum_size = Vector2(200, 0)
		row.add_child(l)
		var pair := []
		for col in 2:
			var b := Button.new()
			b.custom_minimum_size = Vector2(120, 26)
			b.focus_mode = Control.FOCUS_NONE
			_key_style(b)
			b.pressed.connect(func():
				show_keys.call()
				waiting.clear()
				waiting.append_array([action, col])
				b.text = "Press key…"
				catcher.grab_focus())
			row.add_child(b)
			var gap := Control.new()
			gap.custom_minimum_size = Vector2(10, 0)
			row.add_child(gap)
			pair.append(b)
		key_buttons[action] = pair
		key_rows.add_child(row)
	show_keys.call()
	# HotkeyConfiguration.apply_change: Esc unassigns; a key of another action asks first
	catcher.gui_input.connect(func(event: InputEvent):
		if not (event is InputEventKey and event.pressed and not event.echo) or waiting.is_empty():
			return
		catcher.accept_event()
		var action: String = waiting[0]
		var col: int = waiting[1]
		waiting.clear()
		var code: int = event.keycode
		if code == KEY_ESCAPE:
			keys[action][col] = Hotkeys.UNASSIGNED
			show_keys.call()
			return
		var old := ""
		for other in keys:
			if code in keys[other]:
				old = other
		if old == action:
			show_keys.call()
			return
		if old != "":
			Dialogs.confirm(parent, "Confirmation for overwriting",
					Lang.t("{key} is already set to {action}.", {"key": Hotkeys.key_name(code), "action": Lang.t(Hotkeys.LABELS.get(old, old))}) + " " + Lang.t("Would you like to overwrite it?"),
					func():
						keys[old][keys[old].find(code)] = Hotkeys.UNASSIGNED
						keys[action][col] = code
						show_keys.call())
			show_keys.call()
			return
		keys[action][col] = code
		show_keys.call())

	# --- Game: Saving | General -----------------------------------------------------------
	var game: VBoxContainer = game_page[1]
	var general: VBoxContainer = game_page[2]
	Dialogs.headline("Saving", game)
	var interval := _steps(game, "Autosave interval in minutes:", 0.0, 60.0, 2.0,
			float(cfg.get_value("uh", "AutosaveInterval", DEFAULT_AUTOSAVE_INTERVAL)),
			func(v): return "off" if v < 1.0 else "%d" % int(v))
	var count := _steps(game, "Number of autosaves:", 1.0, 30.0, 1.0,
			float(cfg.get_value("uh", "AutosaveMaxCount", DEFAULT_AUTOSAVE_COUNT)),
			func(v): return "%d" % int(v))
	var quick_count := _steps(game, "Number of quicksaves:", 1.0, 30.0, 1.0,
			float(cfg.get_value("uh", "QuicksaveMaxCount", DEFAULT_QUICKSAVE_COUNT)),
			func(v): return "%d" % int(v))
	# instead of the fork's "Scroll delay" (higher: slower); the zoom is the port's own
	Dialogs.headline("Camera", game)
	var percent := func(v): return "%d%%" % int(v)
	var speed := _steps(game, "Scroll speed:", 25.0, MAX_SCROLL, 25.0, float(option("MapScrollSpeed")), percent)
	speed.tooltip_text = "How fast the map scrolls with the keys and at the screen's edge"
	var zoom := _steps(game, "Mouse wheel zoom speed:", 25.0, 300.0, 25.0, float(option("ZoomSpeed")), percent)
	zoom.tooltip_text = "How much one step of the mouse wheel zooms"
	Dialogs.headline("General", general)
	var uninterrupted := _check(general, "Uninterrupted building:", option("UninterruptedBuilding"),
			"When enabled, do not exit the build mode after successful construction")
	var unload := _check(general, "Auto-unload ship:", option("AutoUnload"),
			"Whether to unload the ship after founding a settlement")
	var indicators := _check(general, "Production indicators:", option("ShowResourceIcons"),
			"Whether to show resource icons over buildings whenever they finish production")
	var updates := _check(general, "Check for updates:", int(option("UpdateCheck")) == 1,
			"At each start, look online whether a newer version of To The Unknown is out")
	var ql := Dialogs.label("Choose a quote type:")
	ql.tooltip_text = "What kind of quote to display while loading a game"
	ql.mouse_filter = Control.MOUSE_FILTER_PASS
	general.add_child(ql)
	var quotes := ItemList.new()
	for q in ["Gameplay Tips", "Quotes", "Mixed"]:
		quotes.add_item(q)
	quotes.auto_height = true
	quotes.custom_minimum_size = Vector2(200, 0)
	quotes.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	quotes.focus_mode = Control.FOCUS_NONE
	quotes.select(clampi(int(cfg.get_value("uh", "QuotesType", 0)), 0, 2))
	general.add_child(quotes)
	# uni_language: the system's language (System default) or one of those the port has
	Dialogs.headline("Language", general)
	var languages := ItemList.new()
	var lang_codes := [""] + Lang.LANGS.keys()
	lang_codes.sort()
	for code in lang_codes:
		var i := languages.add_item("System default" if code == "" else Lang.LANGS[code])
		if code != "":
			languages.set_item_auto_translate_mode(i, Node.AUTO_TRANSLATE_MODE_DISABLED)
	languages.auto_height = true
	languages.custom_minimum_size = Vector2(200, 0)
	languages.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	languages.focus_mode = Control.FOCUS_NONE
	languages.select(maxi(0, lang_codes.find(Lang.setting())))
	general.add_child(languages)
	var lang_status := Dialogs.label("")
	general.add_child(lang_status)
	var show_status := func(i: int):  # _on_Language_changed
		var code: String = lang_codes[i] if lang_codes[i] != "" else Lang.system_code()
		lang_status.text = "" if code == "en" else Lang.t("Translation {percentage}% completed", {"percentage": Lang.completed(code)})
	languages.item_selected.connect(show_status)
	show_status.call(maxi(0, lang_codes.find(Lang.setting())))

	# --- Music -------------------------------------------------------------------------
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(340, 0)
	music.add_child(left)
	Dialogs.headline("Music tracks", left)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(340, 340)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(scroll)
	var list := VBoxContainer.new()
	scroll.add_child(list)
	_whole_rows(scroll, list, 340.0)
	var boxes := []  # [track name, CheckBox]
	for t in Audio.all_tracks():
		var c := CheckBox.new()
		c.text = t[1]
		c.button_pressed = not Audio.disabled_music.has(t[0])
		c.focus_mode = Control.FOCUS_NONE
		list.add_child(c)
		boxes.append([t[0], c])
	var music_right := VBoxContainer.new()
	music_right.custom_minimum_size = Vector2(COLUMN, 0)
	music.add_child(music_right)
	Dialogs.headline("Your selection", music_right)
	var key_of := func(action: String) -> String:
		var set_keys: Array = Hotkeys.bindings()[action].filter(func(k): return k != Hotkeys.UNASSIGNED)
		return "-" if set_keys.is_empty() else ", ".join(set_keys.map(func(k): return Hotkeys.key_name(k)))
	music_right.add_child(Dialogs.label(
			Lang.t("In the game and in the menu, {next_key} plays the next track and {mute_key} switches off the playing track. The keys can be changed under Hotkeys.",
			{"next_key": key_of.call("NEXT_TRACK"), "mute_key": key_of.call("MUTE_TRACK")})))

	# --- reset (left), Cancel, OK ------------------------------------------------------
	var row := Dialogs._buttons(box)
	var defaults := MenuTheme.action_button("reset", "Reset to default settings")
	Dialogs.add_left(row, defaults)
	defaults.pressed.connect(func():
		Dialogs.confirm(parent, "Restore default settings",
				"Restoring the default settings will delete all changes to the settings you made so far. Do you want to continue?",
				func():
					Audio.apply(Audio.DEFAULT_MUSIC, Audio.DEFAULT_EFFECTS, true, false, {})
					set_fullscreen(true)
					save_fullscreen(true)
					set_window_size(DEFAULT_SIZE)
					save_autosave(DEFAULT_AUTOSAVE_INTERVAL, DEFAULT_AUTOSAVE_COUNT, DEFAULT_QUICKSAVE_COUNT)
					MenuTheme.save("light")  # settings-template.xml MenuTheme
					var c3 := ConfigFile.new()
					c3.load(Audio.SETTINGS)
					c3.set_value("fife", "ScreenResolution", "%dx%d" % [DEFAULT_SIZE.x, DEFAULT_SIZE.y])
					for k in OPTION_DEFAULTS:
						c3.set_value("uh", k, OPTION_DEFAULTS[k])
					c3.set_value("uh", "QuotesType", 0)
					c3.set_value("uh", "Language", "")
					c3.save(Audio.SETTINGS)
					_options = {}
					apply_frame_limit()
					Hotkeys.save(Hotkeys.defaults())
					layer.queue_free()
					if Lang.code != Lang.system_code():
						Lang.apply("")
						if parent.get_tree().current_scene != null and parent.get_tree().current_scene.scene_file_path == "res://scenes/menu.tscn":
							parent.get_tree().reload_current_scene()))
	Dialogs.cancel_button(row, "Cancel", func():
		restore.call()  # what was heard while dragging goes back
		set_fullscreen(old_full)
		set_window_size(old_size)
		Audio.preview_switches(old_play, old_mute)
		MenuTheme.preview("")  # the theme that was saved
		_options = {}  # the switches as saved (Show FPS was shown at once)
		apply_frame_limit()
		apply_ui_scale()
		layer.queue_free())
	Dialogs.ok_button(row, "OK", func():
		MenuTheme.save("dark" if themes.is_selected(1) else "light")
		var disabled := {}
		for b in boxes:
			if not b[1].button_pressed:
				disabled[b[0]] = true
		Audio.apply(music_slider.value, effects_slider.value, enable.button_pressed, mute.button_pressed, disabled)
		save_fullscreen(full.button_pressed)
		save_autosave(interval.value, count.value, quick_count.value)
		var c2 := ConfigFile.new()
		c2.load(Audio.SETTINGS)
		c2.set_value("uh", "QuotesType", quotes.get_selected_items()[0] if quotes.is_anything_selected() else 0)
		var chosen: Vector2i = sizes[resolutions.get_selected_items()[0]] if resolutions.is_anything_selected() else old_size
		c2.set_value("fife", "ScreenResolution", "%dx%d" % [chosen.x, chosen.y])
		c2.set_value("uh", "EdgeScrolling", edge.button_pressed)
		c2.set_value("uh", "CursorCenteredZoom", centered.button_pressed)
		c2.set_value("uh", "MiddleMousePan", pan.button_pressed)
		c2.set_value("uh", "UninterruptedBuilding", uninterrupted.button_pressed)
		c2.set_value("uh", "AutoUnload", unload.button_pressed)
		c2.set_value("uh", "MapScrollSpeed", speed.value)
		c2.set_value("uh", "ZoomSpeed", zoom.value)
		c2.set_value("uh", "ShowResourceIcons", indicators.button_pressed)
		if updates.button_pressed or int(option("UpdateCheck")) != -1:  # not asked yet stays so
			c2.set_value("uh", "UpdateCheck", 1 if updates.button_pressed else 0)
		c2.set_value("uh", "ShowFPS", fps.button_pressed)
		c2.set_value("uh", "FrameLimit", FRAME_LIMITS[limits.selected])
		c2.set_value("uh", "UIScale", UI_SCALES[scales.selected])
		c2.save(Audio.SETTINGS)
		_options = {}
		Hotkeys.save(keys)
		layer.queue_free()
		var lang: String = lang_codes[languages.get_selected_items()[0]] if languages.is_anything_selected() else Lang.setting()
		if lang != Lang.setting():  # _apply_Language: the menu is made again in the new language
			Lang.save_setting(lang)
			Lang.apply(lang)
			if parent.get_tree().current_scene != null and parent.get_tree().current_scene.scene_file_path == "res://scenes/menu.tscn":
				parent.get_tree().reload_current_scene())


## hotkeys.xml: the keys on grey boxes (a shade of the headline colour, so both themes).
static func _key_style(b: Button) -> void:
	for state in ["normal", "hover", "pressed", "focus"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(MenuTheme.colour("headline"), 0.32 if state in ["hover", "pressed"] else 0.18)
		sb.content_margin_left = 6
		sb.content_margin_right = 6
		b.add_theme_stylebox_override(state, sb)


const PAGE_WIDTH := 760
const COLUMN := 320  # a column of a page (settings.xml: two columns of about 300)


## A page of two columns (settings.xml: the left and the right VBox); [page, left, right].
static func _page_columns(pages: Control) -> Array:
	var page := HBoxContainer.new()
	page.add_theme_constant_override("separation", 40)
	page.set_anchors_preset(Control.PRESET_FULL_RECT)
	pages.add_child(page)
	var cols := []
	for i in 2:
		var c := VBoxContainer.new()
		c.add_theme_constant_override("separation", 8)
		c.custom_minimum_size = Vector2(COLUMN, 0)
		page.add_child(c)
		cols.append(c)
	return [page, cols[0], cols[1]]


# --- the fork's switches (settings-template.xml) ------------------------------------------

const FRAME_LIMITS := [0, 30, 45, 60, 90, 120, 144, 165, 240]  # 0: the screen's refresh rate
const MAX_SCROLL := 400.0  # percent
const OPTION_DEFAULTS := {"EdgeScrolling": true, "CursorCenteredZoom": true, "MiddleMousePan": true,
	"UninterruptedBuilding": false, "AutoUnload": true, "MapScrollSpeed": 100.0, "ZoomSpeed": 100.0, "ShowResourceIcons": true,
	"ShowFPS": false, "FrameLimit": 0, "UIScale": 0, "UpdateCheck": -1, "Buildstyle": 0, "ResourceOverviewBarConfiguration": []}
static var _options := {}


static func option(key: String):
	if _options.is_empty():
		var cfg := ConfigFile.new()
		cfg.load(Audio.SETTINGS)
		for k in OPTION_DEFAULTS:
			_options[k] = cfg.get_value("uh", k, OPTION_DEFAULTS[k])
		# a "Scroll delay" saved before 2026-12-01 (0.7: 100 %)
		if not cfg.has_section_key("uh", "MapScrollSpeed") and cfg.has_section_key("uh", "ScrollSpeed"):
			var delay := maxf(0.05, float(cfg.get_value("uh", "ScrollSpeed")))
			_options["MapScrollSpeed"] = clampf(snappedf(70.0 / delay, 25.0), 25.0, MAX_SCROLL)
	return _options[key]


## set_uh_setting + save_settings.
static func set_option(key: String, value) -> void:
	option(key)
	_options[key] = value
	var cfg := ConfigFile.new()
	cfg.load(Audio.SETTINGS)
	cfg.set_value("uh", key, value)
	cfg.save(Audio.SETTINGS)


# --- the window size (ScreenResolution) ----------------------------------------------------

const DEFAULT_SIZE := Vector2i(1280, 800)  # the port's window (project.godot)
const COMMON_SIZES := [Vector2i(1024, 768), Vector2i(1280, 720), Vector2i(1280, 800), Vector2i(1366, 768),
	Vector2i(1440, 900), Vector2i(1600, 900), Vector2i(1680, 1050), Vector2i(1920, 1080),
	Vector2i(1920, 1200), Vector2i(2560, 1440), Vector2i(3840, 2160)]


## The sizes that fit on the screen (get_resolutions: the display's modes).
static func window_sizes() -> Array:
	var screen := DisplayServer.screen_get_size()
	var out := COMMON_SIZES.filter(func(s): return screen.x <= 0 or (s.x <= screen.x and s.y <= screen.y))
	var saved := resolution()
	if not saved in out:
		out.append(saved)
	out.sort_custom(func(a, b): return a.x < b.x or (a.x == b.x and a.y < b.y))
	return out


static func resolution() -> Vector2i:
	var cfg := ConfigFile.new()
	cfg.load(Audio.SETTINGS)
	var parts := str(cfg.get_value("fife", "ScreenResolution", "%dx%d" % [DEFAULT_SIZE.x, DEFAULT_SIZE.y])).split("x")
	if parts.size() != 2:
		return DEFAULT_SIZE
	return Vector2i(int(parts[0]), int(parts[1]))


## The window in that size, in the middle of the screen (not in full screen).
static func set_window_size(s: Vector2i) -> void:
	if DisplayServer.get_name() == "headless" or is_fullscreen():
		return
	DisplayServer.window_set_size(s)
	var screen := DisplayServer.screen_get_usable_rect()
	DisplayServer.window_set_position(screen.position + (screen.size - s) / 2)


const DEFAULT_AUTOSAVE_INTERVAL := 10.0  # settings-template.xml AutosaveInterval
const DEFAULT_AUTOSAVE_COUNT := 10.0     # AutosaveMaxCount
const DEFAULT_QUICKSAVE_COUNT := 10.0    # QuicksaveMaxCount


static var _autosave := []  # the saved values, read once


static func save_autosave(interval: float, count: float, quick: float) -> void:
	var cfg := ConfigFile.new()
	cfg.load(Audio.SETTINGS)
	cfg.set_value("uh", "AutosaveInterval", interval)
	cfg.set_value("uh", "AutosaveMaxCount", count)
	cfg.set_value("uh", "QuicksaveMaxCount", quick)
	cfg.save(Audio.SETTINGS)
	_autosave = [interval, int(count), int(quick)]


## [minutes between autosaves (0: none), autosaves kept, quicksaves kept].
static func autosave_settings() -> Array:
	if _autosave.is_empty():
		var cfg := ConfigFile.new()
		cfg.load(Audio.SETTINGS)
		_autosave = [float(cfg.get_value("uh", "AutosaveInterval", DEFAULT_AUTOSAVE_INTERVAL)),
			int(cfg.get_value("uh", "AutosaveMaxCount", DEFAULT_AUTOSAVE_COUNT)),
			int(cfg.get_value("uh", "QuicksaveMaxCount", DEFAULT_QUICKSAVE_COUNT))]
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


## Until the player chooses in the settings: full screen, but a window for a game started with
## options (tests and pictures ask for a size of their own).
static func fullscreen_by_default() -> bool:
	return OS.get_cmdline_user_args().is_empty()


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


## FrameLimit (not for the headless tests).
static func apply_frame_limit(limit := int(option("FrameLimit"))) -> void:
	Engine.max_fps = 0 if DisplayServer.get_name() == "headless" else limit


# --- the interface size (UIScale, the port's own) ------------------------------------------

const UI_SCALES := [0, 100, 125, 150, 200]  # percent; 0: automatic, from the window's size
const UI_STEPS := [1.0, 1.25, 1.5, 2.0]
const UI_FULL := Vector2(1600, 1080)  # automatic: the largest size that leaves this much room
const UI_LEAST := Vector2(1280, 720)  # a chosen size never leaves less (the dialogs need it)
## Whether the size is offered in the settings (false: the interface stays at 100 %, --uiscale
## still tries it), for a time when too few of its pictures are drawn at 2x.
const UI_SCALE_SHOWN := true
static var _scale_hooked := false
static var _scale_choice := 0  # the size in use (a dialog's choice before it is saved)
static var _scaling := false  # setting the factor resizes the window's content: not again


## A scrolled list as high as a whole number of its rows, at most height (no row cut in half
## at the bottom).
static func _whole_rows(scroll: ScrollContainer, rows: VBoxContainer, height: float) -> void:
	var snap := func():
		if not rows.is_inside_tree() or rows.get_child_count() == 0:
			return
		var row := (rows.get_child(0) as Control).get_combined_minimum_size().y
		var gap := float(rows.get_theme_constant("separation"))
		if row <= 0.0:
			return
		var n := maxi(1, floori((height + gap) / (row + gap)))
		scroll.custom_minimum_size.y = n * (row + gap) - gap
	rows.resized.connect(snap)
	snap.call_deferred()


static func _largest(window: Vector2i, room: Vector2) -> float:
	var best := 1.0
	for f in UI_STEPS:
		if window.x / f >= room.x and window.y / f >= room.y:
			best = f
	return best


## Automatic: 100 % up to Full HD, 125 % at 2560x1440, 150 % at 2880x1800, 200 % at 4K.
static func auto_ui_scale(window: Vector2i) -> float:
	return _largest(window, UI_FULL)


## The largest size the window has room for (a 1920x1080 window: 150 %).
static func largest_ui_scale(window: Vector2i) -> float:
	return _largest(window, UI_LEAST)


## The window's content scale: menus, panels, text and the world grow by it; the camera
## takes the world back (main.gd view_zoom). Again whenever the window changes its size.
static func apply_ui_scale(choice := -1) -> void:
	if choice < 0:  # the saved size
		choice = int(option("UIScale")) if UI_SCALE_SHOWN else 100
	_scale_choice = choice
	var root := (Engine.get_main_loop() as SceneTree).root
	if not _scale_hooked:
		_scale_hooked = true
		root.size_changed.connect(func(): _rescale())
	_rescale()


static func _rescale() -> void:
	if _scaling:
		return
	var root := (Engine.get_main_loop() as SceneTree).root
	var window := Vector2i(root.size)
	var f := auto_ui_scale(window) if _scale_choice <= 0 else minf(_scale_choice / 100.0, largest_ui_scale(window))
	if is_equal_approx(f, root.content_scale_factor):
		return
	var old := root.content_scale_factor
	_scaling = true
	root.content_scale_factor = f
	# text at a size between whole ones (125 %, 150 %): its letters drawn at the next whole size
	# and made smaller; drawn at 1.25 the engine cut off the bottom of some (Hotkeys, Music)
	root.oversampling_override = 0.0 if is_equal_approx(f, roundf(f)) else ceilf(f)
	_scaling = false
	root.get_tree().call_group("ui_scale", "ui_scale_changed", old, f)
	preload("res://scripts/cursors.gd").rescale()
	MenuTheme.refresh()  # the theme's pictures at the new size


## At the start (menu, or a game started with options): the saved window mode and frame limit.
static func apply_display() -> void:
	apply_frame_limit()
	apply_ui_scale()
	var cfg := ConfigFile.new()
	cfg.load(Audio.SETTINGS)
	set_window_size(resolution())
	set_fullscreen(bool(cfg.get_value("fife", "FullScreen", fullscreen_by_default())))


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
