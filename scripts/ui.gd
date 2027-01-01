extends RefCounted
## The toolbar, the top bar, the building and ship panel, messages and toasts.

const Main := preload("res://scripts/main.gd")

var main: Main  # the view this belongs to

const TRANSFER_STEP := 10  # goods per click between ship and warehouse
var buttons := {}
var buildmenu  # buildmenu.gd
var diplomacy  # diplomacy.gd
var hud  # hud.gd: resource bar, city info, minimap ring, parchment panel
var tabs  # tabs.gd: the fork's building tabs
var tab_names: Array = []  # the selection's tab classes
var tab_index := 0
var tab_content: Control   # what the panel shows for the selection
var found_button: Button
var minimap: Control
var lines_box: VBoxContainer
var trade_box: VBoxContainer
var shipyard_box: VBoxContainer
var trade_rows: Array = []
var shipyard_progress: ProgressBar
var shipyard_needs: Label  # [good menu, buy/sell button, limit slider, amount label] per slot
var trade_hint: Label
var trade_totals: Label
var line_rows: Array = []   # [state label, progress bar, pause button] per line
var construction := {}      # costs shown while placing
var construction_ship = null  # the ship the warehouse is built from
var construction_settlement = null  # the settlement where the preview stands
var route_window = null     # routeconfig.gd while the trade route window is open
var info_panel: VBoxContainer
var info_label: RichTextLabel
var info_timer := 0.0
var tax_box: VBoxContainer
var cargo_box: VBoxContainer
var message_box: VBoxContainer
var messages_shown: Array = []   # [control, ends at ms]
var last_message := {}           # id -> [ms, point] for the duplicate check
var cargo_labels := {}  # resource -> label in the ship panel
var ui_layer: CanvasLayer
var toast: Label
var tax_labels: Array = []


func _init(view: Main) -> void:
	main = view


func atlas_icon(e: Array) -> AtlasTexture:
	var tex := AtlasTexture.new()
	tex.atlas = main.page(int(e[0]))
	tex.region = Rect2(e[1], e[2], e[3], e[4])
	return tex


## A good's icon: with a larger interface its picture drawn at twice the size (guitex.gd),
## else the one in the atlas.
func res_icon(r: String) -> Texture2D:
	if main.get_tree().root.content_scale_factor > 1.01:
		var path := "icons/resources/32/%03d.png" % int(r)
		if ResourceLoader.exists("res://gen/gui/" + path.trim_suffix(".png") + "@2x.png"):
			return preload("res://scripts/guitex.gd").load_gui(path)
	return atlas_icon(main.world.resources[r].icon)


var pause_overlay: Control  # "Paused" over the dimmed map (pauseoverlay.gd)


func add_toolbar() -> void:
	var layer := CanvasLayer.new()
	main.add_child(layer)
	ui_layer = layer
	layer.add_child(preload("res://scripts/shippointer.gd").new(main))  # first: under the panels
	pause_overlay = preload("res://scripts/pauseoverlay.gd").new(main)
	layer.add_child(pause_overlay)
	main.multi.add_layer(layer)
	hud = preload("res://scripts/hud.gd").new(main)
	buildmenu = preload("res://scripts/buildmenu.gd").new(main)
	buildmenu.build()
	diplomacy = preload("res://scripts/diplomacy.gd").new(main)
	tabs = preload("res://scripts/tabs.gd").new(main)
	add_info_panel(layer)
	hud.build(layer)
	# MessageWidget: the icons at the left, vertically centred, the texts beside them
	message_box = VBoxContainer.new()
	message_box.add_theme_constant_override("separation", 6)
	message_box.anchor_top = 0.5
	message_box.anchor_bottom = 0.5
	message_box.offset_left = 5
	message_box.offset_top = -125
	message_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.root.add_child(message_box)
	# the panel contents live outside the tree while hidden: free them with the view
	main.tree_exiting.connect(func():
		tabs.refreshers.clear()  # their lambdas hold the tabs object (a reference cycle)
		tabs.cogs.clear()
		main.place_panel.free_content()
		for c in [info_panel, buildmenu.scroll, diplomacy.content]:
			if is_instance_valid(c) and c.get_parent() == null:
				c.free())
	update_toolbar()


## The build menu follows the settlement and the player's tier.
func update_toolbar() -> void:
	buildmenu.refresh()


## Building.get_tooltip ("{building}: {description}"), the costs below.
func tooltip(name: String, description: String, costs: String) -> String:
	var head := name if description == "" else Lang.t("{building}: {description}", {"building": name, "description": description})
	return "%s\n%s" % [head, costs]


func cost_text(costs: Dictionary) -> String:
	var parts := []
	for r in costs:
		parts.append("%d %s" % [int(costs[r]), main.world.resources[r].name.capitalize()])
	return ", ".join(parts)


