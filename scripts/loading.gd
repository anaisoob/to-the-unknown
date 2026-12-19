extends RefCounted
## The loading screen (horizons/gui/modules/loadingscreen.py, loadingscreen.xml): the menu's
## picture, the parchment box with "Loading…" and its progress bar in the middle, at the
## bottom the stage of the loading and a gameplay tip or a quote (setting QuotesType).
## main.gd moves it on stage by stage and draws a frame in between.

const SETTINGS := "user://settings.cfg"
const STAGE_TEXT := {
	"session_create_world": "Starting engine…",
	"load_objects": "Chomping game data…",
	"world_load_map": "Shaping islands…",
	"world_init_water": "Filling world with water…",
	"world_load_buildings": "Preparing blueprints…",
	"world_load_stuff": "Burying treasures…",
	"world_load_units": "Raising animals…",
	"session_load_gui": "Drawing user interface…",
	"session_finish": "Activating timer…",
}
const TOTAL_STEPS := 9
const LOAD_COLOUR := Color8(120, 100, 65)    # large_load
const QUOTE_COLOUR := Color8(188, 154, 114)  # headline_light, default_load
const FUN_QUOTES := [
	"Beer, the cause and solution to all problems of humanity.",
	"Trying is the first step t'wards failing.",
	"# nobody actually knows how the code below works.",
	"Here are dragons.",
	"Procrastination is the first step towards getting stuff done.",
	"Patience is a virtue. \n(barra)",
	"You must really, really love to test. \n(portal 2)",
	"Here are bugs.",
	"Strength is the capacity to break a chocolate bar into four pieces with your bare hands - and then eat just one of the pieces.",
	"If one does not know to which port one is sailing, no wind is favorable.",
	"The pessimist complains about the wind; \nthe optimist expects it to change; \nthe realist adjusts the sails.",
	"Travel beyond the horizon and discover unknown worlds!",
	"War… war never changes.",
	"Support To The Unknown with Cookies!",
	"Wow, looks nearly completed. \n(Neomex)",
	"Anchor is missing ...",
	"Campfire is lighted.",
	"The fish was as large as the whole island.",
	"Bugs are for your personal fun.",
	"Your game is unique. Please wait.",
	"Take it easy, the shore is near.",
	"Come on, let's discover new land.",
]
# GAMEPLAY_TIPS (the fork's, cleaned: no duplicates, no notes about unfinished tiers, our names)
const GAMEPLAY_TIPS := [
	"Press 'ESC' to access Game Menu.",
	"Use 'SHIFT' to place multiple buildings.",
	"You can pause the game with 'P'.",
	"You can drag paths by holding the left mouse button.",
	"You can increase the happiness of your inhabitants by lowering the taxes.",
	"Build fire stations and doctors to protect your inhabitants from fire and disease.",
	"Build storage tents to increase your storage capacity.",
	"Make sure every house is in range of a main square.",
	"Press 'T' to make trees transparent.",
	"Build storage tents and lookouts to expand your settlement range.",
	"While you place a pavilion, its range is shown: build it where it covers your tents.",
	"Make singleplayer more fun with additional computer players by increasing 'AI players' when starting a new game.",
	"First steps are easier by looking at how AI players are setting up their settlement.",
	"Want funny quotes only? Change the quote types shown here in the settings menu on the game page.",
	"A main square links your buildings like a road.",
	"A house moves up a tier only while its residents get every good their tier needs.",
	"Citizens want beer: hop fields round a farm and a brewery make it.",
	"Settlers want meat beside their food: a pigsty or cattle run by a farm and a butchery make it.",
	"Citizens want bread too: corn fields round a farm, a windmill and a bakery make it.",
	"Houses on the edge of town rise only once the public buildings they need stand within their reach: a house's panel names those missing.",
	"A house that lacks the goods of the tier below for six months moves down a tier.",
	"A new tier opens only once enough of your houses live at the tier below.",
]

var layer: CanvasLayer
var bar: TextureProgressBar
var stage: Label
var step := 0


func _init(parent: Node, tiers: int) -> void:
	layer = CanvasLayer.new()
	layer.layer = 100
	parent.add_child(layer)
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	black.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(black)
	var picture := TextureRect.new()  # the main menu's picture (Background)
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS)
	picture.texture = load(str(cfg.get_value("menu", "background", "res://gen/menu/bg_2.png")))
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	picture.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(picture)
	# loading_box: 250 x 137 in the middle
	var box := Control.new()
	box.size = Vector2(250, 137)
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.position = -box.size / 2
	layer.add_child(box)
	var bg := TextureRect.new()
	bg.texture = load("res://gen/menu/loading.png")
	box.add_child(bg)
	var title := Label.new()
	title.text = "Loading…"
	title.position = Vector2(25, 50)
	title.add_theme_font_override("font", load("res://gen/gui/LinLibertineBI.ttf"))
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", LOAD_COLOUR)
	box.add_child(title)
	bar = TextureProgressBar.new()  # ProgressBar: bar_bg with progressbar_fill
	bar.position = Vector2(25, 110)
	bar.size = Vector2(200, 12)
	bar.nine_patch_stretch = true
	bar.texture_under = preload("res://scripts/guitex.gd").load_gui("images/background/bar_bg.png")
	bar.texture_progress = preload("res://scripts/guitex.gd").load_gui("images/background/widgets/progressbar_fill.png")
	bar.max_value = 100
	box.add_child(bar)
	# quote_area: at the bottom over the whole width
	var area := Control.new()
	area.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	area.offset_top = -207
	layer.add_child(area)
	var shade := TextureRect.new()
	shade.texture = load("res://gen/menu/quotearea.png")
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	area.add_child(shade)
	stage = _label(area, "", 15, "res://gen/gui/LinLibertineBI.ttf")
	stage.position = Vector2(150, 90)
	var quote := quote_now(tiers)
	# quote_type_label and quote_label 600 px from the right edge
	var kind := _label(area, quote[0], 18, "res://gen/gui/LinLibertineC.ttf")
	_at_right(kind, 600, 80, 315, 24)
	var text := _label(area, quote[1], 15, "res://gen/gui/LinLibertineBI.ttf")
	_at_right(text, 600, 106, 315, 75)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD


static func _at_right(c: Control, from_right: float, top: float, w: float, h: float) -> void:
	c.anchor_left = 1.0
	c.anchor_right = 1.0
	c.offset_left = -from_right
	c.offset_right = -from_right + w
	c.offset_top = top
	c.offset_bottom = top + h


func _label(parent: Control, text: String, size: int, font_path: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", load(font_path))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", QUOTE_COLOUR)
	parent.add_child(l)
	return l


## get_random_quote: QuotesType 0 tips, 1 quotes, 2 mixed.
static func quote_now(tiers: int) -> Array:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS)
	var kind := int(cfg.get_value("uh", "QuotesType", 0))
	if kind == 2:
		kind = randi_range(0, 1)
	if kind == 1:
		return ["Quotes", FUN_QUOTES[randi_range(0, FUN_QUOTES.size() - 1)]]
	var tip: String = GAMEPLAY_TIPS[randi_range(0, GAMEPLAY_TIPS.size() - 1)]
	return ["Gameplay Tips", Lang.t(tip, {"tier": tiers})]


## LoadingScreen._update: the next stage.
func next(name: String) -> void:
	step += 1
	stage.text = STAGE_TEXT.get(name, name)
	bar.value = 100 * step / TOTAL_STEPS


func finish() -> void:
	if layer != null and is_instance_valid(layer):
		layer.queue_free()
	layer = null
