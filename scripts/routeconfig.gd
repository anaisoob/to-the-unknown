extends RefCounted
## The trade route window (horizons/gui/widgets/routeconfig.py, configure_route.xml,
## route_entry.xml, trade_single_slot.xml): the warehouses of the route on the left, each
## with four goods to load or unload; the map on the right (a click on a settlement adds
## its warehouse), the goods to choose from, the start/stop button and OK. In the dark
## panel of the port's dialogs.

const Dialogs := preload("res://scripts/dialogs.gd")
const Settings := preload("res://scripts/settings.gd")
const Tabs := preload("res://scripts/tabs.gd")
const Main := preload("res://scripts/main.gd")
const MAP_SIZE := Vector2i(256, 256)          # the minimap icon
const ISLAND := Color8(137, 117, 87)          # Minimap.COLORS
const WATER := Color8(198, 188, 165)
const NAME_CHARS := 14                         # settlement names longer than that are cut
const PLAYER_CHARS := 18

var main: Main
var ship: Dictionary
var routes
var layer: CanvasLayer
var entries_box: VBoxContainer
var entries: Array = []      # {"control", "slots": [slot dict]} per waypoint, in route order
var hint: Label              # "Click on a settlement to add a waypoint!"
var picker: GridContainer    # the resource selection
var picker_label: Label
var start_button: TextureButton
var exit_button: TextureButton  # (the tutorial rings it when the window is left open)
var map_rect: TextureRect
var _transform := []          # [centre, ratio] of the map image


static func open(view: Main, s: Dictionary) -> void:
	var w = new()
	w._build(view, s)
	view.ui.route_window = w  # kept while open


func _build(view: Main, s: Dictionary) -> void:
	main = view
	ship = s
	routes = main.sim.routes
	routes.route(ship)  # CreateRoute
	var m := Dialogs.modal(main, "Trade route", 820, "logbook")
	layer = m[0]
	var box: VBoxContainer = m[1]
	box.get_child(0).text = Lang.t("Trade route") + ": " + str(ship.name)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 24)
	box.add_child(cols)

	# --- left: the waypoints
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(440, 470)
	cols.add_child(left)
	var head := HBoxContainer.new()
	var l1 := Dialogs.label("Island Name:", 16)
	l1.custom_minimum_size = Vector2(130, 0)
	head.add_child(l1)
	var l2 := Dialogs.label("Player Name:", 16)
	l2.autowrap_mode = TextServer.AUTOWRAP_OFF
	head.add_child(l2)
	left.add_child(head)
	entries_box = VBoxContainer.new()
	entries_box.add_theme_constant_override("separation", 2)
	entries_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(entries_box)
	hint = Dialogs.label("Click on a settlement to add a waypoint!", 16)
	entries_box.add_child(hint)
	var r: Dictionary = routes.route(ship)
	var load_box := Settings._check(left, "Wait at load:", bool(r.wait_load),
			"Whether to wait until all goods could be loaded.")
	load_box.toggled.connect(func(on): _order(["wait_load", on]))
	var unload_box := Settings._check(left, "Wait at unload:", bool(r.wait_unload),
			"Whether to wait until all goods could be unloaded.")
	unload_box.toggled.connect(func(on): _order(["wait_unload", on]))

	# --- right: map, goods, route activity
	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(300, 0)
	right.add_theme_constant_override("separation", 8)
	cols.add_child(right)
	map_rect = TextureRect.new()
	map_rect.custom_minimum_size = Vector2(MAP_SIZE)
	map_rect.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	map_rect.texture = ImageTexture.create_from_image(_map_image())
	map_rect.tooltip_text = "Click on a settlement to add a waypoint!"
	map_rect.gui_input.connect(_on_map_input)
	map_rect.draw.connect(_draw_map_icons)
	right.add_child(map_rect)
	picker_label = Dialogs.label("", 16)  # "Select a resource:" while choosing (keeps its place)
	picker_label.custom_minimum_size = Vector2(0, 24)
	right.add_child(picker_label)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(290, 130)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(scroll)
	picker = GridContainer.new()
	picker.columns = 5  # amount_per_line
	scroll.add_child(picker)
	right.add_child(Dialogs.label("Route activity:", 16))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 40)
	right.add_child(row)
	start_button = TextureButton.new()
	start_button.focus_mode = Control.FOCUS_NONE
	start_button.custom_minimum_size = Vector2(52, 52)
	start_button.ignore_texture_size = true
	start_button.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	start_button.pressed.connect(_toggle_route)
	row.add_child(start_button)
	exit_button = Dialogs.ok_button(row, "Exit", close)
	Dialogs._keys(exit_button, [KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE])
	var timer := Timer.new()  # on_route_change: the route may stop by itself
	timer.wait_time = 0.5
	timer.autostart = true
	timer.timeout.connect(_update_start)
	layer.add_child(timer)

	for wp in r.waypoints:  # a warehouse that is gone keeps its row ("?"): the rows are the
		_add_entry(routes.warehouse(wp), wp.res)  # route's waypoints, index for index
	_check_hint()
	_update_start()


