extends RefCounted
## Scenarios and tutorials (horizons/scenario: ScenarioEventHandler, conditions.py, actions.py).
## A scenario is a list of events, each a list of conditions and a list of actions; when all
## conditions of an event hold, its actions run and the event is gone (every event happens
## once). Conditions are checked when the game says something they ask about changed
## (settlements, the tier, a building built) and the others every CHECK_SECONDS.
## The scenario files are content/scenarios/*.yaml, made JSON by tools/convert_uh.py
## (gen/scenarios: BUILDINGS.X is the port's kind, RES.X the good's id, UNITS.X the unit's
## name already). Timing follows the simulation's ticks; the state is saved with the game.
## Scenarios are games of one player: "the player" is sim.me.

const Main := preload("res://scripts/main.gd")
const Dialogs := preload("res://scripts/dialogs.gd")
const TPS := 16
const CHECK_SECONDS := 3            # CHECK_CONDITIONS_INTERVAL
const LOGBOOK_DELAY := 1            # MESSAGES.LOGBOOK_DEFAULT_DELAY (seconds)
const MESSAGE_SECONDS := 90.0       # MESSAGES.CUSTOM_MSG_VISIBLE_FOR
const PIRATE_SHIPS_SUNK := "_pirate_ships_sunk"
const PERIODIC := ["player_gold_greater", "player_gold_less", "settlement_balance_greater",
	"player_balance_greater", "settlement_inhabitants_greater", "player_inhabitants_greater",
	"player_res_stored_greater", "player_res_stored_less", "settlement_res_stored_greater",
	"player_total_earnings_greater", "settlement_produced_res_greater", "player_produced_res_greater",
	"buildings_connected_to_warehouse_gt", "buildings_connected_to_warehouse_lt",
	"buildings_connected_to_building_gt", "buildings_connected_to_building_lt", "building_in_range",
	"buildings_supplied_gt",
	"time_passed", "player_number_of_ships_gt", "player_number_of_ships_lt", "player_ships_of_type_gt",
	"player_trade_routes_gt", "pirate_ships_sunk_gt"]

var main: Main
var file := ""                # gen/scenarios/<file>.json ("": no scenario, the fork's dummy handler)
var events: Array = []        # {"actions": [{"type", "arguments"}], "conditions": [...]}, in file order
var vars := {}                # set_var, var_eq, ...
var sleep_until := 0          # wait: nothing of the scenario happens before this tick
var pending: Array = []       # [tick, kind, value]: actions, logbook entries, checks for later
var next_check := 0           # the next periodic check
var won := false              # its "win" action ran
var win_shown := true         # its window was shown (false: the game was saved while the winning ship sank)
var _started := false
var _checking := false


func _init(view: Main) -> void:
	main = view


func active() -> bool:
	return file != "" and _started


## Index of the scenarios (gen/scenarios/index.json): [{name, display, langs: {lang: {file,
## map, difficulty, author, description}}}], tutorials first.
static func index() -> Array:
	var path := "res://gen/scenarios/index.json"
	if not FileAccess.file_exists(path):
		return []
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	return d if d is Array else []


static func read(name: String) -> Dictionary:
	var path := "res://gen/scenarios/%s.json" % name.validate_filename()  # a saved game names it
	if not FileAccess.file_exists(path):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	return d if d is Dictionary else {}


## _find_scenario: a scenario's file from its file name or its name (then the English one;
## the game has no language setting yet). The name as it is when there is no such scenario.
static func find(name_or_file: String) -> String:
	if read(name_or_file).has("events"):
		return name_or_file
	for e in index():
		if str(e.name) == name_or_file and not e.langs.is_empty():
			return str(e.langs["en"].file) if e.langs.has("en") else str(e.langs.values()[0].file)
	push_error("scenario '%s' not found" % name_or_file)
	return name_or_file