## Top right under the top bar, as UH's minimap.
func update_hud() -> void:
	hud.update()
	if buildmenu != null:
		buildmenu.refresh()
	if main.build_type != "":
		main._update_ghost()


func _have(r: String) -> int:
	if r == "1":
		return main.sim.gold
	if construction_ship != null:
		return int(construction_ship.inv.get(r, 0))
	var st = bar_settlement()
	return int(st.inventory.get(r, 0)) if st != null else 0


## The settlement the resource bar shows (ResourceOverviewBar.current_instance): while
## placing, where the preview stands (else the last one); otherwise the one under the mouse.
func bar_settlement():
	if not construction.is_empty():
		return construction_settlement if construction_settlement != null else main.current_settlement()
	return main.current_settlement(true)


## ResourceOverviewBar.set_construction_mode: what placing this costs, under the amounts.
func set_construction(costs: Dictionary, ship = null, st = null) -> void:
	if costs == construction and is_same(ship, construction_ship) and is_same(st, construction_settlement):
		return
	construction = costs
	construction_ship = ship
	construction_settlement = st
	hud.update()


func close_construction() -> void:
	set_construction({})


func add_info_panel(layer: CanvasLayer) -> void:
	# the selection's tab, shown in the HUD's parchment panel (TabWidget)
	info_panel = VBoxContainer.new()
	info_panel.custom_minimum_size = Vector2(211, 0)
	var box: VBoxContainer = info_panel
	info_label = RichTextLabel.new()
	info_label.bbcode_enabled = true
	info_label.fit_content = true
	info_label.scroll_active = false
	info_label.custom_minimum_size = Vector2(211, 0)
	box.add_child(info_label)
	# ShipOverviewTab found_settlement: the big button that starts the warehouse tool
	found_button = Button.new()
	found_button.text = "Build settlement"
	found_button.toggle_mode = true
	found_button.focus_mode = Control.FOCUS_NONE
	found_button.icon = atlas_icon(main.world.buildings.warehouse.rotations["45"])
	found_button.expand_icon = true
	found_button.custom_minimum_size = Vector2(0, 56)
	found_button.tooltip_text = tooltip(main.world.buildings.warehouse.name, main.world.buildings.warehouse.tooltip,
			cost_text(main.world.buildings.warehouse.costs))
	found_button.toggled.connect(func(on): main.start_building("warehouse") if on else main.stop_building())
	buttons["warehouse"] = found_button
	box.add_child(found_button)
	lines_box = VBoxContainer.new()  # the production lines (ProductionOverviewTab)
	box.add_child(lines_box)
	# UH settlement tax settings, one row per tier
	cargo_box = VBoxContainer.new()
	box.add_child(cargo_box)
	tax_box = VBoxContainer.new()
	box.add_child(tax_box)
	for level in main.world.tier_names.size():
		var row := HBoxContainer.new()
		tax_box.add_child(row)
		var name := Label.new()
		name.text = "Tax, %s" % main.world.tier_names[level].to_lower()
		name.custom_minimum_size = Vector2(100, 0)
		row.add_child(name)
		for step in [-1, 1]:
			var b := Button.new()
			b.text = "−" if step < 0 else "+"
			b.focus_mode = Control.FOCUS_NONE
			b.custom_minimum_size = Vector2(32, 0)
			b.pressed.connect(func():
				var lst = _legacy_st()
				if lst != null:
					main.commands.give("tax", [int(lst.id), level, float(lst.tax[level]) + step * main.sim.TAX_STEP])
				show_info())
			if step < 0:
				row.add_child(b)
				var value := Label.new()
				value.custom_minimum_size = Vector2(44, 0)
				value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				row.add_child(value)
				tax_labels.append(value)
			else:
				row.add_child(b)
	add_trade_box(box)
	shipyard_box = VBoxContainer.new()  # the boat builder's orders (BoatbuilderTab)
	box.add_child(shipyard_box)


