extends RefCounted
## "New game - Singleplayer" (the fork's horizons/gui/modules/singleplayermenu.py) with its
## free play page (FreeMapsWidget, sp_free_maps.xml): the maps (the development ones
## hidden), the recommended number of players, a preview of the map and the game settings
## (GameSettingsWidget, game_settings.xml), which are saved as soon as they change.
## Scenarios, random maps, the player's name and colour and AI players are not ported yet.

const Dialogs := preload("res://scripts/dialogs.gd")
const Settings := preload("res://scripts/settings.gd")
const DENSITY_STEPS := [0.5, 0.7, 1.0, 1.4, 2.0]   # resource_density_slider steps
const PREVIEW_SIZE := Vector2i(128, 128)            # map_preview_minimap
const ISLAND := Color8(137, 117, 87)                # Minimap.COLORS
const WATER := Color8(198, 188, 165)
# settings-template.xml
const DEFAULTS := {"MapResourceDensity": 2.0, "MapSettingsFreeTraderEnabled": true,
	"MapSettingsPirateEnabled": true, "MapSettingsDisastersEnabled": true}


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
		layer.queue_free()
		on_start.call({"map": str(maps[picked[0]].name), "seed": randi() % 1000000000,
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
