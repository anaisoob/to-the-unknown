extends RefCounted
## "New game - Singleplayer" (the fork's horizons/gui/modules/singleplayermenu.py) with its
## free play page (FreeMapsWidget, sp_free_maps.xml): the maps (the development ones
## hidden), the recommended number of players, a preview of the map and the game settings
## (GameSettingsWidget, game_settings.xml), which are saved as soon as they change.
## Laid out anew (the fork's window was crowded): the kinds of game as tabs over the map,
## and beside it, past a rule, the player's name and colour (PlayerDataSelection,
## playerdataselection.xml) and the settings in two groups, the opponents and the world.
## The number of AI players (AIDataSelection, setting AIPlayers). The scenario page is
## ScenarioMapWidget (_scenario_page).

const Dialogs := preload("res://scripts/dialogs.gd")
const Settings := preload("res://scripts/settings.gd")
const DENSITY_STEPS := [0.5, 0.7, 1.0, 1.4, 2.0]   # resource_density_slider steps
const PREVIEW_SIZE := Vector2i(128, 128)            # map_preview_minimap
const ISLAND := Color8(137, 117, 87)                # Minimap.COLORS
const WATER := Color8(198, 188, 165)
# settings-template.xml
const DEFAULTS := {"MapResourceDensity": 2.0, "MapSettingsFreeTraderEnabled": true,
	"MapSettingsPirateEnabled": true, "MapSettingsDisastersEnabled": true, "MapSettingsUnexplored": true,
	"Nickname": "Unnamed Traveler", "ColorID": 1, "AIPlayers": 1, "AIDifficulty": 3,
	"NewGameMode": "scenario"}
const MAX_PLAYER_COUNT := 8  # MULTIPLAYER.MAX_PLAYER_COUNT
const DEFAULT_NAME := "Unnamed Traveler"
const RandomMap := preload("res://scripts/randommap.gd")
const MenuTheme := preload("res://scripts/menutheme.gd")
## The seed explained to a player (the fork's "String to initialize random number generator with")
const SEED_TIP := "The map's code: the same code always makes the same map.\nRoll the die or click the map for another one."
const Scenario := preload("res://scripts/scenario.gd")
const Maps := preload("res://scripts/maps.gd")
# RandomMapWidget (sp_random.xml): [parameter, label, setting, steps, default step value]
# (the settings' defaults 2.0 / 3.0 are step indices in the fork: 150, 50, 50, 50, 20)
const RANDOM_PARAMS := [
	["map_size", "Map size:", "RandomMapSize", [50, 100, 150, 200, 250], 150],
	["water_percent", "Water:", "RandomMapWaterPercent", [20, 30, 40, 50, 60, 70, 80], 50],
	["max_island_size", "Max island size:", "RandomMapMaxIslandSize", [30, 40, 50, 60, 70, 80], 50],
	["preferred_island_size", "Preferred island size:", "RandomMapPreferredIslandSize", [30, 40, 50, 60, 70, 80], 50],
	["island_size_deviation", "Island size deviation:", "RandomMapIslandSizeDeviation", [5, 10, 20, 30, 40], 20],
]


static func setting(name: String, default = null):
	var cfg := ConfigFile.new()
	cfg.load(Audio.SETTINGS)
	# the unexplored map is on by default since 2026-12-27 (his wish): switched on once for
	# those who played before too; whoever turns it off afterwards keeps it off
	if name == "MapSettingsUnexplored" and not cfg.get_value("uh", "UnexploredDefaultOn", false):
		cfg.set_value("uh", name, true)
		cfg.set_value("uh", "UnexploredDefaultOn", true)
		cfg.save(Audio.SETTINGS)
	return cfg.get_value("uh", name, DEFAULTS[name] if default == null else default)


static func save_setting(name: String, value) -> void:
	var cfg := ConfigFile.new()
	cfg.load(Audio.SETTINGS)
	cfg.set_value("uh", name, value)
	cfg.save(Audio.SETTINGS)


## The maps a player may choose, in file name order (SavegameManager.get_maps).
static func playable_maps() -> Array:
	var world: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://gen/world.json"))
	# the player's own first: get_maps sorts the paths, and the user's directory is an absolute one
	return Maps.user_maps() + world.maps.filter(func(m): return not m.hidden)


## get_max_recommended_players: a map's "4" or "4-6" (the upper end); 0: it does not say.
static func max_players(map: Dictionary) -> int:
	return int(str(map.players).get_slice("-", str(map.players).get_slice_count("-") - 1))