## UH BuySellTab on the warehouse: three slots, each a good, buy or sell, and a limit.
func add_trade_box(box: VBoxContainer) -> void:
	trade_box = VBoxContainer.new()
	box.add_child(trade_box)
	var head := Label.new()
	head.text = "Trade with the free trader"
	trade_box.add_child(head)
	var goods: Array = main.world.resources.keys().filter(func(r): return main.world.resources[r].tradeable)
	goods.sort_custom(func(a, b): return int(a) < int(b))
	for i in main.sim.trader.SLOTS:
		var row := HBoxContainer.new()
		trade_box.add_child(row)
		var pick := OptionButton.new()
		pick.focus_mode = Control.FOCUS_NONE
		pick.fit_to_longest_item = false
		pick.custom_minimum_size = Vector2(150, 0)
		pick.add_item("—")
		pick.set_item_metadata(0, "")
		for r in goods:
			var res: Dictionary = main.world.resources[r]
			if res.has("icon"):
				pick.add_icon_item(res_icon(r), res.name.capitalize())
			else:
				pick.add_item(res.name.capitalize())
			pick.set_item_metadata(pick.item_count - 1, r)
		row.add_child(pick)
		var mode := Button.new()  # toggle_buysell
		mode.focus_mode = Control.FOCUS_NONE
		mode.custom_minimum_size = Vector2(44, 0)
		row.add_child(mode)
		row = HBoxContainer.new()  # the limit on a second line (the panel is 211 px wide)
		trade_box.add_child(row)
		var slider := HSlider.new()
		slider.focus_mode = Control.FOCUS_NONE
		slider.custom_minimum_size = Vector2(160, 0)
		slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		slider.min_value = 0
		slider.step = 1
		row.add_child(slider)
		var amount := Label.new()
		amount.custom_minimum_size = Vector2(36, 0)
		row.add_child(amount)
		var apply := func():
			var r: String = pick.get_item_metadata(pick.selected)
			var lst = _legacy_st()
			if lst == null:
				return
			if r == "":
				main.commands.give("trade_clear", [int(lst.id), i])
			else:
				main.commands.give("trade_slot", [int(lst.id), i, r, mode.get_meta("selling", false), int(slider.value)])
				trade_hint.text = _trade_hint(lst.trade.slots[i])
			show_info()
		pick.item_selected.connect(func(_index): apply.call())
		mode.pressed.connect(func():
			mode.set_meta("selling", not mode.get_meta("selling", false))
			apply.call())
		slider.value_changed.connect(func(_v): apply.call())
		trade_rows.append([pick, mode, slider, amount])
	trade_hint = Label.new()
	trade_hint.autowrap_mode = TextServer.AUTOWRAP_WORD
	trade_hint.custom_minimum_size = Vector2(211, 0)
	trade_hint.add_theme_font_size_override("font_size", 13)
	trade_hint.text = "Pick a good, set buy or sell with the button, then the amount with the slider."
	trade_box.add_child(trade_hint)
	trade_totals = Label.new()
	trade_totals.add_theme_font_size_override("font_size", 13)
	trade_box.add_child(trade_totals)


## BoatbuilderTab: the ship being built (progress, goods still missing, cancel), the
## orders after it, and a button per ship type (the Trade and War tabs of UH).
func show_shipyard(o: Dictionary) -> void:
	var yard = main.sim.shipyard
	var job = o.get("ship_job")
	var key := "%d %s %s %s" % [o.id, o.get("queue", []), job.unit if job != null else "", job.state if job != null else ""]
	if shipyard_box.get_meta("key", "") != key:
		shipyard_box.set_meta("key", key)
		for child in shipyard_box.get_children():
			child.queue_free()
		var units: Dictionary = main.world.ship_units
		if job != null:
			var head := Label.new()
			head.text = "Building: %s%s" % [units[job.unit].name,
					" (waiting for goods)" if job.state == "waiting" else ""]
			shipyard_box.add_child(head)
			var row := HBoxContainer.new()
			shipyard_box.add_child(row)
			shipyard_progress = ProgressBar.new()
			shipyard_progress.custom_minimum_size = Vector2(180, 14)
			shipyard_progress.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			shipyard_progress.max_value = 1.0
			shipyard_progress.show_percentage = false
			row.add_child(shipyard_progress)
			var cancel := Button.new()
			cancel.text = "Cancel"
			cancel.tooltip_text = "Stop building this ship; the goods used so far are lost."
			cancel.focus_mode = Control.FOCUS_NONE
			cancel.pressed.connect(func():
				main.commands.give("yard_cancel", [int(o.id)])
				show_info())
			row.add_child(cancel)
			shipyard_needs = Label.new()
			shipyard_needs.add_theme_font_size_override("font_size", 13)
			shipyard_needs.autowrap_mode = TextServer.AUTOWRAP_WORD
			shipyard_needs.custom_minimum_size = Vector2(211, 0)
			shipyard_box.add_child(shipyard_needs)
		var queue: Array = o.get("queue", [])
		for i in queue.size():
			var row := HBoxContainer.new()
			shipyard_box.add_child(row)
			var l := Label.new()
			l.text = "Then: %s" % units[queue[i]].name
			l.custom_minimum_size = Vector2(150, 0)
			row.add_child(l)
			var x := Button.new()
			x.text = "Remove"
			x.focus_mode = Control.FOCUS_NONE
			x.pressed.connect(func():
				main.commands.give("yard_remove", [int(o.id), i])
				show_info())
			row.add_child(x)
		var buttons := HBoxContainer.new()
		shipyard_box.add_child(buttons)
		for line in main.data_of(o).ship_lines:
			var b := Button.new()
			b.text = "Build %s" % units[line.unit].name
			b.tooltip_text = cost_text(line.consumes) + "\n%d s of work" % int(line.time)
			b.focus_mode = Control.FOCUS_NONE
			var unit: String = line.unit
			b.pressed.connect(func():
				main.commands.give("yard_order", [int(o.id), unit])
				show_info())
			buttons.add_child(b)
	if job != null and is_instance_valid(shipyard_progress):
		shipyard_progress.value = yard.progress(o)
		var parts := []
		for r in job.remaining:
			if int(job.remaining[r]) > 0:
				parts.append("%d %s" % [int(job.remaining[r]), main.world.resources[r].name])
		shipyard_needs.text = "Still needed: " + (", ".join(parts) if not parts.is_empty() else "nothing")


