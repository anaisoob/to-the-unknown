extends RefCounted
## --cardbot[=minutes] (with --scenario=tutorial_en or tutorial_at_sea_en, in a window: under
## xvfb-run for tests): plays a tutorial only from its task card, as a player new to the game.
## It clicks with the mouse what the card rings (buttons, tabs, the hold's cannons), builds on
## the gold field, selects the ringed ship, right-clicks where a row says so, drags paths. Only
## what a row asks in words beyond a click (a slider's value, goods to move, a route's stops) it
## does through the same orders those widgets give. It does not look at the scenario's events.
##
## It fails (exit 1) where a player would be lost: a ringed control hidden, disabled, off the
## window or under another; a building to place with no gold field, or a gold field where it
## cannot be built; every row ticked and no next task; no progress for STUCK_MINUTES. Rows
## ticked whose own check is not true are warned about ("FALSE TICK").

const Main := preload("res://scripts/main.gd")
const TPS := 16
const STUCK_MINUTES := 12
const ALL_TICKED_SECONDS := 20  # every row ticked: the next task must come by then
const NO_FIELD_STEPS := 6       # a building chosen and no gold field for so many looks: lost
const IDLE_ACTS := 30           # actions without the card or the town changing: going in circles
const REPEATS := 8              # the same step so often in a row: the card leads in a circle

var main: Main
var cmd
var sim
var tut
var helper  # tutorialbot.gd: shortest paths between buildings (what a player sees on the map)
var failed := ""
var _warned := {}
var _no_field := 0
var _all_ticked_since := -1
var _log_last := ""
var _warp_off := Vector2.ZERO
var _repeats := 0
var _card_key := ""
var _idle_acts := 0


func _init(view: Main, cmdline) -> void:
	main = view
	cmd = cmdline
	sim = view.sim
	helper = preload("res://scripts/tutorialbot.gd").new(view, cmdline)


var _most_people := 0
var _drained := false
var _moved := false


func _people() -> int:
	var n := 0
	for st in main.scenario._settlements():
		n += int(sim.inhabitants(st))
	return n


func progress() -> int:
	return int(main.scenario.vars.get("tutorial_progress", 0))


func run(minutes: float) -> bool:
	if main.scenario.won:
		print("CARDBOT WON already")
		return true
	tut = main.tutorial
	if tut == null or not main.scenario.active():
		print("CARDBOT FAIL: no tutorial loaded (--scenario=tutorial_en, tutorial_at_sea_en)")
		return false
	main.tick_rate = 0  # the bot steps the game itself, between its looks at the card
	if not await _mouse_works():
		print("CARDBOT FAIL: the mouse cannot be moved here (run it in a window: xvfb-run)")
		return false
	var end: int = sim.tick + int(minutes * 60 * TPS)
	var last := -1
	var since: int = sim.tick
	while sim.tick < end and not main.scenario.won and failed == "":
		var p := progress()
		if p != last:
			print("t=%d s  task %d" % [sim.tick / TPS, p])
			last = p
			since = sim.tick
			_all_ticked_since = -1
			_no_field = 0
		elif _people() > _most_people:  # the town grows: that is progress too
			_most_people = _people()
			since = sim.tick
		elif sim.tick - since > STUCK_MINUTES * 60 * TPS:
			_fail("no progress for %d minutes" % STUCK_MINUTES)
			break
		if p == 60 and not _drained and "--carddrain" in OS.get_cmdline_user_args():
			_drained = true  # as a trade route that carried the boards away
			for st in main.scenario._settlements():
				st.inventory.erase("4")
			sim.inventory_changed.emit()
			print("   (test) the boards in store taken away")
		if p == 70 and not _moved and "--cardfar" in OS.get_cmdline_user_args() and tut._frigate() != null:
			_moved = true  # as a frigate launched off the warehouse: the card must lead it there
			var f: Dictionary = tut._frigate()
			var wh = sim.warehouse()
			var far = null
			for c in main.sea_cells:
				var d := Vector2(c - wh.origin).length()
				if d >= 14 and d <= 18 and sim.ships.all(func(o): return Vector2(sim.ship_cell(o) - Vector2i(c)).length() > 3):
					far = c
					break
			if far != null:
				sim.stop_ship(f)
				f.cell = far
				f.seg = null
				main.ui.select(null)
				print("   (test) the frigate put at ", far, ", away from the warehouse")
		var acted: bool = await _step(p)
		var key := str([p, tut.done, tut.current, sim.buildings.size(), main.roads.size()])
		if key != _card_key:
			_card_key = key
			_idle_acts = 0
		elif acted:
			_idle_acts += 1
			if _idle_acts > IDLE_ACTS:
				_fail("%d actions without the card or the town changing (the last: %s)" % [IDLE_ACTS, _log_last])
		main.tick_rate = 0
		_watch_fight()
		helper.run_ticks(8 if acted else 2 * TPS)
	if main.scenario.won:
		print("CARDBOT WON after %d min %d s of game time" % [sim.tick / TPS / 60, sim.tick / TPS % 60])
		await _closing_pages()
		return true
	if failed == "":
		print("CARDBOT NOT WON after %s minutes, task %d" % [minutes, progress()])
	return false


