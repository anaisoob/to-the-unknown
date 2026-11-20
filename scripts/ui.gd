extends RefCounted
## The toolbar, the top bar, the building and ship panel, messages and toasts.

const Main := preload("res://scripts/main.gd")

var main: Main  # the view this belongs to

const TRANSFER_STEP := 10  # goods per click between ship and warehouse
var buttons := {}
var tier_rows: Array = []  # one toolbar row per tier above sailors, shown once reached
var minimap: Control
var right_column: VBoxContainer
var lines_box: VBoxContainer
var trade_box: VBoxContainer
var shipyard_box: VBoxContainer
var trade_rows: Array = []
var shipyard_progress: ProgressBar
var shipyard_needs: Label  # [good menu, buy/sell button, limit slider, amount label] per slot
var trade_hint: Label
var trade_totals: Label
var line_rows: Array = []   # [state label, progress bar, pause button] per line
var cost_labels := {}       # resource -> label under its amount
var construction := {}      # costs shown while placing
var construction_ship = null  # the ship the warehouse is built from
var hud_labels := {}
var speed_label: Label
var info_panel: PanelContainer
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


func tool_button(kind: String, tip: String, icon: Texture2D) -> Button:
	var button := Button.new()
	button.toggle_mode = true
	button.tooltip_text = tip
	button.focus_mode = Control.FOCUS_NONE
	button.icon = icon
	button.expand_icon = true
	button.custom_minimum_size = Vector2(56, 56)
	button.toggled.connect(func(on): main.start_building(kind) if on else main.stop_building())
	buttons[kind] = button
	return button


func atlas_icon(e: Array) -> AtlasTexture:
	var tex := AtlasTexture.new()
	tex.atlas = main.pages[int(e[0])]
	tex.region = Rect2(e[1], e[2], e[3], e[4])
	return tex


func add_toolbar() -> void:
	var layer := CanvasLayer.new()
	main.add_child(layer)
	ui_layer = layer
	var panel := PanelContainer.new()
	# the toolbar, below it the messages
	var column := VBoxContainer.new()
	column.position = Vector2(12, 12)
	column.add_theme_constant_override("separation", 12)
	layer.add_child(column)
	column.add_child(panel)
	var rows := VBoxContainer.new()
	panel.add_child(rows)
	var row := HBoxContainer.new()
	rows.add_child(row)
	tier_rows = [row]
	for i in range(1, main.world.tier_names.size()):
		tier_rows.append(HBoxContainer.new())
		rows.add_child(tier_rows[i])
	for t in [["warehouse", ""], ["tent", "T"], ["mainsquare", "M"], ["storagetent", "B"],
			["lumberjack", "L"], ["fisherman", "F"], ["hunter", ""], ["pavilion", "C"], ["signalfire", ""], ["lookout", ""], ["claypit", ""],
			["brickyard", ""], ["villageschool", ""], ["fireservice", ""], ["farm", ""], ["pasture", ""], ["potatofield", ""], ["weaver", ""], ["sugarfield", ""], ["distillery", ""], ["boatbuilder", ""],
			["saltponds", ""], ["tobaccofield", ""], ["tobacconist", ""], ["tavern", ""], ["herbary", ""], ["doctor", ""], ["cattlerun", ""], ["pigsty", ""], ["butchery", ""], ["spicefield", ""], ["blender", ""],
			["mine", ""], ["charcoalburner", ""], ["smeltery", ""], ["toolmaker", ""]]:
		var b: Dictionary = main.world.buildings[t[0]]
		var key: String = " (%s)" % t[1] if t[1] != "" else ""
		tier_rows[int(b.tier)].add_child(tool_button(t[0],
				tooltip(b.name + key, b.tooltip, cost_text(b.costs)), atlas_icon(b.rotations["45"])))
	row.add_child(tool_button("trail", tooltip("Trail (R)", main.world.trail_tooltip,
			cost_text(main.world.trail_costs) + " per tile"), atlas_icon(main.world.road["bd"]["45"])))
	var tree_set: Dictionary = main.world.nature.tree.sets.values()[0]
	row.add_child(tool_button("tree", tooltip("Trees (G)", main.world.buildings.tree.tooltip + " Drag for an area.",
			cost_text(main.world.buildings.tree.costs) + " each"), atlas_icon(tree_set.idle_full["45"].frames[0])))
	row.add_child(tool_button("demolish", "Demolish (X)", atlas_icon(main.world.icons.demolish)))
	# top right: the top bar, the minimap under it
	right_column = VBoxContainer.new()
	right_column.anchor_left = 1.0
	right_column.anchor_right = 1.0
	right_column.offset_left = -12
	right_column.offset_right = -12
	right_column.offset_top = 12
	right_column.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	right_column.add_theme_constant_override("separation", 8)
	layer.add_child(right_column)
	add_hud(right_column)
	add_minimap(right_column)
	# the rotate buttons by the minimap, as in UH's minimap.xml
	var turn := HBoxContainer.new()
	turn.size_flags_horizontal = Control.SIZE_SHRINK_END
	right_column.add_child(turn)
	for step in [1, -1]:
		var b := Button.new()
		b.text = "⟲" if step == 1 else "⟳"
		b.tooltip_text = ("Rotate left (,)" if step == 1 else "Rotate right (.)") + "\nSide mouse buttons too; while placing they turn the building"
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(40, 36)
		b.add_theme_font_size_override("font_size", 20)
		b.pressed.connect(main.rotate_view.bind(step))
		turn.add_child(b)
	add_info_panel(layer)
	message_box = VBoxContainer.new()
	message_box.add_theme_constant_override("separation", 6)
	column.add_child(message_box)
	update_toolbar()


