extends Node
## The tutorials' task card (Tutorial 1: Basics, Tutorial 2: At sea). The scenario's events (the fork's tutorial
## yaml) still decide when a task is done; this shows the current one as a short card at the
## top left: what it is for, a checklist that ticks itself, a gold ring round the button to
## press next and a marker on the map where to build. "Show me" moves the camera there,
## "More..." opens the journal with the fork's long text, "Hide" folds the card to its title
## line (and takes the ring and the marker away) until "Open" there.
## It changes the game in one way only: when a task starts, the settlers' supplies fill the
## boards up to what the task needs (SUPPLIES), so that nobody waits long for the lumberjack.

const Main := preload("res://scripts/main.gd")
const Hud := preload("res://scripts/hud.gd")
const MenuTheme := preload("res://scripts/menutheme.gd")
const FOLDED := "_tutorial_card_folded"   # scenario var: the player folded the card
const PROGRESS := "tutorial_progress"
const LAST := 58                    # Tutorial 1's last task's progress value; 61 and on: won
const SEA_LAST := 70                # Tutorial 2's (the pirate); 80: won
const GOLD := Color8(255, 200, 60)
const SUPPLIED := "_tutorial_supplied_"  # scenario var + progress: the task's boards came
const CALLED := "_tutorial_trader_called"  # the free trader's ship was called for the trade task
# task -> seconds: at most so often 4 boards while the store has fewer than 2 (from the next
# tier on the houses that move up take the boards)
const REFILL := {43: 45, 46: 45, 49: 45, 52: 45, 55: 45, 58: 45}
const REFILLED := "_tutorial_refilled"
## progress -> boards the task's buildings need (hunter 2 + fisherman 3, square 5, a tent 2,
## three more tents, signal fire 5, pavilion 5, farm 4, pasture 1 (and one spare), storage
## tent 4, weaver 3)
const SUPPLIES := {22: 5, 25: 5, 28: 2, 31: 6, 34: 5, 38: 2, 40: 5, 46: 4, 49: 2, 52: 4, 55: 3}
## Tutorial 2: boat builder 4, huker 8, the second warehouse 12 (loaded on a ship), frigate 13
const SEA_SUPPLIES := {20: 4, 30: 8, 40: 12, 60: 13, 70: {"40": 7}}  # boards, or {good: tons}
## The card's looks (--cardstyle=N for previews): bg, border, title, text, done, warn, wait, line
const STYLES := [
	{"bg": Color8(52, 36, 22, 245), "border": Color8(201, 160, 72), "title": Color8(250, 222, 150),
		"text": Color8(238, 226, 204), "done": Color8(238, 226, 204, 110), "warn": Color8(255, 150, 120),
		"wait": Color8(250, 200, 110), "line": Color8(201, 160, 72), "dark": true},
	{"bg": Color8(24, 22, 20, 235), "border": Color8(230, 190, 90), "title": Color8(255, 210, 100),
		"text": Color8(222, 216, 204), "done": Color8(222, 216, 204, 100), "warn": Color8(255, 140, 110),
		"wait": Color8(255, 210, 100), "line": Color8(150, 120, 60), "dark": true},
	{"bg": Color8(214, 190, 140), "border": Color8(84, 54, 22), "title": Color8(66, 38, 10),
		"text": Color8(56, 38, 16), "done": Color8(56, 38, 16, 120), "warn": Color8(150, 30, 20),
		"wait": Color8(120, 60, 0), "line": Color8(120, 80, 30), "dark": false},
]

var main: Main
var card: PanelContainer
var title: Label
var text: Label
var rows_box: VBoxContainer
var ring: Control           # the gold ring over the HUD
var marker: Node2D          # the place on the map
var ticks: Array            # [unchecked, checked] textures
var task := -1              # the progress value shown
var done: Array = []        # per row of the task: ticked (stays ticked)
var target: Control = null  # the button the ring is round
var spot = null             # [kind, origin] the marker shows
var _spot_kind := ""
var _spot_checked := -10.0
var _spot_key := ""  # what the last search depended on (_search_key)
var _sums := {}  # _tree_sums: the trees of the search area, summed for quick counts
var _next_update := 0.0
var _time := 0.0
var _shown := ""
var hide_button: Button
var body: Array = []        # what folding hides
var current := -1           # the row to do now
var ship_ring := false      # a ring round a ship on the map (the row is about it): ring_ship
var ring_ship = null        # that ship
var sea := false            # Tutorial 2 (At sea)
var style: Dictionary       # one of STYLES
var icon: TextureRect       # the task's building
var _done_note := ""        # "Done: <last task>" for a moment after a task
var _done_until := 0.0
var _flash_until := 0.0
var _ways := {}            # path cells that lead to the main square (_ways_to)
var _room_key := ""
var _room_checked := -100.0
var _room := true
var _store_for = null              # a workplace beyond the stores' carriers: the storage tent's field by it
var way: Array = []                # the gold tiles of the path the card asks for (cells still without one)
var _trouble_way: Array = []       # _trouble: the path its warning asks for
var _floods := {}                  # _flood: building key -> {cell: [previous, steps]}
var _floods_key := ""
var _need_way: Array = []          # _best/_find_spot: the field needs a path to one of these buildings
var _food_key := ""                # _food_fix, looked up again when the map changes
var _food_answer := ""
var _counts := {}                  # _just_built: kind -> how many there were
var _built_at := {}                # kind -> the tick its count last went up
var _hungry := false               # _food_short
var _no_room := ""                 # what makes room then (_no_room_aim)
var _wall_house = null             # _no_room "demolish": the house whose place opens the walled square
var _tent_banned := {}             # _tent_spot_at: places that would close the square in
var _land_key := ""
var _land := {}
var _ways_key := ""
var _was_on := false        # the card was on: when it goes, the journal opens (the last pages)


## Whether this scenario gets the card (both tutorials, in any language).
static func wanted(file: String) -> bool:
	return file.begins_with("tutorial")


func _init(view: Main) -> void:
	main = view
	name = "Tutorial"
	sea = str(main.scenario.file).contains("at_sea")


func _ready() -> void:
	var n := 2  # the user's pick: deep parchment
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--cardstyle="):
			n = clampi(int(a.trim_prefix("--cardstyle=")) - 1, 0, STYLES.size() - 1)
	style = STYLES[n]
	ticks = MenuTheme._ticks(style.text, style.bg) if style.dark else MenuTheme._ticks(style.text, Color8(240, 235, 223))
	_build_card()
	ring = Control.new()
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.set_anchors_preset(Control.PRESET_FULL_RECT)
	ring.draw.connect(_draw_ring)
	main.ui.hud.root.add_child(ring)
	marker = Node2D.new()
	marker.z_index = 3
	marker.draw.connect(_draw_marker)
	main.add_child(marker)
	_update()


## The card is on (the tutorial not over).
func on() -> bool:
	return int(main.scenario.vars.get(PROGRESS, 0)) <= (SEA_LAST if sea else LAST)


func folded() -> bool:
	return bool(main.scenario.vars.get(FOLDED, false))


func _process(delta: float) -> void:
	_time += delta
	if _flash_until > 0.0:  # a task done: the border glows gold for a moment
		var k := clampf((_flash_until - _time) / 1.5, 0.0, 1.0)
		var sb: StyleBoxFlat = card.get_theme_stylebox("panel")
		sb.border_color = style.border.lerp(GOLD, k * (0.5 + 0.5 * sin(_time * 12.0)))
		if k <= 0.0:
			_flash_until = 0.0
	if _time >= _next_update:
		_next_update = _time + 0.25
		_update()
	ring.queue_redraw()
	marker.queue_redraw()


# --- the card ---------------------------------------------------------------------------------

func _build_card() -> void:
	card = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = style.bg
	sb.border_color = style.border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(5)
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_size = 8
	sb.shadow_offset = Vector2(2, 3)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	card.add_theme_stylebox_override("panel", sb)
	card.position = Vector2(12, 116)
	card.custom_minimum_size = Vector2(CARD_WIDTH, 0)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	main.ui.hud.root.add_child(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	card.add_child(box)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	box.add_child(head)
	icon = TextureRect.new()
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(46, 40)
	head.add_child(icon)
	title = Label.new()
	title.add_theme_font_override("font", main.ui.hud.fonts.LinLibertineC)
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", style.title)
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(title)
	var line := ColorRect.new()
	line.color = style.line
	line.custom_minimum_size = Vector2(0, 1)
	box.add_child(line)
	text = Label.new()
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size = Vector2(394, 0)
	text.add_theme_font_override("font", main.ui.hud.fonts.LinLibertineI)
	text.add_theme_font_size_override("font_size", 17)
	text.add_theme_color_override("font_color", style.text)
	box.add_child(text)
	rows_box = VBoxContainer.new()
	rows_box.add_theme_constant_override("separation", 3)
	box.add_child(rows_box)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 8)
	box.add_child(buttons)
	for b in [["Show me", _show_me], ["More…", _more], ["Hide", _fold]]:
		var button := Button.new()
		button.text = b[0]
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(b[1])
		buttons.add_child(button)
		hide_button = button
	body = [line, text, rows_box]


## A row: a box ticked or not; kind "warn" (a "!"), "wait" (the good's icon: what the next
## building still lacks), "note" (a gold tick: done, or supplies that came).
func _row(label: String, ticked: bool, kind := "", res := "") -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var warning := kind == "warn"
	var colour: Color = style.warn if warning else style.wait if kind in ["wait", "note", "tip"] else style.done if ticked else style.text
	if kind == "wait" and res != "":
		var pic := TextureRect.new()
		pic.texture = Hud.tex("icons/resources/32/%03d.png" % int(res))
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.custom_minimum_size = Vector2(18, 22)
		row.add_child(pic)
	elif kind in ["note", "tip"]:
		var mark := Label.new()
		mark.text = "✓" if kind == "note" else "»"
		mark.custom_minimum_size = Vector2(18, 22)
		mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		mark.add_theme_font_size_override("font_size", 18)
		mark.add_theme_color_override("font_color", style.wait)
		row.add_child(mark)
	elif warning:
		var mark := Label.new()
		mark.text = "!"
		mark.custom_minimum_size = Vector2(18, 22)
		mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		mark.add_theme_font_override("font", main.ui.hud.fonts.LinLibertineC)
		mark.add_theme_font_size_override("font_size", 22)
		mark.add_theme_color_override("font_color", style.warn)
		row.add_child(mark)
	else:
		var box := TextureRect.new()
		box.texture = ticks[1 if ticked else 0]
		box.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		box.custom_minimum_size = Vector2(18, 22)
		row.add_child(box)
	var l := RichTextLabel.new()
	l.bbcode_enabled = true
	l.fit_content = true
	l.scroll_active = false
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(card.custom_minimum_size.x - 60.0, 0)  # (430: 370)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("normal_font", main.ui.hud.fonts.LinLibertine)
	l.add_theme_font_size_override("normal_font_size", 17)
	l.add_theme_color_override("default_color", colour)
	l.text = ("[s]%s[/s]" if ticked else "%s") % label.replace("[", "[lb]")
	row.add_child(l)
	return row