## BuySellTab._update_hint.
func _trade_hint(slot: Dictionary) -> String:
	var res: Dictionary = main.world.resources[slot.res]
	var text := "Will sell %s for %s gold/t whenever more than %dt are available." if slot.selling \
			else "Will buy %s for %s gold/t whenever less than %dt are in stock."
	return text % [res.name, str(res.value), int(slot.limit)]


## The slots as the trader has them (rows kept, so the controls keep their state).
func show_trade() -> void:
	var lst = _legacy_st()
	if lst == null:
		return
	var limit := mini(int(lst.limit), main.sim.trader.ITEMS_PER_TRADE_SLOT)
	for i in trade_rows.size():
		var row: Array = trade_rows[i]
		var slot = lst.trade.slots[i]
		var pick: OptionButton = row[0]
		var mode: Button = row[1]
		var slider: HSlider = row[2]
		slider.max_value = limit
		var index := 0
		for j in pick.item_count:
			if slot != null and pick.get_item_metadata(j) == slot.res:
				index = j
		if pick.selected != index:
			pick.select(index)
		var selling: bool = slot != null and slot.selling
		mode.set_meta("selling", selling)
		mode.text = "Sell" if selling else "Buy"
		mode.disabled = slot == null
		slider.editable = slot != null
		slider.set_value_no_signal(0 if slot == null else int(slot.limit))
		row[3].text = "" if slot == null else "%dt" % int(slot.limit)
	var t = main.sim.trader
	trade_totals.text = "Income %d gold, expenses %d gold" % [t.income, t.expenses]


## The diplomacy menu's boxes follow a change (also one the other player made).
func diplomacy_refresh() -> void:
	if diplomacy != null:
		diplomacy.refresh()


func select(o) -> void:
	main.multi.items = []
	main.selected = o
	main.ring_layer.queue_redraw()
	main.show_range(o)
	if o != null:
		buildmenu.close()  # IngameGui.show_menu: the selection's tabs take the place
		tab_names = tabs.tabs_of(o)
		_show_tab(0)
	else:
		_drop_tab()


## Several things (selection.gd): the first one leads, the tab shows them all.
func select_many(first: Dictionary) -> void:
	main.selected = first
	main.ring_layer.queue_redraw()
	main.show_range(first)
	buildmenu.close()
	tab_names = ["SelectMultiTab"]
	_show_tab(0)


## The selection's tab again after something else used the panel.
func reshow_tab() -> void:
	if not tab_names.is_empty():
		_show_tab(mini(tab_index, tab_names.size() - 1))


## IngameGui.show_build_related_menu: jump to the related tab; with a single choice start
## building it at once. False when the selection has no such tab.
func show_build_related() -> bool:
	var o = main.selected
	if o == null or not "BuildRelatedTab" in tab_names:
		return false
	_show_tab(tab_names.find("BuildRelatedTab"))
	var kinds: Array = tabs.related_kinds(o)
	if kinds.size() == 1:
		tabs.build_related(kinds[0])
	return true


## The selection's tab number i (TabWidget.show_tab).
func _show_tab(i: int) -> void:
	var o: Dictionary = main.selected
	tab_index = i
	var name: String = tab_names[i]
	var content: Control = info_panel
	if name != "legacy":
		content = tabs.make(o, name)
	var buttons := []
	for k in tab_names.size():
		var b: Array = tabs.button_of(tab_names[k])
		buttons.append([b[0], b[1], k == i])
	var old = tab_content
	hud.show_panel(content, buttons, _show_tab)
	if old != null and old != info_panel and old != content and is_instance_valid(old):
		old.queue_free()
	tab_content = content
	if name == "legacy":
		show_info()


func _drop_tab() -> void:
	if tab_content != null and is_instance_valid(tab_content):
		hud.hide_panel(tab_content)
		if tab_content != info_panel:
			tab_content.queue_free()
	tab_content = null


## The name of a building as its tier shows it.
func display_name(o: Dictionary) -> String:
	var d: Dictionary = main.world.buildings[o.kind]
	return str(d.names[mini(o.level if d.settler else int(o.get("look", 0)), d.names.size() - 1)])