const PAGE_HEIGHT := 340   # the map page: the same for the three kinds of game (no jumping)
const BIG_PREVIEW := Vector2i(264, 264)   # about as large as the list of maps beside it


## on_start gets the choices: {map, seed, density, trader, pirates, disasters}.
static func open(parent: Node, on_start: Callable, title := "New game - Singleplayer") -> void:
	var m := Dialogs.modal(parent, title, 1080, "book")
	var layer: CanvasLayer = m[0]
	var box: VBoxContainer = m[1]
	var maps := playable_maps()
	var world: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://gen/world.json"))
	var single := not title.contains("Multiplayer")  # scenarios are games of one player
	# two columns: left the kind of game and its map, right the players (you, the opponents)
	# and the world, a rule between them
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 22)
	box.add_child(columns)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 12)
	columns.add_child(left)
	columns.add_child(_column_rule())
	var side := VBoxContainer.new()
	side.add_theme_constant_override("separation", 14)
	side.custom_minimum_size = Vector2(330, 0)
	columns.add_child(side)
	side.add_child(_group_head("You"))
	var player_box := VBoxContainer.new()
	player_box.add_theme_constant_override("separation", 10)
	side.add_child(player_box)
	var player := _player_line(player_box, world.get("player_colors", []))
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	left.add_child(tabs)
	var group := ButtonGroup.new()
	var mode_scenario := _tab(tabs, "Scenario", group)
	var mode_random := _tab(tabs, "Random map", group)
	var mode_free := _tab(tabs, "Free play", group)
	mode_scenario.visible = single
	var pages := Control.new()
	pages.custom_minimum_size = Vector2(610, PAGE_HEIGHT)
	left.add_child(pages)
	var free_box := HBoxContainer.new()
	free_box.add_theme_constant_override("separation", 24)
	free_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	pages.add_child(free_box)
	var random := _random_page(pages, world.get("ground_sets", {}))
	random.box.visible = false
	var random_veil := _veil(random.preview)
	var scenario := _scenario_page(pages)
	scenario.box.visible = false
	var list := ItemList.new()
	list.custom_minimum_size = Vector2(300, PAGE_HEIGHT)
	Dialogs.whole_rows(list, PAGE_HEIGHT)
	list.focus_mode = Control.FOCUS_NONE
	for e in maps:
		list.add_item(Maps.title(str(e.name)))
	free_box.add_child(list)
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 10)
	free_box.add_child(right)
	var preview := TextureRect.new()
	preview.custom_minimum_size = Vector2(BIG_PREVIEW)
	preview.stretch_mode = TextureRect.STRETCH_KEEP
	right.add_child(preview)
	var veils := [_veil(preview)]  # the unexplored map: the preview hidden under old paper
	var players := Dialogs.label("", 16)
	players.custom_minimum_size = Vector2(240, 0)
	right.add_child(players)
	# util.too_many_players_text: more players than the map is made for
	var too_many := Dialogs.label("", 15)
	too_many.custom_minimum_size = Vector2(240, 0)
	right.add_child(too_many)
	var show_map := func(i: int):
		players.text = Lang.t("Recommended number of players: {number}", {"number": maps[i].players})
		preview.texture = ImageTexture.create_from_image(preview_image(str(maps[i].name), BIG_PREVIEW))
	list.item_selected.connect(show_map)
	if not maps.is_empty():  # select the first entry
		list.select(0)
		show_map.call(0)

	# Game settings (not for a scenario: it has its own): the opponents and the world
	var opponents := _group("Opponents")
	var ai_count := OptionButton.new()
	for n in MAX_PLAYER_COUNT:
		ai_count.add_item(str(n))
	ai_count.focus_mode = Control.FOCUS_NONE
	ai_count.select(clampi(int(setting("AIPlayers")), 0, MAX_PLAYER_COUNT - 1))
	_row(opponents, "AI players:", ai_count)
	var warn := func():
		var picked := list.get_selected_items()
		var n: int = ai_count.selected + 1
		var most: int = max_players(maps[picked[0]]) if not picked.is_empty() else 0
		too_many.text = "" if most <= 0 or n <= most else \
				Lang.t("This map is too small for {players} players: there is not enough land for everyone.", {"players": n})
	ai_count.item_selected.connect(func(i):
		save_setting("AIPlayers", i)
		warn.call())
	# the port's own: how strong the AI players are (scripts/ai/difficulty.gd)
	var ai_diff := OptionButton.new()
	# the ids are the saved setting (0-2 from before Very easy), the order is the list's
	for t in [["Very easy", 3], ["Easy", 0], ["Standard", 1], ["Hard", 2]]:
		ai_diff.add_item(t[0], t[1])
	ai_diff.focus_mode = Control.FOCUS_NONE
	ai_diff.select(maxi(0, ai_diff.get_item_index(clampi(int(setting("AIDifficulty")), 0, 3))))
	ai_diff.item_selected.connect(func(i): save_setting("AIDifficulty", ai_diff.get_item_id(i)))
	ai_diff.tooltip_text = "Very easy: it stays a little behind you. Easy: it builds at its own pace. Neither ever starts a war; they fight back when attacked. Standard: it keeps pace with you. Hard: it plays as well as it can."
	_row(opponents, "AI difficulty:", ai_diff)
	# SingleplayerMenu._update_map_infos: a map sets the AI players to its players - 1
	var by_map := func(i: int):
		if max_players(maps[i]) > 0:
			var n := clampi(max_players(maps[i]) - 1, 0, MAX_PLAYER_COUNT - 1)
			ai_count.select(n)
			save_setting("AIPlayers", n)
		warn.call()
	list.item_selected.connect(by_map)
	if not maps.is_empty() and not list.get_selected_items().is_empty():  # the map selected at the start
		by_map.call(list.get_selected_items()[0])
	var world_box := _group("World")
	var density := float(setting("MapResourceDensity"))
	var step := DENSITY_STEPS.find(density)
	if step < 0:
		step = DENSITY_STEPS.size() - 1
	var slider_row := HBoxContainer.new()
	slider_row.add_theme_constant_override("separation", 10)
	var slider := HSlider.new()
	slider.min_value = 0
	slider.max_value = DENSITY_STEPS.size() - 1
	slider.step = 1
	slider.value = step
	slider.custom_minimum_size = Vector2(110, 20)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.focus_mode = Control.FOCUS_NONE
	slider_row.add_child(slider)
	var density_text := Dialogs.label("", 16)
	density_text.autowrap_mode = TextServer.AUTOWRAP_OFF
	slider_row.add_child(density_text)
	var show_density := func(v: float): density_text.text = "%sx" % _density_text(DENSITY_STEPS[int(v)])
	show_density.call(slider.value)
	slider.value_changed.connect(show_density)
	slider.value_changed.connect(func(v: float):
		save_setting("MapResourceDensity", DENSITY_STEPS[int(v)]))
	_row(world_box, "Resource density:", slider_row)
	var checks := {}
	for e in [["pirates", "Pirates", "MapSettingsPirateEnabled", opponents],
			["trader", "Free Trader", "MapSettingsFreeTraderEnabled", world_box],
			["disasters", "Disasters", "MapSettingsDisastersEnabled", world_box],
			["unexplored", "Unexplored map", "MapSettingsUnexplored", world_box]]:
		var c := CheckBox.new()
		c.button_pressed = bool(setting(e[2]))
		c.focus_mode = Control.FOCUS_NONE
		Settings.style_check(c)
		_row(e[3], e[1], c)
		var name: String = e[2]
		c.toggled.connect(func(on: bool): save_setting(name, on))
		checks[e[0]] = c
	checks.unexplored.tooltip_text = "At the start only the sea round your ship is known: sail out to find the islands and the other players."
	veils.append(random_veil)
	for v in veils:
		v.visible = checks.unexplored.button_pressed
	checks.unexplored.toggled.connect(func(on: bool):  # ticked again: hidden again
		for v in veils:
			v.visible = on)
	# without the Free Trader the AI must make its own tools: one with no iron stays small, the
	# easier levels (the original game's AI, which buys them) may stall; the note keeps its
	# place, so the window does not change size
	var trader_note := Dialogs.label("Without the Free Trader the AI players must make their own tools: those with no iron on their islands stay small, and the easier levels may stop growing.", 15)
	trader_note.theme_type_variation = "Small"
	trader_note.custom_minimum_size = Vector2(300, 0)
	world_box.add_child(trader_note)
	var show_note := func(_x = null):
		var shown: bool = not checks.trader.button_pressed and ai_count.selected > 0
		trader_note.self_modulate.a = 1.0 if shown else 0.0
	checks.trader.toggled.connect(show_note)
	ai_count.item_selected.connect(show_note)
	list.item_selected.connect(show_note)  # (a map sets the number of AI players)
	show_note.call()
	var settings := VBoxContainer.new()
	settings.add_theme_constant_override("separation", 18)
	settings.add_child(opponents)
	settings.add_child(world_box)
	# a scenario brings its own settings: a line in their place, the window keeps its size
	var settings_place := Control.new()
	settings_place.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	settings_place.add_child(settings)
	var scenario_note := Dialogs.label("A scenario brings its own opponents and world.", 16)
	scenario_note.theme_type_variation = "Small"
	scenario_note.custom_minimum_size = Vector2(300, 0)
	settings_place.add_child(scenario_note)
	side.add_child(settings_place)
	settings_place.custom_minimum_size = settings.get_combined_minimum_size()


	var show_mode := func():
		random.box.visible = mode_random.button_pressed
		free_box.visible = mode_free.button_pressed
		scenario.box.visible = mode_scenario.button_pressed
		settings.visible = not mode_scenario.button_pressed
		scenario_note.visible = mode_scenario.button_pressed
		if mode_random.button_pressed:
			random.update.call()
	for b in [mode_scenario, mode_random, mode_free]:
		b.toggled.connect(func(_on): show_mode.call())
	# The page shown first: the one the player chose last time. On the very first game that is
	# the scenarios with Tutorial 1 picked (tutorials first), so a new player starts there.
	# (The fork always opens on the scenarios.) Multiplayer has no scenarios: free play.
	var mode_buttons := {"scenario": mode_scenario, "random": mode_random, "free": mode_free}
	var first: String = setting("NewGameMode") if single else "free"
	(mode_buttons.get(first, mode_free) as Button).button_pressed = true
	if not (mode_buttons.get(first, mode_free) as Button).visible:
		mode_free.button_pressed = true
	show_mode.call()
	if single:
		for key in mode_buttons:
			var b: Button = mode_buttons[key]
			b.toggled.connect(func(on: bool):
				if on:
					save_setting("NewGameMode", key))

	var buttons := Dialogs._buttons(box)
	var save_player := func():  # PlayerDataSelection.save_settings (SingleplayerMenu.hide)
		var typed: String = player.name_field.text.strip_edges()
		if typed != "":
			save_setting("Nickname", typed)
		save_setting("ColorID", int(player.color[0]))
	Dialogs.cancel_button(buttons, "Exit to main menu", func():
		save_player.call()
		layer.queue_free())

	var start := func():
		var picked := list.get_selected_items()
		if picked.is_empty() and mode_free.button_pressed:
			return
		if mode_scenario.button_pressed and scenario.file.call() == "":
			return
		var name: String = player.name_field.text.strip_edges()
		if name == "":  # SingleplayerMenu.act
			Dialogs.popup(parent, "Invalid player name", "You entered an invalid playername.")
			return
		save_player.call()
		layer.queue_free()
		if mode_scenario.button_pressed:  # StartGameOptions.create_start_scenario: the defaults
			var file: String = scenario.file.call()
			var fixed := Scenario.fixed_seed(file)  # (the tutorials: always the same island)
			on_start.call({"map": Scenario.map_of(file), "scenario": file, "seed": fixed if fixed >= 0 else randi() % 1000000000,
				"player_name": name, "color_id": int(player.color[0]), "density": 1.0, "trader": true,
				"pirates": true, "disasters": true, "ai_players": 0, "ai_difficulty": "easy"})
			return
		var map_name: String = random.map_id.call() if mode_random.button_pressed else str(maps[picked[0]].name)
		on_start.call({"map": map_name, "seed": randi() % 1000000000,
			"player_name": name, "color_id": int(player.color[0]),
			"density": DENSITY_STEPS[int(slider.value)], "trader": checks.trader.button_pressed,
			"pirates": checks.pirates.button_pressed, "disasters": checks.disasters.button_pressed,
			"unexplored": checks.unexplored.button_pressed,
			"ai_players": ai_count.selected, "ai_difficulty": ["easy", "standard", "hard", "very_easy"][ai_diff.get_selected_id()]})
	Dialogs.ok_button(buttons, "Start game", start)
	player.name_field.text_submitted.connect(func(_t): start.call())
	list.item_activated.connect(func(_i): start.call())