func _update() -> void:
	card.visible = on()
	if _was_on and not card.visible:  # the tutorial is over: its closing pages (after a sinking ship)
		var left: float = main.combatfx.sinking_left() if main.combatfx != null else 0.0
		if left > 0.0:
			var view := main
			main.get_tree().create_timer(left + 0.5).timeout.connect(func():
				if is_instance_valid(view) and view.is_inside_tree():
					view.logbook.open("logbook"))
		elif not main.scenario.logbook_due():  # else the page the last task still writes opens it
			main.logbook.open("logbook")
	_was_on = card.visible
	_make_room()
	_route_window_aside()
	if not card.visible:
		target = null
		spot = null
		return
	var p := int(main.scenario.vars.get(PROGRESS, 0))
	var tasks := _tasks()
	if not tasks.has(p):  # between two tasks (Tutorial 2's 15) or before the first
		card.visible = false
		_make_room()
		target = null
		spot = null
		return
	var t: Dictionary = tasks[p]
	var fold := folded()
	for c in body:
		c.visible = not fold
	hide_button.text = Lang.t("Open" if fold else "Hide")
	if p != task:
		if task >= 0 and tasks.has(task):  # the last one done: said for a moment, with a sound
			_done_note = Lang.t("Done: {task}", {"task": Lang.t(tasks[task].title)})
			_done_until = _time + 4.0
			_flash_until = _time + 1.5
			Audio.special("success")
		icon.texture = _task_icon(t, p)
	if _done_note != "" and _time > _done_until:
		_done_note = ""
	if p != task or t.get("live", false):  # live: the rows follow the state (the ship can be deselected)
		if p != task:
			_spot_kind = ""
		task = p
		done = []
		for r in t.rows:
			done.append(false)
	if sea and p == SEA_LAST and _frigate() == null:  # sunk: the steps again with a new one
		for i in done.size():
			done[i] = false
	# a row done ticks it and every row before it (a later step shows the earlier ones happened);
	# "each": the rows are separate things to do (the hunter does not follow from the fisherman)
	var labels := []
	for i in t.rows.size():
		var r: Array = t.rows[i]
		var state = r[1].call()
		var ok: bool = state[0] if state is Array else bool(state)
		labels.append(Lang.t(r[0], {"n": state[1]}) if state is Array else Lang.t(r[0]))
		if ok and t.get("each", false):
			done[i] = true
		elif ok:
			for j in i + 1:
				done[j] = true
	var keys := tasks.keys()
	keys.sort()
	title.text = Lang.t("Task {n}/{total}", {"n": keys.find(p) + 1, "total": keys.size()}) + " · " + Lang.t(t.title)
	text.text = Lang.t(t.text)
	current = done.find(false)  # (_lacking reads it)
	var trouble: Array = _trouble(p)
	var lacks := _lacking(t) if done.has(false) else []
	var tips: Array = _tips(t, p, lacks)
	if not trouble.is_empty():  # (no "speed the game up" while something blocks the task)
		tips = tips.filter(func(x): return str(x[1]) != "speed")
	var supplied := int(main.scenario.vars.get(SUPPLIED + str(p), 0))
	var shown := str([title.text, labels, done, trouble, fold, lacks, supplied, _done_note, tips])
	if shown != _shown:  # the rows again only when something changed
		_shown = shown
		for c in rows_box.get_children():
			rows_box.remove_child(c)
			c.queue_free()
		if _done_note != "":
			rows_box.add_child(_row(_done_note, false, "note"))
		if not trouble.is_empty():
			rows_box.add_child(_row(Lang.t(trouble[0], {"n": trouble[3]}), false, "warn"))
		for i in t.rows.size():
			rows_box.add_child(_row(labels[i], done[i]))
		if supplied > 0:
			rows_box.add_child(_row(Lang.t("Your settlers' supplies: +{n} boards for this task", {"n": supplied}), false, "note"))
		for l in lacks:
			rows_box.add_child(_row(l[1], false, "wait", l[0]))
		for tip in tips:
			rows_box.add_child(_row(tip[0], false, "tip"))
		card.size = Vector2.ZERO  # shrink to the content
		card.reset_size.call_deferred()
	current = done.find(false)
	target = null
	ship_ring = false
	way = []
	ring_ship = null
	var want_spot := ""
	if fold:
		_place_spot("")
		return
	if _route_left_open(p):  # first shut the route window: it covers the map (and the yard)
		target = main.ui.route_window.exit_button
		_place_spot("")
		return
	if not trouble.is_empty():  # first out of the dead end: what it says (a lumberjack, a path)
		way = _trouble_way
		if str(trouble[1]).begins_with("buy:"):  # the trader: the warehouse, its Buy/Sell tab, its slot
			var res := str(trouble[1]).trim_prefix("buy:")
			target = _tab_target("BuySellTab", "warehouse")
			if target == null and main.selected is Dictionary and str(main.selected.get("kind", "")) == "warehouse":
				target = _buysell_target(res)
			if target == null and not (main.selected is Dictionary and str(main.selected.get("kind", "")) == "warehouse"):
				var wh = main.sim.warehouse()
				_spot_kind = ""
				spot = [wh.kind, wh.origin] if wh != null else null
			else:
				_place_spot("")
			return
		target = trouble[1] if trouble[1] is Control else _target(str(trouble[1]))
		if trouble[2] is Array:  # an arrow over the building it is about
			_spot_kind = ""
			spot = trouble[2]
		else:
			_place_spot(str(trouble[2]) if trouble[2] != null else "")
		return
	if current >= 0:
		var r: Array = t.rows[current]
		var aim := str(r[2]) if r.size() > 2 else ""
		if aim == "menu:tent" and not _tent_room():  # full round the square: what makes room
			aim = _no_room_aim()
			if aim == "demolish" and _wall_house != null and not _wall_house.get("removed", false):
				target = _target("demolish")
				_spot_kind = ""
				spot = [_wall_house.kind, _wall_house.origin]
				return
		if aim == "menu:trail":  # the path to draw: gold tiles
			way = _row_way(p)
		if aim.begins_with("order:"):  # unit@tab@kind: the ship's order button, else its tab, else the yard
			var parts := aim.trim_prefix("order:").split("@")
			var b = main.ui.tabs.order_buttons.get(parts[0])
			if b != null and is_instance_valid(b) and b.is_visible_in_tree():
				target = b
				aim = ""
			else:
				aim = "tab:%s@%s" % [parts[1], parts[2]]
		if aim in ["trade", "route"]:  # a button of the selected ship's panel, else the ship
			var b = main.ui.tabs.trade_button if aim == "trade" else main.ui.tabs.route_button
			# the ship the task means (the pirate task: the frigate), by a warehouse for Load/Unload
			var right: bool = _ship_selected() and (not (sea and p == SEA_LAST) or is_same(main.selected, _frigate())) \
					and (aim != "trade" or main.sim.warehouse_near(main.selected) != null) \
					and (aim != "trade" or not (sea and p == SEA_LAST) or is_same(main.sim.warehouse_near(main.selected), _cannon_warehouse()))
			var cell = _goods_cell("40" if sea and p == SEA_LAST else "4") if right and aim == "trade" else null
			if cell != null:  # Load/Unload open: the good to click in the warehouse's row
				target = cell
				aim = ""
			elif right and b != null and is_instance_valid(b) and b.is_visible_in_tree():
				target = b.get_parent() if aim == "trade" else b
				aim = ""
			else:
				aim = "frigate" if sea and p == SEA_LAST else "ship"  # (the pirate task: the frigate's)
		if aim == "hold":  # the cannons in the selected warship's hold, else its first tab, else the ship
			var grid = main.ui.tabs.hold_grid
			if _ship_selected() and grid != null and is_instance_valid(grid) and grid.is_visible_in_tree():
				for cell in grid.get_children():
					if str(cell.get_meta("res", "")) == "40":
						target = cell
				aim = ""
			elif _ship_selected() and main.ui.tab_index != 0 and main.ui.hud.tab_buttons.get_child_count() > 0:
				target = main.ui.hud.tab_buttons.get_child(0)
				aim = ""
			else:
				aim = "frigate"
		if aim == "frigate>warehouse":  # the frigate to select, then the warehouse to sail to
			var f = _frigate()
			aim = "at:warehouse" if f != null and is_same(main.selected, f) else "frigate"
		if aim in ["ship", "frigate", "pirate"]:  # a ring round that ship on the map
			ring_ship = _my_ship() if aim == "ship" else _frigate() if aim == "frigate" else _pirate()
			if sea and p == 40 and current == 0:  # one that lies by the warehouse (it loads the boards there)
				ring_ship = _ship_by_warehouse()
			ship_ring = ring_ship != null
			aim = ""
		if aim.begins_with("tab:"):  # a tab of the selected building, or that building on the map
			var parts := aim.trim_prefix("tab:").split("@")
			target = _tab_target(parts[0], parts[1])
			if target == null and parts[0] == "BuySellTab":  # the tab is open: its next control
				target = _buysell_target("6")
			if target == null and not (main.selected is Dictionary and str(main.selected.get("kind", "")) == parts[1]):
				aim = "at:" + parts[1]
		elif aim != "" and not aim.begins_with("at:"):
			target = _target(aim)
		if aim.begins_with("at:"):  # an arrow over a building of the player
			var b = _first(aim.trim_prefix("at:"))
			if sea and p == SEA_LAST and aim == "at:warehouse":  # the one with the cannons
				b = _cannon_warehouse()
			_spot_kind = ""
			spot = [b.kind, b.origin] if b != null else null
			return
		# the ship's buttons show only while it is selected: then the ring goes round the ship
		if aim == "found" and target == null:
			if _ship_selected() and main.ui.tab_index != 0 and main.ui.hud.tab_buttons.get_child_count() > 0:
				target = main.ui.hud.tab_buttons.get_child(0)  # the anchor is on the ship's first tab
			else:
				ship_ring = true
				ring_ship = _my_ship()
		for i in range(current, t.rows.size()):  # the place to build shows already while choosing
			if t.rows[i].size() > 3 and str(t.rows[i][3]) != "":  # (the building, the ship), not
				want_spot = str(t.rows[i][3])          # across a step of its own (loading boards)
				if want_spot == "tent" and not _tent_room():
					want_spot = aim.trim_prefix("menu:")
				break
			var ahead := str(t.rows[i][2]) if t.rows[i].size() > 2 else ""
			if not (ahead.begins_with("menu:") or ahead in ["found", "ship"]):
				break
	for tip in tips:  # waiting: the trader's ship on its way (gold ring) and the speed button
		if target == null and not ship_ring and tip[1] is Dictionary:
			ring_ship = tip[1]
			ship_ring = true
		elif target == null and str(tip[1]) == "speed" and main.ui.hud.speed_up != null \
				and main.ui.hud.speed_up.is_visible_in_tree():
			target = main.ui.hud.speed_up
	_place_spot(want_spot)


## When a task starts: the boards filled up to what it needs (once; as far as the store holds).
## After every tick of the scenario (in the game's own time, so a replay gets the boards at
## the same tick): the settlers' supplies of the task that has just begun.
func supply() -> void:
	var p := int(main.scenario.vars.get(PROGRESS, 0))
	_supply(p)
	if not sea and p == 37:
		_call_trader()
	if not sea and REFILL.has(p):
		_refill(p)
	if sea and p in [30, 60, SEA_LAST]:
		_yard_refill()
	if sea and p == SEA_LAST:
		_deck_refill()


## A new frigate after the first was sunk: the 7 cannons to load are in store again.
func _deck_refill() -> void:
	var f = _frigate()
	var sts: Array = main.scenario._settlements()
	if f == null or sts.is_empty() or _cannons(f) >= 14:
		return
	var st: Dictionary = sts[0]
	var want := 14 - _cannons(f)
	if int(st.inventory.get("40", 0)) < want and int(main.scenario.vars.get(SUPPLIED + "70", -1)) >= 0 \
			and main.sim.tick - int(main.scenario.vars.get(REFILLED, -1000000000)) >= 20 * main.sim.TICKS_PER_SECOND:
		st.inventory["40"] = mini(want, int(st.limit))
		main.scenario.vars[REFILLED] = main.sim.tick
		main.sim.inventory_changed.emit()


## Tutorial 2 has no lumberjack: a ship on order whose boards (or cannons) went elsewhere (a
## trade route, a ship's hold) gets what it still lacks from the settlers every 20 s.
func _yard_refill() -> void:
	var vars: Dictionary = main.scenario.vars
	if main.sim.tick - int(vars.get(REFILLED, -1000000000)) < 20 * main.sim.TICKS_PER_SECOND:
		return
	for yard in _mine("boatbuilder"):
		var job = yard.get("ship_job")
		var st = main.sim.settlement_of(yard)
		if job == null or st == null:
			continue
		for r in ["4", "40"]:
			var need := int(job.remaining.get(r, 0)) - int(yard.inv.get(r, 0))
			var have := int(st.inventory.get(r, 0))
			var now := mini(need, int(st.limit))
			if now > have:
				st.inventory[r] = now
				vars[REFILLED] = main.sim.tick
				if r == "4":  # the card's "+n boards for this task": what was given
					var key := SUPPLIED + str(int(vars.get(PROGRESS, 0)))
					vars[key] = int(vars.get(key, 0)) + now - have
				main.sim.inventory_changed.emit()


## From the next tier on the houses that move up take the boards as they come, so a new
## building could wait for its boards for ever; the settlers' supplies bring some now and then.
func _refill(p: int) -> void:
	var vars: Dictionary = main.scenario.vars
	var sts: Array = main.scenario._settlements()
	if sts.is_empty():
		return
	var st: Dictionary = sts[0]
	var have := int(st.inventory.get("4", 0))
	var last := int(vars.get(REFILLED, -1000000000))
	if have >= 2 or main.sim.tick - last < int(REFILL[p]) * main.sim.TICKS_PER_SECOND:
		return
	st.inventory["4"] = mini(have + 4, int(st.limit))
	main.sim.inventory_changed.emit()
	vars[REFILLED] = main.sim.tick


## Tutorial 1's trade task: once the warehouse buys tools, the nearest ship of the free trader
## comes at once (it would come by in its own time, minutes later).
func _call_trader() -> void:
	var vars: Dictionary = main.scenario.vars
	var wh = main.sim.warehouse()
	if vars.has(CALLED) or wh == null or main.sim.trader == null or main.sim.trader.ships.is_empty():
		return
	var buys := false
	for st in main.scenario._settlements():
		for slot in st.trade.slots:
			if slot != null and str(slot.res) == "6" and not bool(slot.selling):
				buys = true
	if not buys:
		return
	vars[CALLED] = true
	var at := Vector2(wh.origin)
	var ships: Array = main.sim.trader.ships.duplicate()
	ships.sort_custom(func(a, b): return Vector2(main.sim.ship_cell(a)).distance_squared_to(at) \
			< Vector2(main.sim.ship_cell(b)).distance_squared_to(at))
	for ship in ships:
		if str(ship.get("state", "")) == "moving_to_warehouse" and ship.get("trade_with") == wh.id:
			return  # one is coming already
	main.sim.trader.send_to_warehouse(ships[0], wh)


func _supply(p: int) -> void:
	var vars: Dictionary = main.scenario.vars
	var supplies: Dictionary = SEA_SUPPLIES if sea else SUPPLIES
	if not supplies.has(p) or vars.has(SUPPLIED + str(p)):
		return
	var sts: Array = main.scenario._settlements()
	if sts.is_empty():
		return
	var st: Dictionary = sts[0]
	var want: Dictionary = supplies[p] if supplies[p] is Dictionary else {"4": supplies[p]}
	var added := 0
	for r in want:
		var have := int(st.inventory.get(r, 0))
		var add := clampi(int(want[r]) - have, 0, maxi(0, int(st.limit) - have))
		if add > 0:
			st.inventory[r] = have + add
			main.sim.inventory_changed.emit()
		if r == "4":
			added = add
	vars[SUPPLIED + str(p)] = added


## What the next building of the task still lacks: [[res, text]] (gold, boards, tools ...).
func _lacking(t: Dictionary) -> Array:
	var kind := ""
	for i in range(maxi(current, 0), t.rows.size()):
		if t.rows[i].size() > 3 and str(t.rows[i][3]) != "" and not done[i]:
			kind = str(t.rows[i][3])
			break
	var costs: Dictionary = {}
	if t.has("ship"):  # a ship to order: what its line consumes, or what its order still needs
		for line in main.world.buildings.boatbuilder.ship_lines:
			if line.unit == t.ship:
				costs = line.consumes
		for yard in _mine("boatbuilder"):
			var job = yard.get("ship_job")
			if job != null and str(job.unit) == str(t.ship):
				costs = job.remaining  # the collector has brought the rest to the yard
				break
	elif kind == "" or kind == "warehouse":
		return []
	else:
		costs = main.world.buildings[kind].costs
	var sts: Array = main.scenario._settlements()
	var inv: Dictionary = sts[0].inventory if not sts.is_empty() else {}
	var out := []
	for r in costs:
		var need := int(costs[r])
		var have := int(main.sim.gold) if r == "1" else int(inv.get(r, 0))
		if have >= need:
			continue
		var name: String = Lang.t(str(main.world.resources[r].name)) if main.world.resources.has(r) else r
		var how: String = {"1": "Taxes bring gold in.", "4": "Your lumberjack makes them: wait a little."
				if main.sim.player.settler_level == 0 else "Your settlers also use boards to move up a tier; the settlers' supplies bring some now and then."
				if REFILL.has(int(main.scenario.vars.get(PROGRESS, 0))) else "Your settlers also use boards to move up a tier: wait a little.",
			"6": "Tools cannot be made yet: buy them from the free trader."}.get(r, "")
		if sea:
			how = {"1": "Taxes bring gold in.", "4": "Build a lumberjack, or wait for the free trader.",
				"40": "Buy cannons from the free trader."}.get(r, "Buy it from the free trader.")
		out.append([r, Lang.t("Waiting for {res}: {have}/{need}.", {"res": name, "have": have, "need": need}) + (" " + Lang.t(how) if how != "" else "")])
	return out


