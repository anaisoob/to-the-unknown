extends RefCounted
## The fork's in-game HUD (To The Unknown, content/gui/xml/ingame/hud): the resource bar
## top left (resource_overview_bar_*.xml), the settlement's name and inhabitants
## (city_info.xml), the minimap ring with its buttons at the top right (minimap.xml) and,
## under it, the parchment tab panel (TabWidget, TabBG) for the build menu and the selected
## building. Positions and images as in the FIFE version; HUD_MARGIN_RIGHT 12, TOP 6.

const Main := preload("res://scripts/main.gd")
const BROWN := Color8(68, 42, 2)           # fonts default / resourcebar / headline
const TOOLTIP_BROWN := Color8(62, 42, 16)  # font tooltip
const MARGIN_RIGHT := 12                   # GUI.HUD_MARGIN_RIGHT
const MARGIN_TOP := 6                      # GUI.HUD_MARGIN_TOP
const RES_X := 100                         # ResourceOverviewBar.INITIAL_X_OFFSET
const RES_STEP := 52                       # ENTRY_X_OFFSET
const RES_Y := 17                          # ENTRY_Y_OFFSET
const DEFAULT_RESOURCES := ["6", "4", "7", "5", "3", "29"]  # tools, boards, bricks, food, textile, salt
const CONSTRUCTION_RESOURCES := [["6", "4"], ["6", "4", "7"]]  # sailors; pioneers and up

var main: Main
var root: Control              # full window, carries the theme
var theme := Theme.new()
var fonts := {}
var resbar: Control
var gold_label: Label
var balance_label: Label
var gold_cost: Label
var gold_icon: TextureRect      # the gold's icon in the bar (its picture follows the interface size)
var entries := {}              # res -> [Control, amount label, cost label, cost background]
var shown_resources: Array = []
var city: Control
var city_name: Label
var city_emblem: TextureRect
var city_people: Label
var city_settlement = null   # CityInfo._settlement: the settlement under the mouse
var city_hide_at := -1       # ms: hidden then (GUI.CITYINFO_UPDATE_DELAY after leaving it)
const CITYINFO_UPDATE_DELAY := 2000
var mainhud: Control
var speed_text: Label
var speed_up: TextureButton
var speed_down: TextureButton
var zoom_in: TextureButton
var zoom_out: TextureButton
var tab_buttons: VBoxContainer  # left of the panel
var panel: PanelContainer       # the parchment TabBG
var status_tip: PanelContainer  # StatusIconManager: the status of the building under the mouse
var status_label: Label


func _init(view: Main) -> void:
	main = view
	for f in ["LinLibertine", "LinLibertineB", "LinLibertineBI", "LinLibertineC", "LinLibertineI"]:
		fonts[f] = load("res://gen/gui/%s.ttf" % f)
	_make_theme()


static func tex(name: String) -> Texture2D:
	return preload("res://scripts/guitex.gd").load_gui(name)


## libertine.xml fonts and the tooltip box (horizons/gui/widgets/textbox.py).
func _make_theme() -> void:
	theme.default_font = fonts.LinLibertineI
	theme.default_font_size = 15
	theme.set_color("font_color", "Label", BROWN)
	theme.set_color("default_color", "RichTextLabel", BROWN)
	theme.set_font("normal_font", "RichTextLabel", fonts.LinLibertineI)
	theme.set_font("bold_font", "RichTextLabel", fonts.LinLibertineBI)
	var box := _textbox_style()
	theme.set_stylebox("panel", "TooltipPanel", box)
	theme.set_font("font", "TooltipLabel", fonts.LinLibertine)
	theme.set_font_size("font_size", "TooltipLabel", 17)
	theme.set_color("font_color", "TooltipLabel", TOOLTIP_BROWN)
	# buttons inside the parchment: brown on light, as the fork's dialogs (light theme)
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = {"normal": Color8(226, 214, 190), "hover": Color8(240, 230, 208),
			"pressed": Color8(198, 160, 92), "disabled": Color8(214, 206, 190), "focus": Color(0, 0, 0, 0)}[state]
		sb.border_color = Color8(140, 110, 60)
		sb.set_border_width_all(1 if state != "focus" else 0)
		sb.set_corner_radius_all(3)
		sb.content_margin_left = 8
		sb.content_margin_right = 8
		sb.content_margin_top = 2
		sb.content_margin_bottom = 2
		theme.set_stylebox(state, "Button", sb)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		theme.set_color(c, "Button", BROWN)
	theme.set_color("font_disabled_color", "Button", Color(BROWN, 0.5))