## The tutorials are played with one seed (the same forest, fish and deposits on their island
## every time): their task card's places are those the tutorial bot checks.
const FIXED_SEEDS := {"tutorial": 1, "tutorial_at_sea": 2}


## A scenario's fixed seed (-1: a new one each game).
static func fixed_seed(file: String) -> int:
	var name := file.get_file().get_basename()
	if name.rfind("_") > 0:
		name = name.substr(0, name.rfind("_"))  # (tutorial_en -> tutorial)
	return int(FIXED_SEEDS.get(name, -1))


## The map a scenario is played on (metadata.mapfile without .sqlite).
static func map_of(name: String) -> String:
	var meta: Dictionary = read(name).get("metadata", {})
	return str(meta.get("mapfile", str(read(name).get("mapfile", "")))).trim_suffix(".sqlite")


## A new game of this scenario.
func load_file(name: String) -> bool:
	var d := read(name)
	if not d.has("events"):
		push_error("no scenario %s" % name)
		return false
	file = name
	events = d.events.duplicate(true)
	return true


## ScenarioEventHandler.start: the game runs (a new one or a loaded one).
func start() -> void:
	if file == "" or _started:
		return
	_started = true
	var sim = main.sim
	# Island.add_existing_settlement: a new settlement and every one that grows (any player's)
	sim.settlement_founded.connect(func(_st): check_events("settlements_num_greater"))
	sim.settlement_range_changed.connect(func(_st, _cells): check_events("settlements_num_greater"))
	# Player.notify_settler_reached_level: any player's new tier (the condition asks the local one)
	sim.tier_reached.connect(func(_owner, _level): check_events("settler_level_greater"))
	sim.combat.sunk.connect(_on_sunk)
	# a good in store for a moment only (the pioneers take the first cloth at once) is seen too,
	# not only when the periodic check falls on it
	sim.inventory_changed.connect(func(): schedule_check("settlement_res_stored_greater", true))
	var Tutorial := preload("res://scripts/tutorial.gd")
	if Tutorial.wanted(file) and main.tutorial == null:  # the task card of Tutorial 1
		main.tutorial = Tutorial.new(main)
		main.add_child(main.tutorial)
	if won and not win_shown:  # saved before the win window came: the closing pages, then the window
		if main.tutorial != null and not logbook_due():  # (pages already written: shown again)
			main.logbook.open.call_deferred("logbook")
		_after_pages.call_deferred(main)
	check_events("game_started")  # also when a game is loaded, as the fork's start()
	if next_check <= sim.tick:
		next_check = sim.tick + CHECK_SECONDS * TPS


## After every tick of the simulation.
func tick() -> void:
	if not active():
		return
	var now: int = main.sim.tick
	while not pending.is_empty() and int(pending[0][0]) <= now:
		var e: Array = pending.pop_front()
		match str(e[1]):
			"action":
				_run(e[2])
			"logbook":
				_write_logbook(e[2])
			"check":
				check_events(str(e[2]))
			"drop":
				events.clear()
	if now >= next_check:
		next_check = now + CHECK_SECONDS * TPS
		for c in PERIODIC:
			check_events(c)
	if main.tutorial != null:
		main.tutorial.supply()


func _later(at: int, kind: String, value) -> void:
	var i := pending.size()
	while i > 0 and int(pending[i - 1][0]) > at:
		i -= 1
	pending.insert(i, [at, kind, value])


## schedule_check: the conditions of that type next tick (a building just built); once per
## tick (a dragged trail is a build for every tile).
## now: still after this tick (a change inside sim.step, whose tick is already counted: a
## good stored and taken again in the next step is seen), else after the next one.
func schedule_check(condition: String, now := false) -> void:
	if not active():
		return
	var at: int = main.sim.tick + (0 if now else 1) + maxi(0, sleep_until - main.sim.tick)
	for e in pending:
		if int(e[0]) == at and str(e[1]) == "check" and str(e[2]) == condition:
			return
	_later(at, "check", condition)