## RouteConfig.hide: closing with a complete route that is not running reminds of it.
func close() -> void:
	if layer != null:
		layer.queue_free()
		layer = null
	if not ship.get("removed", false) and not routes.enabled(ship) and routes.can_enable(ship):
		main.ui.add_message("ROUTE_DISABLED")
	if is_same(main.ui.route_window, self):
		main.ui.route_window = null


func _tex(path: String) -> Texture2D:
	return Tabs._tex(path)


func _order(what: Array) -> void:
	main.commands.give("route", [int(ship.id)] + what)


# --- route activity ---------------------------------------------------------------------------

func _update_start() -> void:
	var on: bool = routes.enabled(ship)
	# start_route: inactive (running) shows traderoute.png, else the "disabled" image
	start_button.texture_normal = _tex("icons/ship/traderoute.png" if on else "icons/ship/traderoute_disabled.png")
	start_button.texture_hover = _tex("icons/ship/traderoute_hover_to_disable.png") if not on else null
	start_button.tooltip_text = "Stop route" if on else "Start route"


func _toggle_route() -> void:
	if routes.enabled(ship):
		_order(["stop"])
	elif routes.can_enable(ship):
		_order(["start"])
	else:
		Dialogs.popup(main, "Need at least two settlements",
				"You need at least two different settlements in your route.")
	_update_start()


# --- the waypoints ------------------------------------------------------------------------------

func _position(entry: Dictionary) -> int:
	for i in entries.size():
		if is_same(entries[i], entry):
			return i
	return -1


func _check_hint() -> void:
	hint.visible = entries.is_empty()


## append_warehouse: from a click on the map.
func append_warehouse(w: Dictionary) -> void:
	if not main.sim.can_trade(main.sim.me, main.sim.building_owner(w)):
		main.ui.add_custom("You are not allowed to trade with this player")
		return
	if entries.size() >= routes.MAX_ENTRIES:
		Audio.special("error")  # the window holds no more
		return
	_order(["append", int(w.id)])
	_add_entry(w, {})
	_hide_picker()
	_check_hint()


func _add_entry(w, resource_list: Dictionary) -> void:
	var st = main.sim.settlement_of(w) if w != null else null
	var c := Control.new()
	c.custom_minimum_size = Vector2(440, 90)
	entries_box.add_child(c)
	var entry := {"control": c, "slots": [], "st": st}
	entries.append(entry)
	var name: String = st.name if st != null else "?"
	if name.length() > NAME_CHARS:
		name = name.substr(0, NAME_CHARS) + "..."
	var nl := Dialogs.label(name, 16)
	nl.autowrap_mode = TextServer.AUTOWRAP_OFF
	nl.position = Vector2(0, 0)
	c.add_child(nl)
	var owner = main.sim.player_by_id(main.sim.building_owner(w)) if w != null else null
	var player: String = str(owner.name) if owner != null else ""
	if player.length() > PLAYER_CHARS:
		player = player.substr(0, PLAYER_CHARS) + "..."
	var pl := Dialogs.label(player, 16)
	pl.autowrap_mode = TextServer.AUTOWRAP_OFF
	pl.position = Vector2(130, 0)
	c.add_child(pl)
	for i in routes.SLOTS_PER_ENTRY:
		entry.slots.append(_add_slot(entry, Vector2(i * 60, 23)))
	for e in [["up_15", "Move up", Vector2(380, 31), func(): _move(entry, "up")],
			["delete_small", "Delete entry", Vector2(380, 48), func(): _remove(entry)],
			["down_15", "Move down", Vector2(380, 69), func(): _move(entry, "down")]]:
		var b := TextureButton.new()
		b.texture_normal = _tex("images/buttons/%s.png" % e[0])
		b.texture_hover = _tex("images/buttons/%s_h.png" % e[0])
		b.tooltip_text = e[1]
		b.position = e[2]
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(e[3])
		c.add_child(b)
	var i := 0
	for res in resource_list:
		if i >= routes.SLOTS_PER_ENTRY:
			break
		_set_resource(entry, entry.slots[i], str(res), true, int(resource_list[res]), false)
		i += 1


