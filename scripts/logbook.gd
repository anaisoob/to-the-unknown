extends RefCounted
## The captain's log (horizons/gui/widgets/logbook.py, captains_log.xml) with its three
## pickbelts: Logbook (the entries scenarios write; two pages side by side, flipping by
## two), Statistics (PlayersOverview with PlayerStats scores, PlayersShips,
## PlayersSettlements) and Chat (every game message so far, and the chat). It pauses the
## game while it is open. In the dark panel of the port's dialogs.

const Dialogs := preload("res://scripts/dialogs.gd")
const Tabs := preload("res://scripts/tabs.gd")
const Main := preload("res://scripts/main.gd")
const SECTIONS := [["logbook", "Logbook"], ["statistics", "Statistics"], ["chat", "Chat"]]
const STATS_SECONDS := 3.0      # Player.STATS_UPDATE_INTERVAL
const MAX_MESSAGES := 500        # the message history kept

var main: Main
# saved
var pages: Array = []            # each a list of [type, value] (Headline, Label, BoldLabel, Image, ...)
var cur_entry := 0               # the left page shown (0, 2, 4, ...)
var messages: Array = []         # [tick, text] of every game message, oldest first
var chat: Array = []             # the chat lines
var message_log: Array = []      # the entries' Message texts shown so far (_message_log)
var _to_display: Array = []      # the entries' Message texts to show when the logbook closes
var _displayed: Array = []       # [row] of those shown, gone when the next entry comes
# while open
var layer: CanvasLayer = null
var section := "logbook"
var stats_widget := "players"   # last_stats_widget
var content: VBoxContainer
var _speed := 16
var _refresh: Callable
var _timer := 0.0
var _belts := {}               # section -> its pickbelt button


func _init(view: Main) -> void:
	main = view


func is_open() -> bool:
	return layer != null and is_instance_valid(layer)


## IngameGui LOGBOOK (L) and the HUD button.
func toggle() -> void:
	if is_open():
		close()
	else:
		open("logbook")


## toggle_stats_visibility (F2, F3, F4): the same statistics again closes it.
func toggle_stats(widget: String) -> void:
	if is_open() and section == "statistics" and stats_widget == widget:
		close()
		return
	open("statistics", widget)


func open(which := "logbook", widget := "") -> void:
	if widget != "":
		stats_widget = widget
	if not is_open():
		_speed = main.tick_rate  # 0: paused before, and afterwards too
		main.suggest_speed(0)  # the logbook pauses the game (LogBook.hide unpauses it)
		_build()
	_show(which)


func close() -> void:
	if is_open():
		layer.queue_free()
		_display_messages()
	layer = null
	_refresh = Callable()
	main.suggest_speed(_speed)


func _build() -> void:
	var m := Dialogs.modal(main, "", 960, "logbook")
	layer = m[0]
	var box: VBoxContainer = m[1]
	var belts := HBoxContainer.new()  # the pickbelts
	box.add_child(belts)
	var group := ButtonGroup.new()  # the pickbelts: the open one stays marked
	for e in SECTIONS:
		var b := Button.new()
		b.text = e[1]
		b.toggle_mode = true
		b.button_group = group
		b.focus_mode = Control.FOCUS_NONE
		var id: String = e[0]
		b.pressed.connect(func(): _show(id))
		belts.add_child(b)
		_belts[id] = b
	content = VBoxContainer.new()
	content.custom_minimum_size = Vector2(900, 500)
	box.add_child(content)
	var row := Dialogs._buttons(box)
	Dialogs.ok_button(row, "Return to game", close)
	# a timer node for the statistics refresh (StatsWidget refreshes itself)
	var t := Timer.new()
	t.wait_time = STATS_SECONDS
	t.autostart = true
	t.timeout.connect(func():
		if _refresh.is_valid():
			_refresh.call())
	layer.add_child(t)