## The box of tooltips and message texts: dark edge, gold line, light body, soft shadow.
static func _textbox_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color8(240, 235, 223, 252)
	sb.border_color = Color8(198, 160, 92)
	sb.set_border_width_all(2)
	sb.shadow_color = Color8(0, 0, 0, 55)
	sb.shadow_size = 1
	sb.shadow_offset = Vector2(3, 3)
	sb.content_margin_left = 12   # MessageWidget.TEXT_PADDING
	sb.content_margin_right = 12
	sb.content_margin_top = 7
	sb.content_margin_bottom = 7
	return sb


static func textbox_style() -> StyleBoxFlat:
	return _textbox_style()


func label(text: String, font: String, size: int, color := BROWN) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", fonts[font])
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func image(name: String, pos: Vector2, parent: Control, solid := false) -> TextureRect:
	var t: TextureRect = preload("res://scripts/solidimage.gd").new() if solid else TextureRect.new()
	t.texture = tex(name)
	t.position = pos
	t.mouse_filter = Control.MOUSE_FILTER_STOP if solid else Control.MOUSE_FILTER_IGNORE
	parent.add_child(t)
	return t


## An ImageButton (path + _h on hover) at a position.
func image_button(name: String, pos: Vector2, tip: String, action: Callable, parent: Control) -> TextureButton:
	var b := TextureButton.new()
	b.texture_normal = tex(name + ".png")
	b.texture_hover = tex(name + "_h.png")
	b.texture_pressed = b.texture_hover
	b.position = pos
	b.name = name
	b.tooltip_text = tip
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func(): action.call(b.button_pressed))
	parent.add_child(b)
	return b


func build(layer: CanvasLayer) -> void:
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = theme
	layer.add_child(root)
	_build_tab_area()   # under the minimap ring (TabWidget draws first, minimap_to_front)
	_build_mainhud()
	_build_resbar()
	_build_city()
	root.resized.connect(_place_city)
	status_tip = PanelContainer.new()
	status_tip.add_theme_stylebox_override("panel", textbox_style())
	status_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status_tip.visible = false
	status_label = label("", "LinLibertine", 17, TOOLTIP_BROWN)
	status_tip.add_child(status_label)
	root.add_child(status_tip)


## StatusIconManager.on_hover_instances_changed: the helptext near the mouse, or hidden.
func show_status_tip(text: String, at: Vector2) -> void:
	status_tip.visible = text != ""
	if text == "":
		return
	if status_label.text != text:
		status_label.text = text
		status_tip.reset_size()
	var pos := at + Vector2(16, 16)
	var limit: Vector2 = root.size - status_tip.size
	status_tip.position = Vector2(minf(pos.x, limit.x), minf(pos.y, limit.y))


# --- resource bar (ResourceOverviewBar) ----------------------------------------------------

func _build_resbar() -> void:
	resbar = Control.new()
	resbar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(resbar)
	var gold := Control.new()  # resbar_gold_container at (10, 10)
	gold.position = Vector2(10, 10)
	gold.mouse_filter = Control.MOUSE_FILTER_IGNORE
	resbar.add_child(gold)
	image("resbar_stats_bottom.png", Vector2(4, 73), gold)
	image("scales_icon.png", Vector2(9, 74), gold)
	image("res_mon_bg.png", Vector2.ZERO, gold)
	var icon := TextureRect.new()
	gold_icon = icon
	icon.texture = main.ui.res_icon("1")
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.size = Vector2(32, 32)
	icon.position = Vector2(27, 12)
	icon.tooltip_text = "Gold"
	gold.add_child(icon)
	gold_label = label("", "LinLibertineBI", 16)
	gold_label.position = Vector2(0, 52)  # centred on the label like the fork
	gold_label.size = Vector2(84, 20)
	gold_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	gold.add_child(gold_label)
	balance_label = label("", "LinLibertineBI", 14)
	balance_label.position = Vector2(20, 75)
	balance_label.size = Vector2(50, 20)
	balance_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	balance_label.tooltip_text = "Balance: taxes minus running costs"
	balance_label.mouse_filter = Control.MOUSE_FILTER_PASS
	gold.add_child(balance_label)
	gold.mouse_filter = Control.MOUSE_FILTER_STOP
	gold.size = Vector2(84, 98)
	gold.tooltip_text = "Click to show statistics"
	icon.mouse_filter = Control.MOUSE_FILTER_PASS
	gold.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			_toggle_stats())
	gold_cost = balance_label  # set_construction_mode: the costs take the balance's place