## The line between the two columns: the dialogs' rule (hr.png, fading at both ends) upright,
## from the middle almost to the top and bottom.
static func _column_rule() -> Control:
	var img: Image = (load("res://gen/gui/hr.png") as Texture2D).get_image()
	img.rotate_90(CLOCKWISE)
	var rule := TextureRect.new()
	rule.texture = ImageTexture.create_from_image(img)
	rule.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rule.stretch_mode = TextureRect.STRETCH_SCALE
	rule.custom_minimum_size = Vector2(img.get_width(), 0)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_bottom", 24)
	margin.add_child(rule)
	return margin


## A kind of game as a tab: a flat button that stays marked while chosen.
static func _tab(parent: Control, text: String, group: ButtonGroup) -> Button:
	var b := Button.new()
	b.text = text
	b.toggle_mode = true
	b.button_group = group
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 21)
	b.custom_minimum_size = Vector2(150, 40)
	parent.add_child(b)
	return b


## A group of settings: its headline, then rows of a label and its control.
static func _group(text: String) -> VBoxContainer:
	var g := VBoxContainer.new()
	g.add_theme_constant_override("separation", 6)
	g.add_child(_group_head(text))
	var grid := GridContainer.new()
	grid.name = "Rows"
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 8)
	g.add_child(grid)
	return g