## The warehouse comes first (from the ship); the other buildings need a settlement.
func update_toolbar() -> void:
	var settled: bool = main.sim.warehouse() != null
	for k in buttons:
		if k == "warehouse":
			buttons[k].visible = not settled
		elif k != "demolish":
			# buildings of a higher tier appear once the inhabitants reach it
			var tier: int = int(main.world.buildings[k].tier) if main.world.buildings.has(k) else 0
			buttons[k].visible = settled and tier <= main.sim.settler_level
	for r in tier_rows.slice(1):
		r.visible = r.get_children().any(func(b): return b.visible)


## Building.get_tooltip ("{building}: {description}"), the costs below.
func tooltip(name: String, description: String, costs: String) -> String:
	var head := name if description == "" else "%s: %s" % [name, description]
	return "%s\n%s" % [head, costs]


func cost_text(costs: Dictionary) -> String:
	var parts := []
	for r in costs:
		parts.append("%d %s" % [int(costs[r]), main.world.resources[r].name.capitalize()])
	return ", ".join(parts)


## Top right under the top bar, as UH's minimap.
func add_minimap(column: VBoxContainer) -> void:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_SHRINK_END
	column.add_child(panel)
	minimap = preload("res://scripts/minimap.gd").new(main)
	panel.add_child(minimap)


func add_hud(column: VBoxContainer) -> void:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_SHRINK_END
	column.add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	panel.add_child(row)
	for r in ["1", "4", "5", "6", "7", "3"]:
		var icon := TextureRect.new()
		icon.texture = atlas_icon(main.world.resources[r].icon)
		icon.tooltip_text = main.world.resources[r].name.capitalize()
		icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		row.add_child(icon)
		# the amount, under it the building costs while placing (construction mode)
		var amounts := VBoxContainer.new()
		amounts.add_theme_constant_override("separation", 0)
		row.add_child(amounts)
		var label := Label.new()
		label.custom_minimum_size = Vector2(52 if r == "1" else 26, 0)
		amounts.add_child(label)
		hud_labels[r] = label
		var cost := Label.new()
		cost.add_theme_font_size_override("font_size", 13)
		cost.visible = false
		amounts.add_child(cost)
		cost_labels[r] = cost
	var people := TextureRect.new()
	people.texture = atlas_icon(main.world.icons.inhabitants)
	people.tooltip_text = "Inhabitants"
	people.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	people.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	people.custom_minimum_size = Vector2(32, 32)
	row.add_child(people)
	var count := Label.new()
	count.custom_minimum_size = Vector2(26, 0)
	row.add_child(count)
	hud_labels["people"] = count
	speed_label = Label.new()
	speed_label.tooltip_text = "Speed: + and -, pause: P"
	speed_label.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(speed_label)
	update_hud()


