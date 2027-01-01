extends RefCounted
## "What's new": a few lines for players about each release, shown once in the main menu
## after an update (the version last run is kept in settings.cfg) and by the menu's
## "What's new" button. A new install sees nothing: no settings and no saves yet. A player
## of 0.1, which kept no version, has settings or saves: he sees it.

const Dialogs := preload("res://scripts/dialogs.gd")
const SaveGame := preload("res://scripts/savegame.gd")
const SETTINGS := "user://settings.cfg"

## Newest first; the key is the version as shown (major.minor), the lines translated by Lang.
const NOTES := {
	"0.4": [
		"The unexplored map: a new game now starts with only the sea round your ship known. Sail out to find the islands, the other players and their warehouses. You can switch it off in the new game window.",
		"Candles: with merchants in town, a pavilion without candles gives only half its faith. Build alvearies and a pastry shop.",
		"Running out of gold now hurts: when you cannot pay the running costs, defense towers and production stop until the balance is even again.",
		"Defense towers cost 25 gold a month and stand at least 12 tiles apart. You can switch a tower off to save gold.",
		"A building's card: right-click a button of the build menu, or click a building's name, to see what it makes and takes a minute and how many houses it supplies.",
		"Computer players grow better and no longer get stuck as easily. Easy and Very easy never start a war.",
	],
	"0.3": [
		"More than one food: settlers want meat, citizens bread and beer, with new chains of pens, corn and hop fields, butcheries, mills, bakeries and breweries.",
		"A slower climb: a tier opens only once enough houses live below it, a house rises only with every need met, and houses that lack goods move down again.",
		"Interface size: menus, panels and text can be made larger for big or sharp screens, with new sharp icons for the goods and the build menu.",
		"A right click on a good a house needs shows which tiers want it and which buildings make it.",
		"Computer players: a new Very easy level that follows you and stays a little behind, and a much stronger Hard.",
		"Without the Free Trader the game warns before your tools run short and tells you when they are gone for good.",
	],
	"0.2": [
		"A new tier: the Merchants, with their estates and five new houses, the public bath and the need for hygiene.",
		"Interactive tutorials: a task card shows each step, rings the button to press and marks where to build.",
		"New looks: windows on the citizens' houses, a gothic church for the merchants and a red-roofed one for the citizens.",
		"Sea fights: every cannon of a broadside counts, cannons aim where a ship sails to, a fleeing ship fires back.",
		"Trade routes: type the tons or set them with the mouse wheel; Load/Unload moves 5 t a click at first.",
		"Battle music in sea fights, two new music tracks, and many fixes for saving, trade routes, the AI and the pirate.",
	],
}


## "0.2.0" -> "0.2"
static func short(v: String) -> String:
	var parts := v.split(".")
	return ".".join(parts.slice(0, 2)) if parts.size() >= 2 else v


static func current() -> String:
	return short(str(ProjectSettings.get_setting("application/config/version", "")))


## In the main menu: once the note on the early stage of the game (settings.cfg [game]
## early_notice), then the window once after an update to a version with notes.
static func check(parent: Node) -> void:
	var cfg := ConfigFile.new()
	var had_settings := cfg.load(SETTINGS) == OK
	var last := str(cfg.get_value("game", "last_version", ""))
	var now := current()
	var notice := not bool(cfg.get_value("game", "early_notice", false))
	if last == now and not notice:
		return
	var played_before := last != "" or had_settings or SaveGame.newest_save() != ""
	var news := last != now and played_before and NOTES.has(now)
	cfg.set_value("game", "last_version", now)
	cfg.set_value("game", "early_notice", true)
	cfg.save(SETTINGS)
	if notice:
		open_notice(parent, func(): if news: open(parent))
	elif news:
		open(parent)


const NOTICE := [
	"The game is in an early stage of development: expect bugs, unfinished parts and changes between versions. Computer players can still play poorly at times, more so without the free trader.",
	"There is no victory yet: soldiers and land battles will come later. For now you fight at sea. You can still lose, for example without the free trader when your tools run out for good, or when all your ships sink before you have a settlement.",
	"Your saved games are kept when you update.",
]


## The note shown once on the first start: an early version, no victory yet; then: after OK.
static func open_notice(parent: Node, then := Callable()) -> CanvasLayer:
	var m := Dialogs.modal(parent, Lang.t("To The Unknown is still young"), 800)
	var layer: CanvasLayer = m[0]
	var box: VBoxContainer = m[1]
	box.add_theme_constant_override("separation", 12)
	for text in NOTICE:
		var l := Dialogs.label(Lang.t(text))
		l.add_theme_font_size_override("font_size", 21)
		l.custom_minimum_size = Vector2(720, 0)
		box.add_child(l)
	var row := Dialogs._buttons(box)
	Dialogs.ok_button(row, "OK", func():
		layer.queue_free()
		if then.is_valid():
			then.call())
	return layer


## The notes of the newest release that has them (the current one, else the latest).
static func open(parent: Node) -> CanvasLayer:
	var version := current() if NOTES.has(current()) else str(NOTES.keys()[0])
	var m := Dialogs.modal(parent, Lang.t("What's new in To The Unknown {version}", {"version": version}), 800)
	var layer: CanvasLayer = m[0]
	var box: VBoxContainer = m[1]
	box.add_theme_constant_override("separation", 12)
	for line in NOTES[version]:
		var l := Dialogs.label("•  " + Lang.t(line))
		l.add_theme_font_size_override("font_size", 21)
		l.custom_minimum_size = Vector2(720, 0)
		box.add_child(l)
	var row := Dialogs._buttons(box)
	Dialogs.ok_button(row, "OK", func(): layer.queue_free())
	return layer