func _resources_now() -> Array:
	if main.ui.bar_settlement() == null and main.ui.construction_ship == null:
		return []  # no settlement (yet, or the mouse is off them): only the gold
	if main.ui.construction.is_empty():
		var room := max_slots()
		var list := resources_of(main.ui.bar_settlement()).slice(0, room)
		return list + [""] if (_show_dummy or list.is_empty()) and list.size() < room else list
	# set_construction_mode: the tier's construction goods and whatever else it costs
	var list: Array = CONSTRUCTION_RESOURCES[mini(main.sim.settler_level, 1)].duplicate()
	for r in main.ui.construction:
		if r != "1" and not r in list:
			list.append(r)
	return list


## The port's: as many slots as fit in one row before the minimap (on a narrow window the
## last ones of a longer list wait till it is wider again).
func max_slots() -> int:
	var hud_left: float = root.size.x - 230 - MARGIN_RIGHT
	return maxi(1, int((hud_left - 8 - RES_X + (RES_STEP - 49)) / RES_STEP))


## The slots changed: those still at their place stay (a new one would close the tip of the one
## under the mouse, as the empty slot appears when the mouse comes onto the bar).
func _rebuild_entries(list: Array) -> void:
	for r in entries.keys():
		if list.find(r) != shown_resources.find(r):
			entries[r][0].queue_free()
			entries.erase(r)
	for i in list.size():
		var r: String = list[i]
		if entries.has(r):
			continue
		var e := Control.new()
		e.position = Vector2(RES_X + i * RES_STEP, RES_Y)
		e.size = Vector2(49, 66)
		e.tooltip_text = main.world.resources[r].name.capitalize() if r != "" else "Click to add a new slot"
		resbar.add_child(e)
		var bg := image("res_bg.png", Vector2.ZERO, e)
		bg.mouse_filter = Control.MOUSE_FILTER_PASS
		e.mouse_entered.connect(_show_dummy_slot)
		e.gui_input.connect(_slot_input.bind(i))
		if r == "":
			var plus := label("+", "LinLibertineB", 24)
			plus.position = Vector2(17, 8)
			e.add_child(plus)
			entries[r] = [e, plus, plus, plus]
			continue
		var icon := TextureRect.new()
		icon.texture = main.ui.res_icon(r)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.size = Vector2(24, 24)
		icon.position = Vector2(12, 12)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		e.add_child(icon)
		var amount := label("", "LinLibertineBI", 16)
		amount.position = Vector2(0, 45)
		amount.size = Vector2(49, 20)
		amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		e.add_child(amount)
		var cost_bg := image("res_extra_bg.png", Vector2(0, 66), e)
		var cost := label("", "LinLibertineBI", 15)
		cost.position = Vector2(0, 66)
		cost.size = Vector2(49, 20)
		cost.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		e.add_child(cost)
		entries[r] = [e, amount, cost, cost_bg]
	var moved := list.size() != shown_resources.size()
	shown_resources = list
	if moved:  # the settlement's name beside the bar (a loaded game's bar is built after it was placed)
		_place_city()


## A good's name, and (the port's) what the settlement's buildings and houses made and used
## of it a minute lately: "Salt / made 10.7 a minute, used 10.2".
func rate_tip(r: String, rates: Dictionary) -> String:
	var tip: String = Lang.t(main.world.resources[r].name.capitalize())
	if rates.has(r):
		tip += "\n" + Lang.t("made {made} a minute, used {used}", {
			"made": "%.1f" % rates[r][0], "used": "%.1f" % rates[r][1]})
	return tip


## The interface size changed: the goods' icons again (sharp ones at a larger size).
func ui_scale_changed() -> void:
	gold_icon.texture = main.ui.res_icon("1")
	shown_resources = []  # rebuilt at the next update
	update()


## The amounts (from the ship while the warehouse is built from it), costs while placing.
func update() -> void:
	var list := _resources_now()
	if list != shown_resources:
		_rebuild_entries(list)
	var ui = main.ui
	gold_label.text = str(ui._have("1"))
	if ui.construction.has("1"):
		balance_label.text = "-%d" % int(ui.construction["1"])
		balance_label.add_theme_color_override("font_color",
				Color8(170, 20, 10) if ui._have("1") < int(ui.construction["1"]) else BROWN)
	else:
		var bal := balance()
		balance_label.text = "%+d" % bal
		balance_label.add_theme_color_override("font_color", BROWN)
		_check_gold(ui._have("1"), bal)
	var st = ui.bar_settlement() if ui.construction_ship == null else null
	var rates: Dictionary = main.sim.flow_rates(st) if st != null else {}
	for r in entries:
		if r == "":
			continue
		var e: Array = entries[r]
		var have: int = ui._have(r)
		e[1].text = str(have)
		var tip := rate_tip(r, rates)
		# (a new text closes a tip being shown: the hovered good's keeps its numbers till left)
		var hovered = root.get_viewport().gui_get_hovered_control()
		if e[0].tooltip_text != tip and not (hovered != null and (hovered == e[0] or e[0].is_ancestor_of(hovered))):
			e[0].tooltip_text = tip
		var costs: bool = ui.construction.has(r)
		e[2].visible = costs
		e[3].visible = costs
		if costs:
			e[2].text = "-%d" % int(ui.construction[r])
			e[2].add_theme_color_override("font_color",
					Color8(170, 20, 10) if have < int(ui.construction[r]) else BROWN)
	_update_stats()
	update_ends()
	if city_settlement != null:
		city_people.text = str(main.sim.inhabitants(city_settlement))
		city_name.text = city_settlement.name
	city.visible = city_settlement != null or (city_hide_at > 0 and Time.get_ticks_msec() < city_hide_at)
	speed_text.text = "" if main.tick_rate == 16 else ("0x" if main.tick_rate == 0 else "%sx" % str(snappedf(main.tick_rate / 16.0, 0.01)))