func update_hud() -> void:
	_show_amounts()
	if main.build_type != "":
		main._update_ghost()


## The amounts (from the ship while building the warehouse from it) and the costs.
func _show_amounts() -> void:
	if hud_labels.is_empty():
		return
	for r in hud_labels:
		if r == "people":
			hud_labels[r].text = str(main.sim.inhabitants())
			continue
		var have := _have(r)
		hud_labels[r].text = str(have)
		var cost: Label = cost_labels[r]
		cost.visible = construction.has(r)
		if cost.visible:
			cost.text = "-%d" % int(construction[r])
			cost.add_theme_color_override("font_color",
					Color(1.0, 0.45, 0.4) if have < int(construction[r]) else Color(1, 1, 1, 0.85))
	speed_label.text = "Paused" if main.tick_rate == 0 else "x%s" % str(snappedf(main.tick_rate / 16.0, 0.01))


func _have(r: String) -> int:
	if r == "1":
		return main.sim.gold
	if construction_ship != null:
		return int(construction_ship.inv.get(r, 0))
	return int(main.sim.inventory.get(r, 0))


## ResourceOverviewBar.set_construction_mode: what placing this costs, under the amounts.
func set_construction(costs: Dictionary, ship = null) -> void:
	if costs == construction and is_same(ship, construction_ship):
		return
	construction = costs
	construction_ship = ship
	_show_amounts()


func close_construction() -> void:
	set_construction({})


