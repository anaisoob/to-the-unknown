extends RefCounted
## "New game - Singleplayer" (the fork's horizons/gui/modules/singleplayermenu.py) with its
## free play page (FreeMapsWidget, sp_free_maps.xml): the maps (the development ones
## hidden), the recommended number of players, a preview of the map and the game settings
## (GameSettingsWidget, game_settings.xml), which are saved as soon as they change.
## Above them the player's name and colour (PlayerDataSelection, playerdataselection.xml).
## Scenarios, random maps and AI players are not ported yet.

const Dialogs := preload("res://scripts/dialogs.gd")
const Settings := preload("res://scripts/settings.gd")
const DENSITY_STEPS := [0.5, 0.7, 1.0, 1.4, 2.0]   # resource_density_slider steps
const PREVIEW_SIZE := Vector2i(128, 128)            # map_preview_minimap
const ISLAND := Color8(137, 117, 87)                # Minimap.COLORS
const WATER := Color8(198, 188, 165)
# settings-template.xml
const DEFAULTS := {"MapResourceDensity": 2.0, "MapSettingsFreeTraderEnabled": true,
	"MapSettingsPirateEnabled": true, "MapSettingsDisastersEnabled": true,
	"Nickname": "Unnamed Traveler", "ColorID": 1}
const DEFAULT_NAME := "Unnamed Traveler"


static func setting(name: String):
	var cfg := ConfigFile.new()
	cfg.load(Audio.SETTINGS)
	return cfg.get_value("uh", name, DEFAULTS[name])


static func save_setting(name: String, value) -> void:
	var cfg := ConfigFile.new()
	cfg.load(Audio.SETTINGS)
	cfg.set_value("uh", name, value)
	cfg.save(Audio.SETTINGS)


## The maps a player may choose, in file name order (SavegameManager.get_maps).
static func playable_maps() -> Array:
	var world: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://gen/world.json"))
	return world.maps.filter(func(m): return not m.hidden)


## on_start gets the choices: {map, seed, density, trader, pirates, disasters}.
static func open(parent: Node, on_start: Callable) -> void:
	var m := Dialogs.modal(parent, "New game - Singleplayer", 640)
	var layer: CanvasLayer = m[0]
	var box: VBoxContainer = m[1]
	var maps := playable_maps()
	var world: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://gen/world.json"))
	var player := _player_data(box, world.get("player_colors", []))
	box.add_child(Dialogs.label("Choose a map to play:", 20))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	box.add_child(row)
	var list := ItemList.new()
	list.custom_minimum_size = Vector2(300, 200)
	list.add_theme_font_override("font", Dialogs.font(Dialogs.TEXT_FONT))
	list.add_theme_font_size_override("font_size", 18)
	list.focus_mode = Control.FOCUS_NONE
	for e in maps:
		list.add_item(str(e.name))
	row.add_child(list)
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 10)
	row.add_child(right)
	var preview := TextureRect.new()
	preview.custom_minimum_size = Vector2(PREVIEW_SIZE)
	preview.stretch_mode = TextureRect.STRETCH_KEEP
	right.add_child(preview)
	var players := Dialogs.label("", 18)
	players.custom_minimum_size = Vector2(260, 0)
	right.add_child(players)
	var show_map := func(i: int):
		players.text = "Recommended number of players: %s" % maps[i].players
		preview.texture = ImageTexture.create_from_image(preview_image(str(maps[i].name)))
	list.item_selected.connect(show_map)
	if not maps.is_empty():  # select the first entry
		list.select(0)
		show_map.call(0)

	# Game settings
	box.add_child(Dialogs.label("Game settings:", 20))
	var density := float(setting("MapResourceDensity"))
	var step := DENSITY_STEPS.find(density)
	if step < 0:
		step = DENSITY_STEPS.size() - 1
	var slider := Settings._steps(box, "Resource density:", 0, DENSITY_STEPS.size() - 1, 1, step,
			func(v: float): return "%sx" % _density_text(DENSITY_STEPS[int(v)]))
	slider.value_changed.connect(func(v: float):
		save_setting("MapResourceDensity", DENSITY_STEPS[int(v)]))
	var checks := {}
	for e in [["trader", "Free Trader", "MapSettingsFreeTraderEnabled"],
			["pirates", "Pirates", "MapSettingsPirateEnabled"],
			["disasters", "Disasters", "MapSettingsDisastersEnabled"]]:
		var c := Settings._check(box, e[1], bool(setting(e[2])), "")
		var name: String = e[2]
		c.toggled.connect(func(on: bool): save_setting(name, on))
		checks[e[0]] = c

	var buttons := Dialogs._buttons(box)
	var cancel := Dialogs.entry("Cancel", 20)
	cancel.tooltip_text = "Exit to main menu"
	cancel.pressed.connect(func(): layer.queue_free())
	buttons.add_child(cancel)
	var ok := Dialogs.entry("OK", 20)
	ok.tooltip_text = "Start game"
	ok.disabled = maps.is_empty()
	var start := func():
		var picked := list.get_selected_items()
		if picked.is_empty():
			return
		var name: String = player.name_field.text.strip_edges()
		if name == "":  # SingleplayerMenu.act
			Dialogs.confirm(parent, "Invalid player name", "You entered an invalid playername.", func(): pass)
			return
		save_setting("Nickname", name)  # PlayerDataSelection.save_settings
		save_setting("ColorID", int(player.color[0]))
		layer.queue_free()
		on_start.call({"map": str(maps[picked[0]].name), "seed": randi() % 1000000000,
			"player_name": name, "color_id": int(player.color[0]),
			"density": DENSITY_STEPS[int(slider.value)], "trader": checks.trader.button_pressed,
			"pirates": checks.pirates.button_pressed, "disasters": checks.disasters.button_pressed})
	ok.pressed.connect(start)
	list.item_activated.connect(func(_i): start.call())
	buttons.add_child(ok)