func _show(which: String) -> void:
	section = which
	if _belts.has(which):
		_belts[which].set_pressed_no_signal(true)
	_refresh = Callable()
	for ch in content.get_children():
		ch.queue_free()
	match which:
		"logbook":
			_logbook()
		"statistics":
			_statistics()
		"chat":
			_chat()


func _label(text: String, size := 17) -> Label:
	var l := Dialogs.label(text, size)
	return l


func _headline(text: String, parent: Control) -> void:
	var h := Dialogs.label(text, 24)
	h.autowrap_mode = TextServer.AUTOWRAP_OFF
	parent.add_child(h)
	var hr := TextureRect.new()
	hr.texture = Tabs._tex("hr.png")
	hr.stretch_mode = TextureRect.STRETCH_KEEP
	parent.add_child(hr)


## A Headline item: the headline font, no line (the entries draw their own hr.png).
func _title(text: String) -> Label:
	var h := Dialogs.label(text, 24)
	h.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return h


# --- Logbook -----------------------------------------------------------------------------------

## add_captainslog_entry: a list of [type, value]; ["Pagebreak"] starts a new page. The
## first new page is shown (the left one of its pair).
func add_entry(parameters: Array, show := true) -> void:
	for row in _displayed:  # a scenario task was done: its message goes
		main.ui.remove_message(row)
	_displayed = []
	for p in parameters:  # parse_logbook_item: Message
		if p is Array and p.size() > 1 and p[0] == "Message":
			var text := str(p[1])
			if not text in _to_display and not text in message_log:
				_to_display.append(text)
	var split := [[]]
	for p in parameters:
		if p is Array and p.size() == 1 and p[0] == "Pagebreak":
			if not split[-1].is_empty():
				split.append([])
		else:
			split[-1].append(p)
	if split[-1].is_empty():
		split.pop_back()
	if split.is_empty():  # only page breaks: no page to show
		return
	var len_old := pages.size()
	pages.append_array(split)
	cur_entry = len_old - 1 if len_old % 2 == 1 else len_old
	if show:
		open("logbook")
	else:
		_display_messages()


## display_messages (LogBook.hide): the new entries' messages; a click opens their page.
func _display_messages() -> void:
	for text in _to_display:
		var page := cur_entry
		var row = main.ui.add_custom(text, null, 90.0, func():
			cur_entry = page
			open("logbook"))
		if row != null:
			_displayed.append(row)
	message_log.append_array(_to_display)
	_to_display = []


func _logbook() -> void:
	var spread := HBoxContainer.new()
	spread.add_theme_constant_override("separation", 40)
	spread.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(spread)
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(420, 440)
	spread.add_child(left)
	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(420, 440)
	spread.add_child(right)
	if pages.is_empty():
		_page([["Headline", "Emptiness"], ["Label", "\n"],
			["Label", "There is nothing written in your logbook yet!"]], left)
	else:
		_page(pages[cur_entry], left)
		if cur_entry + 1 < pages.size():
			_page(pages[cur_entry + 1], right)
	var arrows := HBoxContainer.new()
	content.add_child(arrows)
	for e in [["parrow_left", "Read previous entries", -2], ["parrow_right", "Read next entries", 2]]:
		var b := TextureButton.new()
		b.texture_normal = Tabs._tex("images/buttons/%s.png" % e[0])
		b.texture_hover = Tabs._tex("images/buttons/%s_h.png" % e[0])
		b.texture_disabled = Tabs._tex("images/buttons/%s_bw.png" % e[0])
		b.tooltip_text = e[1]
		b.focus_mode = Control.FOCUS_NONE
		var step: int = e[2]
		b.disabled = pages.is_empty() or (step < 0 and cur_entry == 0) or (step > 0 and cur_entry >= pages.size() - 2)
		b.pressed.connect(func(): _scroll(step))
		arrows.add_child(b)