func res_line(r: String, have: int, limit: int) -> String:
	return "%s: %d / %d" % [main.world.resources[r].name.capitalize(), have, limit]


func show_info() -> void:
	var o: Dictionary = main.selected
	if tab_content != info_panel:
		tabs.refresh()
		return
	if o.has("ticks"):
		show_ship(o)
		return
	cargo_box.visible = false
	cargo_box.set_meta("key", "")
	found_button.visible = false
	var d: Dictionary = main.world.buildings[o.kind]
	var producer: bool = not d.settler and not main.sim.is_storage(o) and not d.productions.is_empty() \
			and o.kind != "tree"
	lines_box.visible = producer
	if producer:
		show_lines(o)
	tax_box.visible = main.sim.is_storage(o) and o.kind != "storagetent"
	trade_box.visible = o.kind == "warehouse"
	if trade_box.visible:
		show_trade()
	shipyard_box.visible = main.sim.shipyard.is_shipyard(o)
	if shipyard_box.visible:
		show_shipyard(o)
	for i in tax_labels.size():
		var lst = _legacy_st()
		tax_labels[i].text = "%.1f" % (float(lst.tax[i]) if lst != null else 1.0)
	var lines := ["[b]%s[/b]" % d.names[o.level if d.settler else int(o.get("look", 0))]]
	if d.settler:
		lines.append("Inhabitants: %d / %d" % [o.inhabitants, main.sim.inhabitants_max(o)])
		lines.append("Happiness: %d" % main.sim.happiness(o))
		lines.append("Taxes: %d gold" % o.last_tax)
		var wants := []
		for p in o.lines:
			for r in p.line.consumes:
				if int(o.inv.get(r, 0)) == 0 and p.state != "producing":
					wants.append(main.world.resources[r].name)
		if o.has("extra"):
			for r in o.extra:
				lines.append("For %s: %d / %d %s" % [d.names[o.level + 1], int(o.inv.get(r, 0)),
						int(o.extra[r]), main.world.resources[r].name])
		if not wants.is_empty():
			lines.append("Needs: " + ", ".join(wants))
	elif main.sim.is_storage(o):
		for r in ["4", "5", "6", "7", "3"]:
			var lst = _legacy_st()
			lines.append(res_line(r, int(lst.inventory.get(r, 0)) if lst != null else 0, int(lst.limit) if lst != null else 0))
	else:
		# the goods of its production lines (a farm has slots for every crop of UH)
		var used := {}
		for p in d.productions:
			for r in p.consumes.keys() + p.produces.keys():
				used[r] = true
		for r in d.storage:
			if not used.is_empty() and not used.has(r):
				continue
			if int(d.storage[r]) >= 100000:  # a deposit's goods: no real limit
				lines.append("%s: %d" % [main.world.resources[r].name.capitalize(), int(o.inv.get(r, 0))])
			else:
				lines.append(res_line(r, int(o.inv.get(r, 0)), int(d.storage[r])))
	if producer:
		lines.append("Productivity: %d%%" % roundi(main.sim.utilization(o) * 100))
	if main.sim.running_cost(o) > 0:
		lines.append("Running costs: %d gold" % main.sim.running_cost(o))
	info_label.text = "\n".join(lines)
	fit_info_panel.call_deferred()


const LINE_STATES := {"producing": "working", "idle": "waiting for goods", "full": "storage full",
	"paused": "paused"}


## One row per production line: inputs -> outputs, its state, how far the current
## production is, and a button to pause it (ToggleActive). Rows are rebuilt only when
## the building changes, so the buttons keep their clicks.
func show_lines(o: Dictionary) -> void:
	var key := "%d %d" % [o.id, o.lines.size()]
	if lines_box.get_meta("key", "") != key:
		lines_box.set_meta("key", key)
		for child in lines_box.get_children():
			child.queue_free()
		line_rows.clear()
		for i in o.lines.size():
			var line: Dictionary = o.lines[i].line
			var row := HBoxContainer.new()
			lines_box.add_child(row)
			for r in line.consumes:
				_res_icon(row, r, int(line.consumes[r]))
			if not line.consumes.is_empty():
				var arrow := Label.new()
				arrow.text = "→"
				row.add_child(arrow)
			for r in line.produces:
				_res_icon(row, r, int(line.produces[r]))
			row = HBoxContainer.new()  # progress, state and pause on a second line (211 px panel)
			lines_box.add_child(row)
			var progress := ProgressBar.new()
			progress.custom_minimum_size = Vector2(60, 10)
			progress.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			progress.show_percentage = false
			progress.max_value = 1.0
			row.add_child(progress)
			var state := Label.new()
			state.custom_minimum_size = Vector2(70, 0)
			state.add_theme_font_size_override("font_size", 13)
			row.add_child(state)
			var pause := Button.new()
			pause.focus_mode = Control.FOCUS_NONE
			pause.pressed.connect(func():
				main.commands.give("line", [int(o.id), i])
				show_info())
			row.add_child(pause)
			line_rows.append([state, progress, pause])
	for i in mini(line_rows.size(), o.lines.size()):
		var p: Dictionary = o.lines[i]
		var row: Array = line_rows[i]
		var text: String = LINE_STATES.get(p.state, p.state)
		if p.get("paused", false) and p.state == "producing":
			text = "pausing"
		row[0].text = text
		var done := 0.0
		if p.state == "producing" and int(p.get("ends", 0)) > int(p.started):
			done = float(main.sim.tick - int(p.started)) / float(int(p.ends) - int(p.started))
		row[1].value = clampf(done, 0.0, 1.0)
		row[2].text = "Resume" if p.get("paused", false) else "Pause"


