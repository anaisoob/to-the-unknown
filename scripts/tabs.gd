extends RefCounted
## The selection's tabs as in the fork (horizons/gui/tabs, content/gui/xml/ingame/tabwidget):
## each building lists its tab classes in its yaml (SelectableComponent tabs). Ported so far:
## every tab of the buildings the port has (production, generic, inventory, account, main
## square and tiers, settler, ships, trade, buy/sell, signal fire, boat builder, tower,
## resource deposit). Buildings without tabs in the fork are not selectable (main.selectable).

const Main := preload("res://scripts/main.gd")
const ICON_HEIGHT := 53            # ImageFillStatusButton CELL_SIZE[1] + PADDING
const CELL := Vector2(54, 50)      # ImageFillStatusButton.CELL_SIZE
const PRODUCTION := ["ProductionOverviewTab", "LumberjackOverviewTab", "SmallProductionOverviewTab"]
const TIER_TABS := ["MainSquareSailorsTab", "MainSquarePioneersTab", "MainSquareSettlersTab",
	"MainSquareCitizensTab", "MainSquareMerchantsTab", "MainSquareAristocratsTab"]
const PORTED := PRODUCTION + ["GenericOverviewTab", "InventoryTab", "AccountTab", "MainSquareOverviewTab",
	"SettlerOverviewTab", "TradeShipOverviewTab", "TradeTab", "BuySellTab", "SignalFireOverviewTab",
	"BuildRelatedTab", "BoatbuilderTab", "BoatbuilderTradeTab", "BoatbuilderWar2Tab",
	"BoatbuilderFisherTab", "BoatbuilderWar1Tab", "FightingShipOverviewTab", "EnemyShipOverviewTab", "TowerOverviewTab",
	"ResourceDepositOverviewTab"] + TIER_TABS
# TabInterface.icon_path of the tab classes (icons/tabwidget/...)
# BoatbuilderSelectTab classes: the ships they offer (only those ported)
const SHOWCASES := {
	"BoatbuilderFisherTab": ["Fisher boats", "icons/tabwidget/boatbuilder/fisher", []],
	"BoatbuilderTradeTab": ["Trade boats", "icons/tabwidget/boatbuilder/trade", ["HUKER_SHIP"]],
	"BoatbuilderWar1Tab": ["War boats", "icons/tabwidget/boatbuilder/war1", []],
	"BoatbuilderWar2Tab": ["War ships", "icons/tabwidget/boatbuilder/war2", ["FRIGATE"]],
}
const QUEUE_ICONS := 4  # UnitbuilderTabBase: the room for the queue's thumbnails
const ICONS := {"SelectMultiTab": "icons/tabwidget/common/inventory", 
	"BuildRelatedTab": "icons/tabwidget/production/related",
	"InventoryTab": "icons/tabwidget/common/inventory",
	"AccountTab": "icons/tabwidget/warehouse/account",
	"MainSquareOverviewTab": "icons/tabwidget/warehouse/account",
	"BuySellTab": "icons/tabwidget/warehouse/buysell",
	"TradeTab": "icons/tabwidget/warehouse/buysell",
	"TradeShipOverviewTab": "icons/tabwidget/ship/ship_inv",
	"FightingShipOverviewTab": "icons/tabwidget/ship/ship_inv",
	"EnemyShipOverviewTab": "icons/tabwidget/ship/ship_inv",
	"BoatbuilderTab": "icons/tabwidget/boatbuilder/fisher",
}
const HELP := {"SettlerOverviewTab": "Settler overview", "SelectMultiTab": "Selected Units", 
	"BuildRelatedTab": "Build related buildings", "SignalFireOverviewTab": "Overview",
	"BoatbuilderTab": "Boat builder overview",
	"ProductionOverviewTab": "Production overview", "LumberjackOverviewTab": "Production overview",
	"SmallProductionOverviewTab": "Production overview", "GenericOverviewTab": "Overview",
	"InventoryTab": "Settlement inventory", "AccountTab": "Account",
	"MainSquareOverviewTab": "Main square overview", "BuySellTab": "Buy/Sell",
	"TradeShipOverviewTab": "Ship overview", "TradeTab": "Trade",
	"FightingShipOverviewTab": "Ship overview", "EnemyShipOverviewTab": "Ship overview",
	"TowerOverviewTab": "Tower overview", "EnemyWarehouseOverviewTab": "Warehouse overview",
}

const Dialogs := preload("res://scripts/dialogs.gd")
var main: Main
var refreshers: Array = []         # callables of the shown tab, called every 0.25 s
var cogs: Array = []               # the turning cogs (animations/cogs/large)
var small_cogs: Array = []         # the farm's (animations/cogs/small)
var exchange := 5                  # TradeTab: tons per click (1, 5, 10, 20, 50); the fork starts at 50
var found_button: TextureButton    # the ship's "Build settlement" (tests, the tutorial's ring)
var trade_button: TextureButton    # the ship's Load/Unload (the tutorial's ring)
var trade_goods: Control = null    # the open TradeTab's warehouse goods (cells with meta "res"; the tutorial's ring)
var hold_grid: Control              # a warship's hold on its first tab (the tutorial rings its cannons)
var route_button: TextureButton    # the ship's "Configure trade route" (the tutorial's ring)
var order_buttons := {}            # unit -> a boat builder's "Build this ship!" (the tutorial's ring)
var plant_button: Control = null  # the shown lumberjack's "Fill range with trees" (the tutorial's ring)
var buysell_ui := {}               # the Buy/Sell tab shown: "slots" [[res button, slider]], "picker", "pick" {res: button} (the tutorial's ring)
var st = null                      # the settlement of the shown building (instance.settlement)


func _init(view: Main) -> void:
	main = view
	for i in 12:
		cogs.append(_tex("images/animations/cogs/large/%d.png" % i))
		small_cogs.append(_tex("images/animations/cogs/small/%d.png" % i))


static func _tex(path: String) -> Texture2D:
	return preload("res://scripts/guitex.gd").load_gui(path)


func hud():
	return main.ui.hud


## The tab classes of a selected building or ship (legacy: the older panel).
func tabs_of(o: Dictionary) -> Array:
	var names: Array = []
	if o.has("ticks"):
		if o.get("trader", false):
			names = ["TraderShipOverviewTab"]
		elif o.get("owner") != main.sim.me:
			names = ["EnemyShipOverviewTab"]  # enemy_tabs (the pirate's, another player's)
		elif o.has("weapons"):
			names = ["FightingShipOverviewTab", "TradeTab"]  # frigate.yaml
		else:
			names = ["TradeShipOverviewTab", "TradeTab"]  # huker.yaml
	else:
		var d: Dictionary = main.world.buildings.get(o.kind, {})
		var owner: String = main.sim.building_owner(o)
		if owner != "" and owner != main.sim.me:  # SelectableComponent: enemy_tabs
			if o.kind == "warehouse":
				return ["EnemyWarehouseOverviewTab"]
			if "ResourceDepositOverviewTab" in d.get("tabs", []):
				return ["ResourceDepositOverviewTab"]
			return ["EnemyBuildingOverviewTab"]
		for t in d.get("tabs", []):
			var level := TIER_TABS.find(t)
			if level >= 0 and (level > main.sim.settler_level or level >= main.world.tier_names.size()):
				continue  # MainSquareSettlerLevelTab.shown_for: the tiers reached
			var name: String = "legacy" if not t in PORTED else t
			if not name in names:
				names.append(name)
	if names.is_empty():
		names = ["legacy"]
	# SelectableComponent.initialize: a tab for the related buildings (table related_buildings)
	if not o.has("ticks") and not main.world.buildings.get(o.kind, {}).get("related_menu", []).is_empty():
		names.append("BuildRelatedTab")
	return names


## [icon base, tooltip] for the TabWidget button.
func button_of(name: String) -> Array:
	if SHOWCASES.has(name):
		return [SHOWCASES[name][1], SHOWCASES[name][0]]
	var level := TIER_TABS.find(name)
	if level >= 0:
		return ["icons/tabwidget/mainsquare/inhabitants%d" % level, main.world.tier_names[level]]
	return [ICONS.get(name, "icons/tabwidget/common/building_overview"), HELP.get(name, "Overview")]


## A new content control for the tab (211 px wide, in the parchment panel).
func make(o: Dictionary, name: String) -> Control:
	refreshers.clear()
	st = main.sim.settlement_of(o) if o.has("origin") else null
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(211, 0)
	box.add_theme_constant_override("separation", 4)
	if name in PRODUCTION:
		_production(o, box, name == "SmallProductionOverviewTab")
		if name == "LumberjackOverviewTab":
			_tree_area(o, box)
	elif name == "SelectMultiTab":
		_multi(box)
	elif name == "TraderShipOverviewTab":  # overview_tradership.xml
		headline(str(o.name), box)
		var picture := TextureRect.new()
		picture.texture = _tex("images/objects/ships/trader.png")
		picture.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		box.add_child(picture)
		box.add_child(_hr())
		var about := Label.new()
		about.text = "This is the free trader's ship. It will visit you from time to time to buy or sell goods."
		about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		about.custom_minimum_size = Vector2(205, 0)
		box.add_child(about)
	elif name == "GenericOverviewTab":
		_generic(o, box)
	elif name == "TowerOverviewTab":  # overview_tower.xml: the settlement's name as headline
		headline(_st_name(), box)
		var tower_name := Label.new()
		tower_name.text = Lang.t("Name:") + " " + main.ui.display_name(o)
		box.add_child(tower_name)
		_running_costs_row(o, box, false)
		if main.sim.building_owner(o) == main.sim.me:  # the port's: switch it off to save gold
			var row := HBoxContainer.new()
			var toggle := TextureButton.new()
			toggle.focus_mode = Control.FOCUS_NONE
			toggle.pressed.connect(func():
				main.commands.give("tower_toggle", [int(o.id)])
				refresh())
			row.add_child(toggle)
			var state := Label.new()
			state.autowrap_mode = TextServer.AUTOWRAP_WORD
			state.custom_minimum_size = Vector2(150, 0)
			state.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(state)
			box.add_child(row)
			refreshers.append(func():
				var off: bool = o.get("tower_off", false)
				var base := "icons/templates/production/toggle_%s" % ("inactive" if off else "active")
				toggle.texture_normal = _tex(base + ".png")
				toggle.texture_hover = _tex(base + "_h.png")
				toggle.texture_pressed = _tex(base + "_d.png")
				toggle.tooltip_text = "Switch the tower on" if off else "Switch the tower off"
				state.text = Lang.t("Switched off: it does not fire.") if off else Lang.t("It fires at enemy warships in reach."))
	elif name == "InventoryTab":
		_inventory(box)
	elif name in ["AccountTab", "MainSquareOverviewTab"]:
		_account(o, box)
	elif name == "TradeShipOverviewTab":
		_ship(o, box)
	elif name == "FightingShipOverviewTab":
		_ship(o, box, true)
	elif name == "EnemyShipOverviewTab":
		_enemy_ship(o, box)
	elif name == "EnemyBuildingOverviewTab":
		_enemy_building(o, box)
	elif name == "EnemyWarehouseOverviewTab":
		_enemy_warehouse(box)
	elif name == "TradeTab":
		_trade(o, box)
	elif name == "BoatbuilderTab":
		_boatbuilder(o, box)
	elif SHOWCASES.has(name):
		_showcase(o, name, box)
	elif name == "BuildRelatedTab":
		_related(o, box)
	elif name == "SignalFireOverviewTab":
		_signalfire(o, box)
	elif name == "BuySellTab":
		_buysell(box)
	elif name == "SettlerOverviewTab":
		_settler(o, box)
	elif name == "ResourceDepositOverviewTab":
		_deposit(o, box)
	elif name in TIER_TABS:
		_tier(TIER_TABS.find(name), box)
	refresh()
	return box


func refresh() -> void:
	for r in refreshers:
		r.call()