func _scroll(direction: int) -> void:
	var new_cur := cur_entry + direction
	if pages.is_empty() or new_cur < 0 or new_cur >= pages.size():
		return
	cur_entry = new_cur
	Audio.special("flippage")
	_show("logbook")


## A picture of a page; a status frame that is only HD (name@2x.png) at its logical size.
func _picture(path: String) -> TextureRect:
	var t := TextureRect.new()
	var name := path.trim_prefix("content/gui/").trim_prefix("content/")
	t.texture = Tabs._tex(name)
	if t.texture == null and name.ends_with(".png"):
		t.texture = Tabs._tex(name.trim_suffix(".png") + "@2x.png")
		if t.texture != null:
			t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			t.custom_minimum_size = t.texture.get_size() / 2
	return t


## parse_logbook_item for one page.
func _page(items: Array, parent: VBoxContainer) -> void:
	for p in items:
		var kind: String = "Label"
		var value = p
		if p is Array:
			kind = str(p[0])
			value = p[1] if p.size() > 1 else ""
		match kind:
			"Headline":  # a task of an earlier spread: the done tick
				if cur_entry < pages.size() - 2:
					var row := HBoxContainer.new()
					var done := TextureRect.new()
					done.texture = Tabs._tex("images/tabwidget/done.png")
					done.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
					row.add_child(done)
					var inner := VBoxContainer.new()
					inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
					row.add_child(inner)
					inner.add_child(_title(str(value)))
					parent.add_child(row)
				else:
					parent.add_child(_title(str(value)))
			"BoldLabel":
				var l := _label(str(value))
				l.add_theme_font_override("font", Dialogs.font("res://gen/gui/LinLibertineBI.ttf"))
				parent.add_child(l)
			"Image":
				parent.add_child(_picture(str(value)))
			"Label":
				parent.add_child(_label(str(value)))
			"Gallery":
				var row := HBoxContainer.new()
				for pic in (value if value is Array else [value]):
					row.add_child(_picture(str(pic)))
				parent.add_child(row)
			_:
				pass  # Message: shown when the logbook closes (add_entry)


# --- Chat (game messages and chat) --------------------------------------------------------------

## Every message the player got (MessageWidget active + archive).
func note_message(text: String, id := "") -> void:
	if id == "CHAT":
		return  # those are in the chat list instead
	messages.append([main.sim.tick if main.sim != null else 0, text])
	if messages.size() > MAX_MESSAGES:
		messages.pop_front()


func _chat() -> void:
	var spread := HBoxContainer.new()
	spread.add_theme_constant_override("separation", 40)
	content.add_child(spread)
	for side in ["Game messages", "Chat"]:
		var col := VBoxContainer.new()
		col.custom_minimum_size = Vector2(420, 0)
		spread.add_child(col)
		_headline(side, col)
		var list := ItemList.new()
		list.custom_minimum_size = Vector2(420, 360)
		Dialogs.whole_rows(list, 360.0)
		list.add_theme_font_size_override("font_size", 15)
		list.focus_mode = Control.FOCUS_NONE
		col.add_child(list)
		var lines: Array = messages.map(func(m): return str(m[1])) if side == "Game messages" else chat
		for line in lines:
			list.add_item(line)
		if list.item_count > 0:
			list.ensure_current_is_visible()
			list.select(list.item_count - 1)  # scroll to the bottom
			list.ensure_current_is_visible()
		if side == "Chat":
			var field := LineEdit.new()
			field.placeholder_text = "Enter your message here"
			field.text_submitted.connect(func(text: String):  # _send_chat_message
				if text.strip_edges() != "":
					main.commands.give("chat", [text.strip_edges()])
					_show("chat"))
			col.add_child(field)


# --- Statistics ---------------------------------------------------------------------------------