static func _group_head(text: String) -> Label:
	var h := Dialogs.label(text, 20)
	h.autowrap_mode = TextServer.AUTOWRAP_OFF
	return h


static func _row(group: VBoxContainer, text: String, control: Control) -> void:
	var grid: GridContainer = group.get_node("Rows")
	var l := Dialogs.label(text, 17)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.custom_minimum_size = Vector2(150, 0)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	grid.add_child(l)
	control.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	grid.add_child(control)


## The player's name and colour in one line: the colour is one swatch that opens the
## 14 colours (the lobby keeps _player_data). Returns {"name_field", "color": [id]}.
static func _player_line(row: VBoxContainer, colors: Array) -> Dictionary:
	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 10)
	row.add_child(name_row)
	var nl := Dialogs.label("Player name:", 17)
	nl.autowrap_mode = TextServer.AUTOWRAP_OFF
	nl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	name_row.add_child(nl)
	var field := LineEdit.new()
	field.text = str(setting("Nickname"))
	field.custom_minimum_size = Vector2(200, 0)
	field.max_length = 40
	field.gui_input.connect(func(ev: InputEvent):  # a click clears the default name
		if ev is InputEventMouseButton and ev.pressed and field.text == DEFAULT_NAME:
			field.text = "")
	name_row.add_child(field)
	var colour_row := HBoxContainer.new()
	colour_row.add_theme_constant_override("separation", 10)
	row.add_child(colour_row)
	var cl := Dialogs.label("Color:", 17)
	cl.autowrap_mode = TextServer.AUTOWRAP_OFF
	cl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	colour_row.add_child(cl)
	var swatch := Button.new()
	swatch.custom_minimum_size = Vector2(44, 30)
	swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	swatch.focus_mode = Control.FOCUS_NONE
	swatch.tooltip_text = "Choose your color"
	colour_row.add_child(swatch)
	var popup := PopupPanel.new()
	var pst := StyleBoxFlat.new()
	pst.bg_color = Color8(30, 37, 42) if MenuTheme.dark() else Color8(240, 234, 220)
	pst.border_color = MenuTheme.colour()
	pst.set_border_width_all(1)
	pst.set_content_margin_all(8)
	popup.add_theme_stylebox_override("panel", pst)
	swatch.add_child(popup)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	popup.add_child(grid)
	var picked := [int(setting("ColorID"))]
	var show := func(id: int):  # set_color (an unknown id becomes 1)
		var c = null
		for e in colors:
			if int(e.id) == id:
				c = e
		if c == null:
			c = colors[0] if not colors.is_empty() else {"id": 1, "rgb": [1.0, 0.04, 0.04]}
		picked[0] = int(c.id)
		var st := StyleBoxFlat.new()
		st.bg_color = Color(c.rgb[0], c.rgb[1], c.rgb[2])
		st.set_border_width_all(2)
		st.border_color = MenuTheme.colour()
		for state in ["normal", "hover", "pressed", "focus"]:
			swatch.add_theme_stylebox_override(state, st)
	for e in colors:
		var b := Button.new()
		b.custom_minimum_size = Vector2(28, 28)
		b.focus_mode = Control.FOCUS_NONE
		b.tooltip_text = str(e.name)
		var st := StyleBoxFlat.new()
		st.bg_color = Color(e.rgb[0], e.rgb[1], e.rgb[2])
		var hover := st.duplicate()
		hover.set_border_width_all(2)
		hover.border_color = MenuTheme.colour()
		for state in ["normal", "pressed", "focus"]:
			b.add_theme_stylebox_override(state, st)
		b.add_theme_stylebox_override("hover", hover)
		var id: int = int(e.id)
		b.pressed.connect(func():
			show.call(id)
			popup.hide())
		grid.add_child(b)
	swatch.pressed.connect(func():
		var r := swatch.get_global_rect()
		popup.popup(Rect2i(Vector2i(r.position + Vector2(0, r.size.y + 4)), Vector2i.ZERO)))
	show.call(picked[0])
	return {"name_field": field, "color": picked, "swatch": swatch}