func add_info_panel(layer: CanvasLayer) -> void:
	info_panel = PanelContainer.new()
	info_panel.anchor_top = 1.0
	info_panel.anchor_bottom = 1.0
	info_panel.offset_left = 12
	info_panel.offset_top = -200
	info_panel.offset_right = 332
	info_panel.offset_bottom = -12
	info_panel.visible = false
	layer.add_child(info_panel)
	var box := VBoxContainer.new()
	info_panel.add_child(box)
	info_label = RichTextLabel.new()
	info_label.bbcode_enabled = true
	info_label.fit_content = true
	info_label.scroll_active = false
	info_label.custom_minimum_size = Vector2(300, 0)
	box.add_child(info_label)
	lines_box = VBoxContainer.new()  # the production lines (ProductionOverviewTab)
	box.add_child(lines_box)
	# UH settlement tax settings, one row per tier
	cargo_box = VBoxContainer.new()
	box.add_child(cargo_box)
	tax_box = VBoxContainer.new()
	box.add_child(tax_box)
	for level in main.sim.tax_settings.size():
		var row := HBoxContainer.new()
		tax_box.add_child(row)
		var name := Label.new()
		name.text = "Tax, %s" % main.world.tier_names[level].to_lower()
		name.custom_minimum_size = Vector2(150, 0)
		row.add_child(name)
		for step in [-1, 1]:
			var b := Button.new()
			b.text = "−" if step < 0 else "+"
			b.focus_mode = Control.FOCUS_NONE
			b.custom_minimum_size = Vector2(32, 0)
			b.pressed.connect(func():
				main.sim.set_tax(level, main.sim.tax_settings[level] + step * main.sim.TAX_STEP)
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
		pick.custom_minimum_size = Vector2(110, 0)
		pick.add_item("—")
		pick.set_item_metadata(0, "")
		for r in goods:
			var res: Dictionary = main.world.resources[r]
			if res.has("icon"):
				pick.add_icon_item(atlas_icon(res.icon), res.name.capitalize())
			else:
				pick.add_item(res.name.capitalize())
			pick.set_item_metadata(pick.item_count - 1, r)
		row.add_child(pick)
		var mode := Button.new()  # toggle_buysell
		mode.focus_mode = Control.FOCUS_NONE
		mode.custom_minimum_size = Vector2(44, 0)
		row.add_child(mode)
		var slider := HSlider.new()
		slider.focus_mode = Control.FOCUS_NONE
		slider.custom_minimum_size = Vector2(80, 0)
		slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		slider.min_value = 0
		slider.step = 1
		row.add_child(slider)
		var amount := Label.new()
		amount.custom_minimum_size = Vector2(36, 0)
		row.add_child(amount)
		var apply := func():
			var r: String = pick.get_item_metadata(pick.selected)
			if r == "":
				main.sim.trader.clear_slot(i)
			else:
				main.sim.trader.set_slot(i, r, mode.get_meta("selling", false), int(slider.value))
				trade_hint.text = _trade_hint(main.sim.trader.slots[i])
			show_info()
		pick.item_selected.connect(func(_index): apply.call())
		mode.pressed.connect(func():
			mode.set_meta("selling", not mode.get_meta("selling", false))
			apply.call())
		slider.value_changed.connect(func(_v): apply.call())
		trade_rows.append([pick, mode, slider, amount])
	trade_hint = Label.new()
	trade_hint.autowrap_mode = TextServer.AUTOWRAP_WORD
	trade_hint.custom_minimum_size = Vector2(300, 0)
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
				yard.cancel_current(o)
				show_info())
			row.add_child(cancel)
			shipyard_needs = Label.new()
			shipyard_needs.add_theme_font_size_override("font_size", 13)
			shipyard_needs.autowrap_mode = TextServer.AUTOWRAP_WORD
			shipyard_needs.custom_minimum_size = Vector2(300, 0)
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
				yard.remove_from_queue(o, i)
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
				yard.order(o, unit)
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
	var limit := mini(main.sim.storage_limit, main.sim.trader.ITEMS_PER_TRADE_SLOT)
	for i in trade_rows.size():
		var row: Array = trade_rows[i]
		var slot = main.sim.trader.slots[i]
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


func select(o) -> void:
	main.selected = o
	main.ring_layer.queue_redraw()
	main.show_range(o)
	info_panel.visible = o != null
	if o != null:
		show_info()


func res_line(r: String, have: int, limit: int) -> String:
	return "%s: %d / %d" % [main.world.resources[r].name.capitalize(), have, limit]


func show_info() -> void:
	var o: Dictionary = main.selected
	if o.has("ticks"):
		show_ship(o)
		return
	cargo_box.visible = false
	cargo_box.set_meta("key", "")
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
		tax_labels[i].text = "%.1f" % main.sim.tax_settings[i]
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
			lines.append(res_line(r, int(main.sim.inventory.get(r, 0)), main.sim.storage_limit))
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
	if int(d.running_cost) > 0:
		lines.append("Running costs: %d gold" % int(d.running_cost))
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
			var progress := ProgressBar.new()
			progress.custom_minimum_size = Vector2(70, 10)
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
				main.sim.toggle_line(o, i)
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
		icon.texture = atlas_icon(res.icon)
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
	info_panel.offset_top = info_panel.offset_bottom - info_panel.get_combined_minimum_size().y