func _statistics() -> void:
	_headline("Statistics", content)
	var buttons := HBoxContainer.new()
	content.add_child(buttons)
	for e in [["players", "Players"], ["ships", "My ships"], ["settlements", "My settlements"]]:
		var b := Button.new()
		b.text = e[1]
		b.toggle_mode = true
		b.button_pressed = e[0] == stats_widget
		b.focus_mode = Control.FOCUS_NONE
		var w: String = e[0]
		b.pressed.connect(func():
			stats_widget = w
			_show("statistics"))
		buttons.add_child(b)
	var table := GridContainer.new()
	table.add_theme_constant_override("h_separation", 18)
	table.add_theme_constant_override("v_separation", 4)
	content.add_child(table)
	_refresh = func():
		for ch in table.get_children():
			ch.free()
		match stats_widget:
			"players":
				_players(table)
			"ships":
				_ships(table)
			"settlements":
				_settlements(table)
	_refresh.call()


func _cell(table: GridContainer, text: String, tip := "", on_click := Callable()) -> void:
	var l := _label(text, 16)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.tooltip_text = tip
	if on_click.is_valid():
		l.mouse_filter = Control.MOUSE_FILTER_STOP
		l.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		l.gui_input.connect(func(ev: InputEvent):
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
				on_click.call())
	elif tip != "":
		l.mouse_filter = Control.MOUSE_FILTER_PASS
	table.add_child(l)


## The view goes to a map point (StatsWidget _go_to_point / view.center).
func _look(p: Vector2) -> void:
	main.camera.position = main.to_screen(p)


func _players(table: GridContainer) -> void:
	table.columns = 9
	_headline_row(table, [["", ""], ["Name", "Player Name"],
		["Money", "Player's current treasury + income expected in near future"],
		["Land", "Value of usable land i.e Amount of Land that can be used to create buildings "],
		["Resources", "Value of resources generated from all the possible sources in the player's settlement(s)"],
		["Buildings", "Value of all the buildings in the player's settlement(s)"],
		["Settlers", "Value denoting the progress of the settlement(s) in terms of inhabitants, buildings and overall happiness"],
		["Units", "Value of all the units owned by the player"],
		["Total", "The total value from all individual entities or in short: Total Player Score"]])
	var all: Array = main.sim.players.map(func(p): return [p, player_stats(p.id)])
	var place := {}
	for i in all.size():
		place[str(all[i][0].id)] = i
	all.sort_custom(func(a, b):  # the best first
		return a[1].total > b[1].total or (a[1].total == b[1].total and place[str(a[0].id)] < place[str(b[0].id)]))
	for e in all:  # PlayersOverview: every player, his colour first
		var p: Dictionary = e[0]
		var s: Dictionary = e[1]
		var swatch := ColorRect.new()
		var c: Array = main.color_by_id(int(p.color)).rgb
		swatch.color = Color(c[0], c[1], c[2])
		swatch.custom_minimum_size = Vector2(12, 20)
		table.add_child(swatch)
		for v in [p.name, s.money, s.land, s.resources, s.buildings, s.settlers, s.units, s.total]:
			_cell(table, str(v))


## A name (a click looks there) with the rename feather (RenameImageButton) after it.
func _named_cell(table: GridContainer, text: String, look: Callable, obj: Dictionary, tip: String) -> void:
	var row := HBoxContainer.new()
	table.add_child(row)
	var tmp := GridContainer.new()  # _cell adds to a grid; borrow one for the label
	_cell(tmp, text, "", look)
	var l: Control = tmp.get_child(0)
	tmp.remove_child(l)
	tmp.free()
	row.add_child(l)
	var b := TextureButton.new()
	b.texture_normal = Tabs._tex("images/background/rename_feather_20.png")
	b.texture_hover = Tabs._tex("images/background/rename_feather_20_h.png")
	b.tooltip_text = tip
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func():
		main.rename(obj, func():
			if is_open() and _refresh.is_valid():
				_refresh.call()))
	row.add_child(b)