func _res_icon(row: HBoxContainer, r: String, amount: int) -> void:
	var res: Dictionary = main.world.resources[r]
	if res.has("icon"):
		var icon := TextureRect.new()
		icon.texture = res_icon(r)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size = Vector2(24, 24)
		icon.tooltip_text = res.name.capitalize()
		row.add_child(icon)
	var label := Label.new()
	label.text = "%d" % amount if res.has("icon") else "%d %s" % [amount, res.name]
	row.add_child(label)


func fit_info_panel() -> void:
	await main.get_tree().process_frame  # freed rows are gone, new ones measured
	hud.panel.reset_size()


func show_ship(ship: Dictionary) -> void:
	tax_box.visible = false
	shipyard_box.visible = false
	trade_box.visible = false
	lines_box.visible = false
	cargo_box.visible = true
	found_button.visible = main.sim.found_settlement_state(ship)[0]
	var lines := ["[b]%s[/b] (%s)" % [ship.name, main.sim.ship_data(ship).name]]
	var docked: bool = main.sim.ship_at_warehouse(ship)
	if main.sim.warehouse() == null:
		lines.append("Sail to the coast and build a warehouse within %d tiles of the ship." % int(main.world.ship_build_distance))
	elif not docked:
		lines.append("Sail next to a warehouse to load and unload goods.")
	lines.append("Right click on the sea: sail there.")
	info_label.text = "\n".join(lines)
	# goods on the ship, and when docked also those in the warehouse that could be loaded
	var goods: Array = ship.inv.keys()
	var ps = main.sim.ship_settlement(ship)
	if docked and ps != null:
		for r in ps.inventory:
			if main.world.resources[r].tradeable and int(ps.inventory[r]) > 0 and not r in goods:
				goods.append(r)
	goods.sort_custom(func(a, b): return int(a) < int(b))
	var key := "%s %s" % [docked, goods]
	if cargo_box.get_meta("key", "") != key:  # rebuild only when the rows change (keeps clicks)
		cargo_box.set_meta("key", key)
		for child in cargo_box.get_children():
			child.queue_free()
		cargo_labels.clear()
		if docked:
			var head := Label.new()
			head.text = "Ship / warehouse"
			cargo_box.add_child(head)
		for r in goods:
			var label := Label.new()
			cargo_box.add_child(label)
			cargo_labels[r] = label
			if docked:
				var row := HBoxContainer.new()
				cargo_box.add_child(row)
				for step in [-TRANSFER_STEP, TRANSFER_STEP]:
					var b := Button.new()
					b.text = "Load %d" % TRANSFER_STEP if step < 0 else "Unload %d" % TRANSFER_STEP
					b.focus_mode = Control.FOCUS_NONE
					b.pressed.connect(func():
						main.commands.give("transfer", [int(ship.id), r, step])
						show_info())
					row.add_child(b)
	for r in cargo_labels:
		var name: String = main.world.resources[r].name.capitalize()
		if docked:
			cargo_labels[r].text = "%s: %d / %d" % [name, int(ship.inv.get(r, 0)), int(ps.inventory.get(r, 0)) if ps != null else 0]
		else:
			cargo_labels[r].text = "%s: %d" % [name, int(ship.inv.get(r, 0))]
	fit_info_panel.call_deferred()


func show_toast(text: String) -> void:
	if toast == null:
		toast = Label.new()
		toast.anchor_left = 0.5
		toast.anchor_right = 0.5
		toast.offset_left = -150
		toast.offset_right = 150
		toast.offset_top = 100
		toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		toast.add_theme_font_size_override("font_size", 22)
		toast.add_theme_color_override("font_outline_color", Color.BLACK)
		toast.add_theme_constant_override("outline_size", 6)
		ui_layer.add_child(toast)
	toast.text = text
	toast.modulate.a = 1.0
	var tween := main.create_tween()
	tween.tween_interval(1.5)
	tween.tween_property(toast, "modulate:a", 0.0, 0.8)