# --- pieces ----------------------------------------------------------------------------------

func headline(text: String, box: Control) -> Label:
	var h: Label = hud().label(text, "LinLibertineC", 18)
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(h)
	var hr := TextureRect.new()
	hr.texture = _tex("hr.png")
	hr.stretch_mode = TextureRect.STRETCH_KEEP
	box.add_child(hr)
	return h


## A headline a click renames (the ship tab's name, the settlement's in its tabs).
func renamable(h: Label, obj, tip: String) -> void:
	if obj == null:
		return
	h.tooltip_text = tip
	h.mouse_filter = Control.MOUSE_FILTER_STOP
	h.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	h.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			main.rename(obj))


func icon(path: String, tip := "") -> TextureRect:
	var t := TextureRect.new()
	t.texture = _tex(path)
	t.tooltip_text = tip
	t.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	return t


func res_name(r: String) -> String:
	return str(main.world.resources[r].name).capitalize()


## ImageFillStatusButton: the 32 px icon, the amount under it, a green bar to the right
## (how full the slot is) and for inputs a marker at the amount one production needs.
func fill_button(r: String, amount: Callable, limit: Callable, marker := 0, register := true) -> Control:
	var c := Control.new()
	c.custom_minimum_size = CELL
	c.tooltip_text = res_name(r)
	var t := TextureRect.new()
	t.texture = _tex("icons/resources/32/%03d.png" % int(r))
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(t)
	var bar := TextureRect.new()
	bar.texture = _tex("images/tabwidget/green_line.png")
	bar.stretch_mode = TextureRect.STRETCH_SCALE
	bar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(bar)
	var mark: TextureRect = null
	if marker > 0:
		mark = TextureRect.new()
		mark.texture = _tex("icons/templates/production/marker.png")
		mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		mark.size = Vector2(5, 1)
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(mark)
	var l := Label.new()
	l.position = Vector2(9, 28)
	c.add_child(l)
	var update := func():
		var n: int = amount.call()
		var lim: int = maxi(1, limit.call())
		var h := 32 * clampi(n * 100 / lim, 0, 100) / 100
		bar.size = Vector2(4, h)
		bar.position = Vector2(32, 32 - h)
		if marker > 0:
			mark.position = Vector2(31, 32 - 32 * clampi(marker * 100 / lim, 0, 100) / 100)
		l.text = str(n)
	c.set_meta("update", update)
	if register:
		refreshers.append(update)
	else:
		update.call()
	return c


func value_row(icon_path: String, text: String, value: Callable, box: Control, tip := "") -> void:
	var row := Control.new()
	row.custom_minimum_size = Vector2(211, 20)
	if icon_path != "":
		var i := icon(icon_path, tip)
		i.position = Vector2(0, 2)
		row.add_child(i)
	var l := Label.new()
	l.text = text
	l.position = Vector2(19, 0)
	row.add_child(l)
	var v := Label.new()
	v.position = Vector2(150, 0)
	v.size = Vector2(55, 20)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(v)
	refreshers.append(func(): v.text = str(value.call()))
	box.add_child(row)


# --- ProductionOverviewTab ------------------------------------------------------------------

func _running_costs_row(o: Dictionary, box: Control, utilization := true) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	row.add_child(icon("icons/resources/running_costs.png", "Running costs"))
	var cost := Label.new()
	refreshers.append(func(): cost.text = str(main.sim.running_cost(o)))
	cost.tooltip_text = "Running costs"
	cost.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(cost)
	if utilization:
		var gap := Control.new()
		gap.custom_minimum_size = Vector2(40, 0)
		row.add_child(gap)
		row.add_child(icon("icons/resources/cap_util.png", "Capacity utilization"))
		var u := Label.new()
		u.tooltip_text = "Capacity utilization"
		u.mouse_filter = Control.MOUSE_FILTER_PASS
		row.add_child(u)
		refreshers.append(func(): u.text = "%d%%" % roundi(main.sim.utilization(o) * 100))
	box.add_child(row)


## The port's: what the colours of its selection mean (the yellow circle and the green
## houses were easy to take for the same), and a warning when nothing within the circle
## provides what it fetches.
func _range_notes(o: Dictionary, box: Control) -> void:
	var d: Dictionary = main.world.buildings.get(o.kind, {})
	var lines := []
	if int(d.get("radius", 0)) > 0 and not d.get("collectors", {}).is_empty():
		lines.append(Lang.t("The yellow area: where its workers fetch what it needs."))
	for k in main.world.buildings:
		if main.world.buildings[k].get("settler", false) and o.kind in main.world.buildings[k].get("related", []):
			lines.append(Lang.t("The green houses: those whose residents come here."))
			break
	if not lines.is_empty():
		var about := Label.new()
		about.text = "\n".join(lines)
		about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		about.custom_minimum_size = Vector2(200, 0)
		about.theme_type_variation = "Small"
		box.add_child(about)
	var lacking := Label.new()
	lacking.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lacking.custom_minimum_size = Vector2(200, 0)
	lacking.theme_type_variation = "Small"
	lacking.add_theme_color_override("font_color", Color(0.6, 0.1, 0.05))
	box.add_child(lacking)
	var shown := [-1]
	refreshers.append(func():
		if shown[0] == main.sim.change_id:
			return
		shown[0] = main.sim.change_id
		var missing: Array = main.sim.unsupplied(o)
		var shared := ""
		if o.kind == "fisherman":
			var grounds: Array = main.sim.fish_grounds(o)
			if int(grounds[1]) > 0:
				shared = Lang.t("{shared} of its {all} fish grounds are also fished by another fisherman: both catch less there.",
						{"shared": grounds[1], "all": grounds[0]})
		lacking.visible = not missing.is_empty() or shared != ""
		lacking.text = shared
		if not missing.is_empty():
			var makers := []  # who makes it (a distillery for liquor)
			for k in main.world.buildings:
				var bd: Dictionary = main.world.buildings[k]
				if int(bd.get("tier", -1)) >= 0 and int(bd.tier) <= int(main.sim.settler_level) and not bd.get("field", false) and bd.get("costs", {}).size() > 0 \
						and bd.productions.any(func(l): return missing.any(func(r): return l.produces.has(r))):
					makers.append(str(bd.name))
			lacking.text = ((shared + "\n") if shared != "" else "") + Lang.t("Nothing in the yellow area provides {names}: build a storage tent or {makers} there.",
					{"names": ", ".join(missing.map(func(r): return str(main.world.resources[r].name))),
					"makers": " / ".join(makers.slice(0, 2)) if not makers.is_empty() else Lang.t("a producer")}))


func _production(o: Dictionary, box: Control, small := false) -> void:
	var h := headline(main.ui.display_name(o), box)
	h.tooltip_text = "Click: what it makes and takes, and how many it feeds"  # the building's card
	h.mouse_filter = Control.MOUSE_FILTER_STOP
	h.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	h.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			preload("res://scripts/buildingcard.gd").open(main, str(o.kind)))
	_running_costs_row(o, box)
	if not small:
		for i in o.lines.size():
			box.add_child(_line(o, i))
		_range_notes(o, box)
		return
	# SmallProductionOverviewTab (overview_farm.xml): only the lines with a field in range
	# that provides what they take, small toggles, in a scroll area 210 wide (UH: 210x320;
	# ours as tall as the lines where the window has room, so the pastry shop's three fit)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(210, 320)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	preload("res://scripts/buildmenu.gd")._thin_bar(scroll.get_v_scroll_bar())
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override("separation", 4)
	scroll.add_child(lines)
	box.add_child(scroll)
	for i in _displayed_lines(o):
		lines.add_child(_line(o, i, true))
	_fit_lines.call_deferred(scroll, lines)


## As tall as the lines, but no lower than the window has room for (as buildmenu.gd fit).
func _fit_lines(scroll: ScrollContainer, lines: Control) -> void:
	if not is_instance_valid(scroll) or not scroll.is_inside_tree():
		return
	var panel: Control = hud().panel
	var room: float = scroll.get_viewport().get_visible_rect().size.y - scroll.get_global_rect().position.y \
			- panel.get_theme_stylebox("panel").content_margin_bottom - 8
	var need: float = lines.get_combined_minimum_size().y
	scroll.custom_minimum_size.y = minf(need, maxf(room, 150.0))
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN if need > room else Control.GROW_DIRECTION_END


## get_displayed_productions: the lines (by line id) that consume what the fields in the
## building's range provide (PastryShop.get_providers: any building, a farm or warehouse too).
func _displayed_lines(o: Dictionary) -> Array:
	var possible := {}
	var r := int(main.sim.data(o).radius)
	var any: bool = o.kind == "pastryshop"
	for f in main.sim.buildings:
		if (any or main.sim.data(f).field) and not is_same(f, o) and main.sim.rects_distance2(o, f) <= r * r:
			for res in main.sim.provided(f):
				possible[str(res)] = true
	var out := []
	for i in o.lines.size():
		for res in o.lines[i].line.consumes:
			if possible.has(str(res)):
				out.append(i)
				break
	return out


## overview_productionline.xml: inputs, arrows, the toggle (cogs while producing), outputs;
## small: overview_farmproductionline.xml (44 px toggle and cogs).
func _line(o: Dictionary, i: int, small := false) -> Control:
	var p: Dictionary = o.lines[i]
	var line: Dictionary = p.line
	var ins: Array = line.consumes.keys()
	var outs: Array = line.produces.keys()
	var c := Control.new()
	var rows := maxi(1, maxi(ins.size(), outs.size()))
	c.custom_minimum_size = Vector2(205, rows * ICON_HEIGHT + 4)
	var center_y := (ICON_HEIGHT / 2) * (rows - 1)
	var in_y := (ICON_HEIGHT / 2) * maxi(0, outs.size() - maxi(1, ins.size()))
	var out_y := (ICON_HEIGHT / 2) * maxi(0, ins.size() - maxi(1, outs.size()))
	if ins.size() > 0:
		_arrows(c, ins.size(), 58, center_y, false)
	if outs.size() > 0:
		_arrows(c, outs.size(), 96, center_y, true)
	for k in ins.size():
		var r: String = ins[k]
		var b := fill_button(r, func(): return main.sim.amount(o, r), func(): return main.sim.limit(o, r),
				int(line.consumes[r]))
		b.position = Vector2(1, in_y + k * ICON_HEIGHT)
		c.add_child(b)
		_link_to_producers(o, r, b)
		var n := Label.new()
		n.text = str(int(line.consumes[r]))
		n.position = Vector2(60, in_y + k * ICON_HEIGHT + 15)
		c.add_child(n)
	for k in outs.size():
		var r: String = outs[k]
		var b := fill_button(r, func(): return main.sim.amount(o, r), func(): return main.sim.limit(o, r))
		b.position = Vector2(160, out_y + k * ICON_HEIGHT)
		c.add_child(b)
		var n := Label.new()
		n.text = str(int(line.produces[r]))
		n.position = Vector2(142, out_y + k * ICON_HEIGHT + 15)
		c.add_child(n)
	var bg := TextureRect.new()  # msg_button behind the cogs while producing
	bg.texture = _tex("images/buttons/msg_button%s.png" % ("_small" if small else ""))
	bg.position = Vector2(82 if small else 80, center_y + ICON_HEIGHT / 2 - 22 - 2)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(bg)
	var toggle := TextureButton.new()
	toggle.position = bg.position
	toggle.focus_mode = Control.FOCUS_NONE
	toggle.pressed.connect(func():
		main.commands.give("line", [int(o.id), i])
		refresh())
	c.add_child(toggle)
	refreshers.append(func():
		var paused: bool = p.get("paused", false)
		var producing: bool = p.state == "producing" and not paused
		var base := "icons/templates/production/toggle_%s%s" % ["small_" if small else "", "inactive" if paused else "active"]
		bg.visible = producing
		if producing:  # PychanAnimation at 12 frames per second
			var frames: Array = small_cogs if small else cogs
			toggle.texture_normal = frames[(Time.get_ticks_msec() / 83) % frames.size()]
			toggle.texture_hover = toggle.texture_normal
		else:
			toggle.texture_normal = _tex(base + ".png")
			toggle.texture_hover = _tex(base + "_h.png")
		toggle.texture_pressed = _tex(base + "_d.png")
		toggle.tooltip_text = "Start production" if paused else "Pause production")
	return c