## check_events: the events with a condition of this type whose conditions all hold run.
func check_events(condition: String) -> void:
	if not active():
		return
	if _checking:  # an action told of a change (a tier reached): looked at next tick
		_later(main.sim.tick + 1, "check", condition)
		return
	_checking = true
	var done := []
	for ev in events:
		if not ev.conditions.any(func(c): return str(c.type) == condition):
			continue
		if ev.conditions.all(func(c): return _holds(c)):
			done.append(ev)
			for a in ev.actions:
				if main.sim.tick < sleep_until:  # schedule_action
					_later(sleep_until, "action", a)
				else:
					_run(a)
	for ev in done:
		events.erase(ev)
	_checking = false


func _on_sunk(ship: Dictionary) -> void:
	if str(ship.get("owner", "")) == "pirate":  # combat.sink: sunk in a fight
		vars[PIRATE_SHIPS_SUNK] = int(vars.get(PIRATE_SHIPS_SUNK, 0)) + 1


# --- conditions (conditions.py) --------------------------------------------------------------------

func _holds(c: Dictionary) -> bool:
	var a: Array = c.get("arguments", [])
	var sim = main.sim
	var mine := _settlements()
	match str(c.type):
		"game_started":
			return true
		"settlements_num_greater":
			return mine.size() > int(a[0])
		"settler_level_greater":
			return int(sim.player.settler_level) > int(a[0])
		"player_gold_greater":
			return int(sim.player.gold) > int(a[0])
		"player_gold_less":
			return int(sim.player.gold) < int(a[0])
		"settlement_balance_greater":
			return mine.any(func(st): return _balance(st) > int(a[0]))
		"player_balance_greater":
			return mine.reduce(func(s, st): return s + _balance(st), 0) > int(a[0])
		"settlement_inhabitants_greater":
			return mine.any(func(st): return sim.inhabitants(st) > int(a[0]))
		"player_inhabitants_greater":
			return mine.reduce(func(s, st): return s + sim.inhabitants(st), 0) > int(a[0])
		"building_num_of_type_greater":
			return mine.any(func(st): return _of_kind(st, str(a[0])).size() > int(a[1]))
		"player_res_stored_greater":
			return mine.reduce(func(s, st): return s + int(st.inventory.get(str(a[0]), 0)), 0) > int(a[1])
		"player_res_stored_less":
			return mine.reduce(func(s, st): return s + int(st.inventory.get(str(a[0]), 0)), 0) < int(a[1])
		"settlement_res_stored_greater":
			return mine.any(func(st): return int(st.inventory.get(str(a[0]), 0)) > int(a[1]))
		"player_total_earnings_greater":
			return mine.reduce(func(s, st): return s + int(st.trade.income) - int(st.trade.expenses), 0) > int(a[0])
		"settlement_produced_res_greater":
			return mine.any(func(st): return int(st.get("produced", {}).get(str(a[0]), 0)) > int(a[1]))
		"player_produced_res_greater":
			return mine.reduce(func(s, st): return s + int(st.get("produced", {}).get(str(a[0]), 0)), 0) > int(a[1])
		"buildings_connected_to_warehouse_gt":
			return _connected(str(a[0]), ["warehouse", "storagetent"]) > int(a[1])
		"buildings_connected_to_warehouse_lt":
			return _connected(str(a[0]), ["warehouse", "storagetent"]) < int(a[1])
		"buildings_connected_to_building_gt":
			return _connected(str(a[0]), [str(a[1])]) > int(a[2])
		"buildings_connected_to_building_lt":
			return _connected(str(a[0]), [str(a[1])]) < int(a[2])
		"building_in_range":
			return _in_range(str(a[0]), str(a[1]))
		"buildings_supplied_gt":  # (ours) a path to a warehouse or storage tent its collector reaches
			return _supplied(str(a[0])) > int(a[1])
		"time_passed":
			return sim.tick >= int(a[0]) * TPS
		"var_eq":
			return vars.has(str(a[0])) and vars[str(a[0])] == a[1]
		"var_gt":
			return vars.has(str(a[0])) and float(vars[str(a[0])]) > float(a[1])
		"var_lt":
			return vars.has(str(a[0])) and float(vars[str(a[0])]) < float(a[1])
		"player_number_of_ships_gt":
			return _ships_of(_owner_id(a[0])).size() > int(a[1])
		"player_number_of_ships_lt":
			return _ships_of(_owner_id(a[0])).size() < int(a[1])
		"player_ships_of_type_gt":
			return _ships_of(sim.me).filter(func(s): return str(s.get("unit", "")) == str(a[0])).size() > int(a[1])
		"player_trade_routes_gt":
			return _ships_of(sim.me).filter(func(s): return s.has("route") and bool(s.route.get("enabled", false)) \
				and s.route.get("waypoints", []).size() >= 2 \
				and _moves_goods(s.route)).size() > int(a[0])
		"pirate_ships_sunk_gt":
			return int(vars.get(PIRATE_SHIPS_SUNK, 0)) > int(a[0])
	push_warning("scenario: unknown condition %s" % c.type)
	return false