# --- what the bar shows (ResourceOverviewBar, per settlement), the statistics under the gold -----

var configurations := {}     # settlement id -> goods
var _show_dummy := false     # the empty slot at the end
var _selection: PanelContainer = null
var _stats: Control = null
var _stats_labels: Array = []
const Settings := preload("res://scripts/settings.gd")
const Hotkeys := preload("res://scripts/hotkeys.gd")


func _default_resources() -> Array:
	var own: Array = Settings.option("ResourceOverviewBarConfiguration")
	return own if not own.is_empty() else DEFAULT_RESOURCES


func resources_of(st) -> Array:
	if st != null and configurations.has(int(st.id)):
		return configurations[int(st.id)].duplicate()
	return _default_resources().duplicate()


func save_resbar() -> Dictionary:
	var out := {}
	for id in configurations:
		out[str(id)] = configurations[id]
	return out


func load_resbar(d: Dictionary) -> void:
	configurations.clear()
	for id in d:
		configurations[int(id)] = d[id].map(func(r): return str(r))


func _show_dummy_slot() -> void:
	if not _show_dummy and main.ui.construction.is_empty():
		_show_dummy = true
		main.hud_dirty = true


## A click elsewhere ends the choosing (ResBarMouseTool).
func close_resbar() -> void:
	if is_instance_valid(_selection):
		_selection.queue_free()
	_selection = null
	if _show_dummy:
		_show_dummy = false
		main.hud_dirty = true


func _slot_input(e: InputEvent, i: int) -> void:
	if not (e is InputEventMouseButton and e.pressed) or not main.ui.construction.is_empty():
		return
	if e.button_index == MOUSE_BUTTON_RIGHT:
		_set_slot.call_deferred(i, "")
	elif e.button_index == MOUSE_BUTTON_LEFT:
		_choose_resource.call_deferred(i)


func _set_slot(i: int, r: String) -> void:
	var st = main.ui.bar_settlement()
	if st == null:
		return
	var list := resources_of(st)
	if i < list.size():
		if r == "":
			list.remove_at(i)
		else:
			list[i] = r
	elif r != "":
		list.append(r)
	configurations[int(st.id)] = list
	close_resbar()
	_place_city()
	main.hud_dirty = true


## resbar_resource_selection.xml: the goods not shown yet, the empty one takes the slot away.
func _choose_resource(i: int) -> void:
	var st = main.ui.bar_settlement()
	if is_instance_valid(_selection):
		_selection.queue_free()
	if st == null:
		return
	_selection = PanelContainer.new()
	_selection.add_theme_stylebox_override("panel", textbox_style())
	_selection.position = Vector2(RES_X + i * RES_STEP, RES_Y + 70)
	var box := VBoxContainer.new()
	_selection.add_child(box)
	var head := label("Select resource:", "LinLibertineC", 18)
	head.mouse_filter = Control.MOUSE_FILTER_PASS
	head.tooltip_text = "The resource you select is displayed instead of the current one. Empty by clicking on X."
	box.add_child(head)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(230, 260)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 4
	scroll.add_child(grid)
	var now := resources_of(st)
	var goods: Array = main.world.resources.keys().filter(func(r):
		return r in main.sim._storable() and not r in now)  # the port's: also candles, corn, hops
	goods.sort_custom(func(a, b): return int(a) < int(b))
	for r in [""] + goods:
		var b := TextureButton.new()
		b.texture_normal = tex("icons/resources/none_gray.png") if r == "" else tex("icons/resources/32/%03d.png" % int(r))
		b.custom_minimum_size = Vector2(50, 40)
		b.stretch_mode = TextureButton.STRETCH_KEEP_CENTERED
		b.focus_mode = Control.FOCUS_NONE
		b.tooltip_text = "No resource" if r == "" else main.ui.tabs.price_tip(r)
		b.pressed.connect(func(): _set_slot.call_deferred(i, r))
		grid.add_child(b)
	var row := HBoxContainer.new()
	box.add_child(row)
	var store := Button.new()
	store.text = "Set as default"
	store.tooltip_text = "Save current resource configuration as default for all settlements."
	store.pressed.connect(func():
		Settings.set_option("ResourceOverviewBarConfiguration", now)
		Audio.special("success"))
	var reset := Button.new()
	reset.text = "Reset"
	var custom: Array = Settings.option("ResourceOverviewBarConfiguration")
	if custom.is_empty():
		reset.tooltip_text = "Reset this configuration to the factory default."
	elif custom != now:
		reset.tooltip_text = "Reset this settlement's displayed resources to the default configuration you have saved."
	else:
		reset.tooltip_text = "Reset the default configuration (which you see here) to the factory default for all settlements."
	reset.pressed.connect(func():
		configurations.erase(int(st.id))
		if not custom.is_empty() and custom == now:
			Settings.set_option("ResourceOverviewBarConfiguration", [])
		close_resbar.call_deferred()
		main.hud_dirty = true)
	for b in [store, reset]:
		b.focus_mode = Control.FOCUS_NONE
		row.add_child(b)
	root.add_child(_selection)