func show_ship(ship: Dictionary) -> void:
	tax_box.visible = false
	shipyard_box.visible = false
	trade_box.visible = false
	lines_box.visible = false
	cargo_box.visible = true
	var lines := ["[b]%s[/b] (%s)" % [ship.name, main.sim.ship_data(ship).name]]
	var docked: bool = main.sim.ship_at_warehouse(ship)
	if main.sim.warehouse() == null:
		lines.append("Sail to the coast and build a warehouse (first button) within %d tiles of the ship." % int(main.world.ship_build_distance))
	elif not docked:
		lines.append("Sail next to the warehouse to load and unload goods.")
	lines.append("Right click on the sea: sail there.")
	info_label.text = "\n".join(lines)
	# goods on the ship, and when docked also those in the warehouse that could be loaded
	var goods: Array = ship.inv.keys()
	if docked:
		for r in main.sim.inventory:
			if main.world.resources[r].tradeable and int(main.sim.inventory[r]) > 0 and not r in goods:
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
			var row := HBoxContainer.new()
			cargo_box.add_child(row)
			var label := Label.new()
			label.custom_minimum_size = Vector2(170, 0)
			row.add_child(label)
			cargo_labels[r] = label
			if docked:
				for step in [-TRANSFER_STEP, TRANSFER_STEP]:
					var b := Button.new()
					b.text = "Load %d" % TRANSFER_STEP if step < 0 else "Unload %d" % TRANSFER_STEP
					b.focus_mode = Control.FOCUS_NONE
					b.pressed.connect(func():
						main.sim.transfer(ship, r, step)
						show_info())
					row.add_child(b)
	for r in cargo_labels:
		var name: String = main.world.resources[r].name.capitalize()
		if docked:
			cargo_labels[r].text = "%s: %d / %d" % [name, int(ship.inv.get(r, 0)), int(main.sim.inventory.get(r, 0))]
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


const DUPLICATE_MS := 10000   # MessageWidget._DUPLICATE_TIME_THRESHOLD

const DUPLICATE_DISTANCE := 8 # _DUPLICATE_SPACE_THRESHOLD
const MAX_MESSAGES := 5


## A message with its icon; clicking it shows the place it is about. Messages about a
## place are not repeated within 10 s and 8 tiles (check_duplicate).
func add_message(id: String, point = null, values := {}) -> void:
	if not main.world.messages.has(id) or message_box == null:
		return
	var now := Time.get_ticks_msec()
	if point != null and last_message.has(id):
		var last: Array = last_message[id]
		if now - int(last[0]) < DUPLICATE_MS and Vector2(last[1]).distance_to(Vector2(point)) < DUPLICATE_DISTANCE:
			return
	if point != null:
		last_message[id] = [now, point]
	var m: Dictionary = main.world.messages[id]
	var text: String = m.text
	for k in values:
		text = text.replace("{%s}" % k, str(values[k]))
	var row := HBoxContainer.new()
	var icon := TextureButton.new()
	icon.texture_normal = main._tex(m.icon)
	icon.focus_mode = Control.FOCUS_NONE
	if point != null:
		icon.tooltip_text = "Show"
		icon.pressed.connect(func(): main.camera.position = main.to_screen(Vector2(point)))
	row.add_child(icon)
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 5)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD
	label.custom_minimum_size = Vector2(360, 0)
	row.add_child(label)
	message_box.add_child(row)
	messages_shown.append([row, now + int(float(m.visible) * 1000)])
	while messages_shown.size() > MAX_MESSAGES:
		messages_shown.pop_front()[0].queue_free()


func expire_messages() -> void:
	var now := Time.get_ticks_msec()
	while not messages_shown.is_empty() and int(messages_shown[0][1]) < now:
		messages_shown.pop_front()[0].queue_free()


## UH NEED_MORE_RES: which good is missing for this building.
func explain_missing(kind: String) -> void:
	var d: Dictionary = main.world.buildings[kind]
	var ship = null
	if d.from_ship:
		ship = main.sim.ships[0] if not main.sim.ships.is_empty() else null
	for r in d.costs:
		var have: int
		if r == "1":
			have = main.sim.gold
		elif ship != null:
			have = int(ship.inv.get(r, 0))
		else:
			have = int(main.sim.inventory.get(r, 0))
		if have < int(d.costs[r]):
			add_message("NEED_MORE_RES", null, {"resource": main.world.resources[r].name})
			return
