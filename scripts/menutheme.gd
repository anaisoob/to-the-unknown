extends RefCounted
## The fork's menu theme (horizons/gui/style.py, content/fonts/libertine.xml): dialogs on
## cards (content/gui/images/background/cards, cards/dark), light or dark, the action
## buttons of imagebutton.py (OkButton ✓, CancelButton ✕, DeleteButton, reset) per theme.
## One Godot Theme per variant; dialogs register themselves and follow a switch at once
## (preview_menu_theme / refresh_menu_theme).

const SETTINGS := "user://settings.cfg"
const GUI := "res://gen/gui/"
# libertine.xml colours
const BROWN := Color8(68, 42, 2)                # default, headline (light)
const LIGHT_SMALL := Color8(68, 42, 2)          # pause_small
const MENU_TEXT := Color8(238, 229, 208)        # dark_default
const MENU_GOLD := Color8(198, 160, 92)         # dark_headline
const DARK_SMALL := Color8(190, 180, 160)       # dark_pause_small
const MENU_SURFACE := Color8(28, 36, 41)        # dark lists, fields, slider tracks
const MENU_SELECTION := Color8(108, 86, 48)
const STYLE_BROWN := Color8(80, 80, 40)         # style.py BROWN (light sliders, buttons)
# card sizes of the fork's dialogs (change_name 230, chat / popups / quit 290, ..., book)
# "logbook": the leather book.png in the light theme (captains_log.xml, configure_route.xml)
const CARDS := {"230": "card_230.png", "290": "card_290.png", "350": "card_350.png", "book": "card_book.png",
	"logbook": "card_book.png"}

static var _preview := ""            # a theme shown without saving it (the settings' list)
static var _themes := {}             # "light" / "dark" -> Theme
static var _roots: Array = []        # [WeakRef to a Control, card name] following the theme
static var _buttons: Array = []      # [WeakRef to a TextureButton, action]
static var _listeners: Array = []    # [WeakRef to a Node, Callable] after a switch (dialogs drawing by hand)


static func current() -> String:
	if _preview != "":
		return _preview
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS)
	return "dark" if str(cfg.get_value("uh", "MenuTheme", "light")) == "dark" else "light"


static func dark() -> bool:
	return current() == "dark"


static func save(theme: String) -> void:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS)
	cfg.set_value("uh", "MenuTheme", theme)
	cfg.save(SETTINGS)
	_preview = ""
	refresh()


## preview_menu_theme: "" goes back to the saved one.
static func preview(theme: String) -> void:
	_preview = theme
	refresh()


static func refresh() -> void:
	var keep := []
	for e in _roots:
		var c = e[0].get_ref()
		if c != null and is_instance_valid(c):
			_apply(c, e[1])
			keep.append(e)
	_roots = keep
	keep = []
	for e in _buttons:
		var b = e[0].get_ref()
		if b != null and is_instance_valid(b):
			_set_action(b, e[1])
			keep.append(e)
	_buttons = keep
	_listeners = _listeners.filter(func(e): return e[0].get_ref() != null)
	for e in _listeners.duplicate():
		e[1].call()


## c is called after a switch, as long as the node is there.
static func on_change(node: Node, c: Callable) -> void:
	_listeners.append([weakref(node), c])


static func colour(kind := "text") -> Color:
	var d := dark()
	match kind:
		"headline":
			return MENU_GOLD if d else BROWN
		"small":
			return DARK_SMALL if d else LIGHT_SMALL
		"surface":
			return MENU_SURFACE if d else Color(1, 1, 1, 0.25)
		"selection":
			return MENU_SELECTION if d else Color8(222, 200, 160)
		"accent":
			return MENU_GOLD
	return MENU_TEXT if d else BROWN


static func font(name: String) -> Font:
	return load(GUI + name)


## A card (a dialog's background): the image stretched by its border (9-patch).
static func card_style(card: String) -> StyleBoxTexture:
	var st := StyleBoxTexture.new()
	if card == "logbook" and not dark():
		st.texture = load(GUI + "images/background/book.png")  # the logbook's leather book
		st.set_texture_margin_all(60)
		st.content_margin_left = 70
		st.content_margin_right = 70
		st.content_margin_top = 44
		st.content_margin_bottom = 40
		return st
	st.texture = load(GUI + "images/background/cards/" + ("dark/" if dark() else "") + CARDS.get(card, CARDS["290"]))
	st.set_texture_margin_all(22)
	st.content_margin_left = 34
	st.content_margin_right = 34
	st.content_margin_top = 26
	st.content_margin_bottom = 22
	return st