## A route that carries something: a good loaded at one stop and unloaded at another.
func _moves_goods(route: Dictionary) -> bool:
	var wps: Array = route.get("waypoints", [])
	for i in wps.size():
		for r in wps[i].get("res", {}):
			if int(wps[i].res[r]) <= 0:
				continue
			for j in wps.size():
				if j != i and wps[j].get("wh") != wps[i].get("wh") and int(wps[j].get("res", {}).get(r, 0)) < 0:
					return true
	return false


func _settlements() -> Array:
	return main.sim.settlements.filter(func(st): return str(st.owner) == main.sim.me)


func _of_kind(st: Dictionary, kind: String) -> Array:
	return main.sim.of_kind(kind).filter(func(b): return not b.get("removed", false) and is_same(main.sim.settlement_of(b), st))


## Settlement.balance: last month's taxes and sales less running costs and purchases.
func _balance(st: Dictionary) -> int:
	var sim = main.sim
	var out := 0
	for b in sim.buildings:
		if is_same(sim.settlement_of(b), st):
			out += int(b.get("last_tax", 0)) - int(sim.running_cost(b))
	var trade: Array = sim.trader.last_month(st.trade)
	return out + int(trade[0]) - int(trade[1])


## player_id is a world id in the fork (1: the first player); here an owner id, or the first player.
func _owner_id(id) -> String:
	return str(id) if main.sim.player_by_id(str(id)) != null else main.sim.LOCAL


func _ships_of(owner: String) -> Array:
	return main.sim.ships.filter(func(s): return str(s.get("owner", "")) == owner and not s.get("removed", false))


## _building_connected_to_any_of: buildings of the kind with a way on roads (and squares) to one
## of the others, all of the player's settlements.
func _connected(kind: String, others: Array) -> int:
	var sim = main.sim
	var target := {}
	var from := []
	for st in _settlements():
		from.append_array(_of_kind(st, kind))
		for k in others:
			for b in _of_kind(st, k):
				for c in sim.cells_of(b):
					target[c] = true
	var n := 0
	for b in from:
		if _reaches(b, target):
			n += 1
	return n


## Buildings of a kind whose collectors can fetch from a store: a warehouse or storage tent of
## their settlement within their radius, joined by a path (a path alone is not enough).
func _supplied(kind: String) -> int:
	var n := 0
	for st in _settlements():
		for b in _of_kind(st, kind):
			if _joined_in_reach(b):
				n += 1
	return n