func _remove(entry: Dictionary) -> void:
	_hide_picker()
	var pos := _position(entry)
	_order(["remove", pos])
	entries.remove_at(pos)
	entry.control.queue_free()
	_check_hint()
	_update_start()
	map_rect.queue_redraw()


func _move(entry: Dictionary, direction: String) -> void:
	var pos := _position(entry)
	if (pos == entries.size() - 1 and direction == "down") or (pos == 0 and direction == "up"):
		Audio.special("error")
		return
	var new_pos := pos - 1 if direction == "up" else pos + 1
	entries.insert(new_pos, entries.pop_at(pos))
	_order(["move", pos, direction])
	entries_box.move_child(entry.control, new_pos + 1)  # after the hint label
	map_rect.queue_redraw()


# --- the goods of a waypoint (trade_single_slot.xml) -------------------------------------------

func _add_slot(entry: Dictionary, at: Vector2) -> Dictionary:
	var c := Control.new()
	c.position = at
	c.size = Vector2(60, 60)
	entry.control.add_child(c)
	var mode := TextureButton.new()
	mode.focus_mode = Control.FOCUS_NONE
	c.add_child(mode)
	var bg := TextureRect.new()
	bg.texture = _tex("images/background/inv_bg.png")
	bg.position = Vector2(0, 10)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(bg)
	var button := TextureButton.new()
	button.position = Vector2(4, 14)
	button.focus_mode = Control.FOCUS_NONE
	button.texture_normal = _tex("icons/resources/none_gray.png")
	button.ignore_texture_size = true
	button.stretch_mode = TextureButton.STRETCH_SCALE
	button.size = Vector2(32, 32)
	c.add_child(button)
	var amount := Dialogs.label("", 14)
	amount.position = Vector2(0, 42)
	amount.size = Vector2(40, 18)
	amount.mouse_filter = Control.MOUSE_FILTER_STOP  # a click: type the tons
	amount.tooltip_text = "Click to type the tons; mouse wheel: 1 t more or less"
	c.add_child(amount)
	var bar := TextureRect.new()  # fillbar: how much of it the settlement has
	bar.texture = _tex("images/tabwidget/green_line.png")
	bar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(bar)
	var slider := VSlider.new()
	slider.position = Vector2(45, 1)
	slider.size = Vector2(10, 55)
	slider.min_value = 0
	slider.step = 1
	slider.max_value = mini(int(main.sim.ship_data(ship).limit), main.sim.trader.ITEMS_PER_TRADE_SLOT)
	slider.focus_mode = Control.FOCUS_NONE
	c.add_child(slider)
	var slot := {"res": "", "action": "load", "mode": mode, "button": button, "amount": amount,
		"slider": slider, "bar": bar}
	_show_action(slot)
	mode.pressed.connect(func(): _toggle_load_unload(entry, slot))
	slider.value_changed.connect(func(_v): _slider_adjust(entry, slot))
	c.gui_input.connect(func(ev: InputEvent): _wheel(slot, ev, c))
	amount.gui_input.connect(func(ev: InputEvent):
		if _wheel(slot, ev, amount):
			return
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT and slot.res != "":
			_type_amount(slot)
		)
	button.gui_input.connect(func(ev: InputEvent):
		if _wheel(slot, ev, button):
			return
		if ev is InputEventMouseButton and ev.pressed:
			if ev.button_index == MOUSE_BUTTON_LEFT:
				_show_picker(entry, slot)
			elif ev.button_index == MOUSE_BUTTON_RIGHT:
				if picker_label.text != "":
					_hide_picker()  # abort the selection
				else:
					_set_resource(entry, slot, "")  # remove the order
		)
	_update_bar(entry, slot)
	return slot