## resource_overview_bar_stats.xml under the gold: costs, taxes, trade, balance.
func _toggle_stats() -> void:
	if is_instance_valid(_stats):
		_stats.queue_free()
		_stats = null
		return
	_stats_labels.clear()
	_stats = PanelContainer.new()
	_stats.add_theme_stylebox_override("panel", textbox_style())
	_stats.position = Vector2(10, 110)
	_stats.mouse_filter = Control.MOUSE_FILTER_STOP
	_stats.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed:
			_toggle_stats.call_deferred())
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stats.add_child(box)
	for e in [["images/resbar_stats/expense.png", "Running costs"], ["images/resbar_stats/income.png", "Taxes"],
			["images/resbar_stats/buy.png", "Buy expenses"], ["images/resbar_stats/sell.png", "Sell income"],
			["scales_icon.png", "Balance"]]:
		var row := HBoxContainer.new()
		row.tooltip_text = e[1]
		row.mouse_filter = Control.MOUSE_FILTER_PASS
		var t := TextureRect.new()
		t.texture = tex(e[0])
		t.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(t)
		var l := label("", "LinLibertineBI" if e[1] == "Balance" else "LinLibertineI", 15)
		l.custom_minimum_size = Vector2(64, 0)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(l)
		_stats_labels.append(l)
		box.add_child(row)
	root.add_child(_stats)
	_update_stats()


func _update_stats() -> void:
	if not is_instance_valid(_stats):
		return
	var costs := 0
	var taxes := 0
	for b in main.sim.buildings:
		if main.sim.building_owner(b) == main.sim.me:
			costs += main.sim.running_cost(b)
			taxes += int(b.get("last_tax", 0))
	var sold := 0
	var bought := 0
	for st in main.sim.settlements:
		if st.owner == main.sim.me:
			var month: Array = main.sim.trader.last_month(st.trade)
			sold += int(month[0])
			bought += int(month[1])
	var figures := [-costs, taxes, -bought, sold, taxes - costs + sold - bought]
	for i in figures.size():
		_stats_labels[i].text = "%+d" % figures[i]


## _display_speed, _update_zoom: the buttons go grey at the ends.
func update_ends() -> void:
	if speed_up == null:
		return
	var rates: Array = main.sim.TICK_RATES
	speed_up.disabled = main.tick_rate == 0 or main.tick_rate >= int(rates[-1])
	speed_down.disabled = main.tick_rate == 0 or main.tick_rate <= int(rates[0])
	zoom_in.disabled = main.view_zoom() >= main.ZOOM_MAX - 0.001
	zoom_out.disabled = main.view_zoom() <= main.ZOOM_MIN + 0.001


## _replace_hotkeys_in_widgets: the key as it is set.
func _tip(text: String, action: String) -> String:
	var keys: Array = Hotkeys.bindings().get(action, []).filter(func(k): return k != Hotkeys.UNASSIGNED)
	return Lang.t(text) if keys.is_empty() else Lang.t(text + " ({key})", {"key": Hotkeys.key_name(keys[0]).capitalize()})


## The port's own warnings (the fork says nothing; when the gold is gone buildings stop,
## sim._unpaid_month). Once when the gold lasts only about LOW_MONTHS more months of the
## deficit, once at SOON_MONTHS, once when it is gone (unless buildings stopped then: their
## message says it); again only after the balance or the gold has recovered (no repeats
## while the gold goes up and down near nothing).
const LOW_MONTHS := 10
const SOON_MONTHS := 2
var _gold_warned := 0  # 0 none, 1 low, 2 soon, 3 empty