## 0.5 -> "0.5", 1.0 -> "1", as Python prints the step values.
static func _density_text(d: float) -> String:
	return str(int(d)) if d == floorf(d) else str(d)


## The map preview (Minimap with preview=True, use_rotation=False): every pixel of the
## square takes the colour of the map cell under it, island or water.
static func preview_image(map_name: String, size := PREVIEW_SIZE) -> Image:
	var d := Maps.read(map_name, {}) if not map_name.begins_with("random:") else {}
	if d.is_empty():
		var img := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
		img.fill(WATER)
		return img
	return preview_of(d, size)


static func preview_of(d: Dictionary, size := PREVIEW_SIZE) -> Image:
	var img := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	var land := {}
	for g in d.ground:
		if int(g[2]) > 0:  # tile.id <= 0 is water
			land[Vector2i(int(g[0]), int(g[1]))] = true
	var b: Array = d.bounds
	var dims := Vector2(float(b[2]) - float(b[0]), float(b[3]) - float(b[1]))
	var center := Vector2(float(b[0]), float(b[1])) + dims / 2
	var ratio := Vector2(size) / dims
	for x in size.x:
		for y in size.y:
			var c := (Vector2(x, y) - Vector2(size) / 2) / ratio + center
			var p := Vector2i(int(c.x), int(c.y))  # python int(): towards zero
			img.set_pixel(x, y, ISLAND if land.has(p) else WATER)
	return img