## The stores (warehouse, storage tent) of its settlement within the building's radius.
func _stores_in_reach(b: Dictionary) -> Array:
	var sim = main.sim
	var st = sim.settlement_of(b)
	if st == null:
		return []
	var r: int = int(main.world.buildings[b.kind].radius)
	var out := []
	for k in ["warehouse", "storagetent"]:
		for s in _of_kind(st, k):
			if sim.rects_distance2(b, s) <= r * r:
				out.append(s)
	return out


## The task's rule (the fork's "connected to the warehouse", within reach): a path to a store
## within its radius.
func _joined_in_reach(b: Dictionary) -> bool:
	var target := {}
	for s in _stores_in_reach(b):
		for c in main.sim.cells_of(s):
			target[c] = true
	return not target.is_empty() and _reaches(b, target)


## Whether its collector can fetch goods: a store within its radius that it can walk to (the
## boat builder's BuildingCollector walks across the land, it needs no path).
func supplied_one(b: Dictionary) -> bool:
	for s in _stores_in_reach(b):
		if not main.sim.find_path({"type": "BuildingCollector"}, b, s).is_empty():
			return true
	return false


func _reaches(b: Dictionary, target: Dictionary) -> bool:
	var sim = main.sim
	var own := {}
	var queue := []
	for c in sim.cells_of(b):
		own[c] = true
		queue.append(c)
	var seen := own.duplicate()
	var i := 0
	while i < queue.size():
		var c: Vector2i = queue[i]
		i += 1
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if seen.has(n):
				continue
			seen[n] = true
			if target.has(n):
				return true
			if sim.roads.has(n) or sim.path_cells.has(n):
				queue.append(n)
	return false


## _building_in_range_of: a building of kind1 with one of kind2 within its radius, in one settlement.
func _in_range(kind1: String, kind2: String) -> bool:
	var sim = main.sim
	for st in _settlements():
		for b in _of_kind(st, kind1):
			var r: int = int(main.world.buildings[kind1].radius)
			for b2 in _of_kind(st, kind2):
				if sim.rects_distance2(b, b2) <= r * r:
					return true
	return false


# --- actions (actions.py) --------------------------------------------------------------------------

func _run(action: Dictionary) -> void:
	var a: Array = action.get("arguments", [])
	var sim = main.sim
	match str(action.type):
		"message":  # [type, text...]
			for i in range(1, a.size()):
				main.ui.add_custom(str(a[i]), null, MESSAGE_SECONDS)
		"db_message":
			main.ui.add_message(str(a[0]))
		"logbook":  # after LOGBOOK_DELAY
			_later(sim.tick + LOGBOOK_DELAY * TPS, "logbook", a)
		"win":
			_win()
		"goal_reached":
			pass
		"lose":
			main.ui.add_message("YOU_LOST")
			Audio.play_ui("lose.ogg", 0.7, "sounds/events/scenario")
			_later(sim.tick + 1, "drop", null)
		"set_var":
			vars[str(a[0])] = a[1]
			for c in ["var_eq", "var_lt", "var_gt"]:
				_later(sim.tick + 1, "check", c)
		"wait":
			_sleep(int(a[0]) * TPS)
		"alter_inventory":
			for st in _settlements():
				var w = _warehouse(st)
				if w != null:
					sim.alter(w, str(a[0]), int(a[1]))
		"highlight_position":  # [where, play_sound, colour]
			var color := Color.BLACK
			if a.size() > 2:
				color = Color8(int(a[2][0]), int(a[2][1]), int(a[2][2]))
			main.ui.minimap.highlight(Vector2(float(a[0][0]), float(a[0][1])), color)
			if a.size() > 1 and bool(a[1]):
				Audio.play_ui("ships_bell.ogg")
		"change_increment":  # change_tier: the player reaches that tier
			var w = null
			for st in _settlements():
				w = _warehouse(st) if w == null else w
			if w != null:
				sim.player_reached_level(sim.player, int(a[0]) - 1, w.origin)
		"spawn_ships":  # [owner, unit, number, x, y]
			var owner := _owner_id(a[0])
			var center := Vector2i(int(a[3]), int(a[4]))
			var left := int(a[2])
			var radius := int(sqrt(left))
			while left > 0 and radius < 50:
				for dx in range(-radius, radius + 1):
					for dy in range(-radius, radius + 1):
						var p := center + Vector2i(dx, dy)
						if left == 0 or Vector2(dx, dy).length() > radius or not sim.sea.call(p) or sim.traffic.on(p) != null:
							continue
						sim.add_ship(p, {}, -1, {}, str(a[1]), "", owner)
						left -= 1
				radius += 1
		_:
			push_warning("scenario: unknown action %s" % action.type)