## The mouse wheel anywhere on a slot: 1 t more or less (with Shift 5 t), as exact as typing;
## the slider alone is 55 pixels for 50 t.
func _wheel(slot: Dictionary, ev: InputEvent, on: Control) -> bool:
	if not (ev is InputEventMouseButton and ev.pressed) or slot.res == "" \
			or ev.button_index not in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		return false
	var step := 5 if ev.shift_pressed else 1
	slot.slider.value += step if ev.button_index == MOUSE_BUTTON_WHEEL_UP else -step
	on.accept_event()
	return true


## A click on the tons: a field to type them in (Enter or a click elsewhere takes them).
func _type_amount(slot: Dictionary) -> void:
	var edit := LineEdit.new()
	edit.text = str(int(slot.slider.value))
	edit.position = slot.amount.position + Vector2(-2, -4)
	edit.custom_minimum_size = Vector2(44, 0)
	edit.size = Vector2(44, 24)
	edit.max_length = 3
	edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	edit.add_theme_font_size_override("font_size", 14)
	slot.amount.get_parent().add_child(edit)
	slot.amount.self_modulate.a = 0.0  # the field in its place
	edit.grab_focus()
	edit.select_all()
	var take := func(_t := ""):
		if not is_instance_valid(edit) or edit.is_queued_for_deletion():
			return
		var t := edit.text.strip_edges()
		if t.is_valid_int():
			slot.slider.value = clampi(int(t), int(slot.slider.min_value), int(slot.slider.max_value))
		slot.amount.self_modulate.a = 1.0
		edit.queue_free()
	edit.text_submitted.connect(take)
	edit.focus_exited.connect(take)


func _show_action(slot: Dictionary) -> void:
	var loading: bool = slot.action == "load"
	slot.mode.texture_normal = _tex("images/tabwidget/%s.png" % ("warehouse_to_ship" if loading else "ship_to_warehouse"))
	slot.mode.tooltip_text = "Loading into ship" if loading else "Unloading from ship"


func _toggle_load_unload(entry: Dictionary, slot: Dictionary) -> void:
	if slot.res != "":
		_order(["switch", _position(entry), slot.res])
	slot.action = "unload" if slot.action == "load" else "load"
	_show_action(slot)


func _slider_adjust(entry: Dictionary, slot: Dictionary) -> void:
	var amount := int(slot.slider.value)
	slot.amount.text = "%dt" % amount if slot.res != "" else ""
	if slot.res == "":
		return
	_order(["set", _position(entry), slot.res, -amount if slot.action == "unload" else amount])


## add_resource: res "" empties the slot (the order is removed). order false: only shows
## what the route has (the window filled from it), no order goes out.
func _set_resource(entry: Dictionary, slot: Dictionary, res: String, has_value := false, value := 0,
		order := true) -> void:
	var pos := _position(entry)
	if slot.res != "" and order:
		_order(["unset", pos, slot.res])
	slot.res = res
	_hide_picker()
	slot.button.texture_normal = _tex("icons/resources/32/%03d.png" % int(res)) if res != "" \
			else _tex("icons/resources/none_gray.png")
	slot.button.tooltip_text = str(main.world.resources[res].name).capitalize() if res != "" else ""
	if not has_value:
		value = int(slot.slider.value)
		if slot.action == "unload":
			value = -value
	if value < 0:
		slot.action = "unload"
	elif value > 0:
		slot.action = "load"
	_show_action(slot)
	slot.slider.set_value_no_signal(absi(value))
	if res != "":
		slot.amount.text = "%dt" % absi(value)
		if order:
			_order(["set", pos, res, value])
	else:
		slot.amount.text = ""
	_update_bar(entry, slot)


func _update_bar(entry: Dictionary, slot: Dictionary) -> void:
	var st = entry.st
	if slot.res == "" or st == null:
		slot.bar.size = Vector2.ZERO
		return
	var have := int(st.inventory.get(slot.res, 0))
	var h := 32 * clampi(have * 100 / maxi(1, int(st.limit)), 0, 100) / 100
	slot.bar.size = Vector2(3, h)
	slot.bar.position = Vector2(37, 46 - h)