## PlayerDataSelection: "Player name:" and "Color:" (the chosen one large, the 14 colours
## in rows of five). Returns {"name_field", "color": [id]}.
## name / color: shown instead of the saved settings (the lobby's change of name and colour).
static func _player_data(box: VBoxContainer, colors: Array, name := "", color := -1) -> Dictionary:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	box.add_child(row)
	var left := VBoxContainer.new()
	row.add_child(left)
	left.add_child(Dialogs.label("Player name:", 18))
	var field := LineEdit.new()
	field.text = name if name != "" else str(setting("Nickname"))
	field.custom_minimum_size = Vector2(240, 0)
	field.max_length = 40
	field.gui_input.connect(func(ev: InputEvent):  # a click clears the default name
		if ev is InputEventMouseButton and ev.pressed and field.text == DEFAULT_NAME:
			field.text = "")
	left.add_child(field)
	var right := VBoxContainer.new()
	row.add_child(right)
	right.add_child(Dialogs.label("Color:", 18))
	var colours := HBoxContainer.new()
	colours.add_theme_constant_override("separation", 12)
	right.add_child(colours)
	var chosen := Panel.new()  # selectedcolor
	chosen.custom_minimum_size = Vector2(50, 50)
	chosen.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	colours.add_child(chosen)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	colours.add_child(grid)
	var picked := [color if color >= 0 else int(setting("ColorID"))]
	var show := func(id: int):  # set_color (an unknown id becomes 1)
		var c = null
		for e in colors:
			if int(e.id) == id:
				c = e
		if c == null:
			c = colors[0] if not colors.is_empty() else {"id": 1, "rgb": [1.0, 0.04, 0.04]}
		picked[0] = int(c.id)
		var st := StyleBoxFlat.new()
		st.bg_color = Color(c.rgb[0], c.rgb[1], c.rgb[2])
		st.set_border_width_all(2)
		st.border_color = MenuTheme.colour()
		chosen.add_theme_stylebox_override("panel", st)
	for e in colors:
		var b := Button.new()
		b.custom_minimum_size = Vector2(20, 20)
		b.focus_mode = Control.FOCUS_NONE
		b.tooltip_text = str(e.name)
		var st := StyleBoxFlat.new()
		st.bg_color = Color(e.rgb[0], e.rgb[1], e.rgb[2])
		var hover := st.duplicate()
		hover.set_border_width_all(2)
		hover.border_color = MenuTheme.colour()
		for state in ["normal", "pressed", "focus"]:
			b.add_theme_stylebox_override(state, st)
		b.add_theme_stylebox_override("hover", hover)
		var id: int = int(e.id)
		b.pressed.connect(func(): show.call(id))
		grid.add_child(b)
	show.call(picked[0])
	return {"name_field": field, "color": picked}