## ProductionOverviewTab._draw_pretty_arrows
func _arrows(c: Control, amount: int, x: int, y: int, out: bool) -> void:
	var d := "icons/templates/production/"
	if amount % 2:
		var mid := icon(d + ("production_arrow_head.png" if out else "production_arrow_start.png"))
		mid.position = Vector2(x, 17 + y)
		c.add_child(mid)
	for res in amount / 2:
		var offset := -17 + (ICON_HEIGHT / 2) * (2 * res + (amount % 2) + 1)
		var top := icon(d + ("production_arrowhead_top.png" if out else "production_arrow_top.png"))
		top.position = Vector2(x, y - offset)
		c.add_child(top)
		var bottom := icon(d + ("production_arrowhead_bottom.png" if out else "production_arrow_bottom.png"))
		bottom.position = Vector2(x, y + offset)
		c.add_child(bottom)
		if amount > 3 + 2 * res:
			var down := icon(d + ("production_arrowhead_connect_down.png" if out else "production_arrow_connect_down.png"))
			down.position = Vector2(98, y - offset)
			c.add_child(down)
			var up := icon(d + ("production_arrowhead_connect_up.png" if out else "production_arrow_connect_up.png"))
			up.position = Vector2(98, y + offset)
			c.add_child(up)


# --- GenericOverviewTab ------------------------------------------------------------------------

func _generic(o: Dictionary, box: Control) -> void:
	headline("Building overview", box)
	var name := Label.new()
	name.text = Lang.t("Name:") + " " + main.ui.display_name(o)
	box.add_child(name)
	_running_costs_row(o, box, false)


# --- ResourceDepositOverviewTab (overview_resourcedeposit.xml) ----------------------------------

## What is left in a clay pit's, stone pit's or mine's deposit; the bars run from 0 to the
## most a deposit of the kind can hold (get_res_ranges), not from its own start.
func _deposit(o: Dictionary, box: Control) -> void:
	headline("Resource deposit", box)
	for text in ["This is a resource deposit where you can build a mine to dig up resources.",
			"It contains these resources:"]:
		var l := Label.new()
		l.text = text
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(200, 0)
		box.add_child(l)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	box.add_child(row)
	var ranges: Dictionary = main.world.buildings[o.kind].get("deposit", {})
	for r in ranges:
		var cell := Control.new()
		cell.custom_minimum_size = CELL
		cell.add_child(icon("images/background/inv_bg.png"))
		var top := int(ranges[r][1])
		var fb := fill_button(r, func(): return main.sim.amount(o, r), func(): return top)
		fb.position = Vector2(4, 4)
		for l in fb.get_children():  # Inventory: the exact amount of a deposit is not told
			if l is Label:
				l.visible = false
		cell.add_child(fb)
		row.add_child(cell)


# --- a line's inputs lead to their producers (ProductionOverviewTab._link_to_producers) -----

## The kinds a player can build that produce a good, lowest tier first.
func _producers_of(r: String) -> Array:
	var out := []
	for k in main.world.buildings:
		var d: Dictionary = main.world.buildings[k]
		if d.get("costs", {}).is_empty():
			continue
		if d.productions.any(func(p): return p.produces.has(r)):
			out.append(k)
	out.sort_custom(func(a, b):
		var ta: int = int(main.world.buildings[a].tier)
		var tb: int = int(main.world.buildings[b].tier)
		return ta < tb or (ta == tb and int(main.world.buildings[a].bid) < int(main.world.buildings[b].bid)))
	return out


static var _producer_cycle := {}  # "settlement good" -> the producer shown last


func _link_to_producers(o: Dictionary, r: String, b: Control) -> void:
	var kinds := _producers_of(r)
	if kinds.is_empty():
		return
	var names: Array = kinds.map(func(k): return str(main.world.buildings[k].name))
	var lines := [res_name(r), Lang.t("Produced by: {buildings}", {"buildings": ", ".join(names)})]
	var mine := _own_producers(o, kinds)
	var can: Array = kinds.filter(func(k): return main.ui.buildmenu.available(k))
	if not mine.is_empty():
		lines.append(Lang.t("Click: show your {building}", {"building": str(main.world.buildings[mine[0].kind].name)}))
	elif not can.is_empty():
		lines.append(Lang.t("Click: build {building}", {"building": str(main.world.buildings[can[0]].name)}))
	else:
		var tier := int(main.world.buildings[kinds[0]].tier)
		lines.append(Lang.t("Available from the {tier} tier", {"tier": str(main.world.tier_names[mini(tier, main.world.tier_names.size() - 1)])}))
	b.tooltip_text = "\n".join(lines)
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	b.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			_go_to_producer.call_deferred(o, r, kinds))


## find_own_producers: in the building's settlement, the nearest first; not single trees.
func _own_producers(o: Dictionary, kinds: Array) -> Array:
	var ost = main.sim.settlement_of(o)
	var out := []
	for k in kinds:
		if k == "tree":
			continue
		for p in main.sim.of_kind(k):
			if ost != null and is_same(main.sim.settlement_of(p), ost):
				out.append(p)
	out.sort_custom(func(a, b):
		var da: int = main.sim.rects_distance2(a, o)
		var db: int = main.sim.rects_distance2(b, o)
		return da < db or (da == db and int(a.id) < int(b.id)))
	return out


func _go_to_producer(o: Dictionary, r: String, kinds: Array) -> void:
	var mine := _own_producers(o, kinds)
	if not mine.is_empty():
		var key := "%d %s" % [int(main.sim.settlement_of(o).id), r]
		var i: int = (int(_producer_cycle.get(key, -1)) + 1) % mine.size()
		_producer_cycle[key] = i
		main.ui.select(mine[i])
		main.multi.center(mine[i])
		return
	for k in kinds:
		if main.ui.buildmenu.available(k):  # IngameGui.start_building
			main.ui.select(null)
			main.start_building(k)
			return


# --- SelectMultiTab (overview_select_multi.xml, unit_entry_widget.xml) ----------------------------

func _multi(box: Control) -> void:
	headline("Selected Units", box)
	var grid := GridContainer.new()
	grid.columns = 4
	box.add_child(grid)
	var types := {}  # unit or building kind -> what is selected of it
	for o in main.multi.items:
		var t := str(o.get("unit", "")) if o.has("ticks") else str(o.kind)
		if not types.has(t):
			types[t] = []
		types[t].append(o)
	var entries: Array = types.values()
	if entries.size() == 1:  # one type: each on its own
		entries = entries[0].map(func(o): return [o])
	for e in entries.slice(0, 12):
		grid.add_child(_unit_entry(e, types.size() > 1))
	if entries.size() > 12:
		var more := Label.new()
		more.text = "+ %d" % (entries.size() - 12)
		box.add_child(more)
	var warships: Array = main.multi.items.filter(func(o): return o.has("ticks") and o.has("weapons") and main.multi.own(o))
	if warships.is_empty():
		return
	box.add_child(_hr())
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	var buttons := {}
	for name in main.sim.combat.STANCE_NAMES:
		var b := TextureButton.new()
		b.focus_mode = Control.FOCUS_NONE
		b.tooltip_text = STANCE_HELP[name]
		b.pressed.connect(func():
			for s in warships:
				main.commands.give("stance", [int(s.id), name]))
		row.add_child(b)
		buttons[name] = b
	box.add_child(row)
	refreshers.append(func():
		for name in buttons:
			var on: bool = warships.all(func(s): return s.get("stance") == name)
			var tex := _tex("icons/units/stances/%s%s.png" % [name, "" if on else "_gr"])
			if buttons[name].texture_normal != tex:
				buttons[name].texture_normal = tex)


## UnitEntry: the picture, how many, their health; a click leaves only these selected.
func _unit_entry(list: Array, numbered: bool) -> Control:
	var o: Dictionary = list[0]
	var c := Control.new()
	c.custom_minimum_size = Vector2(50, 50)
	var b := TextureButton.new()
	b.ignore_texture_size = true
	b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	b.size = Vector2(48, 48)
	b.focus_mode = Control.FOCUS_NONE
	if o.has("ticks"):
		b.texture_normal = _tex("icons/thumbnails/%d.png" % int(main.sim.ship_data(o).get("uid", 0)))
		if b.texture_normal == null:
			b.texture_normal = _tex("icons/thumbnails/unknown_unit.png")
		b.tooltip_text = str(o.name) if list.size() == 1 else str(main.sim.ship_data(o).get("name", ""))
	else:
		b.texture_normal = main.ui.atlas_icon(main._image(o))
		b.tooltip_text = main.ui.display_name(o)
	b.pressed.connect(func(): main.multi.choose.call_deferred(list))
	c.add_child(b)
	if numbered:
		var n := Label.new()
		n.text = str(list.size())
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(n)
	var red := TextureRect.new()
	red.texture = _tex("images/tabwidget/red_line.png")
	var green := TextureRect.new()
	green.texture = _tex("images/tabwidget/green_line.png")
	for t in [red, green]:
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_SCALE
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		t.position = Vector2(44, 0)
		t.size = Vector2(4, 48)
		c.add_child(t)
	refreshers.append(func():
		var have := 0.0
		var full := 0.0
		for u in list:
			var m: float = float(main.sim.ship_data(u).get("maxhealth", 0)) if u.has("ticks") else main.sim.max_health(u)
			full += m
			have += float(u.get("health", m))
		var h := 48.0 * (have / full if full > 0.0 else 1.0)
		green.position.y = 48.0 - h
		green.size = Vector2(4, h))
	return c


# --- InventoryTab (island_inventory.xml) -------------------------------------------------------

func _inventory(box: Control) -> void:
	headline("Settlement inventory", box)
	var grid := GridContainer.new()
	grid.columns = 4  # items_per_line
	grid.add_theme_constant_override("h_separation", 0)
	grid.add_theme_constant_override("v_separation", 0)
	box.add_child(grid)
	var legend := Label.new()
	box.add_child(legend)
	var shown := [""]
	var cells := []
	refreshers.append(func():
		for u in cells:
			u.call()
		var inv: Dictionary = _st_inv()
		var goods: Array = inv.keys().filter(func(r):
			return int(inv[r]) > 0 and main.world.resources.get(r, {}).get("inventory", false))
		goods.sort_custom(func(a, b): return int(a) < int(b))
		var key := str(goods)
		if key != shown[0]:  # Inventory._draw: only the goods there are
			shown[0] = key
			for ch in grid.get_children():
				ch.queue_free()
			cells.clear()
			for r in goods:
				var cell := Control.new()
				cell.custom_minimum_size = CELL
				var bg := icon("images/background/inv_bg.png")
				cell.add_child(bg)
				var fb := fill_button(r, func(): return int(_st_inv().get(r, 0)),
						func(): return _st_limit(), 0, false)
				cells.append(fb.get_meta("update"))
				fb.position = Vector2(4, 4)
				cell.add_child(fb)
				grid.add_child(cell)
		legend.text = Lang.t("Limit: {amount}t per slot", {"amount": _st_limit()}))


# --- AccountTab --------------------------------------------------------------------------------

