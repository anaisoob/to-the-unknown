extends RefCounted
## The selection's tabs as in the fork (horizons/gui/tabs, content/gui/xml/ingame/tabwidget):
## each building lists its tab classes in its yaml (SelectableComponent tabs). Ported so far:
## ProductionOverviewTab (also Lumberjack/SmallProduction), GenericOverviewTab, InventoryTab,
## AccountTab / MainSquareOverviewTab. Other tabs still show the older single panel
## (ui.info_panel) under the building overview icon.

const Main := preload("res://scripts/main.gd")
const ICON_HEIGHT := 53            # ImageFillStatusButton CELL_SIZE[1] + PADDING
const CELL := Vector2(54, 50)      # ImageFillStatusButton.CELL_SIZE
const PRODUCTION := ["ProductionOverviewTab", "LumberjackOverviewTab", "SmallProductionOverviewTab"]
const PORTED := PRODUCTION + ["GenericOverviewTab", "InventoryTab", "AccountTab", "MainSquareOverviewTab"]
# TabInterface.icon_path of the tab classes (icons/tabwidget/...)
const ICONS := {
	"InventoryTab": "icons/tabwidget/common/inventory",
	"AccountTab": "icons/tabwidget/warehouse/account",
	"MainSquareOverviewTab": "icons/tabwidget/warehouse/account",
	"BuySellTab": "icons/tabwidget/warehouse/buysell",
	"TradeTab": "icons/tabwidget/warehouse/buysell",
	"TradeShipOverviewTab": "icons/tabwidget/ship/ship_inv",
	"BoatbuilderTab": "icons/tabwidget/boatbuilder/fisher",
}
const HELP := {
	"ProductionOverviewTab": "Production overview", "LumberjackOverviewTab": "Production overview",
	"SmallProductionOverviewTab": "Production overview", "GenericOverviewTab": "Overview",
	"InventoryTab": "Settlement inventory", "AccountTab": "Account",
	"MainSquareOverviewTab": "Main square overview", "BuySellTab": "Buy/Sell",
	"TradeShipOverviewTab": "Ship overview", "TradeTab": "Trade",
}

var main: Main
var refreshers: Array = []         # callables of the shown tab, called every 0.25 s
var cogs: Array = []               # the turning cogs (animations/cogs/large)


func _init(view: Main) -> void:
	main = view
	for i in 12:
		cogs.append(_tex("images/animations/cogs/large/%d.png" % i))


static func _tex(path: String) -> Texture2D:
	var p := "res://gen/gui/%s" % path
	return load(p) if ResourceLoader.exists(p) else null


func hud():
	return main.ui.hud


## The tab classes of a selected building or ship (legacy: the older panel).
func tabs_of(o: Dictionary) -> Array:
	var names: Array = []
	if o.has("ticks"):
		names = ["legacy"]  # ships: TradeShipOverviewTab, TradeTab come later
	else:
		var d: Dictionary = main.world.buildings.get(o.kind, {})
		for t in d.get("tabs", []):
			var name: String = "legacy" if not t in PORTED else t
			if not name in names:
				names.append(name)
	if names.is_empty():
		names = ["legacy"]
	return names


## [icon base, tooltip] for the TabWidget button.
func button_of(name: String) -> Array:
	return [ICONS.get(name, "icons/tabwidget/common/building_overview"), HELP.get(name, "Overview")]


## A new content control for the tab (211 px wide, in the parchment panel).
func make(o: Dictionary, name: String) -> Control:
	refreshers.clear()
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(211, 0)
	box.add_theme_constant_override("separation", 4)
	if name in PRODUCTION:
		_production(o, box)
	elif name == "GenericOverviewTab":
		_generic(o, box)
	elif name == "InventoryTab":
		_inventory(box)
	elif name in ["AccountTab", "MainSquareOverviewTab"]:
		_account(o, box)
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
func fill_button(r: String, amount: Callable, limit: Callable, marker := 0) -> Control:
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
	var mark := TextureRect.new()
	if marker > 0:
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
	refreshers.append(update)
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
	cost.text = str(int(main.sim.data(o).running_cost))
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