func _fail(why: String) -> void:
	failed = why
	print("CARDBOT FAIL at task %d: %s" % [progress(), why])
	print("  card: ", _card_text())
	helper._report()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--failshot="):  # the window as it was
			main.get_viewport().get_texture().get_image().save_png(a.trim_prefix("--failshot="))
			print("  picture: ", a.trim_prefix("--failshot="))


func _card_text() -> String:
	var t: Dictionary = tut._tasks().get(progress(), {})
	var out := []
	for i in t.get("rows", []).size():
		out.append(("[x] " if i < tut.done.size() and tut.done[i] else "[ ] ") + Lang.t(str(t.rows[i][0]), {"n": "?"}))
	return " | ".join(out)


func _say(what: String) -> void:
	if what != _log_last:
		print("   ", what)
		_log_last = what
		_repeats = 0
		return
	_repeats += 1
	if _repeats > REPEATS and not what.begins_with("waits"):
		_fail("the same step %d times without the card moving on: %s" % [REPEATS, what])


# --- the mouse --------------------------------------------------------------------------------------

func _frames(n := 2) -> void:
	for i in n:
		await main.get_tree().process_frame


func _move(at: Vector2) -> void:
	main.get_viewport().warp_mouse(at - _warp_off)  # the pointer itself (the map reads where it is)
	await _frames()
	var e := InputEventMouseMotion.new()
	e.position = at
	e.global_position = at
	Input.parse_input_event(e)
	await _frames()


func _press(at: Vector2, button := MOUSE_BUTTON_LEFT, pressed := true) -> void:
	var e := InputEventMouseButton.new()
	e.position = at
	e.global_position = at
	e.button_index = button
	e.pressed = pressed
	Input.parse_input_event(e)
	await _frames(1)