## The task's building, for the card's head.
func _task_icon(t: Dictionary, p: int) -> Texture2D:
	var kind := ""
	for row in t.rows:
		if row.size() > 3 and str(row[3]) != "":
			kind = str(row[3])
			break
	if kind == "":  # trade: the warehouse, the next tier: the main square; at sea: by task
		kind = ({30: "boatbuilder", 40: "warehouse", 50: "warehouse", 60: "boatbuilder"} if sea else
			{37: "warehouse", 43: "mainsquare"}).get(p, "")
	if kind == "" or not main.world.buildings.has(kind):
		return null
	return main.ui.atlas_icon(main.world.buildings[kind].rotations["45"])


## The game's messages (left edge, from 125 px above the middle) start below the card, so
## that it covers none of them.
func _make_room() -> void:
	var box: Control = main.ui.message_box
	var top := -125.0
	if card.visible:
		var middle: float = main.ui.hud.root.size.y / 2.0
		top = maxf(top, card.position.y + card.size.y + 10.0 - middle)
	if box.offset_top != top:
		box.offset_top = top


## The trade route window stands right of the card, so that the card's steps for it stay
## readable (centred it covered the card on 1280 x 800); the card gets narrower if need be.
const CARD_WIDTH := 430.0


func _set_card_width(w: float) -> void:
	if card.custom_minimum_size.x == w:
		return
	card.custom_minimum_size.x = w
	text.custom_minimum_size.x = w - 36.0
	_shown = ""  # the rows again, at the new width
	card.size = Vector2.ZERO


func _route_window_aside() -> void:
	var rw = main.ui.route_window
	var center = null
	if rw != null and rw.layer != null and is_instance_valid(rw.layer) and rw.layer.get_child_count() > 1:
		center = rw.layer.get_child(1)
	if not center is CenterContainer or center.get_child_count() == 0 or not card.visible:
		_set_card_width(CARD_WIDTH)
		return
	var view: Vector2 = center.get_viewport_rect().size
	var width := view.x
	var panel_w: float = (center.get_child(0) as Control).size.x
	var card_w := clampf(width - panel_w - card.position.x - 20.0, 300.0, CARD_WIDTH)
	_set_card_width(card_w)
	var card_end := card.position.x + maxf(card_w, card.size.x) + 8.0  # (its text may keep it wider)
	if width - panel_w >= card_end or panel_w <= 0.0:
		var left := minf(card_end, maxf(width - panel_w, 0.0))
		if center.offset_left != left:
			center.offset_left = left
		return
	# the narrowest card and the whole window still overlap (1024 x 768): the window smaller,
	# beside the card (as Dialogs._fit shrinks a dialog too large for the screen)
	var panel_h: float = (center.get_child(0) as Control).get_combined_minimum_size().y + 16.0
	var sc := minf((width - card_end - 8.0) / panel_w, minf(view.y / panel_h, 1.0))
	if not is_equal_approx(center.scale.x, sc) or center.position.x != card_end:
		center.scale = Vector2.ONE * sc
		center.position = Vector2(card_end, 0)
		center.size = Vector2((width - card_end) / sc, view.y / sc)


## The control a row points at: "build" (the build menu button), "menu:<kind>" (that button
## of the build menu, or the build menu button while it is closed), "found" (the ship's
## Build settlement).
func _target(name: String) -> Control:
	var c: Control = null
	if name.begins_with("menu:") and main.build_type == name.trim_prefix("menu:"):
		return null  # chosen: now it is placed (or a path dragged), the menu would cancel it
	if name == "build" or (name.begins_with("menu:") and not main.ui.buildmenu.is_open()):
		c = main.ui.hud.root.find_child("build", true, false)
	elif name.begins_with("menu:"):
		var kind := name.trim_prefix("menu:")
		c = main.ui.buttons.get(kind)
		if c == null:  # on another tab of the build menu: ring that tab
			c = _tab_with(kind)
	elif name == "speed":
		c = main.ui.hud.speed_up
	elif name == "demolish" and main.build_type != "demolish":  # the Destroy button below the minimap
		c = main.ui.buttons.get("demolish")
	elif name == "plant":
		var pb = main.ui.tabs.plant_button
		c = pb if is_instance_valid(pb) else null
	elif name == "found":
		var b = main.ui.tabs.found_button
		if b != null and is_instance_valid(b) and not b.disabled:
			c = b.get_parent()  # the round frame round the anchor
	if c != null and is_instance_valid(c) and c.is_visible_in_tree():
		return c
	return null


## The tab button of the selected building's panel (null: another building, or that tab open).
func _tab_target(tab: String, kind: String) -> Control:
	if not (main.selected is Dictionary and str(main.selected.get("kind", "")) == kind):
		return null
	var i: int = main.ui.tab_names.find(tab)
	if i < 0 or i == main.ui.tab_index or i >= main.ui.hud.tab_buttons.get_child_count():
		return null
	return main.ui.hud.tab_buttons.get_child(i)


## The open Load/Unload tab's cell of res in the warehouse's goods (null: not shown).
func _goods_cell(res: String) -> Control:
	var grid = main.ui.tabs.trade_goods
	if grid == null or not is_instance_valid(grid) or not grid.is_visible_in_tree():
		return null
	for cell in grid.get_children():
		if str(cell.get_meta("res", "")) == res:
			return cell
	return null


## The open Buy/Sell tab's control for buying res: its slider when a slot buys it, the good in
## the open list of goods, else the first empty slot (null: the tab is not shown).
func _buysell_target(res: String) -> Control:
	var ui: Dictionary = main.ui.tabs.buysell_ui
	if ui.is_empty() or not is_instance_valid(ui.picker) or not ui.picker.is_visible_in_tree():
		if ui.is_empty() or ui.slots.is_empty() or not is_instance_valid(ui.slots[0][0]) \
				or not ui.slots[0][0].is_visible_in_tree():
			return null
	var st = main.sim.settlement_of(main.selected) if main.selected is Dictionary else null
	if st == null:
		return null
	var slots: Array = st.trade.slots
	for i in mini(slots.size(), ui.slots.size()):
		if slots[i] != null and str(slots[i].res) == res and not bool(slots[i].selling):
			return ui.slots[i][1]
	if ui.picker.visible and ui.pick.has(res) and is_instance_valid(ui.pick[res]):
		return ui.pick[res]
	for i in mini(slots.size(), ui.slots.size()):
		if slots[i] == null:
			return ui.slots[i][0]
	return null


## The build menu's tab button that holds kind (null: none shown).
func _tab_with(kind: String) -> Control:
	var bm = main.ui.buildmenu
	var tabs: Node = main.ui.hud.tab_buttons
	for i in mini(bm._tab_count(), tabs.get_child_count()):
		for row in bm._menu()[i].rows:
			if kind in row.kinds:
				return tabs.get_child(i)
	return null


# --- the ring and the marker ------------------------------------------------------------------

func _draw_ring() -> void:
	_draw_offscreen()
	if target == null or not is_instance_valid(target) or not target.is_visible_in_tree() or not card.visible:
		return
	var r := target.get_global_rect()
	r.position -= ring.get_global_rect().position
	var pulse := 0.5 + 0.5 * sin(_time * 5.0)
	for i in 3:
		var grow := 3.0 + i * 3.0 + pulse * 3.0
		var c := GOLD
		c.a = [0.95, 0.5, 0.25][i] * (0.6 + 0.4 * pulse)
		ring.draw_rect(r.grow(grow), c, false, 3.0 - i)
	# and an arrow from the left pointing at it: easy to see on the busy panel
	var bob := 8.0 * sin(_time * 4.0)
	var tip := Vector2(r.position.x - 10.0 - bob, r.get_center().y)
	var arrow := PackedVector2Array([tip, tip + Vector2(-24, -14), tip + Vector2(-24, -5), tip + Vector2(-50, -5),
			tip + Vector2(-50, 5), tip + Vector2(-24, 5), tip + Vector2(-24, 14)])
	ring.draw_colored_polygon(arrow, GOLD)
	arrow.append(tip)
	ring.draw_polyline(arrow, Color8(110, 70, 10), 1.5, true)


## The marker or the ringed ship outside the view: a gold arrow at the window's edge points
## the way ("Show me" goes there).
func _draw_offscreen() -> void:
	if not card.visible or folded():
		return
	var world = null
	if spot != null:
		var s: Array = main.world.buildings[spot[0]].size
		world = main.to_screen(Vector2(spot[1]) + Vector2(int(s[0]), int(s[1])) / 2.0 - Vector2(0.5, 0.5))
	elif ship_ring and ring_ship != null:
		world = main.to_screen(main.ships.ship_position(ring_ship))
	if world == null:
		return
	var at: Vector2 = main.get_viewport().get_canvas_transform() * world - ring.get_global_rect().position
	var view := Rect2(Vector2.ZERO, ring.size)
	if view.grow(-20).has_point(at):
		return
	var centre := view.get_center()
	var dir := (at - centre).normalized()
	var inner := view.grow(-60)
	# where the line from the middle leaves the inner rectangle
	var t := INF
	if dir.x != 0.0:
		t = minf(t, ((inner.end.x if dir.x > 0 else inner.position.x) - centre.x) / dir.x)
	if dir.y != 0.0:
		t = minf(t, ((inner.end.y if dir.y > 0 else inner.position.y) - centre.y) / dir.y)
	var tip := centre + dir * t + dir * (6.0 * sin(_time * 4.0))
	var side := Vector2(-dir.y, dir.x)
	var arrow := PackedVector2Array([tip, tip - dir * 26 + side * 16, tip - dir * 26 + side * 6, tip - dir * 54 + side * 6,
			tip - dir * 54 - side * 6, tip - dir * 26 - side * 6, tip - dir * 26 - side * 16])
	ring.draw_colored_polygon(arrow, GOLD)
	arrow.append(tip)
	ring.draw_polyline(arrow, Color8(110, 70, 10), 1.5, true)


func _draw_marker() -> void:
	if not card.visible:
		return
	var ship = ring_ship
	if ship_ring and ship != null and not ship.get("removed", false):
		var at: Vector2 = main.to_screen(main.ships.ship_position(ship))
		var pulse := 0.5 + 0.5 * sin(_time * 5.0)
		for i in 3:
			var c := GOLD
			c.a = [0.95, 0.5, 0.25][i] * (0.6 + 0.4 * pulse)
			var rx := 62.0 + i * 6.0 + pulse * 5.0
			var pts := PackedVector2Array()
			for k in 41:
				var a := TAU * k / 40.0
				pts.append(at + Vector2(cos(a) * rx, sin(a) * rx * 0.5))
			marker.draw_polyline(pts, c, 3.0 - i, true)
	if not way.is_empty():  # the path to draw: gold tiles, gently pulsing
		var fill := GOLD
		fill.a = 0.3 + 0.15 * sin(_time * 4.0)
		for c in way:
			var lo := Vector2(c) - Vector2(0.5, 0.5)
			var d: PackedVector2Array = main.ground_diamond(lo, lo + Vector2(1, 1))
			marker.draw_colored_polygon(d, fill)
			d.append(d[0])
			marker.draw_polyline(d, GOLD, 1.5, true)
	if spot == null:
		return
	var kind: String = spot[0]
	var o: Vector2i = spot[1]
	var s: Array = main.world.buildings[kind].size
	var lo := Vector2(o) - Vector2(0.5, 0.5)
	var d: PackedVector2Array = main.ground_diamond(lo, lo + Vector2(int(s[0]), int(s[1])))
	var fill := GOLD
	fill.a = 0.22
	marker.draw_colored_polygon(d, fill)
	var outline := d.duplicate()
	outline.append(d[0])
	marker.draw_polyline(outline, GOLD, 3.0, true)
	var bob := 8.0 * sin(_time * 4.0)
	var tip: Vector2 = d[0] + Vector2(0, -14 + bob)  # above the diamond's top corner
	marker.draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-15, -26), tip + Vector2(15, -26)]), GOLD)
	marker.draw_rect(Rect2(tip + Vector2(-5, -56), Vector2(10, 31)), GOLD)
	marker.draw_polyline(PackedVector2Array([tip, tip + Vector2(-15, -26), tip + Vector2(-5, -26), tip + Vector2(-5, -56),
			tip + Vector2(5, -56), tip + Vector2(5, -26), tip + Vector2(15, -26), tip]), Color8(110, 70, 10), 1.5, true)


## The marker for kind: kept while it can still be built there, else looked for again (at
## most once a second: a search tries many fields).
func _place_spot(kind: String) -> void:
	if kind == "":
		spot = null
		_spot_kind = ""
		return
	# (need_ship false: a far warehouse spot is still good while the ship sails there)
	if kind == _spot_kind and spot != null and main.can_build(kind, spot[1], 45, false, main.sim.me, null, false):
		return
	var key := _search_key(kind)
	var lost: bool = kind == _spot_kind and spot != null  # the field kept can no longer be built on
	if kind == _spot_kind and not lost and (_time - _spot_checked < 1.0 or _spot_key == key):  # (lost: at once)
		return  # nothing built or felled since: the same answer
	_spot_kind = kind
	_spot_checked = _time
	_spot_key = key
	var o = _find_spot(kind)
	spot = [kind, o] if o != null else null


var _far_spot = null  # Tutorial 2: the first warehouse's spot when no coast is within 40 tiles of the ship


## What a search for kind depends on: the warehouse's on where the ship is (it sails without
## changing the map); the fisherman's only on the island's buildings and paths (path searches
## to the fish are dear, and every felled tree would change change_id); the rest on change_id.
func _search_key(kind: String) -> String:
	var sim = main.sim
	if kind == "warehouse":
		var ship = _my_ship()
		if ship == null:
			return "none"
		var near: bool = sim.found_settlement_state(ship)[0]
		if sim.warehouse() != null and not near:  # the second island: found once, from the first warehouse
			return "far %d" % sim.settlements.size()  # (change_id would change with every felled tree)
		return "%s %s" % [sim.ship_cell(ship), near]
	if kind == "fisherman" and sim.warehouse() != null:
		var wh = sim.warehouse()
		return "%d %d" % [sim.island_change(int(sim.island_of.get(wh.origin, -1))), _mine("fisherman").size()]
	return str(sim.change_id)


func _find_spot(kind: String):
	_need_way = []
	if kind in ["lumberjack", "hunter", "fisherman", "storagetent", "weaver", "mainsquare", "boatbuilder"] \
			and main.sim.warehouse() != null:
		# only where a path can join it (to the workplace the storage tent is for; else a store)
		_need_way = [_store_for] if kind == "storagetent" and _store_for != null else _mine("warehouse") + _mine("storagetent")
	var o = _find_spot_for(kind)
	_need_way = []
	return o