const DUPLICATE_TICKS := 10 * 16  # MessageWidget._DUPLICATE_TIME_THRESHOLD
const CHECK_DUPLICATE := ["SETTLERS_MOVED_OUT", "SETTLERS_MOVED_DOWN", "SETTLERS_MOVED_DOWN_FEW", "SETTLERS_MOVED_DOWN_PLAGUE", "NO_MAIN_SQUARE_IN_RANGE", "FIELD_NEEDS_FARM"]
const DUPLICATE_DISTANCE := 8 # _DUPLICATE_SPACE_THRESHOLD
const MAX_MESSAGES := 5
# a click on these also opens the building the message is about (the house that moved down)
const SELECT_ON_CLICK := ["SETTLERS_MOVED_DOWN", "SETTLERS_MOVED_DOWN_FEW", "SETTLERS_MOVED_DOWN_PLAGUE",
	"BUILDINGS_UNPAID", "BUILDING_PAID_AGAIN"]
# told also about a place the player has not seen (the unexplored map): his own ship cannot go there
const TOLD_IN_THE_DARK := ["MOVE_INVALID_LOCATION", "MOVE_OUTSIDE_OF_WORLD"]


## A message with its icon; clicking it shows the place it is about. Some are not repeated
## within 10 s (of the game) and 8 tiles (check_duplicate).
func add_message(id: String, point = null, values := {}, speech := true) -> void:
	if not main.world.messages.has(id) or message_box == null:
		return
	if point != null and main.fog != null and not id in TOLD_IN_THE_DARK \
			and not main.fog.known(Vector2i(Vector2(point).round())):
		return  # the unexplored map: nothing is told about places the player has not seen
	var now := Time.get_ticks_msec()
	var check: bool = point != null and id in CHECK_DUPLICATE
	if check and last_message.has(id):
		var last: Array = last_message[id]
		if main.sim.tick - int(last[0]) < DUPLICATE_TICKS and main.sim.tick >= int(last[0]) and Vector2(last[1]).distance_to(Vector2(point)) < DUPLICATE_DISTANCE:
			return
	if check:
		last_message[id] = [main.sim.tick, point]
	Audio.message(id if speech else "")  # MessageWidget: its speech, else the ship's bell
	if id in ["SHIP_ATTACKED", "BUILDING_SHELLED"]:
		Audio.play_at("alarm_bell.ogg")  # CombatEffects.alarm: heard wherever the player looks
	var m: Dictionary = main.world.messages[id]
	var text: String = m.text
	for k in values:
		if k != "goods_ids":
			text = text.replace("{%s}" % k, str(values[k]))
	if id == "SETTLER_LEVEL_UP" and values.has("level"):  # the tier's name, its number after it
		var tier := int(values.level) - 1
		if tier >= 0 and tier < main.world.tier_names.size():
			text = Lang.t("Your inhabitants are now {tier} (level {level}).",
					{"tier": main.world.tier_names[tier], "level": values.level})
	var on_click := Callable()
	if point != null and id in SELECT_ON_CLICK:
		on_click = func():
			main.camera.position = main.to_screen(Vector2(point))
			minimap.highlight(Vector2(point))
			var o = main.occupied.get(Vector2i(point))
			if main.selectable(o) and not o.get("removed", false):
				if main.build_type != "":
					main.stop_building()  # as a click on the map selects only without a tool
				select(o)
	_show_message(text, id, m.icon, float(m.visible), point, now, on_click, values.get("goods_ids", []))


## MessageWidget.add_custom: a text of its own with the letter icon, 40 s.
## on_click: what a click on its icon does instead (a logbook task: that page of the logbook).
func add_custom(text: String, point = null, seconds := 40.0, on_click := Callable()) -> Control:
	if message_box == null:
		return null
	text = Lang.t(text)  # a whole text of the catalogue (the others come translated)
	Audio.message("")
	return _show_message(text, "", main.world.messages.CHAT.icon, seconds, point, Time.get_ticks_msec(), on_click)


## MessageWidget.remove: a message goes before its time (a scenario task is done).
func remove_message(row) -> void:
	if row == null or not is_instance_valid(row):
		return
	messages_shown = messages_shown.filter(func(e): return e[0] != row)
	row.queue_free()