func _account(o: Dictionary, box: Control) -> void:
	var h := headline(_st_name(), box)
	renamable(h, st, "Click to change the name of your settlement")
	refreshers.append(func(): h.text = _st_name())
	var util := Label.new()
	util.text = "---"
	if main.sim.collector_use_length(o) > 0 and main.sim.is_storage(o):  # refresh_collector_utilization
		refreshers.append(func(): util.text = "%d%%" % roundi(main.sim.collector_utilization(o) * 100))
	var u := HBoxContainer.new()
	u.add_child(icon("icons/resources/cap_util.png", "Collector utilization"))
	u.add_child(util)
	box.add_child(u)
	var income := Label.new()
	income.text = "Income:"
	box.add_child(income)
	# Settlement.cumulative_taxes / cumulative_running_costs / balance: this settlement's
	var taxes := func():
		var t := 0
		for b in _st_buildings():
			t += int(b.get("last_tax", 0))
		return t
	var costs := func():
		var t := 0
		for b in _st_buildings():
			t += main.sim.running_cost(b)
		return t
	value_row("images/resbar_stats/income.png", "Taxes", taxes, box)
	value_row("images/resbar_stats/sell.png", "Sale", func(): return _st_trade()[0], box)
	var expenses := Label.new()
	expenses.text = "Expenses:"
	box.add_child(expenses)
	value_row("images/resbar_stats/expense.png", "Running costs", costs, box)
	value_row("images/resbar_stats/buy.png", "Buying", func(): return _st_trade()[1], box)
	value_row("scales_icon.png", "Balance:", func():
		var b: int = int(taxes.call()) - int(costs.call()) + int(_st_trade()[0]) - int(_st_trade()[1])
		return ("+ " if b >= 0 else "- ") + str(absi(b)), box)
	if st != null:  # AccountTab.show_production_overview
		var overview := TextureButton.new()
		var owner = main.sim.owner_of(st)
		overview.texture_normal = _tex("emblems/settlement_%s.png" % str(main.color_by_id(int(owner.get("color", 1))).name))
		overview.tooltip_text = "Show resources produced in this settlement"
		overview.focus_mode = Control.FOCUS_NONE
		overview.size_flags_horizontal = Control.SIZE_SHRINK_END
		var of: Dictionary = st
		overview.pressed.connect(func(): preload("res://scripts/prodoverview.gd").open(main, of))
		box.add_child(overview)


# --- SettlerOverviewTab (overview_settler.xml) -----------------------------------------------------

func happiness_icon(value: int) -> Array:
	var sad: float = float(main.world.balance.happiness_inhabitants_decrease_limit)
	var happy: float = float(main.world.balance.happiness_inhabitants_increase_requirement)
	if value <= sad:
		return ["icons/templates/happiness/sad.png", "sad"]
	if value < happy:
		return ["icons/templates/happiness/average.png", "satisfied"]
	return ["icons/templates/happiness/happy.png", "happy"]


## The tax rate of a tier: value label and StepSlider 0.5 .. 1.5 in steps of 0.1.
func tax_slider(level: int, box: Control) -> void:
	var slider := HSlider.new()
	slider.min_value = main.sim.TAX_MIN
	slider.max_value = main.sim.TAX_MAX
	slider.step = main.sim.TAX_STEP
	slider.focus_mode = Control.FOCUS_NONE
	slider.custom_minimum_size = Vector2(200, 20)
	var s0 = st
	slider.value = _tax(level)
	slider.value_changed.connect(func(v):
		if s0 != null:
			main.commands.give("tax", [int(s0.id), level, v]))
	box.add_child(slider)
	var ref: WeakRef = weakref(slider)  # (replaced when the house moves up a tier: its refresher stays)
	refreshers.append(func():
		var sl: HSlider = ref.get_ref()
		if sl != null and not is_equal_approx(sl.value, _tax(level)):
			sl.set_value_no_signal(_tax(level)))


func _settler(o: Dictionary, box: Control) -> void:
	var h := headline(_st_name(), box)
	renamable(h, st, "Click to change the name of your settlement")
	var image := TextureRect.new()
	image.custom_minimum_size = Vector2(211, 120)
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	box.add_child(image)
	var name := Label.new()
	box.add_child(name)
	var row := HBoxContainer.new()
	var mood := TextureRect.new()
	mood.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	row.add_child(mood)
	var bar := TextureProgressBar.new()
	bar.texture_under = _tex("images/background/bar_bg.png")
	bar.texture_progress = _tex("images/background/widgets/progressbar_fill.png")
	bar.nine_patch_stretch = true
	bar.custom_minimum_size = Vector2(100, 20)
	bar.max_value = 100
	bar.tooltip_text = "Happiness"
	row.add_child(bar)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(18, 0)
	row.add_child(gap)
	row.add_child(icon("icons/widgets/cityinfo/inhabitants_small.png", "Residents"))
	var people := Label.new()
	people.tooltip_text = "Residents"
	people.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(people)
	box.add_child(row)
	box.add_child(_hr())
	var taxes := HBoxContainer.new()
	var tl := Label.new()
	tl.text = "Taxes:"
	taxes.add_child(tl)
	var paid := Label.new()
	paid.tooltip_text = "Paid taxes"
	paid.mouse_filter = Control.MOUSE_FILTER_PASS
	taxes.add_child(paid)
	taxes.add_child(icon("icons/resources/running_costs.png", "Paid taxes"))
	var gap2 := Control.new()
	gap2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	taxes.add_child(gap2)
	var rate := Label.new()
	rate.tooltip_text = "Tax rate"
	rate.mouse_filter = Control.MOUSE_FILTER_PASS
	taxes.add_child(rate)
	taxes.add_child(icon("icons/resources/running_costs.png", "Tax rate"))
	box.add_child(taxes)
	var slider_box := VBoxContainer.new()
	box.add_child(slider_box)
	box.add_child(_hr())
	var needed_label := Label.new()
	needed_label.text = "Needed resources:"
	box.add_child(needed_label)
	var needed := HBoxContainer.new()
	box.add_child(needed)
	var waits := Label.new()  # happy enough, but a need of the tier unmet: it does not move up
	waits.text = "These residents move up a tier only once they get every good they need."
	waits.autowrap_mode = TextServer.AUTOWRAP_WORD
	waits.custom_minimum_size = Vector2(200, 0)
	waits.theme_type_variation = "Small"
	box.add_child(waits)
	var closed := Label.new()  # the next tier waits for more houses of the player at this tier
	closed.autowrap_mode = TextServer.AUTOWRAP_WORD
	closed.custom_minimum_size = Vector2(200, 0)
	closed.theme_type_variation = "Small"
	box.add_child(closed)
	var far := Label.new()  # public buildings out of the house's reach
	far.autowrap_mode = TextServer.AUTOWRAP_WORD
	far.custom_minimum_size = Vector2(200, 0)
	far.theme_type_variation = "Small"
	box.add_child(far)
	var falling := Label.new()  # a good of the tier below lacking: it moves down soon
	falling.autowrap_mode = TextServer.AUTOWRAP_WORD
	falling.custom_minimum_size = Vector2(200, 0)
	falling.theme_type_variation = "Small"
	falling.add_theme_color_override("font_color", Color(0.6, 0.1, 0.05))
	box.add_child(falling)
	var shown := [-1, ""]
	refreshers.append(func():
		h.text = _st_name()
		var level: int = o.level
		if shown[0] != level:  # SettlerUpdate: the new tier's image, name and tax slider
			shown[0] = level
			image.texture = main.ui.atlas_icon(main._image(o))
			name.text = main.ui.display_name(o)
			for c in slider_box.get_children():
				c.queue_free()
			tax_slider(level, slider_box)
		var hap: int = main.sim.happiness(o)
		var m := happiness_icon(hap)
		mood.texture = _tex(m[0])
		mood.tooltip_text = m[1]
		bar.value = hap
		people.text = "%d/%d" % [o.inhabitants, main.sim.inhabitants_max(o)]
		paid.text = str(int(o.get("last_tax", 0)))
		rate.text = str(_tax(level))
		# get_currently_not_consumed_resources: needs waiting for goods; the port's: only those
		# waiting NEED_SHOWN or longer (the fork's flickered with every carrier on its way)
		var wants := []
		var used := []
		for p in o.lines:
			for r in p.line.consumes:
				if p.state == "producing":
					used.append(r)
				elif not r in wants and main.sim.tick - int(p.history[-1][0]) >= NEED_SHOWN \
						and not main.sim.fetching(o, r):
					wants.append(r)
		if o.has("extra") and not o.get("upgrading", false) and main.sim._upgrade_should_run(o):
			for r in o.extra:  # the materials the house upgrades with
				if not r in wants:
					wants.append(r)
		wants = wants.filter(func(r): return not r in used)
		waits.visible = o.level < main.sim.level_max and not main.sim.needs_met(o) \
				and main.sim.happiness(o) > float(main.world.balance.happiness_level_up_requirement)
		var missing: int = main.sim.tier_houses_missing(o)
		closed.visible = o.level < main.sim.level_max and missing > 0
		if closed.visible:
			closed.text = Lang.tn("The next tier opens once {n} more of your houses lives at this tier or higher.",
					"The next tier opens once {n} more of your houses live at this tier or higher.", missing, {"n": missing})
		var unreached: Array = main.sim.providers_out_of_reach(o)
		far.visible = not unreached.is_empty()
		if far.visible:
			far.text = Lang.t("Missing within this house's reach: {names}.",
					{"names": ", ".join(unreached.map(func(k): return str(main.world.buildings[k].name)))})
		var left: int = main.sim.decline_months_left(o)
		var lacking: Array = main.sim.tier_lacking(o) if left > 0 else []
		falling.visible = not lacking.is_empty()
		if falling.visible:
			falling.text = Lang.tn("Without the goods of the tier below these residents move down a tier in {n} month.",
					"Without the goods of the tier below these residents move down a tier in {n} months.", left, {"n": left})
			for r in lacking:
				if not r in wants:
					wants.append(r)
		for r in main.sim.needs_missing(o):  # (a need not met lately, its good there again)
			if waits.visible and not r in wants:
				wants.append(r)
		if str(wants) != shown[1]:
			shown[1] = str(wants)
			for c in needed.get_children():
				c.queue_free()
			for r in wants:
				needed.add_child(_good_icon(r)))


const NEED_SHOWN := 30 * 16  # ticks a house waits for a good before its panel shows it


## A building's build menu icon (null: it has none there).
func _build_icon(kind: String) -> Texture2D:
	for tab in main.world.build_menu:
		for row in tab.rows:
			var i: int = row.kinds.find(kind)
			if i >= 0:
				return preload("res://scripts/buildmenu.gd").tex("%03d.png" % int(row.ids[i]))
	return null


## A good the house needs: a right click opens its card (who needs it, who makes it).
func _good_icon(r: String) -> TextureRect:
	var tip := res_name(r)
	var shown: Texture2D = null
	if not r in main.sim._storable():  # the port's: a building's service (a tavern's get-together)
		var kinds: Array = main.sim._provider_kinds(r)
		if not kinds.is_empty():
			tip += "\n" + Lang.t("Provided by: {names}", {"names": " / ".join(kinds.map(func(k): return str(main.world.buildings[k].name)))})
			shown = _build_icon(kinds[0])  # the icon to look for in the build menu
	var t := icon("icons/resources/32/%03d.png" % int(r), tip + "\n" + Lang.t("Right click: who makes it"))
	if shown != null:
		t.texture = shown
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		t.custom_minimum_size = Vector2(32, 32)
	t.mouse_filter = Control.MOUSE_FILTER_STOP
	t.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_RIGHT:
			preload("res://scripts/goodscard.gd").open(main, r))
	return t


func _hr() -> TextureRect:
	var hr := TextureRect.new()
	hr.texture = _tex("hr.png")
	hr.stretch_mode = TextureRect.STRETCH_KEEP
	return hr


# --- MainSquareSettlerLevelTab (mainsquare_inhabitants.xml) ---------------------------------------