func _find_spot_for(kind: String):
	var sim = main.sim
	var wh = sim.warehouse()
	if wh == null and kind != "warehouse":
		return null
	match kind:
		"warehouse":
			var ship = _my_ship()
			if ship == null:
				return null
			var cell: Vector2i = sim.ship_cell(ship)
			if sim.found_settlement_state(ship)[0]:  # near enough: a spot the ship can build on
				var o = _ring_search(kind, cell, 0, 12, func(_o): return true, true)
				if o != null:
					return o
			if wh != null:  # another island (can_build refuses the settled one), nearest the first
				var far = _ring_search(kind, wh.origin, 6, 70, func(_o): return true, false, 2)
				if far == null:  # (a warehouse at the far end of its island)
					far = _ring_search(kind, wh.origin, 70, 200, func(_o): return true, false, 2)
				return far
			var o = _ring_search(kind, cell, 0, 40, func(_o): return true, false)
			if o != null:
				return o
			# the ship starts far out at sea: the nearest coast further off, kept while it sails
			# there (searched again only when it no longer fits)
			if _far_spot == null or not main.can_build(kind, _far_spot, 45, false, sim.me, null, false):
				_far_spot = _ring_search(kind, cell, 40, 250, func(_o): return true, false, 2)
			return _far_spot
		"lumberjack":  # deep in the forest: the most trees in its small reach no other lumberjack has
			_tree_sums(wh.origin, 22 + 6, true)
			return _best(kind, wh.origin, 22, func(o):
				var n := _count_reach(o, kind)
				return null if n < 10 else -float(n) + 0.6 * _dist(o, wh.origin), true)
		"hunter":  # at the forest's edge: many trees in reach, none under it
			_tree_sums(wh.origin, 22 + 13, false)
			var others := not _mine("hunter").is_empty()
			return _best(kind, wh.origin, 22, func(o):
				var n := _count_reach(o, kind)
				if n < 12:
					return null
				var game := _fresh_game(o) if others else 0  # (another hunter: only game he does not reach)
				if others and game < 2:
					return null
				return -minf(n, 60) - 4.0 * game + _dist(o, wh.origin))
		"fisherman":  # the nearest coast with fish, no trees cut
			var fish: Array = sim.buildings.filter(func(f): return f.kind == "fishdeposit" and _dist(f.origin, wh.origin) < 45)
			var taken := {}  # fish grounds another fisherman takes already: no more fish for a new one
			for m in _mine("fisherman"):
				for f in fish:
					if sim.rects_distance2(m, f) <= 256:
						taken[f.origin] = true
			var near_fish := func(o):  # two fish grounds of its own in the hut's reach (before the dear path search)
				var probe := {"kind": "fisherman", "origin": o}
				return fish.filter(func(f): return not taken.has(f.origin) and sim.rects_distance2(probe, f) <= 256).size() >= 2 \
					and (_need_way.is_empty() or _way_possible(o, kind, _need_way))
			var o = _ring_search(kind, wh.origin, 0, 25, func(o): return _trees_under(o, kind) == 0 and near_fish.call(o) and main.cmd.boat_reaches_fish(o))
			return o if o != null else _ring_search(kind, wh.origin, 0, 25, func(o): return near_fish.call(o) and main.cmd.boat_reaches_fish(o))
		"mainsquare":  # open land some way from the warehouse, room round it for tents: land on
			# most sides (not a spit of land in the sea), open land best, forest (cut for the
			# houses) counts a little less
			var first = _first("mainsquare")
			if first != null:  # a second one (no room left round the first): further off
				return _second_square(first)
			_land_sums(wh.origin, 20 + 11, true)
			var land := _sums
			_land_sums(wh.origin, 20 + 11)
			var free_sums := _sums
			var area := (_size(kind).x + 10) * (_size(kind).y + 10)
			# away from the workplaces (and the warehouse): their land stays theirs, the
			# square's for the houses
			var works: Array = main.sim.buildings.filter(func(b): return b.kind != "tree" \
					and main.sim.building_owner(b) == main.sim.me)
			return _best(kind, wh.origin, 20, func(o):
				if _dist(o, wh.origin) < 6.0:
					return null
				_sums = land
				var all := _free_land(o, kind, 5)
				_sums = free_sums
				var free := _free_land(o, kind, 5)
				if all < area * 0.8:  # (beach and sea do not count: no tents there)
					return null
				var near_works := 0.0
				var probe := {"origin": o, "kind": kind, "rot": 45}
				for b in works:
					var d := sqrt(float(main.sim.rects_distance2(probe, b)))
					if d < SQUARE_CLEAR:
						near_works += (SQUARE_CLEAR - d) * 8.0
				return -(free + 0.6 * (all - free)) + 2.0 * absf(_dist(o, wh.origin) - 10.0) + near_works)
		"lookout":
			return _lookout_spot()
		"tent":
			return _tent_spot(false)
		"pavilion":  # among the tents, beside a path; another one: where tents would fit but
			# no pavilion reaches (no room left round the square)
			var lone = _unserved_square()
			if lone != null and not _mine("pavilion").is_empty():  # beside the second square
				var mid: Vector2i = lone.origin + _size("mainsquare") / 2
				return _best(kind, mid, 10, func(o):
					return _dist(o, mid) + (0.0 if _touches_way(o, kind) else 8.0))
			if not _mine("pavilion").is_empty():
				var open = _tent_spot(true)
				if open == null:
					return null
				# as near the town as it can stand while its reach still takes in that land
				var town = _middle("tent")
				var mid: Vector2i = town if town != null else open
				var tent_at := {"origin": open, "kind": "tent", "rot": 45}
				var reach := int(main.world.buildings.tent.radius)
				return _best(kind, open, 12, func(o):
					if main.sim.rects_distance2({"origin": o, "kind": kind, "rot": 45}, tent_at) > reach * reach:
						return null
					return _dist(o, mid) + (0.0 if _touches_way(o, kind) else 8.0))
			var at = _middle("tent")
			if at == null:
				return null
			# among the tents: nearness counts most; a tree under it costs a little (it is felled),
			# so that a wooded town does not push the pavilion out to the open land far off
			return _best(kind, at, 12, func(o):
				return 2.0 * _dist(o, at) + 1.0 * _trees_under(o, kind) + (0.0 if _touches_way(o, kind) else 6.0), true)
		"boatbuilder":  # on the coast near the warehouse, within the reach of its collector
			var r: int = int(main.world.buildings.boatbuilder.radius)
			var near := func(o): return main.sim.rects_distance2({"kind": kind, "origin": o, "rot": 45}, wh) <= r * r
			var o = _ring_search(kind, wh.origin, 0, 16, func(o): return _trees_under(o, kind) == 0 and near.call(o))
			return o if o != null else _ring_search(kind, wh.origin, 0, 16, near)
		"signalfire":
			var o = _ring_search(kind, wh.origin, 0, 12, func(o): return _trees_under(o, kind) == 0)
			return o if o != null else _ring_search(kind, wh.origin, 0, 12)
		"farm":  # free land all round for the fields, away from the forest
			var sq = _first("mainsquare")
			var near: Vector2i = sq.origin if sq != null else wh.origin
			_land_sums(near, 22 + 8)
			return _best(kind, near, 22, func(o):
				var free := _free_land(o, kind, 4)
				return -free + 0.5 * _dist(o, near))
		"pasture":  # in the farm's reach
			var farm = _first("farm")
			if farm == null:
				return null
			return _best(kind, farm.origin, 8, func(o):
				return null if not _in_range(o, "farm", farm, true) else _dist(o, farm.origin))
		"storagetent":
			if _store_for != null:  # by a workplace out of the carriers' reach
				var b: Dictionary = _store_for
				var at: Vector2i = b.origin
				return _best(kind, at, 10, func(o):
					return _dist(o, at) + (0.0 if _touches_way(o, kind) else 6.0) + _town_cost(o))
			var farm = _first("farm")
			var near: Vector2i = farm.origin if farm != null else wh.origin
			if farm == null:
				return _best(kind, near, 14, func(o): return _dist(o, near) + (0.0 if _touches_way(o, kind) else 6.0))
			# a few tiles off the farm, out of the land its fields need (its reach + 1): not
			# against its wall, which looks as if it had to stand there
			var keep := int(main.world.buildings.farm.radius) + 1
			return _best(kind, near, 14, func(o):
				var d := sqrt(float(main.sim.rects_distance2({"origin": o, "kind": kind, "rot": 45}, farm)))
				if d <= keep:
					return null
				return absf(d - (keep + 2)) + (0.0 if _touches_way(o, kind) else 6.0) + _town_cost(o))
		"weaver":
			var store = _first("storagetent")
			var near: Vector2i = store.origin if store != null else wh.origin
			return _best(kind, near, 14, func(o): return _dist(o, near) + (0.0 if _touches_way(o, kind) else 6.0) + _town_cost(o))
	return null


## A second main square when the first has no room left for tents: on open land in the
## settlement, so far from the first that most of its tents' land is new.
func _second_square(first: Dictionary):
	var kind := "mainsquare"
	var centre: Vector2i = first.origin
	_land_sums(centre, 26 + 11, true)
	var land := _sums
	_land_sums(centre, 26 + 11)
	var free_sums := _sums
	var area := (_size(kind).x + 10) * (_size(kind).y + 10)
	return _best(kind, centre, 26, func(o):
		var d := _dist(o, first.origin)
		if d < 14.0:
			return null
		_sums = land
		var all := _free_land(o, kind, 5)
		_sums = free_sums
		var free := _free_land(o, kind, 5)
		if all < area * 0.8:
			return null
		return -(free + 0.6 * (all - free)) + 1.5 * absf(d - 16.0) + (0.0 if _touches_way(o, kind) else 6.0))


## No room for tents: "menu:pavilion" (another pavilion opens land round the square),
## "menu:mainsquare" (a second square) or "" (neither fits).
func _no_room_aim() -> String:
	_tent_room()
	return _no_room

## A new tent's place: in a main square's (and a pavilion's) reach, on a path that leads to
## the square: a tent there gets its goods at once; next to the other tents.
## any_pavilion: ignore the pavilions' reach (where another pavilion would make room).
func _tent_spot(any_pavilion: bool):
	var pavs := [] if any_pavilion else _mine("pavilion")
	var squares := _mine("mainsquare")
	for sq in squares:
		if not any_pavilion and squares.size() > 1 and not _served(sq):
			continue  # a second square: its pavilion first, then the tents round it
		var o = _tent_spot_at(sq, pavs)
		if o != null:
			return o
	return null


## The cells along the main square's sides (not its corners) a path can join it at: paths
## there or free land.
func _square_ring(sq: Dictionary) -> Dictionary:
	var size := _size("mainsquare")
	var out := {}
	var o: Vector2i = sq.origin
	for x in range(o.x, o.x + size.x):
		for c in [Vector2i(x, o.y - 1), Vector2i(x, o.y + size.y)]:
			if main.sim.roads.has(c) or main.sim.path_cells.has(c) or main._road_ok(c):
				out[c] = true
	for y in range(o.y, o.y + size.y):
		for c in [Vector2i(o.x - 1, y), Vector2i(o.x + size.x, y)]:
			if main.sim.roads.has(c) or main.sim.path_cells.has(c) or main._road_ok(c):
				out[c] = true
	return out


## How many of those cells stay open with kind at o (it covers free land; paths it cannot).
func _ring_left(ring: Dictionary, o: Vector2i, kind: String) -> int:
	var size := _size(kind)
	var n := ring.size()
	for c in ring:
		if c.x >= o.x and c.y >= o.y and c.x < o.x + size.x and c.y < o.y + size.y:
			n -= 1
	return n


## Workshops keep off the land round the main square (the tents' land): a cost for each
## tile nearer to its middle than TOWN_RADIUS.
func _town_cost(o: Vector2i) -> float:
	var cost := 0.0
	for sq in _mine("mainsquare"):
		var mid: Vector2i = sq.origin + _size("mainsquare") / 2
		cost += 1.5 * maxf(0.0, TOWN_RADIUS - _dist(o, mid))
	return cost


## The player's workplaces whose goods no store fetches: no store whose carriers reach it
## (its radius) with a path between them.
func _uncollected(p: int) -> Array:
	var out := []
	for kind in WORKPLACES:
		if p <= int(WORKPLACES[kind]):
			continue
		for b in _mine(kind):
			if not _stores_reaching(b).any(func(s): return main.scenario._reaches(b, _cells_of(s))):
				out.append(b)
	return out


## The warehouses and storage tents whose carriers reach b (their radius).
func _stores_reaching(b: Dictionary) -> Array:
	var out := []
	for k in ["warehouse", "storagetent"]:
		var r := int(main.world.buildings[k].radius)
		for s in _mine(k):
			if main.sim.rects_distance2(s, b) <= r * r:
				out.append(s)
	return out


func _cells_of(b: Dictionary) -> Dictionary:
	var cells := {}
	for c in main.sim.cells_of(b):
		cells[c] = true
	return cells


## A kind was built in the last SETTLE_SECONDS (its count went up): wait before asking again.
func _just_built(kind: String) -> bool:
	var n := _mine(kind).size()
	var now: int = main.sim.tick
	if n > int(_counts.get(kind, n)):
		_built_at[kind] = now
	_counts[kind] = n
	return now - int(_built_at.get(kind, -1000000)) < SETTLE_SECONDS * 16


## What helps when food runs short: "fisherman" (fish no other fisherman takes, a path can
## reach it), "hunter" (game no other hunter reaches), else "buy" (the trader).
func _food_fix() -> String:
	var key := "%d %d" % [main.sim.change_id, main.sim.tick / (60 * 16)]  # (game moves: once a minute)
	if key == _food_key:
		return _food_answer
	_food_key = key
	_food_answer = "buy"
	if _find_spot("fisherman") != null:
		_food_answer = "fisherman"
	elif _find_spot("hunter") != null:
		_food_answer = "hunter"
	return _food_answer


## Wild animals near a hunter at o that no hunter of the player reaches.
func _fresh_game(o: Vector2i) -> int:
	var r := int(main.world.buildings.hunter.radius)
	var probe := {"kind": "hunter", "origin": o}
	var hunters := _mine("hunter")
	var n := 0
	for a in main.sim.animals.list:
		var at := {"kind": "tree", "origin": a.cell}
		if main.sim.rects_distance2(probe, at) > r * r:
			continue
		if hunters.any(func(h): return main.sim.rects_distance2(h, at) <= r * r):
			continue
		n += 1
	return n