func _warehouse(st: Dictionary):
	for b in main.sim.of_kind("warehouse"):
		if is_same(main.sim.settlement_of(b), st) and not b.get("removed", false):
			return b
	return null


## ScenarioEventHandler.sleep: what was to come comes that much later.
func _sleep(ticks: int) -> void:
	var now: int = main.sim.tick
	sleep_until = now + ticks
	for e in pending:
		e[0] = int(e[0]) + ticks
	next_check += ticks


func _write_logbook(params: Array) -> void:
	# with the tutorial's task card the journal does not open by itself ("More..." on the card)
	# (the closing pages come after the last task: the card opens the journal when it goes)
	# (nor while the ship that ended the tutorial still goes under: the card opens it after that)
	var sinking: bool = main.combatfx != null and main.combatfx.sinking_left() > 0.0
	main.logbook.add_entry(params, main.tutorial == null or (not main.tutorial.on() and not sinking))


## do_win: paused, the message and the sound; play on or leave.
func _win() -> void:
	won = true
	win_shown = false
	var left: float = main.combatfx.sinking_left() if main.combatfx != null else 0.0
	var wait := left + 1.0 if left > 0.0 else 0.0  # the ship that won it still goes under: the window after it
	var view := main
	if wait > 0.0:
		await view.get_tree().create_timer(wait).timeout
	_after_pages(view)


## The win window after the last pages (written a moment after the last task), once the player
## has closed them; also after loading a game saved before the window came.
func _after_pages(view) -> void:
	while _waiting_for(view) and (view.logbook.is_open() or logbook_due()):
		await view.get_tree().process_frame
	if _waiting_for(view):  # (else left or loaded meanwhile: a save of these seconds shows it after loading)
		_show_win()


## A page for the logbook is still to come (LOGBOOK_DELAY after its event).
func logbook_due() -> bool:
	return pending.any(func(e): return str(e[1]) == "logbook")


func _waiting_for(view) -> bool:
	return is_instance_valid(view) and view.is_inside_tree() and view.scenario == self and not win_shown


func _show_win() -> void:
	win_shown = true
	var rate: int = main.tick_rate if main.tick_rate > 0 else 16
	main.set_speed(0)
	main.ui.add_message("YOU_HAVE_WON")
	Audio.play_ui("win.ogg", 0.6, "sounds/events/scenario")  # (the fork: 10, full volume, far above the music)
	Dialogs.confirm(main, "You have won!", "You have completed this scenario. Do you want to continue playing?",
		func(): main.set_speed(rate), true,
		func(): main.get_tree().change_scene_to_file("res://scenes/menu.tscn"))


# --- saving ----------------------------------------------------------------------------------------

func save_state() -> Dictionary:
	if file == "":
		return {}
	return {"file": file, "events": events, "vars": vars, "sleep_until": sleep_until, "pending": pending,
		"next_check": next_check, "won": won, "win_shown": win_shown}


func load_state(d: Dictionary) -> void:
	file = str(d.get("file", ""))
	events = d.get("events", [])
	vars = d.get("vars", {})
	sleep_until = int(d.get("sleep_until", 0))
	pending = d.get("pending", [])
	next_check = int(d.get("next_check", 0))
	won = bool(d.get("won", false))
	win_shown = bool(d.get("win_shown", true))