## Makes a Control (usually the dialog's PanelContainer) follow the theme.
static func apply(c: Control, card := "") -> void:
	_roots.append([weakref(c), card])
	_apply(c, card)


static func _apply(c: Control, card: String) -> void:
	c.theme = theme()
	if card != "" and c is PanelContainer:
		c.add_theme_stylebox_override("panel", card_style(card))


## The action buttons (ActionButton): ok, close, delete, reset.
static func action_button(action: String, tip := "") -> TextureButton:
	var b := TextureButton.new()
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = tip
	_set_action(b, action)
	_buttons.append([weakref(b), action])
	return b


## A button like the action buttons with a die on it (the close button's frame and colours,
## its cross painted over): another random map.
static func dice_button(tip := "") -> TextureButton:
	var b := TextureButton.new()
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = tip
	var base := GUI + "images/buttons/actions/%s/close" % current()
	b.texture_normal = _dice(load(base + ".png"))
	b.texture_hover = _dice(load(base + "_h.png"))
	b.texture_pressed = _dice(load(base + "_d.png"))
	return b


static func _dice(frame: Texture2D) -> ImageTexture:
	var img := frame.get_image()
	img.convert(Image.FORMAT_RGBA8)
	var fill := img.get_pixel(7, 10)
	var ink := img.get_pixel(12, 15)  # a pixel of the cross
	img.fill_rect(Rect2i(5, 7, 24, 23), fill)
	var c := Vector2(16.5, 18.5)
	for x in range(5, 29):
		for y in range(7, 30):
			var d := (Vector2(x + 0.5, y + 0.5) - c).abs()
			var r := maxf(d.x, d.y)
			var corner := d.x > 6.0 and d.y > 6.0 and (d - Vector2(6.0, 6.0)).length() > 3.4
			if r > 7.7 and r <= 9.4 and not corner:
				img.set_pixel(x, y, ink)  # the die's rounded outline
	for p in [Vector2(-4, -4), Vector2(4, -4), Vector2(0, 0), Vector2(-4, 4), Vector2(4, 4)]:  # five
		img.fill_rect(Rect2i(int(c.x + p.x) - 1, int(c.y + p.y) - 1, 3, 3), ink)
	return ImageTexture.create_from_image(img)


static func _set_action(b: TextureButton, action: String) -> void:
	var GuiTex := preload("res://scripts/guitex.gd")  # (drawn at 2x for a larger interface)
	var base := "images/buttons/actions/%s/%s" % [current(), action]
	b.texture_normal = GuiTex.load_gui(base + ".png")
	b.texture_hover = GuiTex.load_gui(base + "_h.png")
	b.texture_pressed = GuiTex.load_gui(base + "_d.png")
	b.texture_disabled = GuiTex.load_gui(base + "_bw.png")


static func theme() -> Theme:
	var key := current() + ("@2x" if _sharp() == 2 else "")
	if not _themes.has(key):
		_themes[key] = _build(current() == "dark")
	return _themes[key]


## 2 with a larger interface (settings.gd apply_ui_scale): the pictures drawn here are drawn
## at twice the size then, shown at the same size, so they stay sharp.
static func _sharp() -> int:
	return 2 if (Engine.get_main_loop() as SceneTree).root.content_scale_factor > 1.01 else 1