func _check_gold(gold: int, bal: int) -> void:
	if main.sim.settlements.all(func(st): return st.owner != main.sim.me):
		return
	if bal >= 0 or gold > -bal * LOW_MONTHS * 2:
		_gold_warned = 0
	elif gold <= 0 and _gold_warned < 3:
		_gold_warned = 3
		if main.sim.tick - int(main.sim.player.get("unpaid_stopped_at", -main.sim.MONTH * 2)) > main.sim.MONTH:
			main.ui.add_custom("Your treasury is empty: the running costs of your buildings can no longer be paid. Raise the taxes, sell goods or pause buildings you do not need.")
	elif gold <= -bal * SOON_MONTHS and _gold_warned < 2:
		_gold_warned = 2
		main.ui.add_custom("Your gold lasts only about two more months: then the buildings you need least stop, defense towers first.")
	elif gold <= -bal * LOW_MONTHS and _gold_warned < 1:
		_gold_warned = 1
		main.ui.add_custom("Your gold is running low: your buildings cost more each month than your taxes and trade bring in.")


## Settlement.balance: taxes of the last round minus the running costs, plus the trade.
func balance() -> int:
	var b := 0
	for kind in main.sim.by_kind:  # the local player's (he pays for those outside too)
		var d: Dictionary = main.sim.world.buildings[kind]
		if int(d.running_cost) == 0 and not d.get("settler", false):
			continue  # trees, deposits, fields, ...: neither taxes nor costs (7000 on a big map)
		for building in main.sim.by_kind[kind]:
			if main.sim.building_owner(building) in [main.sim.me, ""]:
				b += int(building.get("last_tax", 0)) - main.sim.running_cost(building)
	for st in main.sim.settlements:  # + sell income - buy expenses of his trade posts
		if st.owner != main.sim.me:
			continue
		var trade: Array = main.sim.trader.last_month(st.trade)
		b += int(trade[0]) - int(trade[1])
	return b


## CityInfo.set_settlement: shown for the settlement under the mouse; hidden a little
## later after leaving it (players moving the mouse up to it from the island).
func on_hover_settlement(st) -> void:
	if st != null:
		city_settlement = st
		city_hide_at = -1
		city_name.text = st.name
		var owner = main.sim.player_by_id(str(st.owner))
		if owner != null:  # the owner's emblem and name
			city_emblem.texture = tex(_emblem_of(main.color_by_id(int(owner.color)).name))
			city_emblem.tooltip_text = str(owner.name)
		var own: bool = st.owner == main.sim.me
		city_name.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if own else Control.CURSOR_ARROW
		city_name.tooltip_text = "Click to change the name of your settlement" if own else ""
		_place_city()
	else:
		city_settlement = null
		city_hide_at = Time.get_ticks_msec() + CITYINFO_UPDATE_DELAY


func _emblem_of(color_name: String) -> String:
	var f := "emblems/settlement_%s.png" % color_name
	return f if ResourceLoader.exists("res://gen/gui/" + f) else "settlement_emblem.png"


# --- settlement name and inhabitants (CityInfo) ----------------------------------------------

func _build_city() -> void:
	city = Control.new()
	city.size = Vector2(252, 40)
	city.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(city)
	var x := 0.0
	image("cityinfo_left.png", Vector2(x, 10), city)
	x += 6
	for i in 24:  # TilingHBox amount 24
		image("cityinfo_fill.png", Vector2(x, 10), city)
		x += 10
	image("cityinfo_right.png", Vector2(x, 10), city)
	# CityInfo owner_emblem: settlement_<colour>.png of the owner (set when hovered)
	city_emblem = image(_emblem_of(main.player_color().name), Vector2(2, -4), city)
	city_emblem.mouse_filter = Control.MOUSE_FILTER_PASS
	city_emblem.tooltip_text = main.player_name
	var people := image("inhabitants.png", Vector2(180, 4), city)
	people.mouse_filter = Control.MOUSE_FILTER_PASS
	people.tooltip_text = "Inhabitants"
	city_name = label("", "LinLibertineI", 15)
	city_name.position = Vector2(45, 12)
	# CityInfo: a click on the name renames the player's settlement
	city_name.mouse_filter = Control.MOUSE_FILTER_STOP
	city_name.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	city_name.tooltip_text = "Click to change the name of your settlement"
	city_name.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT \
				and city_settlement != null and city_settlement.owner == main.sim.me:
			main.rename(city_settlement))
	city.add_child(city_name)
	city_people = label("", "LinLibertineI", 15)
	city_people.position = Vector2(206, 12)
	city_people.size = Vector2(40, 20)
	city_people.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT  # ' {:>4d}'
	city.add_child(city_people)
	_place_city()