func _tier(level: int, box: Control) -> void:
	headline(main.world.tier_names[level], box)
	var houses := func(): return _st_buildings().filter(func(b): return main.sim.data(b).settler and b.level == level)
	var taxes := HBoxContainer.new()
	taxes.add_child(icon("icons/resources/running_costs.png", "Paid taxes"))
	var tl := Label.new()
	tl.text = "Taxes:"
	taxes.add_child(tl)
	var paid := Label.new()
	paid.custom_minimum_size = Vector2(50, 0)
	paid.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	taxes.add_child(paid)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	taxes.add_child(gap)
	taxes.add_child(icon("icons/resources/running_costs.png", "Tax rate"))
	var rate := Label.new()
	taxes.add_child(rate)
	box.add_child(taxes)
	tax_slider(level, box)
	var up_label := Label.new()
	box.add_child(up_label)
	var allow := TextureButton.new()
	allow.focus_mode = Control.FOCUS_NONE
	allow.pressed.connect(func():
		if level < main.sim.level_max:
			if st != null:
				main.commands.give("upgrades", [int(st.id), level, not st.perms[level]])
			refresh())
	box.add_child(allow)
	box.add_child(_hr())
	var hh := Label.new()
	hh.text = "Happiness per house"
	box.add_child(hh)
	var moods := GridContainer.new()
	moods.columns = 4
	moods.add_child(Control.new())
	for m in [["sad.png", "sad"], ["average.png", "satisfied"], ["happy.png", "happy"]]:
		var i := icon("icons/templates/happiness/" + m[0], m[1])
		i.custom_minimum_size = Vector2(50, 0)
		moods.add_child(i)
	moods.add_child(icon("icons/widgets/cityinfo/house_small.png", "Amount of houses with this happiness"))
	var mood_counts := []
	for k in 3:
		var l := Label.new()
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		moods.add_child(l)
		mood_counts.append(l)
	box.add_child(moods)
	var rh := Label.new()
	rh.text = "Residents per house"
	box.add_child(rh)
	var table := GridContainer.new()
	box.add_child(table)
	var sl := Label.new()
	sl.text = "Summary"
	box.add_child(sl)
	var summary := Label.new()
	box.add_child(summary)
	var min_i: int = 0 if level == 0 else int(main.world.tiers[level - 1][1])
	var max_i: int = int(main.world.tiers[level][1])
	refreshers.append(func():
		var list: Array = houses.call()
		var t := 0
		for b in list:
			t += int(b.get("last_tax", 0))
		paid.text = str(t)
		rate.text = str(_tax(level))
		if level >= main.sim.level_max:
			up_label.text = "Upgrade not possible:"
			allow.texture_normal = _tex("images/buttons/upgrade/disallow.png")
			allow.texture_hover = null
			allow.tooltip_text = "This is the highest playable tier for now!"
		else:
			up_label.text = "Upgrade permissions:"
			var on: bool = st != null and st.perms[level]
			allow.texture_normal = _tex("images/buttons/upgrade/%s.png" % ("allow" if on else "disallow"))
			allow.texture_hover = _tex("images/buttons/upgrade/%s.png" % ("hover_to_disallow" if on else "hover_to_allow"))
			allow.tooltip_text = "Don't allow upgrades" if on else "Allow upgrades"
		var sad: float = float(main.world.balance.happiness_inhabitants_decrease_limit)
		var happy: float = float(main.world.balance.happiness_inhabitants_increase_requirement)
		var counts := [0, 0, 0]
		for b in list:
			var hv: int = main.sim.happiness(b)
			counts[0 if hv < sad else (1 if hv < happy else 2)] += 1
		for k in 3:
			mood_counts[k].text = str(counts[k])
		# residents per house: how many houses have 1, 2, ... residents
		var per := {}
		for b in list:
			per[int(b.inhabitants)] = int(per.get(int(b.inhabitants), 0)) + 1
		var key := str(per)
		if table.get_meta("key", "") == key:
			return
		table.set_meta("key", key)
		for c in table.get_children():
			table.remove_child(c)
			c.queue_free()
		var lo := maxi(min_i, 1) if min_i > 0 else 1
		table.columns = max_i - lo + 2
		table.add_child(icon("icons/widgets/cityinfo/inhabitants_small.png", "Number of inhabitants per house"))
		for n in range(lo, max_i + 1):
			var l := Label.new()
			l.text = str(n)
			l.custom_minimum_size = Vector2(28, 0)
			table.add_child(l)
		table.add_child(icon("icons/widgets/cityinfo/house_small.png", "Houses with this amount of inhabitants"))
		var residents := 0
		for n in range(lo, max_i + 1):
			var l := Label.new()
			l.text = str(int(per.get(n, 0)))
			table.add_child(l)
			residents += n * int(per.get(n, 0))
		summary.text = Lang.t("houses {houses}    residents {residents}", {"houses": list.size(), "residents": residents}))


# --- ships: TradeShipOverviewTab (overview_trade_ship.xml), TradeTab (tradetab.xml) ----------------

## A round msg_button with an icon on it (ImageButton path: _h hover, _d down, _bw inactive).
func round_button(icon_base: String, tip: String, action: Callable, offset := Vector2(10, 9)) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(52, 52)
	var bg := TextureRect.new()
	bg.texture = _tex("images/buttons/msg_button.png")
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(bg)
	var b := TextureButton.new()
	b.texture_normal = _tex(icon_base + ".png")
	b.texture_hover = _tex(icon_base + "_h.png")
	b.texture_disabled = _tex(icon_base + "_bw.png")
	b.position = offset
	b.tooltip_text = tip
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(action)
	c.add_child(b)
	c.set_meta("button", b)
	return c


## Inventory: up to `slots` cells (inv_bg) with the goods; a click calls on_click(res).
## full: true when nothing more fits (the empty slots of a full ship are greyed).
func slot_row(goods: Callable, slots: int, limit: Callable, on_click := Callable(), full := Callable()) -> Control:
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 1)
	grid.add_theme_constant_override("v_separation", 1)
	refreshers.append(func():
		var list: Array = goods.call()
		var is_full: bool = full.is_valid() and full.call()
		var key := str(list) + str(slots) + str(is_full)
		if grid.get_meta("key", "") == key:
			return  # the amounts are part of the key: a change rebuilds the cells
		grid.set_meta("key", key)
		for ch in grid.get_children():
			grid.remove_child(ch)
			ch.queue_free()
		for k in maxi(slots, list.size()):
			var cell := Control.new()
			cell.custom_minimum_size = CELL
			cell.add_child(icon("images/background/inv_bg.png"))
			if k < list.size():
				var r: String = list[k][0]
				cell.set_meta("res", r)
				var fb := fill_button(r, func(): return int(list[k][1]), limit, 0, false)
				if int(list[k][1]) == 0:  # use_inactive_icon
					fb.get_child(0).texture = _tex("icons/resources/32/greyscale/%03d.png" % int(r))
				fb.position = Vector2(4, 4)
				cell.add_child(fb)
				if on_click.is_valid():
					fb.gui_input.connect(func(e):
						if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
							on_click.call(r))
			elif is_full:
				var gray := icon("icons/resources/none_gray.png")
				gray.position = Vector2(4, 4)
				cell.add_child(gray)
			grid.add_child(cell))
	return grid


func _ship_full(ship: Dictionary) -> bool:
	var total := 0
	for r in ship.inv:
		total += int(ship.inv[r])
	return total >= int(main.sim.ship_data(ship).limit)


func _ship_goods(ship: Dictionary) -> Array:
	var list := []
	var keys: Array = ship.inv.keys()
	keys.sort_custom(func(a, b): return int(a) < int(b))
	for r in keys:
		if int(ship.inv[r]) > 0:
			list.append([r, int(ship.inv[r])])
	return list


## EnemyShipOverviewTab (overview_enemyunit.xml): the owner, the ship's name, its health.
func _enemy_ship(ship: Dictionary, box: Control) -> void:
	var enemy = main.sim.player_by_id(str(ship.get("owner", "")))
	headline(main.world.pirate_name if enemy == null else str(enemy.name), box)  # the owner's name
	var name := Label.new()
	name.text = str(ship.name)
	box.add_child(name)
	box.add_child(health_widget(ship))


## overview_enemybuilding.xml: the owner's emblem and name, the building's name.
func _enemy_building(o: Dictionary, box: Control) -> void:
	var p = main.sim.player_by_id(main.sim.building_owner(o))
	_emblem_icon(p, box)
	headline(str(p.name) if p != null else "", box)
	var name := Label.new()
	name.text = main.ui.display_name(o)
	box.add_child(name)


## overview_enemywarehouse.xml: the settlement's name, what its trade post sells (above
## its limits) and buys (below them); to trade, a ship of yours goes there (TradeTab).
func _enemy_warehouse(box: Control) -> void:
	_emblem_icon(main.sim.owner_of(st) if st != null else null, box)
	headline(_st_name(), box)
	for selling in [true, false]:
		var l := Label.new()
		l.text = "Selling" if selling else "Buying"
		box.add_child(l)
		box.add_child(slot_row(func(): return _offers(st, selling), 3, func(): return 1000000000))


## The player_emblem Icon: the emblem of the player's colour (as the diplomacy tabs).
func _emblem_icon(p, box: Control) -> void:
	if p == null:
		return
	var name := "no_player"
	for c in main.world.player_colors:
		if int(c.id) == int(p.get("color", -1)):
			name = str(c.name)
	var t := _tex("images/tabwidget/emblems/emblem_%s.png" % name)
	if t != null:
		var icon := TextureRect.new()
		icon.texture = t
		icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		box.add_child(icon)


## HealthWidget (healthwidget.xml): "health/max" over a bar.
func health_widget(ship: Dictionary) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(60, 36)
	var l := Label.new()
	c.add_child(l)
	var bg := TextureRect.new()
	bg.texture = _tex("images/background/bar_bg.png")
	bg.position = Vector2(0, 16)
	bg.size = Vector2(60, 20)
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	c.add_child(bg)
	var bar := TextureRect.new()
	bar.texture = _tex("images/background/widgets/progressbar_fill.png")
	bar.stretch_mode = TextureRect.STRETCH_SCALE
	bar.position = Vector2(1, 17)
	c.add_child(bar)
	var max_health := float(main.sim.ship_data(ship).maxhealth)
	refreshers.append(func():
		l.text = "%d/%d" % [int(ship.get("health", 0)), int(max_health)]
		bar.size = Vector2(47 * clampf(float(ship.get("health", 0)) / max_health, 0, 1), 12))
	return c


## FightingShipOverviewTab's weapon inventory: the cannons on board, a click takes one
## back into the hold (unequip); a click on cannons in the hold mounts one (equip).
func _weapons(ship: Dictionary) -> Control:
	var c := Control.new()
	c.custom_minimum_size = CELL
	var bg := TextureRect.new()
	bg.texture = _tex("images/background/inv_bg.png")
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(bg)
	var b := TextureButton.new()
	b.texture_normal = _tex("icons/resources/32/%03d.png" % int(main.sim.combat.CANNON))
	b.position = Vector2(9, 3)
	b.tooltip_text = "Unequip weapon"
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func(): main.commands.give("unequip", [int(ship.id)]))
	c.add_child(b)
	var n := Label.new()
	n.position = Vector2(26, 30)
	c.add_child(n)
	refreshers.append(func(): n.text = str(ship.weapons.size()))
	return c


## StanceWidget (stancewidget.xml): the ship's stance in colour, the others grey.
const STANCE_HELP := {"aggressive": "Aggressive", "hold_ground": "Hold ground", "none": "Passive", "flee": "Flee"}


func _stances(ship: Dictionary) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	var buttons := {}
	for name in main.sim.combat.STANCE_NAMES:
		var b := TextureButton.new()
		b.focus_mode = Control.FOCUS_NONE
		b.tooltip_text = STANCE_HELP[name]
		b.pressed.connect(func(): main.commands.give("stance", [int(ship.id), name]))
		row.add_child(b)
		buttons[name] = b
	refreshers.append(func():
		for name in buttons:
			var tex := _tex("icons/units/stances/%s%s.png" % [name, "" if ship.get("stance") == name else "_gr"])
			if buttons[name].texture_normal != tex:
				buttons[name].texture_normal = tex)
	row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return row