func _headline_row(table: GridContainer, cols: Array) -> void:
	for e in cols:
		var l := Dialogs.label(e[0], 16)
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
		l.add_theme_font_override("font", Dialogs.font("res://gen/gui/LinLibertineBI.ttf"))
		l.tooltip_text = e[1]
		l.mouse_filter = Control.MOUSE_FILTER_PASS
		table.add_child(l)


## PlayersSettlements: number, name (a click looks there), inhabitants, taxes, running
## costs, balance; then the totals. Renaming is not ported yet.
func _settlements(table: GridContainer) -> void:
	table.columns = 6
	_headline_row(table, [["", ""], [Lang.t("Settlements of {player}", {"player": main.player_name}), ""], ["Inhabitants", ""],
		["Taxes", ""], ["Running costs", ""], ["Balance", ""]])
	var list: Array = main.sim.settlements.filter(func(st): return st.owner == main.sim.me)
	list.sort_custom(func(a, b): return str(a.name) < str(b.name) or (a.name == b.name and int(a.id) < int(b.id)))
	var total := [0, 0, 0]
	var n := 0
	for st in list:
		n += 1
		var people: int = main.sim.inhabitants(st)
		var tc := _taxes_costs(st)
		total[0] += people
		total[1] += tc[0]
		total[2] += tc[1]
		var w = null
		for wh in main.sim.warehouses():
			if is_same(main.sim.settlement_of(wh), st):
				w = wh
		var go := func():
			if w != null:
				_look(Vector2(w.origin))
		_cell(table, str(n))
		_named_cell(table, str(st.name), go, st, "Click to change the name of your settlement")
		for v in [people, tc[0], tc[1], tc[0] - tc[1]]:
			_cell(table, str(v))
	for v in ["", "Total", total[0], total[1], total[2], total[1] - total[2]]:
		_cell(table, str(v))


func _taxes_costs(st: Dictionary) -> Array:
	var taxes := 0
	var costs := 0
	for b in main.sim.buildings:
		if is_same(main.sim.settlement_of(b), st):
			taxes += int(b.get("last_tax", 0))
			costs += main.sim.running_cost(b)
	return [taxes, costs]


## PlayersShips: number, name, type, weapons, health, status (a click looks there).
func _ships(table: GridContainer) -> void:
	table.columns = 6
	_headline_row(table, [["", ""], [Lang.t("Ships of {player}", {"player": main.player_name}), ""], ["Type", ""],
		["Weapons", ""], ["Health", ""], ["Status", ""]])
	var list: Array = main.sim.ships.filter(func(sh): return sh.get("owner", "player") == main.sim.me \
			and not sh.get("trader", false) and not sh.get("removed", false))
	list.sort_custom(func(a, b): return str(a.name) < str(b.name) or (a.name == b.name and int(a.id) < int(b.id)))
	var n := 0
	for ship in list:
		n += 1
		var data: Dictionary = main.sim.ship_data(ship)
		var weapons := "N/A"
		if main.sim.combat.is_warship(ship):
			var cannons: int = ship.get("weapons", []).size()
			weapons = "%d %s" % [cannons, main.world.resources[main.sim.combat.CANNON].name] if cannons > 0 else Lang.t("None")
		var health := "%.1f/%.1f" % [float(ship.get("health", data.get("maxhealth", 0))), float(data.get("maxhealth", 0))]
		var st := status(ship)
		_cell(table, str(n))
		_named_cell(table, str(ship.name), func(): _look(Vector2(main.sim.ship_cell(ship))), ship,
				"Click to change the name of this ship")
		_cell(table, str(data.name))
		_cell(table, weapons)
		_cell(table, health)
		_cell(table, st[0], "", func(): _look(Vector2(st[1])))