## CityInfo._update_position: centred between the resource bar and the minimap ring, or
## centred below the resource bar when there is no room.
func _place_city() -> void:
	if city == null:
		return
	var width: float = root.size.x
	var resbar_w := RES_X + RES_STEP * shown_resources.size()
	var hud_left: float = width - 230 - MARGIN_RIGHT
	var blocked: float = city.size.x + (width - hud_left) + 10
	if blocked < width and width < resbar_w + blocked:
		city.position = Vector2((width - city.size.x) / 2, RES_Y + 66)
	else:
		city.position = Vector2(resbar_w + (width - blocked - resbar_w) / 2, 15)


# --- minimap ring and buttons (minimap.xml) ---------------------------------------------------

func _build_mainhud() -> void:
	mainhud = Control.new()
	mainhud.size = Vector2(230, 235)
	mainhud.anchor_left = 1.0
	mainhud.anchor_right = 1.0
	mainhud.offset_left = -230 - MARGIN_RIGHT
	mainhud.offset_right = -MARGIN_RIGHT
	mainhud.offset_top = MARGIN_TOP
	mainhud.offset_bottom = MARGIN_TOP + 235
	mainhud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(mainhud)
	var ui = main.ui
	ui.minimap = preload("res://scripts/minimap.gd").new(main)
	ui.minimap.position = Vector2(24, 44)
	mainhud.add_child(ui.minimap)
	image("map_bg.png", Vector2.ZERO, mainhud, true)  # its ring and plate: not a click on the map
	var buttons := Control.new()
	buttons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mainhud.add_child(buttons)
	speed_text = label("", "LinLibertineBI", 15)
	speed_text.position = Vector2(40, 40)
	buttons.add_child(speed_text)
	speed_up = image_button("speed_up", Vector2(55, 23), _tip("Increase game speed", "SPEED_UP"), func(_on): main.commands.give("speed_up", []), buttons)
	speed_down = image_button("speed_down", Vector2(20, 55), _tip("Decrease game speed", "SPEED_DOWN"), func(_on): main.commands.give("speed_down", []), buttons)
	zoom_in = image_button("zoom_in", Vector2(120, 25), "Zoom in", func(_on): _zoom(1.25), buttons)
	zoom_out = image_button("zoom_out", Vector2(152, 55), "Zoom out", func(_on): _zoom(0.8), buttons)
	for e in [[speed_up, "speed_up"], [speed_down, "speed_down"], [zoom_in, "zoom_in"], [zoom_out, "zoom_out"]]:
		e[0].texture_disabled = tex(e[1] + "_bw.png")
	var below := Control.new()  # the main buttons under the minimap
	below.position = Vector2(8, 149)
	below.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mainhud.add_child(below)
	image("glass_small.png", Vector2(0, 0), below, true)
	image("glass_small.png", Vector2(35, 28), below, true)
	image("glass_big.png", Vector2(77, 38), below, true)
	image("glass_small.png", Vector2(126, 28), below, true)
	image("glass_small.png", Vector2(157, 0), below, true)
	var tear := image_button("tear", Vector2(3, 2), _tip("Destroy", "DESTROY_TOOL"),
			func(on): main.start_building("demolish") if on else main.stop_building(), below)
	tear.toggle_mode = true
	ui.buttons["demolish"] = tear
	image_button("captainslog", Vector2(39, 32), _tip("Captain's log", "LOGBOOK"), func(_on): main.logbook.toggle(), below)
	image_button("build", Vector2(82, 42), _tip("Build menu", "BUILD_TOOL"), func(_on): ui.buildmenu.toggle(), below)
	image_button("diplomacy", Vector2(130, 32), "Diplomacy", func(_on): ui.diplomacy.toggle(), below)
	image_button("gamemenu", Vector2(160, 0), Lang.t("Game menu ({key})", {"key": "Esc"}), func(_on): main.pause_menu.open(), below)
	image_button("rotate_left", Vector2(53, 1), _tip("Rotate map counterclockwise", "ROTATE_LEFT"), func(_on): main.rotate_view(1), below)
	image_button("rotate_right", Vector2(107, 1), _tip("Rotate map clockwise", "ROTATE_RIGHT"), func(_on): main.rotate_view(-1), below)


## The zoom buttons: one step around the middle of the screen.
func _zoom(factor: float) -> void:
	main._set_zoom(main.view_zoom() * factor, main.get_viewport_rect().size / 2)