func _ship(ship: Dictionary, box: Control, fighting := false) -> void:
	var h := headline(str(ship.name), box)
	renamable(h, ship, "Click to change the name of this ship")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	var trade := round_button("icons/ship/load-unload_32", "Trade", func(): main.ui._show_tab(1))
	trade_button = trade.get_meta("button")
	row.add_child(trade)
	var found := round_button("icons/ship/anchor", "Build settlement", func():
		main.start_building("warehouse"), Vector2(6, 5))
	found_button = found.get_meta("button")
	found_button.mouse_entered.connect(func(): main.ui.set_construction(main.world.buildings.warehouse.costs, ship))
	found_button.mouse_exited.connect(func():
		if main.build_type == "":
			main.ui.close_construction())
	row.add_child(found)
	var route := TextureButton.new()
	route.texture_normal = _tex("icons/ship/traderoute_configure.png")
	route.texture_hover = _tex("icons/ship/traderoute_configure_hover.png")
	route.texture_pressed = _tex("icons/ship/traderoute_configure_pressed.png")
	route.texture_disabled = _tex("icons/ship/traderoute_configure_onroute.png")
	route.focus_mode = Control.FOCUS_NONE
	route.pressed.connect(func(): preload("res://scripts/routeconfig.gd").open(main, ship))
	route_button = route
	row.add_child(route)
	# _refresh_traderoute_config_button: only with more than one settlement to sail to
	refreshers.append(func():
		var possible: bool = main.sim.settlements.filter(func(st):
			return main.sim.can_trade(main.sim.me, str(st.owner))).size() > 1
		if route.disabled == possible:
			route.disabled = not possible
			route.tooltip_text = "Configure trade route" if possible else "No available destinations for a trade route")
	if not fighting:  # overview_war_ship.xml has no discard button
		var discard := round_button("icons/ship/discard_all_32", "Discard all resources",
				func(): main.commands.give("discard", [int(ship.id)]))
		row.add_child(discard)
		refreshers.append(func():  # _refresh_discard_resources
			var empty: bool = ship.inv.is_empty()
			discard.get_meta("button").disabled = empty
			discard.modulate = Color(1, 1, 1, 0.45) if empty else Color.WHITE)
	box.add_child(row)
	box.add_child(_hr())
	var data: Dictionary = main.sim.ship_data(ship)
	var equip := Callable()
	if fighting:
		equip = func(r):
			if r == main.sim.combat.CANNON:
				main.commands.give("equip", [int(ship.id)])
	else:
		equip = func(r):
			if r == main.sim.combat.CANNON:
				Dialogs.popup(main, "Cannot equip trade ship with weapons",
						"It is not possible to equip a trade ship with weapons.")
	var hold := slot_row(func(): return _ship_goods(ship), int(data.slots), func(): return int(data.limit), equip, func(): return _ship_full(ship))
	if fighting:
		hold_grid = hold
	box.add_child(hold)
	var load := Label.new()
	load.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	box.add_child(load)
	if fighting:  # overview_war_ship.xml: the weapon slot, then the StanceWidget
		box.add_child(_hr())
		var bottom := HBoxContainer.new()
		bottom.add_theme_constant_override("separation", 6)
		bottom.add_child(_weapons(ship))
		bottom.add_child(_stances(ship))
		box.add_child(bottom)
	var hint := Label.new()
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size = Vector2(211, 0)
	box.add_child(hint)
	refreshers.append(func():
		var total := 0
		for r in ship.inv:
			total += int(ship.inv[r])
		load.text = "%d/%d" % [total, int(data.limit)]
		# found_settlement: active near an island without a settlement of the player
		var can_found: Array = main.sim.found_settlement_state(ship)
		found_button.disabled = not can_found[0]
		found_button.tooltip_text = can_found[1]
		# _refresh_trade_button: also at another player's warehouse
		var partner = main.sim.trade_partner_near(ship)
		var tb: TextureButton = trade.get_meta("button")
		tb.disabled = partner == null
		if partner == null:
			tb.tooltip_text = "Too far from the nearest tradeable warehouse"
		else:
			tb.tooltip_text = "Load/Unload" if main.sim.building_owner(partner) == main.sim.me else "Buy/Sell"
		if main.sim.routes.enabled(ship):  # on its route: only why it cannot unload, if so
			hint.text = main.sim.routes.full_note(ship)
		elif main.sim.warehouse() == null:
			hint.text = Lang.t("Sail to the coast and build a warehouse within {distance} tiles of the ship.", {"distance": int(main.world.ship_build_distance)})
		elif not main.sim.ship_at_warehouse(ship):
			hint.text = "Sail next to a warehouse to load and unload goods."
		else:
			hint.text = "")


func _trade(ship: Dictionary, box: Control) -> void:
	headline("Trade", box)
	var top := HBoxContainer.new()
	var sl := Label.new()
	sl.text = Lang.t("Ship:") + "  " + str(ship.name)
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sl)
	top.add_child(icon("images/tabwidget/icon_trade_ship.png"))
	box.add_child(top)
	var data: Dictionary = main.sim.ship_data(ship)
	# a click on a good of the ship unloads `exchange` tons of it (another player's
	# warehouse: sells them to it, BuyResource)
	box.add_child(slot_row(func(): return _ship_goods(ship), int(data.slots), func(): return int(data.limit),
			func(r):
				var fp = _foreign_partner(ship)
				if fp != null:
					main.commands.give("deal", [int(fp.id), int(ship.id), r, exchange, false])
				elif not main.commands.give("transfer", [int(ship.id), r, exchange]):
					Audio.special("error"), func(): return _ship_full(ship)))
	box.add_child(_hr())
	var ex := Label.new()
	ex.text = "Exchange:"
	box.add_child(ex)
	var sizes := HBoxContainer.new()
	sizes.add_theme_constant_override("separation", 10)
	var size_buttons := []
	for amount in [1, 5, 10, 20, 50]:
		var col := VBoxContainer.new()
		var b := TextureButton.new()
		b.focus_mode = Control.FOCUS_NONE
		b.texture_hover = _tex("icons/ship/smallbutton_h.png")
		b.pressed.connect(func():
			exchange = amount
			refresh())
		col.add_child(b)
		var l := Label.new()
		l.text = "%dt" % amount
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(l)
		sizes.add_child(col)
		size_buttons.append([amount, b])
	box.add_child(sizes)
	box.add_child(_hr())
	var partner_row := HBoxContainer.new()
	var pl := Label.new()
	pl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # "<settlement> (<owner>)" may be long
	pl.custom_minimum_size.x = 150
	partner_row.add_child(pl)
	partner_row.add_child(icon("images/tabwidget/icon_trade_settlement.png"))
	box.add_child(partner_row)
	# the goods of both kinds of partner scroll when the window has no room for their rows
	# (a big town's warehouse at a large interface size)
	var goods_scroll := ScrollContainer.new()
	goods_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	preload("res://scripts/buildmenu.gd")._thin_bar(goods_scroll.get_v_scroll_bar())
	var goods_box := VBoxContainer.new()
	goods_scroll.add_child(goods_box)
	box.add_child(goods_scroll)
	# the warehouse's goods: a click loads `exchange` tons onto the ship
	var domestic := VBoxContainer.new()
	goods_box.add_child(domestic)
	var partner := func():
		var ps = main.sim.ship_settlement(ship)  # the warehouse the ship is at
		if ps == null or _foreign_partner(ship) != null:
			return []
		var list := []
		var keys: Array = ps.inventory.keys()
		keys.sort_custom(func(a, b): return int(a) < int(b))
		for r in keys:
			if int(ps.inventory[r]) > 0 and main.world.resources[r].tradeable:
				list.append([r, int(ps.inventory[r])])
		return list
	var goods_row := slot_row(partner, 0, func():
			var ps = main.sim.ship_settlement(ship)
			return int(ps.limit) if ps != null else 0,
			func(r):
				if not main.commands.give("transfer", [int(ship.id), r, -exchange]):
					Audio.special("error"))
	domestic.add_child(goods_row)
	trade_goods = goods_row
	# another player's warehouse (tradetab.xml "international", BuySellInventory): what
	# it sells above its limits and buys below them; a click buys / sells `exchange` tons
	var international := VBoxContainer.new()
	goods_box.add_child(international)
	for selling in [true, false]:
		var l := Label.new()
		l.text = "Selling" if selling else "Buying"
		international.add_child(l)
		international.add_child(slot_row(func(): return _offers(_foreign_partner(ship), selling), 3,
				func(): return 1000000000, func(r):  # filled=0: no bar
					var fp = _foreign_partner(ship)
					if fp == null:
						return
					if selling:
						main.commands.give("deal", [int(fp.id), int(ship.id), r, exchange, true])
					else:
						main.commands.give("deal", [int(fp.id), int(ship.id), r, exchange, false])))
	refreshers.append(func():
		for e in size_buttons:
			e[1].texture_normal = _tex("icons/ship/smallbutton%s.png" % ("_a" if e[0] == exchange else ""))
		var w = main.sim.trade_partner_near(ship)
		var ps = main.sim.settlement_of(w) if w != null else null
		var fp = _foreign_partner(ship)
		domestic.visible = fp == null
		international.visible = fp != null
		if ps == null:
			pl.text = "Trade partner: none in range"
		elif fp != null:  # Ship.get_location_based_status: "<settlement> (<owner>)"
			pl.text = Lang.t("Trade partner:") + " %s (%s)" % [ps.name, str(main.sim.owner_of(ps).get("name", ""))]
		else:
			pl.text = Lang.t("Trade partner:") + " " + str(ps.name)
		_fit_scroll(goods_scroll, goods_box))


## As tall as content, but no lower than the window has room for above the panel's bottom
## ornament: then it scrolls (as buildmenu.gd fit, whose panel grows left for the bar).
func _fit_scroll(scroll: ScrollContainer, content: Control) -> void:
	if not scroll.is_inside_tree():
		return
	var panel: Control = hud().panel
	var room: float = scroll.get_viewport().get_visible_rect().size.y - scroll.get_global_rect().position.y \
			- panel.get_theme_stylebox("panel").content_margin_bottom - 8
	var need: float = content.get_combined_minimum_size().y
	var h := need
	if need > room:  # whole rows of goods
		var row := CELL.y + 1
		h = maxf(floorf((room + 1) / row), 2) * row - 1
	if scroll.custom_minimum_size.y != h:
		scroll.custom_minimum_size.y = h
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN if need > h else Control.GROW_DIRECTION_END


## The settlement of another player whose warehouse is the nearest in the ship's range.
func _foreign_partner(ship: Dictionary):
	var w = main.sim.trade_partner_near(ship)
	if w == null:
		return null
	var ps = main.sim.settlement_of(w)
	if ps == null or str(ps.owner) == str(ship.get("owner", main.sim.LOCAL)):
		return null
	return ps


## BuySellInventory._draw: [res, tons offered] of the trade post's sell (or buy) list.
func _offers(ps, selling: bool) -> Array:
	if ps == null:
		return []
	var list := []
	for sl in ps.trade.slots:
		if sl != null and bool(sl.selling) == selling:
			var have := int(ps.inventory.get(sl.res, 0))
			list.append([sl.res, maxi(0, have - int(sl.limit)) if selling else maxi(0, int(sl.limit) - have)])
	list.sort_custom(func(a, b): return int(a[0]) < int(b[0]))
	return list


# --- BuySellTab (buysellmenu.xml, trade_single_slot.xml) ------------------------------------------