## A buy slot of a settlement buys res up to `limit` or more.
func _buying(res: String, limit: int) -> bool:
	for st in main.scenario._settlements():
		for s in st.trade.slots:
			if s != null and str(s.res) == res and not bool(s.selling) and int(s.limit) >= limit:
				return true
	return false


# --- paths the card asks for: where they can go, and the tiles to show --------------------------

## The land a path can join to b: every tile reached from beside b across land where a path
## can be built (or lies), the player's main squares crossed; {cell: [previous, new tiles]}:
## the fewest tiles still to build from b to there (paths and squares cost nothing).
func _flood(b: Dictionary) -> Dictionary:
	var stamp := "%d %d" % [main.sim.change_id, main.roads.size()]
	if stamp != _floods_key:
		_floods.clear()
		_floods_key = stamp
	var key := "%s %s" % [b.kind, b.origin]
	if _floods.has(key):
		return _floods[key]
	var seen := {}
	var free := func(c): return main.roads.has(c) or main._square_tile(c)
	var buckets := [[]]  # by new tiles (0-1 steps: a bucket per count)
	for c in main.cmd.neighbours(b):
		if main._road_buildable(c) or main._square_tile(c):
			var cost := 0 if free.call(c) else 1
			if not seen.has(c) or int(seen[c][1]) > cost:
				seen[c] = [null, cost]
				while buckets.size() <= cost:
					buckets.append([])
				buckets[cost].append(c)
	var k := 0
	while k < buckets.size():
		var i := 0
		while i < buckets[k].size():
			var c: Vector2i = buckets[k][i]
			i += 1
			if int(seen[c][1]) != k or absi(c.x - b.origin.x) > 45 or absi(c.y - b.origin.y) > 45:
				continue
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var n: Vector2i = c + d
				if not ((main._road_ok(n) and main._road_buildable(n)) or main._square_tile(n)):
					continue
				var cost: int = k + (0 if free.call(n) else 1)
				if seen.has(n) and int(seen[n][1]) <= cost:
					continue
				seen[n] = [c, cost]
				while buckets.size() <= cost:
					buckets.append([])
				buckets[cost].append(n)
		k += 1
	_floods[key] = seen
	return seen


## The tiles round kind at o (a path beside it joins it).
func _rim(o: Vector2i, kind: String) -> Array:
	var s := _size(kind)
	var out := []
	for x in range(o.x - 1, o.x + s.x + 1):
		for y in range(o.y - 1, o.y + s.y + 1):
			var inside := x >= o.x and x < o.x + s.x and y >= o.y and y < o.y + s.y
			var corner := (x == o.x - 1 or x == o.x + s.x) and (y == o.y - 1 or y == o.y + s.y)
			if not inside and not corner:
				out.append(Vector2i(x, y))
	return out


## A path can join kind at o to one of the buildings.
func _way_possible(o: Vector2i, kind: String, to: Array) -> bool:
	var rim := _rim(o, kind)
	for b in to:
		var f := _flood(b)
		for c in rim:
			if f.has(c):
				return true
	return false


## Of the buildings, the nearest a path can join b to (null: none).
func _nearest_joinable(b: Dictionary, among: Array):
	var best = null
	var steps := 1 << 30
	for t in among:
		var f := _flood(t)
		for c in main.cmd.neighbours(b):
			if f.has(c) and int(f[c][1]) < steps:
				steps = int(f[c][1])
				best = t
	return best


## The path still to build between b and to: from beside b to the nearest path already
## joined to `to` (or to `to` itself), drawn as the player's drag between those two tiles
## draws it; the tiles still without a path (and off the main squares).
func _way_cells(b: Dictionary, to: Dictionary) -> Array:
	var f := _flood(to)
	var start = null
	for c in main.cmd.neighbours(b):
		if f.has(c) and (start == null or int(f[c][1]) < int(f[start][1])):
			start = c
	if start == null:
		return []
	var chain := []  # back along the fewest new tiles, to where the joined paths begin
	var c = start
	while c != null:
		chain.append(c)
		if int(f[c][1]) == 0:
			break
		c = f[c][0]
	var end: Vector2i = chain[-1]
	var path: Array = main.road_path_between(start, end, true)
	var cells := chain if path.is_empty() or path.size() > chain.size() + 4 else path
	return cells.filter(func(x): return not main.roads.has(x) and not main._square_tile(x))


## The path a row asks for: the first building of the task's kinds not yet joined to its goal.
func _row_way(p: int) -> Array:
	var links: Dictionary = SEA_TRAIL_LINKS if sea else TRAIL_LINKS
	for pair in links.get(p, []):
		for b in _mine(pair[0]):
			var goals: Array = (_stores_reaching(b) if not _stores_reaching(b).is_empty() else _mine("warehouse") + _mine("storagetent")) \
					if pair[1] == "store" else _mine(pair[1])
			if goals.any(func(g): return main.scenario._reaches(b, _cells_of(g))):
				continue
			var to = _nearest_joinable(b, goals)
			if to != null:
				return _way_cells(b, to)
	return []


## Food runs short (hysteresis: short below FOOD_SHORT, enough again from FOOD_OK).
func _food_short() -> bool:
	var food := _stored_any("5")
	if food < FOOD_SHORT:
		_hungry = true
	elif food >= FOOD_OK:
		_hungry = false
	return _hungry


## A pavilion stands near the square (its tents are reached by both).
func _served(sq: Dictionary) -> bool:
	var r := int(main.world.buildings.tent.radius) - 4
	return _mine("pavilion").any(func(pv): return main.sim.rects_distance2(pv, sq) <= r * r)


## A main square without a pavilion near it (null: none).
func _unserved_square():
	var squares := _mine("mainsquare")
	if squares.size() < 2:
		return null
	for sq in squares:
		if not _served(sq):
			return sq
	return null


func _tent_spot_at(sq: Dictionary, pavs: Array):
	var kind := "tent"
	var ways := _ways_to(sq)
	var near = _middle("tent")
	var centre: Vector2i = near if near != null else sq.origin
	_tree_sums(sq.origin, 14 + 4, false)
	var open := _square_ring(sq)
	var banned: Dictionary = _tent_banned.get(sq.id, {})
	if str(banned.get("key", "")) != str(main.sim.change_id):
		banned = {"key": str(main.sim.change_id)}
		_tent_banned[sq.id] = banned
	var reach := func(o):  # (and the square keeps sides a path can still reach it from)
		return not banned.has(o) and not _in_forest_of_lumberjack(o, kind) and _in_range(o, kind, sq) and (pavs.is_empty() or pavs.any(func(pv): return _in_range(o, kind, pv))) \
				and _ring_left(open, o, kind) >= SQUARE_OPEN
	var middle: Vector2i = sq.origin + _size("mainsquare") / 2
	var land := _path_land(sq)
	for tries in 12:  # a place that would wall the square in (no way out to free land left): the next one
		var o = _best(kind, sq.origin, 14, func(o):
			if not reach.call(o) or not _touches(o, kind, ways):
				return null
			return _dist(o, middle) + 0.5 * _dist(o, centre) + 2.0 * _count_reach(o, kind, 1))
		if o == null:
			o = _best(kind, sq.origin, 14, func(o):  # no such place: beside any path (then a path to it)
				if not reach.call(o) or not _touches(o, kind, land):  # (and room left for that path)
					return null
				return _dist(o, sq.origin) + (0.0 if _touches_way(o, kind) else 6.0) + 2.0 * _count_reach(o, kind, 1))
		if o == null or (_way_possible(o, kind, [sq]) and _keeps_way_out(sq, o, kind, land.size())):
			return o  # (a path from the square can reach it, and it leaves the square a way out)
		banned[o] = true
	return null


## The lookout's field: on the player's land near its edge, where it claims the most free land
## (land of no settlement on the island), that near the town counting twice.
func _lookout_spot():
	var sim = main.sim
	var wh = sim.warehouse()
	var sq = _first("mainsquare")
	var mid: Vector2i = (sq.origin + _size("mainsquare") / 2) if sq != null else wh.origin
	var island = sim.island_of.get(wh.origin)
	var free := {}  # unclaimed land of the island round the town
	for x in range(mid.x - 40, mid.x + 41):
		for y in range(mid.y - 40, mid.y + 41):
			var c := Vector2i(x, y)
			if main._land(c) and sim.island_of.get(c) == island and sim.settlement_at(c) == null:
				free[c] = 2 if _dist(c, mid) <= TOWN_RADIUS else 1
	if free.is_empty():
		return null
	var r := int(main.world.buildings.lookout.radius)
	var near_edge := func(o: Vector2i) -> bool:  # unclaimed land within 4 tiles: at the edge
		for dx in range(-4, 6):
			for dy in range(-4, 6):
				if free.has(o + Vector2i(dx, dy)):
					return true
		return false
	return _best("lookout", mid, 26, func(o):
		if not near_edge.call(o):
			return null
		if sq != null and main.sim.rects_distance2({"origin": o, "kind": "lookout", "rot": 45}, sq) < 36:
			return null  # (not on the square's sides: they are for the tents and their paths)
		var probe := {"origin": o, "kind": "lookout", "rot": 45}
		var gain := 0
		for dx in range(-r, r + 2, 2):  # (every other tile: enough to compare)
			for dy in range(-r, r + 2, 2):
				var c: Vector2i = o + Vector2i(dx, dy)
				if free.has(c) and sim.rects_distance2(probe, {"origin": c, "kind": "tree", "rot": 45}) <= r * r:
					gain += int(free[c])
		if gain < 6:
			return null
		return -float(gain) + 0.3 * _dist(o, mid))


## Unclaimed land a tent there would be in the main square's (and a pavilion's) reach.
func _unclaimed_by_square() -> int:
	var sim = main.sim
	var sq = _first("mainsquare")
	if sq == null:
		return 0
	var pavs := _mine("pavilion")
	var island = sim.island_of.get(sq.origin)
	var n := 0
	for x in range(sq.origin.x - 14, sq.origin.x + 20):
		for y in range(sq.origin.y - 14, sq.origin.y + 20):
			var c := Vector2i(x, y)
			if not main._land(c) or sim.island_of.get(c) != island or sim.settlement_at(c) != null:
				continue
			if _in_range(c, "tent", sq) and (pavs.is_empty() or pavs.any(func(pv): return _in_range(c, "tent", pv))):
				n += 1
	return n


## kind at o would stand among a lumberjack's trees (his reach and a tile more): it would fell
## them or take their land.
func _in_forest_of_lumberjack(o: Vector2i, kind: String) -> bool:
	var r := int(main.world.buildings.lumberjack.radius) + 1
	var probe := {"origin": o, "kind": kind, "rot": 45}
	for l in _mine("lumberjack"):
		if main.sim.rects_distance2(probe, l) <= r * r:
			return true
	return false


## The square's path land (paths and free land a path from it reaches) stays open with kind
## at o: it loses no more than the building's own tiles and a few beside them.
func _keeps_way_out(sq: Dictionary, o: Vector2i, kind: String, before: int) -> bool:
	var s := _size(kind)
	var blocked := {}
	for x in range(o.x, o.x + s.x):
		for y in range(o.y, o.y + s.y):
			blocked[Vector2i(x, y)] = true
	return _land_from(sq, blocked).size() >= before - s.x * s.y - 10


## _path_land with some tiles taken (a building planned there, or freed: a house torn down).
func _land_from(b: Dictionary, blocked: Dictionary, freed := {}) -> Dictionary:
	var seen := {}
	var queue := []
	for c in main.sim.cells_of(b):
		seen[c] = true
		queue.append(c)
	var i := 0
	while i < queue.size():
		var c: Vector2i = queue[i]
		i += 1
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if seen.has(n) or blocked.has(n) or absi(n.x - b.origin.x) + absi(n.y - b.origin.y) > 18:
				continue
			if freed.has(n) or main.sim.roads.has(n) or main.sim.path_cells.has(n) or main._road_ok(n):
				seen[n] = true
				queue.append(n)
	return seen


## Houses wall the main square in: the house whose place, torn down, opens the most land a
## path from the square then reaches (null: none opens much).
func _house_in_the_way():
	var sq = _first("mainsquare")
	if sq == null:
		return null
	var land := _path_land(sq)
	var best = null
	var gain := 40  # (a house's place alone, or a little more: not worth a house)
	for h in _mine("tent"):
		var cells := _cells_of(h)
		var next_to := false
		for c in cells:
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if land.has(c + d):
					next_to = true
		if not next_to:
			continue
		var n := _land_from(sq, {}, cells).size() - land.size()
		if n > gain:
			gain = n
			best = h
	return best


## The best place for kind round near: every spot in the player's settlement is scored by
## score(origin) (lower is better, null: not there); trees under it cost (building there
## fells them) unless trees_ok.
func _best(kind: String, near: Vector2i, max_r: int, score: Callable, trees_ok := false):
	var best = null
	var best_score := INF
	var sim = main.sim
	for dx in range(-max_r, max_r + 1):
		for dy in range(-max_r, max_r + 1):
			var o: Vector2i = near + Vector2i(dx, dy)
			var st = sim.settlement_at(o)
			if st == null or str(st.owner) != sim.me:
				continue
			var sc = score.call(o)
			if sc == null:
				continue
			if not trees_ok:
				sc = float(sc) + 4.0 * _trees_under(o, kind)
			if float(sc) >= best_score:
				continue
			if not _need_way.is_empty() and not _way_possible(o, kind, _need_way):
				continue
			if main.can_build(kind, o, 45, false):
				best = o
				best_score = float(sc)
	return best


func _size(kind: String) -> Vector2i:
	var s: Array = main.world.buildings[kind].size
	return Vector2i(int(s[0]), int(s[1]))


func _dist(a: Vector2i, b: Vector2i) -> float:
	return Vector2(a).distance_to(Vector2(b))


func _trees_under(o: Vector2i, kind: String) -> int:
	var n := 0
	var s := _size(kind)
	for x in s.x:
		for y in s.y:
			if main.trees_at.has(o + Vector2i(x, y)):
				n += 1
	return n


## Trees within reach of kind at o (its radius, or r), not under it, in the player's settlement.
func _trees_in_reach(o: Vector2i, kind: String, r := -1) -> int:
	if r < 0:
		r = int(main.world.buildings[kind].get("radius", 3))
	var sim = main.sim
	var s := _size(kind)
	var me := {"origin": o, "kind": kind, "rot": 45}
	var n := 0
	for t in sim.trees_near(o + s / 2, r + maxi(s.x, s.y)):
		var c: Vector2i = t.origin
		if c.x >= o.x and c.y >= o.y and c.x < o.x + s.x and c.y < o.y + s.y:
			continue
		if sim.rects_distance2(me, t) > r * r:
			continue
		var st = sim.settlement_at(c)
		if st == null or str(st.owner) != sim.me:
			continue
		n += 1
	return n