static func _flat(c: Color, margin := 4.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_content_margin_all(margin)
	return s


static func _build(d: bool) -> Theme:
	var t := Theme.new()
	var text := MENU_TEXT if d else BROWN
	var head := MENU_GOLD if d else BROWN
	var surface := MENU_SURFACE if d else Color(1, 1, 1, 0.28)
	var selection := MENU_SELECTION if d else Color8(222, 200, 160)
	t.default_font = font("LinLibertineI.ttf")    # default: LinLibertineI 15
	t.default_font_size = 16
	for type in ["Label", "Button", "LineEdit", "ItemList", "CheckBox", "OptionButton", "RichTextLabel"]:
		t.set_color("font_color", type, text)
	t.set_color("default_color", "RichTextLabel", text)
	# headlines (font "headline": LinLibertineC 18) and the pause title
	t.set_type_variation("Headline", "Label")
	t.set_font("font", "Headline", font("LinLibertineC.ttf"))
	t.set_font_size("font_size", "Headline", 22)
	t.set_color("font_color", "Headline", head)
	t.set_type_variation("Small", "Label")
	t.set_color("font_color", "Small", DARK_SMALL if d else LIGHT_SMALL)
	t.set_font_size("font_size", "Small", 15)
	# buttons with text (pickbelts, sections): flat, a warm bar under the mouse
	var hover := _flat(selection, 6)
	var normal := _flat(Color(0, 0, 0, 0), 6)
	for st in ["normal", "focus", "disabled"]:
		t.set_stylebox(st, "Button", normal)
	t.set_stylebox("hover", "Button", hover)
	t.set_stylebox("pressed", "Button", hover)
	t.set_font("font", "Button", font("LinLibertineC.ttf"))
	t.set_font_size("font_size", "Button", 18)
	for state in ["font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		t.set_color(state, "Button", head if d else BROWN)
	t.set_color("font_disabled_color", "Button", Color(text, 0.4))
	# text fields and lists (TextField, ListBox in a ScrollArea)
	var field := _flat(surface, 5)
	field.border_color = Color(MENU_GOLD, 0.35) if d else Color(STYLE_BROWN, 0.35)
	field.set_border_width_all(1)
	t.set_stylebox("normal", "LineEdit", field)
	t.set_stylebox("focus", "LineEdit", field)
	t.set_color("caret_color", "LineEdit", text)
	t.set_color("selection_color", "LineEdit", selection)
	t.set_color("font_placeholder_color", "LineEdit", Color(text, 0.5))
	t.set_stylebox("panel", "ItemList", _flat(surface, 4))
	t.set_stylebox("focus", "ItemList", StyleBoxEmpty.new())
	var sel := _flat(selection, 2)
	for st in ["selected", "selected_focus", "cursor", "cursor_unfocused", "hovered", "hovered_selected", "hovered_selected_focus"]:
		t.set_stylebox(st, "ItemList", sel)
	t.set_color("font_selected_color", "ItemList", MENU_TEXT if d else BROWN)
	t.set_color("font_hovered_color", "ItemList", text)
	t.set_color("guide_color", "ItemList", Color(text, 0.12))
	# sliders: a track and a square marker (BROWN 64 / 255 light, surface / gold dark)
	var track := _flat(surface if d else Color(STYLE_BROWN, 0.25), 0)
	track.content_margin_top = 4
	track.content_margin_bottom = 4
	t.set_stylebox("slider", "HSlider", track)
	t.set_stylebox("slider", "VSlider", track)
	var filled := _flat(Color(0, 0, 0, 0), 0)
	t.set_stylebox("grabber_area", "HSlider", filled)
	t.set_stylebox("grabber_area_highlight", "HSlider", filled)
	t.set_stylebox("grabber_area", "VSlider", filled)
	t.set_stylebox("grabber_area_highlight", "VSlider", filled)
	var marker := _marker(MENU_GOLD if d else STYLE_BROWN)
	for icon in ["grabber", "grabber_highlight", "grabber_disabled"]:
		t.set_icon(icon, "HSlider", marker)
		t.set_icon(icon, "VSlider", marker)
	# check boxes and radio buttons: a tick (the fork's CheckBox look)
	var ticks := _ticks(text, surface)
	for e in [["checked", 1], ["checked_disabled", 1], ["unchecked", 0], ["unchecked_disabled", 0],
			["radio_checked", 3], ["radio_checked_disabled", 3], ["radio_unchecked", 2], ["radio_unchecked_disabled", 2]]:
		t.set_icon(e[0], "CheckBox", ticks[e[1]])
	t.set_stylebox("normal", "CheckBox", _flat(Color(0, 0, 0, 0), 2))
	t.set_stylebox("hover", "CheckBox", _flat(Color(0, 0, 0, 0), 2))
	t.set_stylebox("pressed", "CheckBox", _flat(Color(0, 0, 0, 0), 2))
	t.set_stylebox("hover_pressed", "CheckBox", _flat(Color(0, 0, 0, 0), 2))
	t.set_stylebox("focus", "CheckBox", StyleBoxEmpty.new())
	# drop-down lists (DropDown): the box as a text field, its list on the card's colour
	t.set_stylebox("normal", "OptionButton", field)
	t.set_stylebox("hover", "OptionButton", field)
	t.set_stylebox("pressed", "OptionButton", field)
	t.set_stylebox("focus", "OptionButton", StyleBoxEmpty.new())
	for state in ["font_hover_color", "font_pressed_color", "font_focus_color"]:
		t.set_color(state, "OptionButton", text)
	var popup := _flat(Color8(30, 37, 42) if d else Color8(240, 234, 220), 4)
	popup.border_color = Color(MENU_GOLD, 0.5) if d else Color(STYLE_BROWN, 0.5)
	popup.set_border_width_all(1)
	t.set_stylebox("panel", "PopupMenu", popup)
	t.set_stylebox("hover", "PopupMenu", _flat(selection, 2))
	t.set_color("font_color", "PopupMenu", text)
	t.set_color("font_hover_color", "PopupMenu", MENU_TEXT if d else BROWN)
	t.set_font("font", "PopupMenu", font("LinLibertineI.ttf"))
	t.set_font_size("font_size", "PopupMenu", 16)
	t.set_icon("radio_checked", "PopupMenu", ticks[3])
	t.set_icon("radio_unchecked", "PopupMenu", ticks[2])
	# tooltips: the game's box (textbox.py), in both themes; without it the engine's grey
	# see-through box was hard to read on the light card
	var Hud := preload("res://scripts/hud.gd")
	t.set_stylebox("panel", "TooltipPanel", Hud.textbox_style())
	t.set_font("font", "TooltipLabel", font("LinLibertine.ttf"))
	t.set_font_size("font_size", "TooltipLabel", 17)
	t.set_color("font_color", "TooltipLabel", Hud.TOOLTIP_BROWN)
	return t


static func _marker(c: Color) -> ImageTexture:
	var img := Image.create(12, 18, false, Image.FORMAT_RGBA8)
	img.fill(c)
	return ImageTexture.create_from_image(img)


## [unchecked, checked, radio off, radio on]: a box (or a dot ring) and a tick.
static func _ticks(c: Color, surface: Color) -> Array:
	if _sharp() == 2:
		return _ticks_2x(c, surface)
	var out := []
	for kind in 4:
		var img := Image.create(18, 18, false, Image.FORMAT_RGBA8)
		var radio := kind >= 2
		for x in 18:
			for y in 18:
				var inside := x >= 1 and y >= 1 and x < 17 and y < 17
				if radio:
					var d := Vector2(x - 8.5, y - 8.5).length()
					if d <= 7.5:
						img.set_pixel(x, y, surface)
					if d > 6.5 and d <= 7.5:
						img.set_pixel(x, y, Color(c, 0.6))
					if kind == 3 and d <= 3.5:
						img.set_pixel(x, y, c)
				elif inside:
					img.set_pixel(x, y, surface)
					if x == 1 or y == 1 or x == 16 or y == 16:  # a frame: seen on the light card too
						img.set_pixel(x, y, Color(c, 0.6))
		if kind == 1:  # the tick
			for i in 5:
				_dot(img, 3 + i, 8 + i, c)
			for i in 9:
				_dot(img, 7 + i, 12 - i, c)
		out.append(ImageTexture.create_from_image(img))
	return out


## _ticks drawn at twice the size (36 x 36 shown as 18 x 18): the same shapes, measured in the
## 18 x 18 grid at each pixel's middle, so the ring and the tick come out smooth.
static func _ticks_2x(c: Color, surface: Color) -> Array:
	var out := []
	for kind in 4:
		var img := Image.create(36, 36, false, Image.FORMAT_RGBA8)
		var radio := kind >= 2
		for x in 36:
			for y in 36:
				var p := Vector2(x + 0.5, y + 0.5) / 2.0
				if radio:
					var d := p.distance_to(Vector2(9, 9))
					if d <= 7.5:
						img.set_pixel(x, y, surface)
					if d > 6.5 and d <= 7.5:
						img.set_pixel(x, y, Color(c, 0.6))
					if kind == 3 and d <= 3.5:
						img.set_pixel(x, y, c)
				elif p.x >= 1 and p.y >= 1 and p.x < 17 and p.y < 17:
					img.set_pixel(x, y, surface)
					if p.x < 2 or p.y < 2 or p.x >= 16 or p.y >= 16:
						img.set_pixel(x, y, Color(c, 0.6))
				if kind == 1:  # the tick: the two strokes of _ticks' dots
					var near := minf(_to_segment(p, Vector2(4, 9), Vector2(8, 13)),
							_to_segment(p, Vector2(8, 13), Vector2(16, 5)))
					if near <= 1.05:
						img.set_pixel(x, y, c)
		var t := ImageTexture.create_from_image(img)
		t.set_size_override(Vector2i(18, 18))
		out.append(t)
	return out


static func _to_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	return p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b))


static func _dot(img: Image, x: int, y: int, c: Color) -> void:
	for dx in 2:
		for dy in 2:
			if x + dx < 18 and y + dy < 18:
				img.set_pixel(x + dx, y + dy, c)