## Ship.get_status: [text, map point].
func status(ship: Dictionary) -> Array:
	var sim = main.sim
	if sim.routes.enabled(ship):
		return [sim.routes.status_text(ship), sim.ship_cell(ship)]
	var enemy = sim.combat.target_of(ship) if sim.combat.is_attacking(ship) else null
	if enemy != null:  # WeaponHolder.get_status
		var foe = sim.player_by_id(str(enemy.get("owner", "")) if enemy.has("ticks") else sim.building_owner(enemy))
		var foe_name: String = str(foe.name) if foe != null else str(main.world.pirate_name)
		if enemy.has("ticks"):
			return [Lang.t("Attacking {target} '{name}' ({owner})", {"target": str(sim.ship_data(enemy).get("name", "ship")), "name": enemy.name, "owner": foe_name}),
				sim.ship_cell(enemy)]
		return [Lang.t("Attacking {owner}", {"owner": foe_name}), enemy.origin]
	if ship.get("action", "") == "move" and ship.get("target") != null:
		var where = _location(ship, ship.target)
		if where != null:
			return [Lang.t("Going to {location}", {"location": where}), ship.target]
		return [Lang.t("Going to {x}, {y}", {"x": ship.target.x, "y": ship.target.y}), ship.target]
	var here: Vector2i = sim.ship_cell(ship)
	var at = _location(ship, here)
	if at != null:
		return [Lang.t("Idle at {location}", {"location": at}), here]
	return [Lang.t("Idle at {x}, {y}", {"x": here.x, "y": here.y}), here]


## get_location_based_status: the settlement of a warehouse within the ship's radius.
func _location(ship: Dictionary, p: Vector2i):
	var sim = main.sim  # get_tradeable_warehouses: not an enemy's; the nearest
	var best = null
	var best_d := INF
	for w in sim.warehouses():
		var d := sqrt(float(sim.rect_distance2(w.origin, sim.size_of(w), p)))
		if d <= float(sim.ship_data(ship).radius) and d < best_d \
				and sim.can_trade(sim.building_owner(w), str(ship.get("owner", sim.LOCAL))):
			best = w
			best_d = d
	if best == null:
		return null
	var st = sim.settlement_of(best)
	if st == null:
		return null
	var other = sim.player_by_id(str(st.owner))
	return st.name if str(st.owner) == str(ship.get("owner", sim.LOCAL)) or other == null \
			else "%s (%s)" % [st.name, other.name]


# --- PlayerStats (horizons/world/playerstats.py) ------------------------------------------------

const SETTLER_VALUES := [2, 3, 7, 15, 20]            # per inhabitant of a tier
const SETTLER_BUILDING_VALUES := [3, 5, 11, 19, 25]  # per house of a tier
const OVERRIDDEN_VALUES := {"20": 1.0, "24": 3.0}    # RAW_CLAY, RAW_IRON
const UNIT_VALUES := {"FRIGATE": 1.5, "HUKER_SHIP": 1.0}
const FISHER_BOAT_VALUE := 0.05