func _buysell(box: Control) -> void:
	var t = main.sim.trader
	var post: Dictionary = st.trade if st != null else t.new_post()  # the settlement's trade post
	headline("Buy or sell resources", box)
	var row := GridContainer.new()  # three a row (more slots at higher tiers: trader.SLOTS_BY_TIER)
	row.columns = 3
	row.add_theme_constant_override("h_separation", 12)
	row.add_theme_constant_override("v_separation", 6)
	box.add_child(row)
	var picker := GridContainer.new()  # create_resource_selection_dialog, in the tab
	picker.columns = 5
	picker.visible = false
	box.add_child(picker)
	buysell_ui = {"slots": [], "picker": picker, "pick": {}}
	box.add_child(_hr())
	var hint := Label.new()
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size = Vector2(211, 68)
	box.add_child(hint)
	box.add_child(_hr())
	var hh := Label.new()
	hh.text = "Trade history"
	hh.add_theme_font_override("font", hud().fonts.LinLibertineC)
	box.add_child(hh)
	var history := VBoxContainer.new()
	box.add_child(history)
	var hint_for := func(i: int) -> String:
		var s = post.slots[i]
		if s == null:
			return "" if post.slots.any(func(x): return x != null) else "Click on one of the resource slots to add a trade offer."
		var price: float = float(main.world.resources[s.res].value) * float(t.PRICE_MODIFIER)
		if s.selling:
			return Lang.t("Will sell {resource_name} for {price} gold/t whenever more than {limit}t are available.",
					{"resource_name": res_name(s.res), "price": int(price), "limit": int(s.limit)})
		return Lang.t("Will buy {resource_name} for {price} gold/t whenever less than {limit}t are in stock.",
				{"resource_name": res_name(s.res), "price": int(price), "limit": int(s.limit)})
	var sid: int = int(st.id) if st != null else -1
	var untouched := {}  # new offers whose slider was not moved yet
	for i in post.slots.size():
		var slot := Control.new()
		slot.custom_minimum_size = Vector2(60, 60)
		row.add_child(slot)
		var mode := TextureButton.new()  # buysell: the arrow shows the direction of the goods
		mode.focus_mode = Control.FOCUS_NONE
		slot.add_child(mode)
		slot.add_child(icon("images/background/inv_bg.png"))
		slot.get_child(1).position = Vector2(0, 10)
		var res_button := TextureButton.new()
		res_button.position = Vector2(4, 14)
		res_button.focus_mode = Control.FOCUS_NONE
		slot.add_child(res_button)
		var amount := Label.new()
		amount.position = Vector2(0, 42)
		slot.add_child(amount)
		var bar := TextureRect.new()
		bar.texture = _tex("images/tabwidget/green_line.png")
		bar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(bar)
		var slider := VSlider.new()
		slider.position = Vector2(45, 1)
		slider.size = Vector2(10, 55)
		slider.min_value = 0
		slider.step = 1
		slider.focus_mode = Control.FOCUS_NONE
		slot.add_child(slider)
		buysell_ui.slots.append([res_button, slider])
		mode.pressed.connect(func():  # toggle_buysell
			var s = post.slots[i]
			if s != null:
				var selling: bool = not s.selling
				main.commands.give("trade_slot", [sid, i, s.res, selling, _trade_start(s.res, selling) if untouched.has(i) else int(s.limit)])
				hint.text = hint_for.call(i)
				refresh())
		# the mouse wheel anywhere on the slot: 1 t more or less (with Shift 5 t), as in the route window
		var wheel := func(ev: InputEvent, on: Control):
			if not (ev is InputEventMouseButton and ev.pressed) or post.slots[i] == null \
					or ev.button_index not in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
				return
			var step := 5 if ev.shift_pressed else 1
			slider.value += step if ev.button_index == MOUSE_BUTTON_WHEEL_UP else -step
			on.accept_event()
		slider.scrollable = false  # (the wheel goes through the handler: one step, not two)
		for c in [slot, res_button, mode, slider]:
			c.gui_input.connect(func(ev: InputEvent): wheel.call(ev, c))
		slider.value_changed.connect(func(v):  # slider_adjust
			var s = post.slots[i]
			if s != null:
				untouched.erase(i)
				main.commands.give("trade_slot", [sid, i, s.res, s.selling, int(v)])
				hint.text = hint_for.call(i))
		res_button.gui_input.connect(func(ev: InputEvent):  # handle_click: the right button takes the offer away
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT:
				main.commands.give("trade_clear", [sid, i])
				untouched.erase(i)
				picker.visible = false
				hint.text = hint_for.call(i)
				refresh())
		res_button.pressed.connect(func():  # show_resource_menu
			for c in picker.get_children():
				c.queue_free()
			buysell_ui.pick = {}
			var none := TextureButton.new()
			none.texture_normal = _tex("icons/resources/none.png")
			none.tooltip_text = "None"
			none.pressed.connect(func():
				main.commands.give("trade_clear", [sid, i])
				untouched.erase(i)
				picker.visible = false
				hint.text = hint_for.call(i)
				refresh())
			picker.add_child(none)
			var goods: Array = main.world.resources.keys().filter(func(r):
				return main.world.resources[r].tradeable and t._slot_of(post, r) == null)
			goods.sort_custom(func(a, b): return int(a) < int(b))
			for r in goods:
				var cell := fill_button(r, func(): return int(_st_inv().get(r, 0)), func(): return _st_limit(), 0, false)
				cell.tooltip_text = price_tip(r)
				cell.custom_minimum_size = Vector2(42, 46)
				var b := TextureButton.new()
				b.texture_normal = _tex("icons/resources/32/%03d.png" % int(r))
				b.tooltip_text = cell.tooltip_text
				b.focus_mode = Control.FOCUS_NONE
				cell.add_child(b)
				buysell_ui.pick[str(r)] = b
				b.pressed.connect(func():
					var old = post.slots[i]
					if old == null:
						untouched[i] = true  # until the slider is moved
					var selling: bool = false if old == null else old.selling
					main.commands.give("trade_slot", [sid, i, r, selling, _trade_start(r, selling) if untouched.has(i) else int(old.limit)])
					picker.visible = false
					hint.text = "Set to buy or sell by clicking on that label, then adjust the amount via the slider to the right."
					refresh())
				picker.add_child(cell)
			picker.visible = true)
		refreshers.append(func():
			var s = post.slots[i]
			slider.max_value = mini(_st_limit(), t.ITEMS_PER_TRADE_SLOT)
			if s == null:
				mode.texture_normal = null
				res_button.texture_normal = _tex("icons/resources/none_gray.png")
				res_button.tooltip_text = "Click to add a trade offer"
				amount.text = ""
				bar.size = Vector2.ZERO
				slider.editable = false
				slider.set_value_no_signal(0)
				return
			mode.texture_normal = _tex("images/tabwidget/%s.png" % ("warehouse_to_ship" if s.selling else "ship_to_warehouse"))
			mode.tooltip_text = "Selling" if s.selling else "Buying"
			res_button.texture_normal = _tex("icons/resources/32/%03d.png" % int(s.res))
			res_button.tooltip_text = res_name(s.res)
			amount.text = "%5dt" % int(s.limit)
			slider.editable = true
			if int(slider.value) != int(s.limit):
				slider.set_value_no_signal(int(s.limit))
			var have := int(_st_inv().get(s.res, 0))
			var h := 32 * clampi(have * 100 / maxi(1, _st_limit()), 0, 100) / 100
			bar.size = Vector2(3, h)
			bar.position = Vector2(37, 46 - h))
	# BuySellTab.refresh: the first hint only while there are no offers
	hint.text = "" if post.slots.any(func(x): return x != null) else "Click on one of the resource slots to add a trade offer."
	refreshers.append(func():  # the last four trades
		var last: Array = post.history.slice(-4)
		var key := str(last)
		if history.get_meta("key", "") == key:
			return
		history.set_meta("key", key)
		for c in history.get_children():
			c.queue_free()
		last.reverse()
		for e in last:
			var line := HBoxContainer.new()
			var with = main.sim.player_by_id(str(e[4])) if e.size() > 4 else null
			var emblem := ColorRect.new()  # TradeHistoryItem: the partner's colour
			emblem.color = main.owner_color(str(e[4])) if with != null else Color.BLACK
			emblem.custom_minimum_size = Vector2(10, 16)
			emblem.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			line.add_child(emblem)
			var who := Label.new()
			who.text = str(with.name) if with != null else Lang.t("Free Trader")
			who.clip_text = true
			who.custom_minimum_size = Vector2(80, 0)
			line.add_child(who)
			var ra := Label.new()
			ra.text = "%+d" % int(e[2])
			line.add_child(ra)
			var ri := icon("icons/resources/32/%03d.png" % int(e[1]), res_name(str(e[1])))
			ri.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ri.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ri.custom_minimum_size = Vector2(20, 20)
			line.add_child(ri)
			var ga := Label.new()
			ga.text = "%+d" % int(e[3])
			line.add_child(ga)
			var gi := icon("icons/resources/32/001.png", "Gold")
			gi.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			gi.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			gi.custom_minimum_size = Vector2(20, 20)
			line.add_child(gi)
			history.add_child(line))


# --- BuildRelatedTab (related_buildings.xml) and SignalFireOverviewTab ------------------------------

## The related buildings the player's tier allows, four per row with the build menu's look.
func related_kinds(o: Dictionary) -> Array:
	var list: Array = main.world.buildings[o.kind].related_menu.filter(func(k):
		return int(main.world.buildings[k].tier) <= main.sim.settler_level)
	list.sort_custom(func(a, b): return int(main.world.buildings[a].tier) < int(main.world.buildings[b].tier))
	return list


func _related(o: Dictionary, box: Control) -> void:
	headline("Related buildings", box)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 0)
	box.add_child(grid)
	for k in related_kinds(o):
		var d: Dictionary = main.world.buildings[k]
		var cell := Control.new()
		cell.custom_minimum_size = Vector2(52, 52)
		cell.add_child(icon("buildmenu_button_bg.png"))
		var b := TextureButton.new()
		b.texture_normal = _tex("%03d.png" % int(d.bid))
		b.texture_hover = _tex("%03d_h.png" % int(d.bid))
		b.ignore_texture_size = true
		b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		b.position = Vector2(2, 2)  # in the middle of the frame
		b.size = Vector2(46, 46)
		b.focus_mode = Control.FOCUS_NONE
		b.tooltip_text = main.ui.tooltip(str(d.name), str(d.tooltip), main.ui.cost_text(d.costs))
		b.pressed.connect(func(): build_related(k))
		cell.add_child(b)
		grid.add_child(cell)


## BuildRelatedTab.build_related: deselect, then the building tool.
func build_related(kind: String) -> void:
	var from = main.selected
	main.ui.select(null)
	main.start_building(kind)
	main.related_from = from


func _signalfire(o: Dictionary, box: Control) -> void:
	headline(main.ui.display_name(o), box)
	var row := HBoxContainer.new()
	var image := TextureRect.new()
	image.texture = main.ui.atlas_icon(main._image(o))
	image.custom_minimum_size = Vector2(60, 90)
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(image)
	var text := Label.new()
	text.text = "The signal fire shows the free trader how to reach your settlement in case you want to buy or sell goods."
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size = Vector2(145, 0)
	row.add_child(text)
	box.add_child(row)


# --- boat builder: BoatbuilderTab (boatbuilder.xml), BoatbuilderSelectTab (showcase) -------------