# --- the tab panel (TabWidget with TabBG) -----------------------------------------------------

## TabWidget: tab buttons at right-(239 + 12):top+(209 + 6), the tab 11 px over their
## right edge and 52 px higher. TabBG: main_bg_top, n x main_bg_fill, main_bg_bottom.
func _build_tab_area() -> void:
	tab_buttons = VBoxContainer.new()
	tab_buttons.add_theme_constant_override("separation", 3)
	tab_buttons.anchor_left = 1.0
	tab_buttons.anchor_right = 1.0
	tab_buttons.offset_left = -(239 + MARGIN_RIGHT) - 54
	tab_buttons.offset_right = -(239 + MARGIN_RIGHT)
	tab_buttons.offset_top = 209 + MARGIN_TOP
	root.add_child(tab_buttons)
	panel = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _tab_bg())
	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.offset_left = -(239 + MARGIN_RIGHT) - 11
	panel.offset_right = panel.offset_left + 251
	panel.offset_top = 209 + MARGIN_TOP - 52
	panel.custom_minimum_size = Vector2(251, 60 + 7 * 50 + 88)  # TabBG amount 7
	# the wheel its controls leave (a scroll area at its end) stops here and does not zoom
	# the map (it did while a panel's list was scrolled)
	panel.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN,
				MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT]:
			panel.accept_event())
	panel.visible = false
	root.add_child(panel)
	root.move_child(tab_buttons, -1)  # the tab buttons lie over the panel's edge


## top + fill + bottom as one texture; the middle tiles (TabBG's 50 px panels).
func _tab_bg() -> StyleBoxTexture:
	var top := tex("main_bg_top.png").get_image()
	var fill := tex("main_bg_fill.png").get_image()
	var bottom := tex("main_bg_bottom.png").get_image()
	for img in [top, fill, bottom]:
		img.decompress()
		img.convert(Image.FORMAT_RGBA8)
	var w := top.get_width()
	var whole := Image.create(w, top.get_height() + fill.get_height() + bottom.get_height(), false, Image.FORMAT_RGBA8)
	whole.blit_rect(top, Rect2i(Vector2i.ZERO, top.get_size()), Vector2i.ZERO)
	whole.blit_rect(fill, Rect2i(Vector2i.ZERO, fill.get_size()), Vector2i(0, top.get_height()))
	whole.blit_rect(bottom, Rect2i(Vector2i.ZERO, bottom.get_size()), Vector2i(0, top.get_height() + fill.get_height()))
	var sb := StyleBoxTexture.new()
	sb.texture = ImageTexture.create_from_image(whole)
	sb.texture_margin_top = top.get_height()
	sb.texture_margin_bottom = bottom.get_height()
	sb.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	sb.content_margin_left = 20
	sb.content_margin_right = 20
	sb.content_margin_top = 72
	sb.content_margin_bottom = 75  # above the ornament of main_bg_bottom
	return sb


## Shows a content control in the panel with these tabs ([icon base, tooltip, active]).
func show_panel(content: Control, tabs: Array, on_tab: Callable) -> void:
	close_resbar()  # ResourceOverviewBar._on_tab_widget_changed
	panel.grow_horizontal = Control.GROW_DIRECTION_END  # (the build menu's scroll bar: buildmenu.gd fit)
	for c in panel.get_children():
		panel.remove_child(c)
	panel.add_child(content)
	panel.visible = true
	for c in tab_buttons.get_children():
		c.queue_free()
	for i in tabs.size():
		var t: Array = tabs[i]
		var box := Control.new()
		box.custom_minimum_size = Vector2(50, 52)
		var bg := TextureRect.new()
		bg.texture = tex("tab_active_xxl.png" if t[2] else "tab_dark.png")
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(bg)
		var b := TextureButton.new()
		if str(t[0]).ends_with(".png"):  # one image for every state (the diplomacy emblems)
			b.texture_normal = tex(t[0])
			b.texture_hover = tex(t[0])
		else:
			b.texture_normal = tex("%s_%s.png" % [t[0], "a" if t[2] else "u"])
			b.texture_hover = tex("%s_%s.png" % [t[0], "a" if t[2] else "h"])
		b.custom_minimum_size = Vector2(50, 50)
		b.focus_mode = Control.FOCUS_NONE
		b.tooltip_text = t[1]
		b.pressed.connect(on_tab.bind(i))
		box.add_child(b)
		tab_buttons.add_child(box)
	tab_buttons.visible = true


func hide_panel(content: Control) -> void:
	if content.get_parent() == panel:
		panel.remove_child(content)
		panel.visible = false
		for c in tab_buttons.get_children():
			c.queue_free()