func player_stats(owner: String = main.sim.me) -> Dictionary:
	var sim = main.sim
	var settlers := {}
	var settler_houses := {}
	var provided := {}   # res -> happiness per second it gives while consumed
	var buildings := {}  # kind -> count
	var available := {}
	var total := {}
	var usable_land := 0
	var taxes := 0
	var costs := 0
	var storage_kinds := ["warehouse", "storagetent", "mainsquare"]
	var own: Array = sim.settlements.filter(func(st): return st.owner == owner)
	for st in own:
		for b in sim.buildings:
			if not is_same(sim.settlement_of(b), st):
				continue
			buildings[b.kind] = int(buildings.get(b.kind, 0)) + 1
			taxes += int(b.get("last_tax", 0))
			costs += sim.running_cost(b)
			if sim.data(b).settler:
				settlers[b.level] = int(settlers.get(b.level, 0)) + int(b.inhabitants)
				settler_houses[b.level] = int(settler_houses.get(b.level, 0)) + 1
				for p in b.lines:
					if p.state == "producing" and p.line.produces.has(sim.HAPPINESS):
						var per_second: float = float(p.line.produces[sim.HAPPINESS]) / (float(p.line.time) * float(p.time_factor))
						for r in p.line.consumes:
							provided[r] = float(provided.get(r, 0.0)) + per_second
			if not b.kind in storage_kinds:
				for r in b.get("inv", {}):
					total[r] = int(total.get(r, 0)) + int(b.inv[r])
			for u in sim.units:  # what its collectors carry
				if is_same(u.home, b):
					for r in u.inv:
						total[r] = int(total.get(r, 0)) + int(u.inv[r])
		for r in st.inventory:
			available[r] = int(available.get(r, 0)) + int(st.inventory[r])
		for c in st.area:
			if main._land(c):
				usable_land += 1
	var ships := {}
	for ship in sim.ships:
		if ship.get("owner", "player") == owner and not ship.get("trader", false) and not ship.get("removed", false):
			ships[str(ship.get("unit", "HUKER_SHIP"))] = int(ships.get(str(ship.get("unit", "HUKER_SHIP")), 0)) + 1
			for r in ship.inv:
				available[r] = int(available.get(r, 0)) + int(ship.inv[r])
	for r in available:
		total[r] = int(total.get(r, 0)) + int(available[r])
	var out := {}
	# settlers
	var t := 0.0
	for level in settlers:
		t += SETTLER_VALUES[mini(int(level), 4)] * int(settlers[level])
	for level in settler_houses:
		t += SETTLER_BUILDING_VALUES[mini(int(level), 4)] * int(settler_houses[level])
	for r in provided:
		t += float(provided[r]) * 0.1
	out.settlers = int(t * 0.3)
	# buildings: what they cost
	var res := {}
	for kind in buildings:
		var cost: Dictionary = main.world.buildings.get(kind, {}).get("costs", {})
		for r in cost:
			res[r] = int(res.get(r, 0)) + int(buildings[kind]) * int(cost[r])
	t = 0.0
	for r in res:
		t += float(res[r]) * (1.0 if r == sim.GOLD else _value(r))
	out.buildings = int(t * 0.006)
	# resources: those at hand count fully, those in buildings and with collectors 30 %
	t = 0.0
	for r in available:
		t += int(available[r]) * (OVERRIDDEN_VALUES[r] if OVERRIDDEN_VALUES.has(r) else _value(r))
	for r in total:
		var extra: int = int(total[r]) - int(available.get(r, 0))
		t += extra * (OVERRIDDEN_VALUES[r] if OVERRIDDEN_VALUES.has(r) else _value(r)) * 0.3
	out.resources = int(t * 0.01)
	# units (the fishermen's boats count a little)
	t = 0.0
	for u in ships:
		t += float(UNIT_VALUES.get(u, 1.0)) * int(ships[u])
	t += FISHER_BOAT_VALUE * sim.units.filter(func(u): return u.type == "Fisher" and sim.building_owner(u.home) == owner).size()
	out.units = int(t * 10)
	out.land = int((usable_land + 30 * own.size()) * 0.03)
	var money := float(sim.player_by_id(owner).gold) + 10.0 * (taxes - costs)
	out.money = int(pow(maxf(500.0, money), 0.4) * 1.3)
	out.total = out.settlers + out.buildings + out.resources + out.units + out.land + out.money
	return out


func _value(r: String) -> float:
	var e = main.world.resources.get(r)
	return float(e.value) if e != null and e.get("value") != null else 0.0


# --- saving (LogBook.save / load) ----------------------------------------------------------------

func save_state() -> Dictionary:
	return {"pages": pages, "cur_entry": cur_entry, "messages": messages, "chat": chat,
		"message_log": message_log + _to_display}


func load_state(d: Dictionary) -> void:
	pages = d.get("pages", [])
	cur_entry = int(d.get("cur_entry", 0))
	messages = d.get("messages", [])
	chat = d.get("chat", [])
	message_log = d.get("message_log", [])