## Sums the player's trees round center (half: the square's half width; skip_reached: not
## those an existing lumberjack reaches) for _count_reach.
func _tree_sums(center: Vector2i, half: int, skip_reached: bool) -> void:
	var sim = main.sim
	var reached := {}
	if skip_reached:
		for l in _mine("lumberjack"):
			for t in sim.trees_near(l.origin + Vector2i(1, 1), 6):
				if sim.rects_distance2(l, t) <= 9:
					reached[t.origin] = true
	_sums = _summed(center, half, func(c):
		if not main.trees_at.has(c) or reached.has(c):
			return false
		var st = sim.settlement_at(c)
		return st != null and str(st.owner) == sim.me)


## Free land (no tree, building or path) of a settlement round center, summed for _count.
func _land_sums(center: Vector2i, half: int, trees_ok := false) -> void:
	_sums = _summed(center, half, func(c):
		return main._land(c) and (not main.occupied.has(c) or (trees_ok and main.trees_at.has(c))) \
				and not main.roads.has(c) and main.sim.settlement_at(c) != null)


## Prefix sums of the cells where yes(cell) round center (a square of half width half).
func _summed(center: Vector2i, half: int, yes: Callable) -> Dictionary:
	var x0 := center.x - half
	var y0 := center.y - half
	var w := 2 * half + 2
	var sum := PackedInt32Array()
	sum.resize(w * w)
	for y in range(1, w):
		var row := 0
		for x in range(1, w):
			if yes.call(Vector2i(x0 + x - 1, y0 + y - 1)):
				row += 1
			sum[y * w + x] = sum[(y - 1) * w + x] + row
	return {"x0": x0, "y0": y0, "w": w, "sum": sum}


## The summed cells in a..b (inclusive), clipped to the summed square.
func _count(a: Vector2i, b: Vector2i) -> int:
	var w: int = _sums.w
	var ax := clampi(a.x - _sums.x0, 0, w - 1)
	var ay := clampi(a.y - _sums.y0, 0, w - 1)
	var bx := clampi(b.x - _sums.x0 + 1, 0, w - 1)
	var by := clampi(b.y - _sums.y0 + 1, 0, w - 1)
	if bx <= ax or by <= ay:
		return 0
	var sum: PackedInt32Array = _sums.sum
	return sum[by * w + bx] - sum[ay * w + bx] - sum[by * w + ax] + sum[ay * w + ax]


## Trees in reach of kind at o (a square of its radius, or r, round it; not under it).
func _count_reach(o: Vector2i, kind: String, r := -1) -> int:
	if r < 0:
		r = int(main.world.buildings[kind].get("radius", 3))
	var s := _size(kind)
	return _count(o - Vector2i(r, r), o + s - Vector2i(1, 1) + Vector2i(r, r)) - _count(o, o + s - Vector2i(1, 1))


## Free land in a margin round kind at o (after _land_sums).
func _free_land(o: Vector2i, kind: String, margin: int) -> int:
	return _count(o - Vector2i(margin, margin), o + _size(kind) - Vector2i(1, 1) + Vector2i(margin, margin))


## A path or the main square touches kind at o (it can be connected at once).
## The path cells that lead to the square b (and its own cells): a tent beside one is connected.
func _ways_to(b: Dictionary) -> Dictionary:
	var key := "%s %d" % [str(main.sim.change_id), int(b.id)]
	if _ways_key == key:
		return _ways
	var seen := {}
	var queue := []
	for c in main.sim.cells_of(b):
		seen[c] = true
		queue.append(c)
	var i := 0
	while i < queue.size():
		var c: Vector2i = queue[i]
		i += 1
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if not seen.has(n) and (main.sim.roads.has(n) or main.sim.path_cells.has(n)):
				seen[n] = true
				queue.append(n)
	_ways_key = key
	_ways = seen
	return seen


## The cells a path could join the building from: its paths and the free land they and it
## reach (within 18 tiles).
func _path_land(b: Dictionary) -> Dictionary:
	var key := "%s %d" % [str(main.sim.change_id), int(b.id)]
	if _land_key == key:
		return _land
	var seen := {}
	var queue := []
	for c in main.sim.cells_of(b):
		seen[c] = true
		queue.append(c)
	var i := 0
	while i < queue.size():
		var c: Vector2i = queue[i]
		i += 1
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if seen.has(n) or absi(n.x - b.origin.x) + absi(n.y - b.origin.y) > 18:
				continue
			if main.sim.roads.has(n) or main.sim.path_cells.has(n) or main._road_ok(n):
				seen[n] = true
				queue.append(n)
	_land_key = key
	_land = seen
	return seen


func _touches(o: Vector2i, kind: String, cells: Dictionary) -> bool:
	var s := _size(kind)
	for x in range(o.x, o.x + s.x):  # beside it, not across a corner (paths join at the sides)
		for y in [o.y - 1, o.y + s.y]:
			if cells.has(Vector2i(x, y)):
				return true
	for y in range(o.y, o.y + s.y):
		for x in [o.x - 1, o.x + s.x]:
			if cells.has(Vector2i(x, y)):
				return true
	return false


func _touches_way(o: Vector2i, kind: String) -> bool:
	var s := _size(kind)
	for x in range(o.x - 1, o.x + s.x + 1):
		for y in range(o.y - 1, o.y + s.y + 1):
			var c := Vector2i(x, y)
			if main.roads.has(c):
				return true
			var b = main.occupied.get(c)
			if b is Dictionary and str(b.get("kind", "")) == "mainsquare":
				return true
	return false


## The middle of the player's buildings of kind (null: none).
func _middle(kind: String):
	var l := _mine(kind)
	if l.is_empty():
		return null
	var sum := Vector2.ZERO
	for b in l:
		sum += Vector2(b.origin)
	return Vector2i((sum / l.size()).round())


func _ring_search(kind: String, near: Vector2i, min_r: int, max_r: int, ok := Callable(), need_ship := true, step := 1):
	for r in range(min_r, max_r, step):
		for dx in range(-r, r + 1, step):
			for dy in range(-r, r + 1, step):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var o: Vector2i = near + Vector2i(dx, dy)
				if main.can_build(kind, o, 45, false, main.sim.me, null, need_ship) and (not ok.is_valid() or ok.call(o)):
					return o
	return null


## Building b within the reach of kind at o (of b's reach round o: reverse).
func _in_range(o: Vector2i, kind: String, b: Dictionary, reverse := false) -> bool:
	var r := int(main.world.buildings[kind].get("radius", 10))
	var probe := {"origin": o, "kind": "pasture" if reverse else kind, "rot": 45}
	return main.sim.rects_distance2(probe, b) <= r * r


# --- buttons ----------------------------------------------------------------------------------

func _show_me() -> void:
	var at = null
	if ship_ring and ring_ship != null:  # a row about a ship: the ship
		at = main.ships.ship_position(ring_ship)
	elif spot != null:
		var s: Array = main.world.buildings[spot[0]].size
		at = Vector2(spot[1]) + Vector2(int(s[0]), int(s[1])) / 2.0 - Vector2(0.5, 0.5)
	elif task == 37 and main.sim.warehouse() != null:
		at = Vector2(main.sim.warehouse().origin)
	elif task == 43 and _first("mainsquare") != null:
		at = Vector2(_first("mainsquare").origin)
	elif main.sim.warehouse() != null:
		at = Vector2(main.sim.warehouse().origin)
	if at != null:
		main.camera.position = main.to_screen(at)


func _more() -> void:
	main.logbook.open("logbook")


func _fold() -> void:
	main.scenario.vars[FOLDED] = not folded()
	_update()


# --- the tasks --------------------------------------------------------------------------------

func _mine(kind: String) -> Array:
	return main.sim.of_kind(kind).filter(func(b): return not b.get("removed", false) and main.sim.building_owner(b) == main.sim.me)


func _first(kind: String):
	var l := _mine(kind)
	if kind == "boatbuilder":  # one whose collector reaches a warehouse first
		for b in l:
			if main.scenario.supplied_one(b):
				return b
	return l[0] if not l.is_empty() else null


## The player's ship the rows mean: the selected one, else the one with the most boards on board
## (Tutorial 2 founds the second settlement from it), else the first.
func _my_ship():
	if main.selected is Dictionary and main.selected.has("ticks") and str(main.selected.get("owner", "")) == main.sim.me \
			and not main.selected.get("removed", false):
		return main.selected
	var best = null
	for s in main.sim.ships:
		if str(s.get("owner", "")) == main.sim.me and not s.get("removed", false) \
				and (best == null or int(s.inv.get("4", 0)) > int(best.inv.get("4", 0))):
			best = s
	return best


## The ship lies within founding reach of the gold field's island (not of any island).
func _near_field(ship: Dictionary) -> bool:
	if spot == null or str(spot[0]) != "warehouse":
		return true
	var island = main.sim.island_of.get(Vector2i(spot[1]))
	return island == null or int(island) in main.sim.islands_near(main.sim.ship_cell(ship), float(main.sim.ship_data(ship).radius))


## The frigate's cannons on deck and in its hold.
func _cannons(f: Dictionary) -> int:
	return (f.weapons.size() if f.has("weapons") else 0) + int(f.inv.get("40", 0))


## Tutorial 2's pirate task: the warehouse the frigate loads its cannons at: the nearest one
## whose settlement holds the cannons it still lacks, else the one with the most cannons (the
## settlers' supplies bring them to the first one).
func _cannon_warehouse():
	var f = _frigate()
	var need := maxi(1, 14 - _cannons(f)) if f != null else 1
	var at := Vector2(main.sim.ship_cell(f)) if f != null else Vector2.ZERO
	var best = null
	var best_d := INF
	var most = null
	var most_n := -1
	for st in main.scenario._settlements():
		var wh = main.scenario._warehouse(st)
		if wh == null:
			continue
		var n := int(st.inventory.get("40", 0))
		if n > most_n:
			most = wh
			most_n = n
		var d := at.distance_squared_to(Vector2(wh.origin))
		if n >= need and d < best_d:
			best = wh
			best_d = d
	return best if best != null else most


## The player's frigate the task is about: the selected one, else the one with the most cannons.
func _frigate():
	if main.selected is Dictionary and str(main.selected.get("unit", "")) == "FRIGATE" \
			and str(main.selected.get("owner", "")) == main.sim.me and not main.selected.get("removed", false):
		return main.selected
	var best = null
	for s in main.scenario._ships_of(main.sim.me):
		if str(s.get("unit", "")) == "FRIGATE" and (best == null or _cannons(s) > _cannons(best)):
			best = s
	return best


## The pirate's ship nearest the frigate (his ships are kept in combat.pirates, not sim.ships).
func _pirate():
	var ships: Array = main.sim.combat.pirates.filter(func(s): return not s.get("removed", false))
	if ships.is_empty():
		return null
	var f = _frigate()
	if f != null:
		var at := Vector2(main.sim.ship_cell(f))
		ships.sort_custom(func(a, b): return Vector2(main.sim.ship_cell(a)).distance_squared_to(at) \
				< Vector2(main.sim.ship_cell(b)).distance_squared_to(at))
	return ships[0]


func _ships(unit: String) -> int:
	return main.scenario._ships_of(main.sim.me).filter(func(s): return str(s.get("unit", "")) == unit).size()


## A boat builder whose collector reaches a warehouse has the unit ordered (waiting or being
## built); an order at one cut off from the warehouses is never built, so it does not count.
func _ordered(unit: String) -> bool:
	for b in _mine("boatbuilder"):
		if not main.scenario.supplied_one(b):
			continue
		var job = b.get("ship_job")
		if job != null and str(job.unit) == unit:
			return true
		if unit in b.get("queue", []):
			return true
	return false


## What blocks the tutorial now ("": nothing): boards run out while the lumberjacks reach
## hardly any trees (a lumberjack costs no boards, so another one in the forest gets out).
## What blocks the town (Tutorial 1): [text, ring target, marker kind or [kind, origin], {n}],
## or []. Boards run out with the forest out of reach; tents without a path to the main square
## get none of its goods and decline.
func _trouble(p: int) -> Array:
	if sea:
		var lost := _frigate_lost(p)
		return lost if not lost.is_empty() else _yard_trouble(p)
	_trouble_way = []
	if p <= 19 or _mine("lumberjack").is_empty():
		return []
	var new_lumberjack := _just_built("lumberjack")  # (counted on every look, to see a new one)
	var new_fisherman := _just_built("fisherman")
	var new_hunter := _just_built("hunter")
	if p > 28 and _first("mainsquare") != null and _mine("tent").is_empty():  # all left (high taxes, no goods)
		return [TENTS_GONE, "" if main.build_type == "tent" else "menu:tent", "tent", 0]
	var cut := _uncollected(p)  # first the goods that do not reach the store, then more workplaces
	if not cut.is_empty():
		var b: Dictionary = cut[0]
		_store_for = null
		var near := _stores_reaching(b)
		if near.is_empty():  # beyond every store's carriers: a storage tent by it
			_store_for = b
			return [TOO_FAR_FROM_STORE, "" if main.build_type == "storagetent" else "menu:storagetent", "storagetent", 0]
		var to = _nearest_joinable(b, near)
		if to == null:  # closed in: no path can reach it
			return [NO_WAY, "demolish", [b.kind, b.origin], 0]
		_trouble_way = _way_cells(b, to)
		return [NOT_CONNECTED, "" if main.build_type == "trail" else "menu:trail", [b.kind, b.origin], cut.size()]
	_store_for = null
	var boards := _stored_any("4")
	var ship = _my_ship()
	if ship != null:
		boards += int(ship.inv.get("4", 0)) if ship.has("inv") else 0
	if boards < 6:
		var trees := 0
		for l in _mine("lumberjack"):
			trees += _trees_in_reach(l.origin, "lumberjack")
		if trees < 8 and not new_lumberjack:
			if main.selected is Dictionary and str(main.selected.get("kind", "")) == "lumberjack":
				return [BOARDS_LOW, "plant", null, 0]  # (its panel shows: ring the trees button)
			return [BOARDS_LOW, "menu:lumberjack", "lumberjack", 0]
	if p > 22 and _first("mainsquare") != null and _food_short() and not new_fisherman and not new_hunter \
			and not _buying("5", 20):
		match _food_fix():
			"fisherman":
				return [FOOD_LOW, "" if main.build_type == "fisherman" else "menu:fisherman", "fisherman", 0]
			"hunter":
				return [FOOD_HUNTER, "" if main.build_type == "hunter" else "menu:hunter", "hunter", 0]
			_:
				return [FOOD_BUY, "buy:5", null, 0]
	if p > 28 and _first("mainsquare") != null:
		var loose := _unconnected_tents()
		if not loose.is_empty():
			var cut_off := loose.filter(func(b): return _nearest_joinable(b, _mine("mainsquare")) == null)
			if not cut_off.is_empty():  # no path can ever join it: away with it, its land for one that can
				return [TENT_CUT_OFF, "demolish", ["tent", cut_off[0].origin], cut_off.size()]
			var sq = _nearest_joinable(loose[0], _mine("mainsquare"))
			_trouble_way = _way_cells(loose[0], sq)
			return [LOOSE_TENTS, "menu:trail", ["tent", loose[0].origin], loose.size()]
	return []