## show_resource_menu: the tradeable goods (with the settlement's stock), not those
## already in this waypoint's list; "none" first.
func _show_picker(entry: Dictionary, slot: Dictionary) -> void:
	_hide_picker()
	picker_label.text = "Select a resource:"
	var pos := _position(entry)
	var wps: Array = routes.route(ship).waypoints  # (a waypoint just added: its order still on the way)
	var listed: Dictionary = wps[pos].res.duplicate() if pos >= 0 and pos < wps.size() else {}
	for other in entry.slots:  # what the window already shows counts too
		if other.res != "":
			listed[other.res] = true
	var none := TextureButton.new()
	none.texture_normal = _tex("icons/resources/none.png")
	none.tooltip_text = "None"
	none.focus_mode = Control.FOCUS_NONE
	none.pressed.connect(func(): _set_resource(entry, slot, ""))
	picker.add_child(none)
	var goods: Array = main.world.resources.keys().filter(func(r):
		return main.world.resources[r].tradeable and not listed.has(r) and r != slot.res)
	goods.sort_custom(func(a, b): return int(a) < int(b))
	for r in goods:
		var cell := VBoxContainer.new()
		cell.add_theme_constant_override("separation", 0)
		var b := TextureButton.new()
		b.texture_normal = _tex("icons/resources/32/%03d.png" % int(r))
		b.tooltip_text = Lang.t("{resource_name}: {price} gold", {"resource_name": str(main.world.resources[r].name).capitalize(), "price": int(main.world.resources[r].value)})
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(func(): _set_resource(entry, slot, r))
		cell.add_child(b)
		if entry.st != null:
			var n := Dialogs.label(str(int(entry.st.inventory.get(r, 0))), 12)
			n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			cell.add_child(n)
		picker.add_child(cell)


func _hide_picker() -> void:
	picker_label.text = ""
	for ch in picker.get_children():
		ch.queue_free()


# --- the map (Minimap without rotation; a click on a settlement adds its warehouse) --------------

func _map_image() -> Image:
	var b: Array = main.world.bounds
	var dims := Vector2(float(b[2]) - float(b[0]), float(b[3]) - float(b[1]))
	var centre := Vector2(float(b[0]), float(b[1])) + dims / 2
	var ratio := Vector2(MAP_SIZE) / dims
	_transform = [centre, ratio]
	var c: Array = main.world.player_color
	var own := Color(c[0], c[1], c[2])
	var img := Image.create(MAP_SIZE.x, MAP_SIZE.y, false, Image.FORMAT_RGBA8)
	var paper: Image = preload("res://scripts/minimap.gd").paper_image(MAP_SIZE) if main.fog != null else null
	for x in MAP_SIZE.x:
		for y in MAP_SIZE.y:
			var p := _to_world(Vector2(x, y))
			var colour := WATER
			if main.fog != null and not main.fog.known(p):
				colour = paper.get_pixel(x, y)  # the unexplored map: old paper
			elif main.ground.has(p):
				colour = own if main.sim.area.has(p) else (main.owner_color(str(main.sim.claimed[p].owner)) if main.sim.claimed.has(p) else ISLAND)
			img.set_pixel(x, y, colour)
	return img


func _to_world(m: Vector2) -> Vector2i:
	var w: Vector2 = (m - Vector2(MAP_SIZE) / 2) / _transform[1] + _transform[0]
	return Vector2i(int(w.x), int(w.y))  # python int(): towards zero


func _to_map(p: Vector2) -> Vector2:
	return (p - _transform[0]) * _transform[1] + Vector2(MAP_SIZE) / 2


func _draw_map_icons() -> void:
	for w in main.sim.warehouses():
		if main.fog != null and not main.fog.known(w.origin):
			continue
		var at := _to_map(Vector2(w.origin) + Vector2(main.sim.size_of(w)) / 2)
		if main.world.icons.has("minimap_warehouse"):
			var tex: AtlasTexture = main._tex(main.world.icons.minimap_warehouse)
			map_rect.draw_texture(tex, (at - tex.get_size() / 2).floor())
	# the route's warehouses, numbered in their order
	var font: Font = Dialogs.font(Dialogs.TEXT_FONT)
	var wps: Array = routes.route(ship).waypoints
	for i in wps.size():
		var w = routes.warehouse(wps[i])
		if w != null:
			var at := _to_map(Vector2(w.origin) + Vector2(main.sim.size_of(w)) / 2)
			map_rect.draw_string(font, at + Vector2(6, -4), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.BLACK)


func _on_map_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		var st = main.sim.settlement_at(_to_world(ev.position))
		if main.fog != null and not main.fog.known(_to_world(ev.position)):
			st = null  # a settlement the player has not found
		if st != null:
			for w in main.sim.warehouses():
				if is_same(main.sim.settlement_of(w), st):
					append_warehouse(w)
					map_rect.queue_redraw()
					return