func _click(at: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	await _move(at)
	await _press(at, button, true)
	await _press(at, button, false)
	await _frames()


func _mouse_works() -> bool:
	await _frames(3)
	var at := main.get_viewport().get_visible_rect().size / 2 + Vector2(13, 7)
	await _move(at)
	var got := main.get_viewport().get_mouse_position()
	_warp_off = got - at  # (under xvfb the window's place on the screen)
	await _move(at)
	got = main.get_viewport().get_mouse_position()
	if got.distance_to(at) >= 2.0:
		print("   mouse at ", got, " instead of ", at)
	return got.distance_to(at) < 2.0


## A point of the map in the window, the camera put over it first (a player scrolls there).
func _show(world: Vector2) -> Vector2:
	main.camera.position = world
	await _frames(3)
	return main.get_viewport().get_canvas_transform() * world


func _cell_world(c: Vector2) -> Vector2:
	return main.to_screen(c)


# --- one look at the card ---------------------------------------------------------------------------

func _step(p: int) -> bool:
	await _frames(1)
	tut._update()
	var tasks: Dictionary = tut._tasks()
	if not tasks.has(p):
		return false
	var t: Dictionary = tasks[p]
	_check_ticks(p, t)
	var current: int = tut.current
	if current < 0:
		if _all_ticked_since < 0:
			_all_ticked_since = sim.tick
		elif sim.tick - _all_ticked_since > ALL_TICKED_SECONDS * TPS:
			_fail("every row ticked for %d s and no next task" % ALL_TICKED_SECONDS)
		return false
	_all_ticked_since = -1
	var row: Array = t.rows[current]
	var label: String = str(row[0])
	var kind: String = str(row[3]) if row.size() > 3 else ""
	# 1. a ringed control: click it (it must be there to be clicked)
	# a building chosen: its gold field first, whatever else is ringed
	var bt: String = main.build_type
	if bt != "" and bt != "trail":
		if tut.spot != null and str(tut.spot[0]) == bt:
			_no_field = 0
			return await _place(bt, tut.spot[1])
		_no_field += 1
		if _no_field > NO_FIELD_STEPS:
			_fail("%s chosen for \"%s\" and no gold field to place it" % [bt, Lang.t(label, {"n": "?"})])
		return false
	if tut.target != null and tut.target == main.ui.hud.speed_up:  # waiting: the bot runs the time itself
		if not tut.target.is_visible_in_tree():
			_fail("the ring is round the hidden speed button")
		_say("waits (the speed button is ringed)")
		return false
	if tut.target != null:
		return await _click_control(tut.target, label)
	# 2. the path tool chosen: a path where one is missing
	if bt == "trail":
		return await _lay_trail(p)
	# 3. a ringed ship
	if tut.ship_ring and tut.ring_ship != null:
		return await _ship_row(tut.ring_ship, label)
	# 4. an arrow over a building to sail to (a ship selected, the row says sail): sail there
	if tut.spot != null and label.begins_with("Sail") and main.selected is Dictionary \
			and main.selected.has("ticks"):
		var sel: Dictionary = main.selected
		if sim.ship_at_warehouse(sel):
			return false
		return await _sail_to(sel, Vector2i(tut.spot[1]))
	# 5. an arrow over a building of the player: click it
	if tut.spot != null and main.occupied.get(Vector2i(tut.spot[1])) is Dictionary \
			and main.occupied[Vector2i(tut.spot[1])].get("kind", "") == str(tut.spot[0]):
		var b: Dictionary = main.occupied[Vector2i(tut.spot[1])]
		_say("clicks the %s under the arrow" % b.kind)
		var size: Vector2 = Vector2(sim.size_of(b))
		await _click(await _show(_cell_world(Vector2(b.origin) + size / 2.0 - Vector2(0.5, 0.5))))
		return true
	# 5. what a row asks in words
	return await _words(label, kind)


## Rows ticked whose own check does not hold (the cascade ticks earlier rows: a later step shows
## they happened; a row about a selection may be undone since). Said once per task and row.
func _check_ticks(p: int, t: Dictionary) -> void:
	for i in t.rows.size():
		if i >= tut.done.size() or not tut.done[i]:
			continue
		var state = t.rows[i][1].call()
		var ok: bool = state[0] if state is Array else bool(state)
		var label := str(t.rows[i][0])
		if ok or label.contains("elect") or label.contains("Click the") or label.contains("click the"):
			continue
		var key := "%d %d" % [p, i]
		if not _warned.has(key):
			_warned[key] = true
			print("   FALSE TICK at task %d: \"%s\" is ticked but not done" % [p, Lang.t(label)])


func _click_control(c: Control, label: String) -> bool:
	if not is_instance_valid(c) or not c.is_visible_in_tree():
		_fail("the ring is round a hidden control (row \"%s\")" % Lang.t(label))
		return false
	var b: BaseButton = c as BaseButton
	if b == null:
		for ch in c.get_children():
			if ch is BaseButton:
				b = ch
	if b != null and b.disabled:
		_fail("the ring is round a disabled button %s (row \"%s\")" % [b.tooltip_text, Lang.t(label)])
		return false
	var rect := c.get_global_rect()
	var at := rect.get_center()
	if not main.get_viewport().get_visible_rect().has_point(at):
		_fail("the ringed control is out of the window (row \"%s\")" % Lang.t(label))
		return false
	await _move(at)
	var hovered := main.get_viewport().gui_get_hovered_control()
	if hovered == null or not (hovered == c or c.is_ancestor_of(hovered)):
		_fail("the ringed control is under %s (row \"%s\")" % [hovered, Lang.t(label)])
		return false
	_say("clicks the ringed %s (%s)" % [c.name if b == null else (b.tooltip_text if b.tooltip_text != "" else str(b.name)), Lang.t(label)])
	await _click(at)
	return true


func _place(kind: String, origin) -> bool:
	var o := Vector2i(origin)
	var size: Vector2 = Vector2(main._size(kind, main.build_rot))
	if main.can_build(kind, o, main.build_rot, false) and not main.can_build(kind, o, main.build_rot):
		_say("waits: the %s's goods are short (the card says which)" % kind)
		return false
	if not main.can_build(kind, o, main.build_rot):
		var sel = main.selected
		if sel is Dictionary and sel.has("ticks") and (sel.get("seg") != null or sel.get("target") != null):
			_say("waits: the ship still sails towards the gold field")
			return false  # (a player waits for the ship too)
		_fail("the gold field for %s at %s cannot be built on" % [kind, o])
		return false
	_say("builds the %s on the gold field %s" % [kind, o])
	var at: Vector2 = await _show(_cell_world(Vector2(o) + size / 2.0 - Vector2(0.5, 0.5)))
	await _click(at)
	if main.build_type == kind:  # Shift held or the tool kept: put it away
		main.stop_building()
	return true


## The path tool chosen: a path from the first building the card wants connected, dragged
## from beside it to beside what it must reach (the shortest, as a player draws it).
func _lay_trail(p: int) -> bool:
	var pair = _to_connect()
	if pair == null:
		main.stop_building()
		_say("path tool: nothing left to connect")
		return true
	var a: Dictionary = pair[0]
	var b: Dictionary = pair[1]
	var best := []
	for x in cmd.neighbours(a):
		for y in cmd.neighbours(b):
			var path: Array = main.road_path_between(x, y)
			if not path.is_empty() and (best.is_empty() or path.size() < best.size()):
				best = path
	if best.is_empty():
		_fail("no way for a path from the %s to the %s" % [a.kind, b.kind])
		return false
	_say("drags a path from the %s to the %s (%d tiles)" % [a.kind, b.kind, best.size()])
	var from: Vector2 = await _show(_cell_world(Vector2(best[0])))
	await _move(from)
	await _press(from)
	var to: Vector2 = main.get_viewport().get_canvas_transform() * _cell_world(Vector2(best[-1]))
	if not main.get_viewport().get_visible_rect().grow(-10).has_point(to):
		main.camera.position = _cell_world((Vector2(best[0]) + Vector2(best[-1])) / 2.0)
		await _frames(3)
		from = main.get_viewport().get_canvas_transform() * _cell_world(Vector2(best[0]))
		to = main.get_viewport().get_canvas_transform() * _cell_world(Vector2(best[-1]))
	await _move(to)
	await _press(to, MOUSE_BUTTON_LEFT, false)
	await _frames()
	if not main.build_type.is_empty() and _to_connect() == null:
		main.stop_building()
	return true


## [building, what it must reach]: the card's warning first (a tent without a path), then the
## player's works without a way to a store, then tents and the pavilion without one to the square.
func _to_connect():
	var sc = main.scenario
	var stores := _mine("warehouse") + _mine("storagetent")
	for kind in ["lumberjack", "hunter", "fisherman", "boatbuilder", "weaver", "farm"]:
		for b in _mine(kind):
			if not stores.is_empty() and not stores.any(func(s): return helper._linked(b, s)):
				return [b, helper._nearest(b, stores)]
	var farms := _mine("farm")  # the storage tent near the farm must reach it
	if not farms.is_empty():
		for b in _mine("storagetent"):
			if not farms.any(func(f): return helper._linked(b, f)):
				return [b, helper._nearest(b, farms)]
	var squares := _mine("mainsquare")
	if not squares.is_empty():
		for kind in ["tent", "pavilion"]:
			for b in _mine(kind):
				if not squares.any(func(s): return helper._linked(b, s)):
					return [b, helper._nearest(b, squares)]
		for b in _mine("tent"):  # the pavilion must reach the tents
			for pv in _mine("pavilion"):
				if not helper._linked(b, pv):
					return [b, pv]
	return null


func _mine(kind: String) -> Array:
	return tut._mine(kind)


## A row about a ship: select it with a click, or the right-click the row asks for.
func _ship_row(ship: Dictionary, label: String) -> bool:
	var mine: bool = str(ship.get("owner", "")) == sim.me
	if mine and not is_same(main.selected, ship):
		_say("clicks the ringed ship %s" % ship.get("name", ""))
		await _click(await _ship_point(ship))
		if not is_same(main.selected, ship):
			_fail("a click on the ringed ship %s selected %s" % [ship.get("name", ""),
					main.selected.get("name", main.selected.get("kind", "")) if main.selected is Dictionary else "nothing"])
			return false
		return true
	var l := Lang.t(label)
	if ship.get("trader", false):  # the free trader's ship on its way: to wait for
		_say("waits for the free trader's ship (ringed)")
		return false
	if not mine:  # the pirate: with the frigate selected, right-click him
		var f = tut._frigate()
		if f != null and int(f.get("attack_target", -1)) == int(ship.id):
			_say("waits: the frigate is on the pirate")
			return false  # (a player watches the fight)
		if f != null and not is_same(main.selected, f):
			await _click(await _ship_point(f))
		_say("right-clicks the pirate")
		await _click(await _ship_point(ship), MOUSE_BUTTON_RIGHT)
		return true
	if label.contains("right-click on the water near the gold field") and tut.spot != null:
		return await _sail_to(ship, Vector2i(tut.spot[1]))
	if label.contains("next to your warehouse") or label.contains("Sail the frigate"):
		var wh = sim.warehouse()
		if wh != null and not sim.ship_at_warehouse(ship):
			return await _sail_to(ship, wh.origin)
		return false
	return await _words(label, "")  # selected: what the row says beyond it


func _ship_point(ship: Dictionary) -> Vector2:
	var spr: Sprite2D = main.ships.ship_sprites[ship.id][1]
	await _show(spr.position)
	var r := spr.get_rect()
	return main.get_viewport().get_canvas_transform() * spr.to_global(r.position + r.size * Vector2(0.5, 0.6))


func _sail_to(ship: Dictionary, near: Vector2i) -> bool:
	if ship.get("seg") != null or ship.get("target") != null:
		return false  # sailing already
	var to: Vector2i = cmd.sea_near(near, 2)
	_say("right-clicks the water at %s" % to)
	await _click(await _show(_cell_world(Vector2(to))), MOUSE_BUTTON_RIGHT)
	return true


## What a row says in words beyond a click: done with the orders its widget gives, once its
## window or tab is open (the ring led there).
func _words(label: String, kind: String) -> bool:
	var st = main.scenario._settlements()
	st = st[0] if not st.is_empty() else null
	var sel = main.selected
	if label.contains("right-click on the water near the gold field") and sel is Dictionary and sel.has("ticks"):
		if tut.spot == null:
			_fail("row \"%s\" and no gold field" % Lang.t(label))
			return false
		return await _sail_to(sel, Vector2i(tut.spot[1]))
	if label.contains("slider to 30") and st != null:
		_say("sets a tools slot to buying, slider at 30")
		main.commands.give("trade_slot", [st.id, 0, "6", false, 30])
		return true
	if label.contains("tax slider") and st != null:
		_say("moves the sailors' tax slider to the left")
		main.commands.give("tax", [st.id, 0, sim.TAX_MIN])
		return true
	if label.contains("move boards on board") and sel is Dictionary and sel.has("ticks"):
		_say("moves 12 boards on board")
		main.commands.give("transfer", [sel.id, "4", -12])
		return true
	if label.contains("cannons on board") and sel is Dictionary and sel.has("ticks"):
		_say("moves 7 cannons on board")
		main.commands.give("transfer", [sel.id, "40", -7])
		return true
	if label.contains("Click both warehouses") and sel is Dictionary and sel.has("ticks"):
		var whs: Array = sim.warehouses(sim.me)
		_say("route: both warehouses, food from the first to the second, start")
		for w in whs:
			main.commands.give("route", [sel.id, "append", w.id])
		main.commands.give("route", [sel.id, "set", 0, "5", 5])
		main.commands.give("route", [sel.id, "set", 1, "5", -5])
		main.commands.give("route", [sel.id, "start"])
		pass  # (the window stays open: the card asks to close it)
		return true
	if kind != "" and main.build_type == "":
		_say("waits: row \"%s\" names a %s, nothing ringed (the card's tips say why)" % [Lang.t(label), kind])
	return false


## After the win: the closing pages open once the last sunk ship has gone under, and the win
## window only after the player has closed them (not over them).
func _closing_pages() -> void:
	var t0 := Time.get_ticks_msec()
	var sinking: float = main.combatfx.sinking_left()
	var tick0: int = sim.tick  # (on a slow computer 10 s are fewer ticks than the last page waits for)
	while (Time.get_ticks_msec() - t0 < 10000 or sim.tick - tick0 < 10 * TPS) and not main.logbook.is_open():
		helper.run_ticks(1)
		await _frames()
	var secs := (Time.get_ticks_msec() - t0) / 1000.0
	print("CARDBOT closing pages after %.1f s (the ship was still sinking %.1f s), win window over them: %s"
			% [secs, sinking, main.scenario.win_shown])
	if main.scenario.win_shown or not main.logbook.is_open() or secs < sinking:
		_fail("closing pages: open %s after %.1f s, sinking %.1f s, win window already %s" % [main.logbook.is_open(), secs, sinking, main.scenario.win_shown])
		return
	main.logbook.close()
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 3000 and not main.scenario.win_shown:
		await _frames()
	print("CARDBOT win window after the pages: %s" % main.scenario.win_shown)


## A player watches the frigate's fight: the pirate sinks in view (its wreck goes under, and
## the closing pages wait for it).
func _watch_fight() -> void:
	if not tut.sea or progress() != 70 or tut._frigate() == null:
		return
	for s in sim.ships:
		if str(s.get("owner", "")) == "pirate":
			main.camera.position = main.to_screen(main.ships.ship_position(s))