## Tutorial 2's pirate task with the frigate sunk: a new one is ordered at the boat builder
## (the settlers bring its boards and cannons), then the task's steps begin again.
func _frigate_lost(p: int) -> Array:
	if p != SEA_LAST or _frigate() != null:
		return []
	var yard = _first("boatbuilder")
	if yard == null:  # the boat builder torn down too: a new one first
		return ["Your frigate was sunk and your boat builder is gone. Build a new boat builder on the coast (gold field) and connect it to the warehouse, then order a frigate there.",
			"" if main.build_type == "boatbuilder" else "menu:boatbuilder", "boatbuilder", 0]
	if not main.scenario.supplied_one(yard):
		return [CUT_OFF, "" if main.build_type == "boatbuilder" else "menu:boatbuilder", "boatbuilder", 0]
	if _paused_yard("FRIGATE") != null:
		return [PAUSED, "", ["boatbuilder", _paused_yard("FRIGATE").origin], 0]
	if _ordered("FRIGATE"):
		return ["Your frigate was sunk. A new one is being built: wait until it is launched.", "speed", null, 0]
	var text := "Your frigate was sunk. Order a new one: click the boat builder (gold arrow), and on its \"War ships\" tab press the tick beside the frigate."
	if not (main.selected is Dictionary and is_same(main.selected, yard)):
		return [text, "", ["boatbuilder", yard.origin], 0]
	var b = main.ui.tabs.order_buttons.get("FRIGATE")
	if b != null and is_instance_valid(b) and b.is_visible_in_tree():
		return [text, b, null, 0]
	return [text, _tab_target("BoatbuilderWar2Tab", "boatbuilder"), null, 0]


## Tutorial 2's ship tasks (huker, frigate) with the boat builder gone or cut off from the
## warehouse: build a new one, or a path to a warehouse its collector reaches.
func _yard_trouble(p: int) -> Array:
	if p == 20:  # placed too far: a path does not help, the collector never reaches the warehouse
		var yards := _mine("boatbuilder")
		if not yards.is_empty() and not yards.any(func(b): return main.scenario.supplied_one(b)):
			return [TOO_FAR, "" if main.build_type == "boatbuilder" else "menu:boatbuilder", "boatbuilder", 0]
		return []
	if not ((p == 30 and _ships("HUKER_SHIP") <= 1) or (p == 60 and _ships("FRIGATE") == 0) \
			or (p == SEA_LAST and _frigate() == null)):
		return []
	var yard = _first("boatbuilder")
	if yard == null:
		return ["Your boat builder is gone. Build a new one on the coast (gold field) and connect it to the warehouse with a path.",
			"" if main.build_type == "boatbuilder" else "menu:boatbuilder", "boatbuilder", 0]
	if not main.scenario.supplied_one(yard):
		return [CUT_OFF, "" if main.build_type == "boatbuilder" else "menu:boatbuilder", "boatbuilder", 0]
	var paused = _paused_yard("HUKER_SHIP" if p == 30 else "FRIGATE")
	if paused != null:
		return [PAUSED, "", ["boatbuilder", paused.origin], 0]
	return []


const EMPTY_ROUTE := "Your route runs but carries nothing: in its window set a good to load at one warehouse and to unload at the other (it need not be started again)."
const NO_ROOM_PAVILION := "No room for more tents within the reach of your pavilion. Build another pavilion where the gold field shows: tents then fit round it."
const NO_ROOM_SQUARE := "No room for more tents round your main square. Build a second main square further off (gold field), then a pavilion and tents round it. Pioneers' houses also hold more inhabitants than tents."
const WALLED_IN := "Your houses close the main square in: no new path can lead from it to free land, so no more tents get its goods. Tear down this house (gold arrow; the Destroy button below the minimap, ringed) and lead a path out across its place: new tents then fit beyond it."
const TENT_CUT_OFF := "No path can join this tent to the main square, so it gets none of its goods and declines. Tear it down: press the Destroy button below the minimap (ringed), then click the tent (gold arrow); the card then shows a better place."
const NO_ROOM_LOOKOUT := "No room for more tents on your land round the main square. Build a lookout at the edge of your land (gold field): the land round it becomes yours, and tents fit there."
const TOWN_RADIUS := 14.0
const SQUARE_CLEAR := 9.0  # the main square's field keeps this far from the player's other buildings
const FOOD_SHORT := 4
const FOOD_OK := 12
const FOOD_LOW := "Food is running short and your people begin to leave. Build another fisherman where his boats reach fish no other fisherman takes (gold field) and connect it with a path: more fishermen at the same fish catch no more."
const FOOD_HUNTER := "Food is running short and the fish near your town are all taken. Build a hunter in a forest with game no other hunter reaches (gold field) and connect it with a path."
const FOOD_BUY := "Food is running short and no fish or game near your town is left untaken. Buy food from the trader: click the warehouse (gold arrow), and on its Buy/Sell tab put food into an empty slot, leave it on buying and move its slider to 20 or more."
const NO_WAY := "No path can reach this workplace from the warehouse or a storage tent: buildings close it in. Tear it down: press the Destroy button below the minimap (ringed), then click the workplace (gold arrow); build it again where the card shows."
const LOOSE_TENTS := "Tents without a path to the main square: {n}. They get none of its goods and decline: connect them with a path (gold arrow)."
## Paths the rows of a task ask for: [kind, what it joins] ("store": a warehouse or storage
## tent whose carriers reach it)
const TRAIL_LINKS := {19: [["lumberjack", "store"]], 22: [["hunter", "store"], ["fisherman", "store"]],
	28: [["tent", "mainsquare"]], 31: [["tent", "mainsquare"]], 40: [["tent", "pavilion"]],
	52: [["storagetent", "farm"]], 55: [["weaver", "store"]]}
const SEA_TRAIL_LINKS := {20: [["boatbuilder", "store"]]}
const SQUARE_OPEN := 8  # tents leave at least these cells along the main square's sides for paths
const BOARDS_LOW := "Boards are running out and your lumberjacks reach too few trees. Build another lumberjack deep in the forest (gold field; it needs no boards) and connect it with a path, or click a lumberjack and plant trees round it with the button in its panel (ringed; they grow for a few minutes)."
const NOT_CONNECTED := "A workplace without a path to the warehouse or a storage tent near it: its goods stay there. Connect it with a path (gold arrow)."
const TOO_FAR_FROM_STORE := "A workplace lies beyond the reach of your warehouse's and storage tents' carriers: its goods stay there. Build a storage tent near it (gold field) and connect both with paths."
# workplaces whose goods the stores' carriers fetch, from the task after the one that built them
const WORKPLACES := {"lumberjack": 19, "hunter": 22, "fisherman": 22, "farm": 52, "weaver": 55}
const SETTLE_SECONDS := 180  # after a new lumberjack or fisherman: give it time before asking for another
const TENTS_GONE := "Your settlers have left and their tents are gone. Build tents round the main square again (gold field) and keep the taxes low, so that they stay."
const TOO_FAR := "This boat builder is too far from the warehouse: its collector cannot fetch the goods. Build another one on the gold field, nearer the warehouse (you can tear the first one down)."
const CUT_OFF := "The boat builder's collector reaches no warehouse: build a boat builder near the warehouse (gold field)."
const PAUSED := "Building the ship is paused: click the boat builder (gold arrow) and press Resume in its panel."


## A boat builder (one that gets goods) with the task's ship paused, while no other one builds
## that ship.
func _paused_yard(unit: String):
	var found = null
	for b in _mine("boatbuilder"):
		var job = b.get("ship_job")
		if job == null or str(job.unit) != unit or not main.scenario.supplied_one(b):
			continue
		if not job.get("paused", false):
			return null
		found = b
	return found


## The player's tents with no path to a main square.
func _unconnected_tents() -> Array:
	var target := {}
	for sq in _mine("mainsquare"):
		for c in main.sim.cells_of(sq):
			target[c] = true
	return _mine("tent").filter(func(b): return not main.scenario._reaches(b, target))


## Rows while the player waits, [text, what to ring: "speed", a ship or ""]: what comes (the
## free trader's ship) and that the game can run faster meanwhile.
func _tips(t: Dictionary, p: int, lacks: Array) -> Array:
	var out := []
	if not sea and p == LAST and not _tent_room():
		match _no_room_aim():
			"menu:pavilion":
				out.append([Lang.t(NO_ROOM_PAVILION), ""])
			"menu:mainsquare":
				out.append([Lang.t(NO_ROOM_SQUARE), ""])
			"menu:lookout":
				out.append([Lang.t(NO_ROOM_LOOKOUT), ""])
			"demolish":
				out.append([Lang.t(WALLED_IN), ""])
			_:
				out.append([Lang.t("No room for more tents round the main square and the pavilion. Your tents grow into pioneers' houses with more inhabitants: they need boards (a second lumberjack) and settlers that are content (their goods, low taxes)."), ""])
	if _route_left_open(p):
		out.append([Lang.t("The trade route window is still open: close it with its tick (ringed)."), ""])
	if sea and p == 50 and main.scenario._ships_of(main.sim.me).any(func(sh): return sh.has("route") \
			and bool(sh.route.get("enabled", false)) and sh.route.get("waypoints", []).size() >= 2 \
			and not main.scenario._moves_goods(sh.route)):
		out.append([Lang.t(EMPTY_ROUTE), ""])
	if main.tick_rate == 0:  # paused: nothing comes (a building waits for it, the tasks do not go on)
		out.append([Lang.t("The game is paused: press P to let it run on."), ""])
		return out
	var waiting: bool = not lacks.is_empty() or (current >= 0 and current in t.get("waits", []))
	if not waiting:
		return out
	if t.get("trader", false) or lacks.any(func(l): return str(l[0]) == "6" or (sea and str(l[0]) != "1")):
		var coming = null
		var wh = main.sim.warehouse()
		for s in (main.sim.trader.ships if main.sim.trader != null else []):
			if wh != null and str(s.get("state", "")) == "moving_to_warehouse" and s.get("trade_with") == wh.id:
				coming = s
		if coming != null:
			out.append([Lang.t("The free trader's ship is on its way (gold ring)."), coming])
		else:
			out.append([Lang.t("The free trader's ship comes by every few minutes; your signal fire calls the ships that sail past."), ""])
	if not sea and p >= 43 and lacks.any(func(l): return str(l[0]) == "4") and _mine("lumberjack").size() < 2:
		out.append([Lang.t("Consider building a second lumberjack: it keeps the boards coming."), ""])
	if main.tick_rate <= main.sim.TICKS_PER_SECOND:
		out.append([Lang.t("Waiting? Speed the game up with + or the ringed button by the minimap."), "speed"])
	return out


func _stored_any(res: String) -> int:
	var n := 0
	for st in main.scenario._settlements():
		n += int(st.inventory.get(res, 0))
	return n


## A tent still fits where the card would put it (looked up at most every 2 s).
func _tent_room() -> bool:
	if _first("mainsquare") == null:
		return true
	var key := str(main.sim.change_id)
	if key != _room_key and _time - _room_checked >= 2.0:
		_room_key = key
		_room_checked = _time
		_room = _find_spot("tent") != null
		_no_room = ""
		if not _room:
			_wall_house = null
			if _tent_spot(true) != null and _find_spot("pavilion") != null:
				_no_room = "menu:pavilion"
			elif _unclaimed_by_square() >= 8 and _find_spot("lookout") != null:
				_no_room = "menu:lookout"
			elif _find_spot("mainsquare") != null:
				_no_room = "menu:mainsquare"
			else:
				_wall_house = _house_in_the_way()
				if _wall_house != null:
					_no_room = "demolish"
	return _room


## The trade route window open in a task that is not about the route.
func _route_left_open(p: int) -> bool:
	var rw = main.ui.route_window
	return rw != null and rw.layer != null and is_instance_valid(rw.exit_button) and not (sea and p == 50)


## The routes of the player's ships (Tutorial 2's trade route task).
func _route_ships() -> Array:
	return main.sim.ships.filter(func(s): return str(s.get("owner", "")) == main.sim.me and not s.get("removed", false) \
			and s.has("route")).map(func(s): return s.route)


## The different warehouses among a route's stops.
func _route_stops(route: Dictionary) -> int:
	var seen := {}
	for wp in route.get("waypoints", []):
		seen[str(wp.get("wh"))] = true
	return seen.size()


## Tutorial 2's second island: the player's ship by a warehouse, the selected one first.
func _ship_by_warehouse():
	var sim = main.sim
	if _ship_selected() and sim.warehouse_near(main.selected) != null:
		return main.selected
	for s in sim.ships:
		if str(s.get("owner", "")) == sim.me and not s.get("removed", false) and sim.warehouse_near(s) != null:
			return s
	return _my_ship()


func _ship_selected() -> bool:
	return main.selected is Dictionary and main.selected.has("ticks") and str(main.selected.get("owner", "")) == main.sim.me


func _stored(res: String) -> int:
	var n := 0
	for st in main.scenario._settlements():
		n = maxi(n, int(st.inventory.get(res, 0)))
	return n


func _chosen_or_built(kind: String) -> bool:
	return main.build_type == kind or not _mine(kind).is_empty()