## ScenarioMapWidget (sp_scenario.xml): the scenarios, tutorials first; the language of the
## one chosen (the game's own if it has it, else English); its author, difficulty and
## description. file: the chosen scenario's file ("" if none).
static func _scenario_page(parent: Control) -> Dictionary:
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	parent.add_child(box)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	box.add_child(row)
	var all := Scenario.index()
	var list := ItemList.new()
	list.custom_minimum_size = Vector2(300, PAGE_HEIGHT)
	Dialogs.whole_rows(list, PAGE_HEIGHT)
	list.focus_mode = Control.FOCUS_NONE
	for e in all:
		list.add_item(str(e.display))
	row.add_child(list)
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 8)
	right.custom_minimum_size = Vector2(280, 0)
	row.add_child(right)
	var lang_row := HBoxContainer.new()
	var lang_label := Dialogs.label("Select a language:", 16)
	lang_label.autowrap_mode = TextServer.AUTOWRAP_OFF  # in a row it would be squeezed to one word a line
	lang_row.add_child(lang_label)
	var langs := OptionButton.new()
	langs.focus_mode = Control.FOCUS_NONE
	langs.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED  # the languages' own names
	lang_row.add_child(langs)
	right.add_child(lang_row)
	var info := Dialogs.label("", 15)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.custom_minimum_size = Vector2(280, 0)
	right.add_child(info)
	const NAMES := {"en": "English", "de": "Deutsch"}
	var codes := []
	var show_lang := func():
		var picked := list.get_selected_items()
		if picked.is_empty() or langs.selected < 0:
			info.text = ""
			return
		var m: Dictionary = all[picked[0]].langs[codes[langs.selected]]
		info.text = "\n".join([Lang.t("Author: {author}", {"author": m.author}),
			Lang.t("Difficulty: {difficulty}", {"difficulty": m.difficulty}),
			Lang.t("Description: {desc}", {"desc": str(m.description).strip_edges()})])
	var show := func(i: int):
		# the language shown first: the one picked before, else the game's
		var before: String = codes[langs.selected] if langs.selected >= 0 and langs.selected < codes.size() else Lang.code
		codes.clear()
		langs.clear()
		for code in all[i].langs:
			codes.append(code)
			langs.add_item(str(NAMES.get(code, code)))
		var pick := codes.find(before)
		langs.select(pick if pick >= 0 else maxi(0, codes.find("en")))
		show_lang.call()
	list.item_selected.connect(show)
	langs.item_selected.connect(func(_i): show_lang.call())
	if not all.is_empty():
		list.select(0)
		show.call(0)
	var file := func() -> String:
		var picked := list.get_selected_items()
		if picked.is_empty() or langs.selected < 0:
			return ""
		return str(all[picked[0]].langs[codes[langs.selected]].file)
	return {"box": box, "file": file}


static func _radio(parent: Control, text: String, group: ButtonGroup) -> CheckBox:
	var c := CheckBox.new()
	c.text = text
	c.button_group = group
	c.focus_mode = Control.FOCUS_NONE
	parent.add_child(c)
	return c