## 0.5 -> "0.5", 1.0 -> "1", as Python prints the step values.
static func _density_text(d: float) -> String:
	return str(int(d)) if d == floorf(d) else str(d)


## The map preview (Minimap with preview=True, use_rotation=False): every pixel of the
## square takes the colour of the map cell under it, island or water.
static func preview_image(map_name: String) -> Image:
	var img := Image.create(PREVIEW_SIZE.x, PREVIEW_SIZE.y, false, Image.FORMAT_RGBA8)
	var path := "res://gen/maps/%s.json" % map_name
	if not FileAccess.file_exists(path):
		img.fill(WATER)
		return img
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var land := {}
	for g in d.ground:
		if int(g[2]) > 0:  # tile.id <= 0 is water
			land[Vector2i(int(g[0]), int(g[1]))] = true
	var b: Array = d.bounds
	var dims := Vector2(float(b[2]) - float(b[0]), float(b[3]) - float(b[1]))
	var center := Vector2(float(b[0]), float(b[1])) + dims / 2
	var ratio := Vector2(PREVIEW_SIZE) / dims
	for x in PREVIEW_SIZE.x:
		for y in PREVIEW_SIZE.y:
			var c := (Vector2(x, y) - Vector2(PREVIEW_SIZE) / 2) / ratio + center
			var p := Vector2i(int(c.x), int(c.y))  # python int(): towards zero
			img.set_pixel(x, y, ISLAND if land.has(p) else WATER)
	return img


## PlayerDataSelection: "Player name:" and "Color:" (the chosen one large, the 14 colours
## in rows of five). Returns {"name_field", "color": [id]}.
static func _player_data(box: VBoxContainer, colors: Array) -> Dictionary:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	box.add_child(row)
	var left := VBoxContainer.new()
	row.add_child(left)
	left.add_child(Dialogs.label("Player name:", 18))
	var field := LineEdit.new()
	field.text = str(setting("Nickname"))
	field.custom_minimum_size = Vector2(240, 0)
	field.max_length = 40
	field.add_theme_font_override("font", Dialogs.font(Dialogs.TEXT_FONT))
	field.add_theme_font_size_override("font_size", 18)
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
		st.border_color = Dialogs.TEXT_COLOR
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
		hover.border_color = Dialogs.TEXT_COLOR
		for state in ["normal", "pressed", "focus"]:
			b.add_theme_stylebox_override(state, st)
		b.add_theme_stylebox_override("hover", hover)
		var id: int = int(e.id)
		b.pressed.connect(func(): show.call(id))
		grid.add_child(b)
	show.call(picked[0])
	return {"name_field": field, "color": picked}