func _show_message(text: String, id: String, icon_frame, visible: float, point, now: int,
		on_click := Callable(), goods := []) -> Control:
	if main.logbook != null:
		main.logbook.note_message(text, id)  # the logbook's game message history
	var row := HBoxContainer.new()
	var icon := TextureButton.new()
	icon.texture_normal = main._tex(icon_frame)
	icon.focus_mode = Control.FOCUS_NONE
	if on_click.is_valid():
		icon.pressed.connect(on_click)
		if point != null:
			minimap.highlight(Vector2(point))
	elif point != null:
		icon.pressed.connect(func():
			main.camera.position = main.to_screen(Vector2(point))
			minimap.highlight(Vector2(point)))
		minimap.highlight(Vector2(point))
	row.add_child(icon)
	var box := PanelContainer.new()  # textbox.py, font tooltip
	box.add_theme_stylebox_override("panel", hud.textbox_style())
	box.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if on_click.is_valid():  # the text too, while it shows
		box.mouse_filter = Control.MOUSE_FILTER_STOP
		box.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		box.gui_input.connect(func(e):
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				on_click.call())
	var label: Label = hud.label(text, "LinLibertine", 17, hud.TOOLTIP_BROWN)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if text.length() > 45:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size = Vector2(300, 0)
	if goods.is_empty():
		box.add_child(label)
	else:  # the goods the message names, as icons after the text (right click: their card)
		var line := HBoxContainer.new()
		line.mouse_filter = Control.MOUSE_FILTER_PASS
		line.add_child(label)
		for r in goods:
			var g := TextureRect.new()
			g.texture = res_icon(str(r))
			g.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
			var n := str(main.world.resources[str(r)].name)
			g.tooltip_text = n.substr(0, 1).to_upper() + n.substr(1) + "\n" \
					+ Lang.t("Right click: who makes it")
			g.mouse_filter = Control.MOUSE_FILTER_STOP
			g.gui_input.connect(func(e):
				if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_RIGHT:
					preload("res://scripts/goodscard.gd").open(main, str(r)))
			line.add_child(g)
		box.add_child(line)
	row.add_child(box)
	# the text shows for a while, later while the mouse is over the icon (show_text), and over
	# the text and its goods once it shows (expire_messages hides it a moment after the mouse
	# left all of them: the gap between icon and text is crossed)
	icon.mouse_entered.connect(func(): box.visible = true)
	var hover := [icon, box] + (box.get_child(0).get_children() if not goods.is_empty() else [])
	for c in hover:
		c.mouse_entered.connect(func(): row.set_meta("over", int(row.get_meta("over", 0)) + 1))
		c.mouse_exited.connect(func():
			row.set_meta("over", maxi(int(row.get_meta("over", 0)) - 1, 0))
			row.set_meta("left_at", Time.get_ticks_msec()))
	row.set_meta("text_until", now + SHOW_TEXT_MS)
	row.set_meta("box", box)
	row.set_meta("icon", icon)
	for e in messages_shown:  # only the newest one's text
		e[0].set_meta("text_until", 0)
		e[0].get_meta("box").visible = false
	message_box.add_child(row)
	message_box.move_child(row, 0)  # the newest first
	messages_shown.push_front([row, now + int(visible * 1000)])
	while messages_shown.size() > MAX_MESSAGES:
		messages_shown.pop_back()[0].queue_free()
	return row


const SHOW_TEXT_MS := 7000  # SHOW_NEW_MESSAGE_TEXT


func expire_messages() -> void:
	var now := Time.get_ticks_msec()
	var alive := []
	for e in messages_shown:
		if int(e[1]) < now:
			e[0].queue_free()
			continue
		alive.append(e)
		var box: Control = e[0].get_meta("box")
		if box.visible and now >= int(e[0].get_meta("text_until")) and not _over_message(e[0]):
			box.visible = false
	messages_shown = alive


## The mouse over a message's icon, its text or goods, or it left them a moment ago.
func _over_message(row: Control) -> bool:
	return int(row.get_meta("over", 0)) > 0 or Time.get_ticks_msec() - int(row.get_meta("left_at", 0)) < 300


## UH NEED_MORE_RES: which good is missing for this building.
func explain_missing(kind: String) -> void:
	var d: Dictionary = main.world.buildings[kind]
	var ship = null
	if d.from_ship:
		ship = main.founding_ship()
	for r in d.costs:
		var have: int
		if r == "1":
			have = main.sim.gold
		elif ship != null:
			have = int(ship.inv.get(r, 0))
		else:
			var st = main.sim.settlement_at(main._origin_under_mouse(kind))
			have = int(st.inventory.get(r, 0)) if st != null else 0
		if have < int(d.costs[r]):
			add_message("NEED_MORE_RES", null, {"resource": main.world.resources[r].name})
			return


## The same for any costs, from that settlement.
func explain_costs(costs: Dictionary, st: Dictionary) -> void:
	for r in costs:
		var have: int = main.sim.gold if r == "1" else int(st.inventory.get(r, 0))
		if have < int(costs[r]):
			add_message("NEED_MORE_RES", null, {"resource": main.world.resources[r].name})
			return


## The settlement of the selected building for the old panel (null: none).
func _legacy_st():
	var o = main.selected
	if o is Dictionary and o.has("origin") and not o.has("ticks"):
		return main.sim.settlement_of(o)
	return null