## progress value -> {title, text, rows: [[label ({n}: the count), done () -> bool or
## [bool, count], ring target, marker kind]]}. The progress values and what ends each task
## are the fork's tutorial events (content/scenarios/tutorial_en.yaml).
func _tasks() -> Dictionary:
	if sea:
		return _sea_tasks()
	var sc = main.scenario
	var sim = main.sim
	return {
		16: {"title": "Found a settlement", "live": true,
			"text": "Your ship carries all a new settlement needs. Its first building is a warehouse on the coast.",
			"rows": [
				["Your ship is selected, its panel is on the right (if not: left-click the ship)", _ship_selected, "ship"],
				["Sail close to the coast: right-click on the water near the gold field",
					func(): return _ship_selected() and main.sim.found_settlement_state(_my_ship())[0], "", "warehouse"],
				["Click the anchor (\"Build settlement\") in the ship's panel on the right", func(): return _chosen_or_built("warehouse"), "found", "warehouse"],
				["Place the warehouse on the gold field (or anywhere on the coast near the ship) with a left click", func(): return sim.warehouse() != null, "", "warehouse"]]},
		19: {"title": "Lumberjack",
			"text": "The lumberjack fells the trees round his tent and makes boards. Goods reach the warehouse only along a path.",
			"rows": [
				["Choose the lumberjack's tent in the build menu (B)", func(): return _chosen_or_built("lumberjack"), "menu:lumberjack"],
				["Place it beside the forest", func(): return not _mine("lumberjack").is_empty(), "", "lumberjack"],
				["Connect it to the warehouse with a path", func(): return sc._connected("lumberjack", ["warehouse", "storagetent"]) > 0, "menu:trail"]]},
		22: {"title": "Food", "each": true,
			"text": "The hunter needs a forest with animals, the fisherman a coast with fish. Both feed your people.",
			"rows": [
				["Build a hunter's tent by the forest", func(): return not _mine("hunter").is_empty(), "menu:hunter", "hunter"],
				["Build a fisherman's hut on the coast near fish", func(): return not _mine("fisherman").is_empty(), "menu:fisherman", "fisherman"],
				["Connect both to the warehouse with paths", func(): return sc._connected("hunter", ["warehouse", "storagetent"]) > 0 \
					and sc._connected("fisherman", ["warehouse", "storagetent"]) > 0, "menu:trail"]]},
		25: {"title": "Main Square",
			"text": "Your people fetch their goods at the main square. Leave room round it for houses.",
			"rows": [
				["Build a main square away from your companies", func(): return not _mine("mainsquare").is_empty(), "menu:mainsquare", "mainsquare"]]},
		28: {"title": "First tent",
			"text": "People move into tents near the main square. Their taxes are your income for now.",
			"rows": [
				["Build a tent near the main square", func(): return not _mine("tent").is_empty(), "menu:tent", "tent"],
				["Connect it to the main square with a path", func(): return sc._connected("tent", ["mainsquare"]) > 0, "menu:trail"]]},
		31: {"title": "More tents",
			"text": "Hold Shift to place several tents one after another.",
			"rows": [
				["Tents with a path to the main square: {n}/4", func():
					var n: int = sc._connected("tent", ["mainsquare"])
					return [n > 3, n], "menu:tent", "tent"]]},
		34: {"title": "Signal Fire",
			"text": "A signal fire on the coast shows the free trader the way to your warehouse.",
			"rows": [
				["Build a signal fire on the coast near the warehouse", func(): return sc._in_range("signalfire", "warehouse"), "menu:signalfire", "signalfire"]]},
		37: {"title": "Trade", "waits": [2], "trader": true,
			"text": "Buy what you cannot make yet. The free trader comes by now and then: this can take a while.",
			"rows": [
				["Click the warehouse (gold arrow)", func(): return main.selected is Dictionary and str(main.selected.get("kind", "")) == "warehouse", "at:warehouse"],
				["Open its Buy/Sell tab (ringed, at the panel's left), click an empty slot, choose tools, leave it on buying and move its slider to 30 or more: {n}", func():
					var n := 0  # (a new buy slot starts at the stock + 5: the trader stops there)
					for st in sc._settlements():
						for s in st.trade.slots:
							if s != null and str(s.res) == "6" and not bool(s.selling):
								n = maxi(n, int(s.limit))
					return [n >= 30, n], "tab:BuySellTab@warehouse"],
				["Tools in the warehouse: {n}/30", func():
					var n := _stored("6")
					return [n > 29, n]]]},
		38: {"title": "Your land",
			"text": "You can build only on your own land: it lights up while you build. Every building claims the land round it; a lookout costs little and claims the most land for its price.",
			"rows": [
				["Choose the lookout in the build menu, on the sailors' tab (I)", func(): return _chosen_or_built("lookout"), "menu:lookout"],
				["Place it at the edge of your land, towards the free land you want for your town (gold field)", func(): return not _mine("lookout").is_empty(), "", "lookout"]]},
		40: {"title": "Pavilion",
			"text": "Your sailors want a place to pray. Only tents with a path to the pavilion are reached.",
			"rows": [
				["Build a pavilion near the tents", func(): return not _mine("pavilion").is_empty(), "menu:pavilion", "pavilion"],
				["Tents with a path to the pavilion: {n}/4", func():
					var n: int = sc._connected("tent", ["pavilion"])
					return [n > 3, n], "menu:trail"]]},
		43: {"title": "Next tier", "waits": [2], "live": true,  # (the tax raised again: lower it again)
			"text": "With low taxes and their needs met, sailors move up to pioneers. Each upgrade costs boards.",
			"rows": [
				["Click the main square (gold arrow)", func(): return main.selected is Dictionary and str(main.selected.get("kind", "")) == "mainsquare", "at:mainsquare"],
				["In its Sailors tab (ringed), move the tax slider all the way to the left", func():
					for st in sc._settlements():
						if float(st.tax[0]) <= sim.TAX_MIN:
							return true
					return false, "tab:MainSquareSailorsTab@mainsquare"],
				["Wait until a tent becomes a pioneers' house", func(): return int(sim.player.settler_level) > 0]]},
		46: {"title": "Farm",
			"text": "A farm works the fields round it: build it where there is free land.",
			"rows": [
				["Build a farm with free land round it", func(): return not _mine("farm").is_empty(), "menu:farm", "farm"]]},
		49: {"title": "Fields",
			"text": "Sheep on a pasture give wool. The field has to lie within the farm's reach.",
			"rows": [
				["Build a pasture within the farm's reach", func(): return sc._in_range("farm", "pasture"), "menu:pasture", "pasture"]]},
		52: {"title": "Storage Tent",
			"text": "Your settlement has one store: a storage tent adds room to it and sends out its own collectors. Near works far from the warehouse, such as the farm, the goods travel a shorter way. Like a lookout, it also claims much land round it.",
			"rows": [
				["Build a storage tent near the farm", func(): return not _mine("storagetent").is_empty(), "menu:storagetent", "storagetent"],
				["Connect the storage tent to the farm with a path", func(): return sc._connected("storagetent", ["farm"]) > 0, "menu:trail"]]},
		55: {"title": "Weaver", "waits": [2],
			"text": "The weaver makes cloth from wool for your pioneers.",
			"rows": [
				["Build a weaver's hut near the storage tent", func(): return not _mine("weaver").is_empty(), "menu:weaver", "weaver"],
				["Connect it to the storage tent or the warehouse with a path", func(): return sc._connected("weaver", ["warehouse", "storagetent"]) > 0, "menu:trail"],
				["Wait for the weaver's first cloth: {n} t", func():  # made by him (cloth unloaded from a ship does not count)
					var n := 0
					for st in main.scenario._settlements():
						n = maxi(n, int(st.get("produced", {}).get("3", 0)))
					return [n > 0, n]]]},
		58: {"title": "Your town", "each": true, "live": true,  # both at once; no "waits": tents to build
			"text": "Grow your town to 50 inhabitants with a positive balance, and the tutorial is done.",
			"rows": [
				["More than 50 inhabitants: {n}", func():
					var n := 0
					for st in sc._settlements():
						n = maxi(n, int(sim.inhabitants(st)))
					return [n > 50, n], "menu:tent", "tent"],
				["A positive balance (main square: Account)", func(): return sc._settlements().reduce(func(s, st): return s + sc._balance(st), 0) > 0]]},
	}


## Tutorial 2 (At sea, content/scenarios/tutorial_at_sea_en.yaml): as _tasks; "ship" the unit
## a task orders (its line's goods: the missing ones are shown).
func _sea_tasks() -> Dictionary:
	var sc = main.scenario
	var sim = main.sim
	return {
		10: {"title": "Found a settlement", "live": true,
			"text": "Your ship carries all a new settlement needs. Its first building is a warehouse on the coast.",
			"rows": [
				["Your ship is selected, its panel is on the right (if not: left-click the ship)", _ship_selected, "ship"],
				["Sail close to the coast: right-click on the water near the gold field",
					func(): return _ship_selected() and sim.found_settlement_state(_my_ship())[0], "", "warehouse"],
				["Click the anchor (\"Build settlement\") in the ship's panel on the right", func(): return _chosen_or_built("warehouse"), "found", "warehouse"],
				["Place the warehouse on the gold field (or anywhere on the coast near the ship) with a left click", func(): return sim.warehouse() != null, "", "warehouse"]]},
		20: {"title": "Boat Builder", "live": true,  # (a boat builder torn down: build one again)
			"text": "The boat builder builds ships. It stands on the coast; its collector fetches the goods from the warehouse along a path.",
			"rows": [
				["Choose the boat builder in the build menu, on the pioneers' tab (II)", func(): return _chosen_or_built("boatbuilder"), "menu:boatbuilder"],
				["Place it on the coast (gold field)", func(): return not _mine("boatbuilder").is_empty(), "", "boatbuilder"],
				["Connect it with a path to the warehouse within its reach", func(): return sc._supplied("boatbuilder") > 0, "menu:trail"]]},
		30: {"title": "A trade ship", "ship": "HUKER_SHIP", "waits": [2], "live": true,  # (an order cancelled: unticked)
			"text": "The huker carries goods and trades. It has no cannons and cannot defend itself.",
			"rows": [
				["Click the boat builder (gold arrow)", func(): return main.selected is Dictionary and is_same(main.selected, _first("boatbuilder")), "at:boatbuilder"],
				["On its \"Trade boats\" tab (ringed), press the tick beside the huker", func(): return _ordered("HUKER_SHIP") or _ships("HUKER_SHIP") > 1,
					"order:HUKER_SHIP@BoatbuilderTradeTab@boatbuilder"],
				["Wait until it is launched: the collector brings the goods first", func(): return _ships("HUKER_SHIP") > 1]]},
		40: {"title": "A second island", "live": true,  # (a ship that sails off without its boards: "next to your warehouse" again)
			"text": "A new warehouse is built from the ship that founds it: the ship must carry its 12 boards. One settlement per island.",
			"rows": [
				["Select a ship next to your warehouse", func(): return _ship_selected() and main.sim.warehouse_near(main.selected) != null, "ship"],
				["Open its Load/Unload (ringed), then click the boards among the warehouse's goods below (ringed) to load them: {n}/12", func():
					var ship = _my_ship()
					var n: int = int(ship.inv.get("4", 0)) if ship != null else 0
					return [n >= 12, n], "trade"],
				["Sail to another island: right-click on the water near the gold field",
					func():  # with its boards on board (else this row ticked the boards' row with it)
						var ship = _my_ship()
						return _ship_selected() and ship != null and int(ship.inv.get("4", 0)) >= 12 \
							and sim.found_settlement_state(ship)[0] and _near_field(ship), "ship", "warehouse"],
				["Click the anchor (\"Build settlement\") and place the warehouse on the coast", func(): return sc._settlements().size() > 1, "found", "warehouse"]]},
		50: {"title": "A trade route", "live": true,  # (the window closed too early: open it again)
			"text": "A trade route lets a ship sail between your warehouses by itself, loading and unloading what you choose.",
			"rows": [
				["Select a ship", _ship_selected, "ship"],
				["Press \"Configure trade route\" in its panel (ringed)", func(): return (main.ui.route_window != null and is_instance_valid(main.ui.route_window)) \
					or sc._holds({"type": "player_trade_routes_gt", "arguments": [0]}), "route"],
				["Click both warehouses on the map as stops", func(): return _route_ships().any(func(r): return _route_stops(r) >= 2)],
				["Choose a good to load at one stop and unload it at the other", func(): return _route_ships().any(func(r): return sc._moves_goods(r))],
				["Press \"Start route\" (the round button)", func(): return sc._holds({"type": "player_trade_routes_gt", "arguments": [0]})]]},
		60: {"title": "A warship", "ship": "FRIGATE", "waits": [2], "live": true,
			"text": "The frigate carries cannons. The boat builder needs 7 cannons and 13 boards from your stock for it.",
			"rows": [
				["Click the boat builder (gold arrow)", func(): return main.selected is Dictionary and is_same(main.selected, _first("boatbuilder")), "at:boatbuilder"],
				["On its \"War ships\" tab (ringed), press the tick beside the frigate", func(): return _ordered("FRIGATE") or _ships("FRIGATE") > 0,
					"order:FRIGATE@BoatbuilderWar2Tab@boatbuilder"],
				["Wait until it is launched", func(): return _ships("FRIGATE") > 0]]},
		70: {"title": "The pirate", "each": true, "live": true,  # (cannons unloaded again: their rows again)
			"text": "The pirate hunts lone trade ships. His ship is stronger than a frigate with its 7 cannons: give yours more. Below half health he flees and fires back. Near your warehouse its cannons help, and damaged ships are mended there.",
			"rows": [
				["Select your frigate (gold ring)", func(): return main.selected is Dictionary and is_same(main.selected, _frigate()), "frigate"],
				["Sail the frigate next to your warehouse (gold arrow): right-click on the water beside it", func():
					var f = _frigate()
					return f != null and (is_same(sim.warehouse_near(f), _cannon_warehouse()) or _cannons(f) >= 14), "frigate>warehouse"],
				["Open its Load/Unload (ringed), then click the cannons among the warehouse's goods below (ringed) to load 7: {n}/7", func():
					var f = _frigate()
					var n := clampi(_cannons(f) - 7, 0, 7) if f != null else 0
					return [n >= 7, n], "trade"],
				["Back on the frigate's first tab (ringed), click the cannons in its hold to put them on deck: {n}/14", func():
					var f = _frigate()
					var n: int = f.weapons.size() if f != null and f.has("weapons") else 0
					return [n >= 14, n], "hold"],
				["Right-click the pirate ship (gold ring) to attack it", func():
					var f = _frigate()
					return f != null and f.has("attack_target"), "pirate"],
				["Sink it: the pirate's health {n} %", func():
					var pir = _pirate()
					var n := 0 if pir == null else int(round(100.0 * sim.combat.health_share(pir)))
					return [sc._holds({"type": "pirate_ships_sunk_gt", "arguments": [0]}), n], "pirate"]]},
	}