func _boatbuilder(o: Dictionary, box: Control) -> void:
	var yard = main.sim.shipyard
	headline("Boat builder overview", box)
	var top := HBoxContainer.new()
	var name := Label.new()
	name.text = main.ui.display_name(o)
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(name)
	top.add_child(icon("icons/resources/running_costs.png", "Running costs"))
	var cost := Label.new()
	refreshers.append(func(): cost.text = str(main.sim.running_cost(o)))
	top.add_child(cost)
	box.add_child(top)
	var inactive := Label.new()  # container_inactive
	inactive.text = "To build a boat, click on one of the class tabs, select the desired ship and confirm the order."
	inactive.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	inactive.custom_minimum_size = Vector2(200, 0)
	box.add_child(inactive)
	var active := VBoxContainer.new()  # container_active
	box.add_child(active)
	var current := Label.new()
	current.text = "Currently building:"
	active.add_child(current)
	var unit_name: Label = hud().label("", "LinLibertineC", 18)
	active.add_child(unit_name)
	var row := HBoxContainer.new()
	active.add_child(row)
	var pic := Control.new()
	pic.custom_minimum_size = Vector2(124, 124)
	pic.add_child(icon("images/background/square_120.png"))
	var unit_icon := TextureRect.new()
	unit_icon.position = Vector2(2, 2)
	unit_icon.mouse_filter = Control.MOUSE_FILTER_PASS
	pic.add_child(unit_icon)
	row.add_child(pic)
	var toggle := TextureButton.new()
	toggle.focus_mode = Control.FOCUS_NONE
	toggle.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	toggle.pressed.connect(func():
		main.commands.give("yard_pause", [int(o.id)])
		refresh())
	row.add_child(toggle)
	var queue_label := Label.new()
	active.add_child(queue_label)
	var queue := HBoxContainer.new()
	queue.add_theme_constant_override("separation", 8)
	active.add_child(queue)
	var progress_box := VBoxContainer.new()  # UB_progress_container
	box.add_child(progress_box)
	var bar := TextureProgressBar.new()
	bar.texture_under = _tex("images/background/bar_bg.png")
	bar.texture_progress = _tex("images/background/widgets/progressbar_fill.png")
	bar.nine_patch_stretch = true
	bar.custom_minimum_size = Vector2(100, 12)
	bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	bar.max_value = 100
	progress_box.add_child(bar)
	var prow := HBoxContainer.new()
	var pl := Label.new()
	pl.text = "Construction progress:"
	pl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prow.add_child(pl)
	var perc := Label.new()
	prow.add_child(perc)
	progress_box.add_child(prow)
	var nl := Label.new()
	nl.text = "Resources still needed:"
	progress_box.add_child(nl)
	var needed := HBoxContainer.new()
	needed.add_theme_constant_override("separation", 8)
	progress_box.add_child(needed)
	var cancel_row := HBoxContainer.new()  # UB_cancel_container
	var cl := Label.new()
	cl.text = Lang.t("Cancel building:") + "\n" + Lang.t("(lose all resources)")
	cl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cancel_row.add_child(cl)
	var cancel := TextureButton.new()
	cancel.texture_normal = _tex("images/buttons/actions/light/close.png")
	cancel.texture_hover = _tex("images/buttons/actions/light/close_h.png")
	cancel.texture_pressed = _tex("images/buttons/actions/light/close_d.png")
	cancel.tooltip_text = "Cancel all building progress"
	cancel.focus_mode = Control.FOCUS_NONE
	cancel.pressed.connect(func():
		main.commands.give("yard_cancel", [int(o.id)])
		refresh())
	cancel_row.add_child(cancel)
	box.add_child(cancel_row)
	refreshers.append(func():
		var job = o.get("ship_job")
		var building := job != null
		inactive.visible = not building
		active.visible = building
		progress_box.visible = building
		cancel_row.visible = building
		if not building:
			return
		var unit: Dictionary = main.world.ship_units[job.unit]
		unit_name.text = str(unit.name)
		unit_icon.texture = _tex("images/objects/ships/116/%d.png" % int(unit.uid))
		unit_icon.tooltip_text = str(unit.tooltip) if str(unit.tooltip) != "" else str(unit.name)
		var paused: bool = job.get("paused", false)
		var base := "icons/templates/production/toggle_%s" % ("inactive" if paused else "active")
		toggle.texture_normal = _tex(base + ".png")
		toggle.texture_hover = _tex(base + "_h.png")
		toggle.texture_pressed = _tex(base + "_d.png")
		toggle.tooltip_text = "Resume" if paused else "Pause"
		var p := floori(yard.progress(o) * 100)
		bar.value = p
		perc.text = "%d%%" % p
		var q: Array = o.get("queue", [])
		queue_label.text = "Next in line:" if not q.is_empty() else ""
		var key := str(q) + str(job.remaining)
		if queue.get_meta("key", "") != key:  # rebuild only when it changed
			queue.set_meta("key", key)
			for c in queue.get_children():
				c.queue_free()
			var room: int = q.size() if q.size() <= QUEUE_ICONS else QUEUE_ICONS - 1
			for k in room:
				var th := TextureButton.new()
				var uid := int(main.world.ship_units[q[k]].uid)
				th.texture_normal = _tex("icons/thumbnails/%d.png" % uid)
				if th.texture_normal == null:
					th.texture_normal = _tex("icons/thumbnails/unknown_unit.png")
				th.tooltip_text = Lang.t("{ship} (place in queue: {place})", {"ship": main.world.ship_units[q[k]].name, "place": k + 1})
				th.focus_mode = Control.FOCUS_NONE
				th.pressed.connect(func():  # RemoveFromQueue
					main.commands.give("yard_remove", [int(o.id), k])
					refresh())
				queue.add_child(th)
			if room < q.size():
				var more := Label.new()
				more.text = "+%d" % (q.size() - room)
				queue.add_child(more)
			for c in needed.get_children():
				c.queue_free()
			var still: Array = job.remaining.keys().filter(func(r): return int(job.remaining[r]) > 0)
			still.sort_custom(func(a, b): return int(job.remaining[a]) > int(job.remaining[b]))
			for r in still:
				var cell := HBoxContainer.new()
				var ic := icon("icons/resources/32/%03d.png" % int(r), res_name(r))
				ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				ic.custom_minimum_size = Vector2(16, 16)
				cell.add_child(ic)
				var al := Label.new()
				al.text = "%dt" % int(job.remaining[r])
				cell.add_child(al)
				needed.add_child(cell))


func _showcase(o: Dictionary, name: String, box: Control) -> void:
	var yard = main.sim.shipyard
	headline(SHOWCASES[name][0], box)
	for unit_key in SHOWCASES[name][2]:
		var line: Dictionary = yard._line(o, unit_key)
		if line.is_empty():
			continue
		var unit: Dictionary = main.world.ship_units[unit_key]
		var w := Control.new()
		w.custom_minimum_size = Vector2(211, 90)
		w.add_child(icon("images/background/square_80.png"))
		var pic := icon("images/objects/ships/76/%d.png" % int(unit.uid), str(unit.tooltip) if str(unit.tooltip) != "" else str(unit.name))
		pic.position = Vector2(2, 2)
		pic.mouse_filter = Control.MOUSE_FILTER_PASS
		w.add_child(pic)
		var ok := TextureButton.new()
		ok.texture_normal = _tex("images/buttons/actions/light/ok.png")
		ok.texture_hover = _tex("images/buttons/actions/light/ok_h.png")
		ok.texture_pressed = _tex("images/buttons/actions/light/ok_d.png")
		ok.position = Vector2(60, 50)
		ok.tooltip_text = "Build this ship!"
		ok.focus_mode = Control.FOCUS_NONE
		order_buttons[unit_key] = ok
		ok.pressed.connect(func():  # AddProduction, then the overview tab
			main.commands.give("yard_order", [int(o.id), unit_key])
			main.ui._show_tab(0))
		w.add_child(ok)
		var costs: Array = line.consumes.keys()
		costs.sort_custom(func(a, b): return int(line.consumes[a]) > int(line.consumes[b]))
		for i in costs.size():
			var r: String = costs[i]
			var x := 103 + (i % 2) * 55
			var y := 20 + (i / 2) * 20
			var ic := icon("icons/resources/32/%03d.png" % int(r), res_name(r))
			ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ic.size = Vector2(16, 16)
			ic.position = Vector2(x - 20, y)
			ic.custom_minimum_size = Vector2(16, 16)
			w.add_child(ic)
			var l := Label.new()
			l.text = str(int(line.consumes[r])) if r == main.sim.GOLD else "%02dt" % int(line.consumes[r])
			l.position = Vector2(x, y - 3)
			w.add_child(l)
		box.add_child(w)


# --- the shown settlement ----------------------------------------------------------------------

func _st_name() -> String:
	return str(st.name) if st != null else ""


func _st_inv() -> Dictionary:
	return st.inventory if st != null else {}


## A new trade offer (the port's own, user 2026-11-29; the fork starts at 0t, where nothing is
## bought and it is not clear why): the amount at which 5t are bought or sold now.
const TRADE_START := 5


func _trade_start(res: String, selling: bool) -> int:
	var have := int(_st_inv().get(res, 0))
	if selling:
		return maxi(0, have - TRADE_START)
	return mini(have + TRADE_START, mini(_st_limit(), main.sim.trader.ITEMS_PER_TRADE_SLOT))


func _st_limit() -> int:
	return int(st.limit) if st != null else 0


func _st_buildings() -> Array:
	var key := [main.sim.change_id, st]
	if _st_key != key:  # the panels ask several times a frame; trees are thousands
		# (change_id counts every building built or gone and every change of the land)
		var claimed: Dictionary = main.sim.claimed
		_st_list = []
		for b in main.sim.buildings:
			if is_same(claimed.get(b.origin), st):
				_st_list.append(b)
		_st_key = key
	return _st_list
var _st_key := []
var _st_list := []


## ImageFillStatusButton.init_for_res with its price (the goods to choose from).
func price_tip(r: String) -> String:
	return Lang.t("{resource_name}: {price} gold", {"resource_name": res_name(r), "price": int(main.world.resources[r].value)})


## [sale, buying] of the settlement's trade post in the last month.
func _st_trade() -> Array:
	return main.sim.trader.last_month(st.trade) if st != null else [0, 0]


func _tax(level: int) -> float:
	return float(st.tax[level]) if st != null else 1.0


# --- LumberjackOverviewTab: "Fill range with trees" (FieldBuilder) ---------------------------------

func _tree_area(o: Dictionary, box: Control) -> void:
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(211, 56)
	box.add_child(holder)
	var bg := TextureRect.new()
	bg.position = Vector2(20, 0)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(bg)
	var button := TextureButton.new()
	button.focus_mode = Control.FOCUS_NONE
	button.ignore_texture_size = true
	button.stretch_mode = TextureButton.STRETCH_SCALE
	button.size = Vector2(46, 46)
	button.position = Vector2(20 + 3, 3)
	holder.add_child(button)
	plant_button = button
	var shown := [""]
	var costs := func() -> Dictionary:  # FieldBuilder.total_cost
		var n: int = main.tree_area_cells(o).size()
		var c := {}
		for r in main.world.buildings.tree.costs:
			c[r] = int(main.world.buildings.tree.costs[r]) * n
		return c
	var update := func():  # LumberjackOverviewTab.update_data
		var n: int = main.tree_area_cells(o).size()
		var ok: bool = n > 0 and main.sim.can_afford(costs.call(), 1, st)
		var key := "%d %s" % [n, ok]
		if key == shown[0]:
			return
		shown[0] = key
		bg.texture = _tex("images/buttons/buildmenu_button_bg%s.png" % ("" if ok else "_bw"))
		var path := "icons/tabwidget/lumberjackcamp/%s" % ("tree_area_build" if ok else "no_area_build")
		button.texture_normal = _tex(path + "_u.png")
		button.texture_hover = _tex(path + "_h.png")
		button.texture_pressed = _tex(path + "_d.png")
		button.tooltip_text = Lang.t("Fill range with {how_many} trees", {"how_many": n})
	button.pressed.connect(func():
		main.fill_tree_area(o)
		main.ui.set_construction(costs.call(), null, st))
	button.mouse_entered.connect(func(): main.ui.set_construction(costs.call(), null, st))
	button.mouse_exited.connect(func(): main.ui.close_construction())
	update.call()
	refreshers.append(update)