func _production(o: Dictionary, box: Control) -> void:
	headline(main.ui.display_name(o), box)
	_running_costs_row(o, box)
	for i in o.lines.size():
		box.add_child(_line(o, i))


## overview_productionline.xml: inputs, arrows, the toggle (cogs while producing), outputs.
func _line(o: Dictionary, i: int) -> Control:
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
	bg.texture = _tex("images/buttons/msg_button.png")
	bg.position = Vector2(80, center_y + ICON_HEIGHT / 2 - 22 - 2)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(bg)
	var toggle := TextureButton.new()
	toggle.position = bg.position
	toggle.focus_mode = Control.FOCUS_NONE
	toggle.pressed.connect(func():
		main.sim.toggle_line(o, i)
		refresh())
	c.add_child(toggle)
	refreshers.append(func():
		var paused: bool = p.get("paused", false)
		var producing: bool = p.state == "producing" and not paused
		var base := "icons/templates/production/toggle_%s" % ("inactive" if paused else "active")
		bg.visible = producing
		if producing:  # PychanAnimation at 12 frames per second
			toggle.texture_normal = cogs[(Time.get_ticks_msec() / 83) % cogs.size()]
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
	name.text = "Name: %s" % main.ui.display_name(o)
	box.add_child(name)
	_running_costs_row(o, box, false)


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
	refreshers.append(func():
		var goods: Array = main.sim.inventory.keys().filter(func(r):
			return int(main.sim.inventory[r]) > 0 and main.world.resources.has(r))
		goods.sort_custom(func(a, b): return int(a) < int(b))
		var key := str(goods)
		if key != shown[0]:  # Inventory._draw: only the goods there are
			shown[0] = key
			for ch in grid.get_children():
				ch.queue_free()
			for r in goods:
				var cell := Control.new()
				cell.custom_minimum_size = CELL
				var bg := icon("images/background/inv_bg.png")
				cell.add_child(bg)
				var fb := fill_button(r, func(): return int(main.sim.inventory.get(r, 0)),
						func(): return main.sim.storage_limit)
				fb.position = Vector2(4, 4)
				cell.add_child(fb)
				grid.add_child(cell)
		legend.text = "Limit: %dt per slot" % main.sim.storage_limit)


# --- AccountTab --------------------------------------------------------------------------------

func _account(o: Dictionary, box: Control) -> void:
	var h := headline(main.sim.settlement_name, box)
	refreshers.append(func(): h.text = main.sim.settlement_name)
	var util := Label.new()
	util.text = "---"  # collector utilization (not computed yet)
	var u := HBoxContainer.new()
	u.add_child(icon("icons/resources/cap_util.png", "Collector utilization"))
	u.add_child(util)
	box.add_child(u)
	var income := Label.new()
	income.text = "Income:"
	box.add_child(income)
	var taxes := func():
		var t := 0
		for b in main.sim.buildings:
			t += int(b.get("last_tax", 0))
		return t
	var costs := func():
		var t := 0
		for b in main.sim.buildings:
			t += int(main.sim.data(b).running_cost)
		return t
	value_row("images/resbar_stats/income.png", "Taxes", taxes, box)
	value_row("images/resbar_stats/sell.png", "Sale", func(): return main.sim.trader.last_month()[0], box)
	var expenses := Label.new()
	expenses.text = "Expenses:"
	box.add_child(expenses)
	value_row("images/resbar_stats/expense.png", "Running costs", costs, box)
	value_row("images/resbar_stats/buy.png", "Buying", func(): return main.sim.trader.last_month()[1], box)
	value_row("scales_icon.png", "Balance:", func():
		var b: int = hud().balance()
		return ("+ " if b >= 0 else "- ") + str(absi(b)), box)