## RandomMapWidget: seed, the five map parameters (each remembered), the preview (a click
## on it: another seed). Returns {box, update, map_id}.
static func _random_page(parent: Control, sets: Dictionary) -> Dictionary:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 24)
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	parent.add_child(box)
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(320, 0)
	box.add_child(left)
	left.add_child(Dialogs.label("Map settings:", 20))
	var seed_row := HBoxContainer.new()
	left.add_child(seed_row)
	var sl := Dialogs.label("Seed:", 18)
	sl.custom_minimum_size = Vector2(80, 0)
	sl.tooltip_text = SEED_TIP
	sl.mouse_filter = Control.MOUSE_FILTER_PASS
	seed_row.add_child(sl)
	var seed_field := LineEdit.new()
	seed_field.custom_minimum_size = Vector2(200, 0)
	seed_field.text = new_seed()
	seed_field.tooltip_text = SEED_TIP
	seed_row.add_child(seed_field)
	var dice := MenuTheme.dice_button("Another random map")
	seed_row.add_child(dice)
	var values := {}
	var sliders := []
	for e in RANDOM_PARAMS:
		var steps: Array = e[3]
		var value := int(float(setting(e[2], e[4])))
		var index := steps.find(value)
		if index < 0:
			index = steps.find(e[4])
		values[e[0]] = steps[index]
		var row := HBoxContainer.new()
		left.add_child(row)
		var l := Dialogs.label("", 18)
		l.custom_minimum_size = Vector2(200, 0)
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
		row.add_child(l)
		var s := HSlider.new()
		s.min_value = 0
		s.max_value = steps.size() - 1
		s.step = 1
		s.value = index
		s.custom_minimum_size = Vector2(120, 20)
		s.focus_mode = Control.FOCUS_NONE
		row.add_child(s)
		var text: String = e[1]
		var param: String = e[0]
		var key: String = e[2]
		l.text = "%s %d" % [text, steps[index]]
		sliders.append([e, s])
		s.value_changed.connect(func(v: float):
			values[param] = steps[int(v)]
			save_setting(key, steps[int(v)])
			l.text = "%s %d" % [text, steps[int(v)]])
	var right := VBoxContainer.new()
	box.add_child(right)
	var preview := TextureRect.new()
	preview.custom_minimum_size = Vector2(BIG_PREVIEW)
	preview.stretch_mode = TextureRect.STRETCH_KEEP
	preview.tooltip_text = "Click to generate a different random map"
	right.add_child(preview)
	var status := Dialogs.label("", 15)
	right.add_child(status)
	var map_id := func() -> String: return RandomMap.map_id(seed_field.text, values)
	var shown := [""]
	var update := func():  # _update_map_preview: only when something changed
		var id: String = map_id.call()
		if id == shown[0] or not box.is_visible_in_tree():
			return
		shown[0] = id
		preview.texture = ImageTexture.create_from_image(preview_of(RandomMap.make(id, sets), BIG_PREVIEW))
	seed_field.text_changed.connect(func(_t): update.call())
	for e in sliders:
		e[1].value_changed.connect(func(_v): update.call())
	var reroll := func():
		seed_field.text = new_seed()
		update.call()
	preview.gui_input.connect(func(ev: InputEvent):  # _on_preview_click: another seed
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			reroll.call())
	dice.pressed.connect(reroll)
	return {"box": box, "update": update, "map_id": map_id, "preview": preview}


## The unexplored map: old paper over a map preview, so the new game does not show its islands;
## a click on it shows the map after all (until the box is ticked again).
static func _veil(preview: TextureRect) -> Control:
	var veil := TextureRect.new()
	veil.texture = ImageTexture.create_from_image(preload("res://scripts/paper.gd").image(BIG_PREVIEW))
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_STOP
	veil.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	veil.tooltip_text = "Click to see the map anyway."
	veil.visible = false
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.add_child(box)
	var title := Dialogs.label("Unexplored", 22)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(title)
	var hint := Dialogs.label("Click to see the map anyway.", 15)
	hint.theme_type_variation = "Small"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(hint)
	veil.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			veil.visible = false
			veil.accept_event())
	preview.add_child(veil)
	return veil


## generate_random_seed: a few letters (with a dash from four on) or numbers like 12345 or
## 47-1234. (The fork derives it from the previous seed; here from Godot's generator.)
static func new_seed() -> String:
	if randi_range(0, 1) == 0:
		var seq := ""
		for i in randi_range(1, 5):
			seq += char(97 + randi_range(0, 25))
		if seq.length() > 3:
			var split := randi_range(2, seq.length() - 2)
			seq = seq.substr(0, split) + "-" + seq.substr(split)
		return seq
	var fields := randi_range(1, 3)
	if fields == 1:
		return str(randi_range(10000, 99999))
	var parts := []
	for i in fields:
		var power := randi_range(1, 3)
		parts.append(str(randi_range(int(pow(10, power)), int(pow(10, power + 1)) - 1)))
	return "-".join(parts)
