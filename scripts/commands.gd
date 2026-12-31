extends RefCounted
## What a player orders (the fork's horizons/command): the interface changes the simulation
## only through here. A command is a name and plain values (ids, tiles, numbers, words), so
## it can be sent to the other players' computers, which all carry it out in the same tick.
## Single player: at once (delay 0). With a delay (multiplayer) an order waits in `queue` for
## the tick it is due in and is carried out by run_due() before that tick: what it returns
## comes too late for the click then. Not all orders are here yet: audit/COMMANDS.md.

const Main := preload("res://scripts/main.gd")

var main: Main
var log: Array = []  # tests: [tick, name, args as JSON, player] of what was carried out, when `record` is on
var record := false
var delay := 0  # ticks between an order and the tick it is carried out in
var done := {}  # player -> orders carried out (tests)
var queue := {}  # due tick -> [[player, name, args], ...] in the order given
## MPManager.get_builds_in_construction: this computer's builds given but not yet carried out,
## [kind, origin, rotation, costs or {} (from a ship)]; the interface takes their tiles and
## goods as taken. Only while orders wait (multiplayer); empty while carrying one out.
var waiting: Array = []
var executing := false
var given := 0  # orders the local player gave (tests: a window that only shows gives none)
## not bound to a tick: the speed (no tick comes while paused) and the chat
const AT_ONCE := ["speed_up", "speed_down", "toggle_pause", "chat"]


func _init(view: Main) -> void:
	main = view


## The local player orders; what the command returns (null: refused, or it waits in the queue).
## Waiting in the queue it returns what the interface may expect (it shows and sounds that
## at once, as the fork's tools do); if the order fails when it is carried out, _tell_failed.
func give(name: String, args: Array):
	given += 1
	if (Net.active() and Net.main == main) or (delay > 0 and name not in AT_ONCE):
		_note_waiting(name, args)
	if Net.active() and Net.main == main:  # the host gives it its tick
		Net.order(name, args)
		return _expected(name, args)
	if delay > 0 and name not in AT_ONCE:
		enqueue(main.sim.tick + delay, main.sim.me, name, args)
		return _expected(name, args)
	return execute(main.sim.me, name, args)


## What an order that waits for its tick returns at once (the interface shows that).
func _expected(name: String, args: Array):
	match name:
		"trails", "trees":
			return args[0].size()
		"build", "found", "sail", "transfer", "equip", "unequip", "route":
			return true
		"deal":
			return 0
	return null


## An order for a later tick (from the network, or delayed).
func enqueue(due: int, player: String, name: String, args: Array) -> void:
	if not queue.has(due):
		queue[due] = []
	queue[due].append([player, name, args])


## Before the simulation's next tick: the orders due now, in the order they came.
func run_due() -> void:
	var due: Array = queue.get(main.sim.tick, [])
	queue.erase(main.sim.tick)
	for e in due:
		var result = execute(str(e[0]), str(e[1]), e[2])
		if str(e[0]) == main.sim.me:
			_tell_failed(str(e[1]), e[2], result)


var _told_at := -1  # Build._notify_aborted: one message a tick


## An order of this computer's player that waited in the queue: the player is told what the
## interface could not tell at the click (circumstances changed meanwhile, as in the fork's
## Build._notify_aborted), and a ship's new way is shown.
func _tell_failed(name: String, a: Array, result) -> void:
	var tile = null
	match name:
		"build", "found":
			if not result:
				var i := 0 if name == "build" else 1
				tile = Vector2i(int(a[i + 1]), int(a[i + 2]))
				if _told_at != main.sim.tick:
					main.explain_problem(str(a[i]), tile, int(a[i + 3]))
		"trails":
			if int(result) == 0 and not a[0].is_empty() and _told_at != main.sim.tick:
				tile = Vector2i(int(a[0][0][0]), int(a[0][0][1]))
				main.explain_trail(tile)
		"trees":
			if int(result) == 0 and not a[0].is_empty() and _told_at != main.sim.tick:
				tile = Vector2i(int(a[0][0][0]), int(a[0][0][1]))
				main.explain_problem("tree", tile, 45)
		"sail":
			tile = Vector2i(int(a[1]), int(a[2]))
			if result:
				var s = _ship(main.sim.me, a[0])
				if s != null:
					main.ui.minimap.show_path(s)
				tile = null
			else:
				main.ui.add_message(main.move_failed_message(tile), tile)
		"transfer", "equip", "unequip":
			if not result:
				Audio.special("error")
	if tile != null:
		_told_at = main.sim.tick


func _note_waiting(name: String, args: Array) -> void:
	if name == "build":
		waiting.append([str(args[0]), Vector2i(int(args[1]), int(args[2])), int(args[3]), args])
	elif name == "found":
		waiting.append([str(args[1]), Vector2i(int(args[2]), int(args[3])), int(args[4]), args])


## The values each order takes (the fork's commands check theirs, NetworkInterface): an order
## from another computer may be anything, so its form is checked before anything is done.
## i: a whole number (ids, tiles, amounts; within MAX_NUMBER, so no sum overflows), f: a
## number, b: true/false, s: a word or text (at most MAX_TEXT), c: a list of tiles, *: as it is.
const ARGS := {"speed_up": "", "speed_down": "", "toggle_pause": "", "chat": "s",
	"tax": "iif", "upgrades": "iib", "trade_slot": "iisbi", "trade_clear": "ii", "rename": "sis",
	"line": "ii", "yard_order": "is", "yard_pause": "i", "tower_toggle": "i", "yard_cancel": "i", "yard_remove": "ii",
	"sail": "iii", "attack": "isi", "stance": "is", "equip": "i", "unequip": "i", "transfer": "isi",
	"discard": "i", "deal": "iisib", "give_up": "i", "diplomacy": "ss", "build": "siii*",
	"found": "isiii*b", "trails": "c", "trees": "c", "tear": "c", "tear_range": "i"}
## route: [ship, what, ...]: what comes after "what"
const ROUTE_ARGS := {"append": "i", "remove": "i", "move": "is", "switch": "is", "set": "isi", "unset": "is",
	"wait_load": "b", "wait_unload": "b", "start": "", "stop": ""}
const MAX_NUMBER := 1000000000
const MAX_TEXT := 200
const MAX_CELLS := 20000
const MAX_NAME := 40  # a settlement's or ship's name


## Whether the values have the form the order takes.
static func valid(name: String, args) -> bool:
	if not args is Array:
		return false
	var form := ""
	if name == "route":
		if args.size() < 2 or not _fits("i", args[0]) or not _fits("s", args[1]) \
				or not ROUTE_ARGS.has(str(args[1])):
			return false
		form = "is" + str(ROUTE_ARGS[str(args[1])])
	elif ARGS.has(name):
		form = ARGS[name]
	else:
		return false
	if args.size() != form.length():
		return false
	for i in form.length():
		if not _fits(form[i], args[i]):
			return false
	return true


static func _number(v) -> bool:
	return (v is int or v is float) and is_finite(float(v)) and absf(float(v)) <= MAX_NUMBER


static func _fits(kind: String, v) -> bool:
	match kind:
		"i":
			return _number(v)
		"f":
			return _number(v)
		"b":
			return v is bool or v is int
		"s":
			return (v is String or v is StringName) and str(v).length() <= MAX_TEXT
		"c":
			if not v is Array or v.size() > MAX_CELLS:
				return false
			for c in v:
				if c is Vector2i:
					continue
				if not c is Array or c.size() != 2 or not _number(c[0]) or not _number(c[1]):
					return false
			return true
	return true  # "*"


## A name typed by a player (a ship, a settlement, a player): no line breaks or other control
## characters, not too long.
static func clean_name(text: String, longest := MAX_NAME) -> String:
	var out := ""
	for ch in text:
		if ch.unicode_at(0) >= 32 and ch.unicode_at(0) != 127:
			out += ch
	return out.strip_edges().left(longest)


## Carried out for a player; null when it is not (no longer) possible or not allowed.
func execute(player: String, name: String, args: Array):
	if not has_method("_do_" + name) or not valid(name, args):
		push_error("no such command or wrong values: %s %s" % [name, str(args).left(200)])
		return null
	if record:
		log.append([main.sim.tick, name, JSON.stringify(args), player])
	done[player] = int(done.get(player, 0)) + 1
	if player == main.sim.me and name in ["build", "found"]:
		for i in waiting.size():
			if waiting[i][3] == args:
				waiting.remove_at(i)
				break
	executing = true
	var result = call("_do_" + name, player, args)
	executing = false
	return result


## The tiles of this computer's waiting builds (Buildable._check_buildings).
func waiting_overlaps(cells: Array) -> bool:
	if waiting.is_empty() or executing:
		return false
	for w in waiting:
		for c in main._footprint(str(w[0]), w[1], int(w[2])):
			if c in cells:
				return true
	return false


## The goods of this computer's waiting builds (Build.check_resources: reserved_res), summed
## (the fork keeps only the last build's costs of a good).
func waiting_costs() -> Dictionary:
	var out := {}
	if executing:
		return out
	for w in waiting:
		if str(w[3][0]) == str(w[0]):  # a build in a settlement (from a ship: the ship pays)
			var costs: Dictionary = main.world.buildings[str(w[0])].costs
			for r in costs:
				out[r] = int(out.get(r, 0)) + int(costs[r])
	return out


# --- the game: speed and chat (the fork's SpeedUpCommand, SpeedDownCommand, TogglePauseCommand,
# Chat): for every player of the game -------------------------------------------------------------

## [] SpeedUpCommand
func _do_speed_up(_player: String, _a: Array):
	main._change_speed(1)


## [] SpeedDownCommand
func _do_speed_down(_player: String, _a: Array):
	main._change_speed(-1)


## [] TogglePauseCommand
func _do_toggle_pause(_player: String, _a: Array):
	main.toggle_pause()


## [text] Chat: "{player}: {message}" to everyone
func _do_chat(player: String, a: Array):
	var text := str(a[0]).strip_edges()
	if text == "":  # cmd_chatmsg.validate
		return
	var p = main.sim.player_by_id(player)
	main.send_chat(text, main.player_name if player == main.sim.me or p == null else str(p.name))


# --- what the ids stand for; only the player's own ------------------------------------------------

func _ship(player: String, id):
	for s in main.sim.ships:
		if int(s.id) == int(id):
			return s if str(s.get("owner", "")) == player and not s.get("removed", false) else null
	return null


func _building(player: String, id):
	for b in main.sim.buildings:
		if int(b.id) == int(id):
			return b if main.sim.building_owner(b) == player else null
	return null


func _settlement(player: String, id):
	var st = main.sim.settlement_by_id(int(id))
	return st if st != null and str(st.owner) == player else null


# --- settlements ----------------------------------------------------------------------------------

## [settlement, tier, tax] SetTaxSetting
func _do_tax(player: String, a: Array):
	var st = _settlement(player, a[0])
	if st != null and int(a[1]) >= 0 and int(a[1]) < st.tax.size():
		main.sim.set_tax(st, int(a[1]), float(a[2]))
	return st != null and int(a[1]) >= 0 and int(a[1]) < st.tax.size()


## [settlement, tier, allowed] SetSettlementUpgradePermissions
func _do_upgrades(player: String, a: Array):
	var st = _settlement(player, a[0])
	if st != null and int(a[1]) >= 0 and int(a[1]) < st.perms.size():
		main.sim.set_upgrade_permission(st, int(a[1]), bool(a[2]))


## [settlement, slot, good, selling, limit] SetTradeSlot
func _do_trade_slot(player: String, a: Array):
	var st = _settlement(player, a[0])
	if st != null and _slot_ok(a[1]) and int(a[1]) < st.trade.slots.size() and _tradeable(a[2]):
		main.sim.trader.set_slot(st.trade, int(a[1]), str(a[2]), bool(a[3]),
				clampi(int(a[4]), 0, main.sim.trader.ITEMS_PER_TRADE_SLOT))


## [settlement, slot] ClearTradeSlot
func _do_trade_clear(player: String, a: Array):
	var st = _settlement(player, a[0])
	if st != null and _slot_ok(a[1]):
		main.sim.trader.clear_slot(st.trade, int(a[1]))


func _slot_ok(i) -> bool:
	return int(i) >= 0 and int(i) < main.sim.trader.SLOTS_BY_TIER.max()


func _tradeable(r) -> bool:
	return main.world.resources.has(str(r)) and bool(main.world.resources[str(r)].get("tradeable", false))


func _good(r) -> bool:
	return main.world.resources.has(str(r))


## ["settlement" or "ship", id, name] RenameObject
func _do_rename(player: String, a: Array):
	var o = _settlement(player, a[1]) if a[0] == "settlement" else _ship(player, a[1]) if a[0] == "ship" else null
	var name := clean_name(str(a[2]))
	if o == null or name == "":
		return
	main.sim.names_used.erase(o.name)  # NamedComponent.set_name
	main.sim.names_used.append(name)
	o.name = name


# --- buildings ------------------------------------------------------------------------------------

## [building, line] ToggleActive
func _do_line(player: String, a: Array):
	var b = _building(player, a[0])
	if b != null and int(a[1]) >= 0 and int(a[1]) < b.lines.size():
		main.sim.unpaid_release(b, int(a[1]))
		main.sim.toggle_line(b, int(a[1]))


## [building, unit] AddProduction
func _do_yard_order(player: String, a: Array):
	var b = _building(player, a[0])
	if b != null and not main.sim.shipyard._line(b, str(a[1])).is_empty():
		if b.get("ship_job") == null:  # (else it only joins the queue: the gold rule still has the
			main.sim.unpaid_release(b)  # ship it paused, and starts it again)
		main.sim.shipyard.order(b, str(a[1]))


## [building] ToggleActive
func _do_tower_toggle(player: String, a: Array):
	var b = _building(player, a[0])
	if b != null:
		main.sim.unpaid_release(b)
		main.sim.toggle_tower(b)


func _do_yard_pause(player: String, a: Array):
	var b = _building(player, a[0])
	if b != null:
		main.sim.unpaid_release(b)
		main.sim.shipyard.toggle_pause(b)


## [building] CancelCurrentProduction
func _do_yard_cancel(player: String, a: Array):
	var b = _building(player, a[0])
	if b != null and b.get("ship_job") != null:
		main.sim.unpaid_release(b)  # the paused ship goes, the next one starts
		main.sim.shipyard.cancel_current(b)


## [building, place in the queue] RemoveFromQueue
func _do_yard_remove(player: String, a: Array):
	var b = _building(player, a[0])
	if b != null and int(a[1]) >= 0 and int(a[1]) < b.get("queue", []).size():
		main.sim.shipyard.remove_from_queue(b, int(a[1]))


# --- ships ----------------------------------------------------------------------------------------

## [ship, x, y] Act; whether it can go there
func _do_sail(player: String, a: Array):
	var s = _ship(player, a[0])
	return s != null and main.sim.combat.user_move(s, Vector2i(int(a[1]), int(a[2])))


## [ship, "ship" or "building", id] Attack
func _do_attack(player: String, a: Array):
	var s = _ship(player, a[0])
	if s == null or not main.sim.combat.is_warship(s):
		return
	for t in (main.sim.combat.all_ships() if a[1] == "ship" else main.sim.buildings):
		if int(t.id) == int(a[2]) and not t.get("removed", false):
			var owner: String = str(t.get("owner", "")) if a[1] == "ship" else main.sim.building_owner(t)
			if main.sim.are_enemies(player, owner):
				main.sim.combat.user_attack(s, t)
			return


## [ship, stance] SetStance
func _do_stance(player: String, a: Array):
	var s = _ship(player, a[0])
	if s != null:
		main.sim.combat.set_stance(s, str(a[1]))


## [ship] EquipWeaponFromInventory
func _do_equip(player: String, a: Array):
	var s = _ship(player, a[0])
	return s != null and main.sim.combat.is_warship(s) and main.sim.combat.equip(s)


## [ship] UnequipWeaponToInventory
func _do_unequip(player: String, a: Array):
	var s = _ship(player, a[0])
	return s != null and main.sim.combat.is_warship(s) and main.sim.combat.unequip(s)


## [ship, good, tons: unloaded, below 0 loaded] TransferResource; whether anything moved
func _do_transfer(player: String, a: Array):
	var s = _ship(player, a[0])
	return s != null and _good(a[1]) and main.sim.transfer(s, str(a[1]), int(a[2]))


## [ship] the cargo overboard
func _do_discard(player: String, a: Array):
	var s = _ship(player, a[0])
	if s != null:
		main.sim.discard_cargo(s)


## [settlement of another player, ship, good, tons, buying] BuyResource, SellResource: at the
## warehouse the ship lies at
func _do_deal(player: String, a: Array):
	var s = _ship(player, a[1])
	if s == null or not _tradeable(a[2]) or int(a[3]) <= 0:
		return 0
	var w = main.sim.trade_partner_near(s)
	var st = main.sim.settlement_of(w) if w != null else null
	if st == null or int(st.id) != int(a[0]) or str(st.owner) == player:
		return 0
	if bool(a[4]):
		return main.sim.trader.post_sells_to_ship(st, s, str(a[2]), int(a[3]))
	return main.sim.trader.post_buys_from_ship(st, s, str(a[2]), int(a[3]))


## [ship] RemoveUnit
func _do_give_up(player: String, a: Array):
	var s = _ship(player, a[0])
	if s != null:
		main.sim.combat.sink(s)


## [player, "ally" / "neutral" / "enemy"] AddAllyPair, AddNeutralPair, AddEnemyPair
func _do_diplomacy(player: String, a: Array):
	if a[1] in ["ally", "neutral", "enemy"] and main.sim.player_by_id(str(a[0])) != null:
		main.sim.set_diplomacy(player, str(a[0]), str(a[1]))


# --- trade routes (RouteConfigCommand, CreateRoute) ------------------------------------------------

## [ship, what, ...]
func _do_route(player: String, a: Array):
	var s = _ship(player, a[0])
	if s == null:
		return null
	var r = main.sim.routes
	var n: int = r.route(s).waypoints.size()
	var place: int = int(a[2]) if a.size() > 2 and not a[2] is bool else 0
	if a[1] in ["remove", "move", "switch", "set", "unset"] and (place < 0 or place >= n):
		return null
	match str(a[1]):
		"append":
			# a warehouse of a player one may trade with (RouteConfig.append_warehouse)
			var w = main.sim.warehouses().filter(func(e): return int(e.id) == int(a[2]))
			if n < r.MAX_ENTRIES and not w.is_empty() \
					and main.sim.can_trade(player, main.sim.building_owner(w[0])):
				r.append(s, int(a[2]))
		"remove":
			r.remove_waypoint(s, place)
		"move":
			if str(a[3]) in ["up", "down"]:
				r.move_waypoint(s, place, str(a[3]))
		"switch":
			r.toggle_load_unload(s, place, str(a[3]))
		"set":
			if _good(a[3]):
				r.add_to_resource_list(s, place, str(a[3]), clampi(int(a[4]), -1000000, 1000000))
		"unset":
			r.remove_from_resource_list(s, place, str(a[3]))
		"wait_load":
			r.set_wait_at_load(s, bool(a[2]))
		"wait_unload":
			r.set_wait_at_unload(s, bool(a[2]))
		"start":
			return r.enable(s)
		"stop":
			r.disable(s)
	return true


# --- building and tearing -------------------------------------------------------------------------

## [kind, x, y, rotation, action set] Build; whether it was built
func _do_build(player: String, a: Array):
	var kind := str(a[0])
	var at := Vector2i(int(a[1]), int(a[2]))
	if not main.world.buildings.has(kind) or main.world.buildings[kind].from_ship \
			or not main.can_build(kind, at, int(a[3]), true, player):
		return false
	main.sim.pay(main.world.buildings[kind].costs, main.sim.settlement_at(at))
	main._place(kind, at, int(a[3]), _set_of(kind, a[4]), player)
	return true


## [ship, kind, x, y, rotation, action set, unload] Build from a ship: a new settlement
func _do_found(player: String, a: Array):
	var s = _ship(player, a[0])
	var kind := str(a[1])
	var at := Vector2i(int(a[2]), int(a[3]))
	if s == null or not main.world.buildings.has(kind) or not main.world.buildings[kind].from_ship \
			or not main.can_build(kind, at, int(a[4]), true, player, s):
		return false
	main.sim.pay_from_ship(s, main.world.buildings[kind].costs)
	main._place(kind, at, int(a[4]), _set_of(kind, a[5]), player)
	# Build: the ship unloads what fits into the new settlement, wherever it lies within the
	# build distance (not only beside the warehouse)
	var st = main.sim.settlement_at(at)
	if bool(a[6]) and st != null:
		for r in s.inv.keys():
			main.sim.transfer_with(s, st, r, int(s.inv[r]))
	return true


## A set the kind has, else one is drawn.
func _set_of(kind: String, set) -> String:
	return str(set) if main.world.buildings[kind].sets.has(str(set)) else ""


## [[x, y], ...] trails, as far as the goods go; how many
func _do_trails(player: String, a: Array):
	var n := 0
	for c in a[0]:
		var p := Vector2i(int(c[0]), int(c[1]))
		var st = main.sim.settlement_at(p)
		if st != null and str(st.owner) == player and not main.roads.has(p) and main._road_ok(p) \
				and main.sim.can_afford(main.world.trail_costs, 1, st):
			main.sim.pay(main.world.trail_costs, st)
			main._place_road(p)
			n += 1
	return n


## [[x, y], ...] trees; how many
func _do_trees(player: String, a: Array):
	var n := 0
	for c in a[0]:
		n += int(main._plant_tree(Vector2i(int(c[0]), int(c[1])), player))
	return n


## [[x, y], ...] Tear: the buildings, trees and trails there
func _do_tear(player: String, a: Array):
	for c in a[0]:
		main._demolish(Vector2i(int(c[0]), int(c[1])), player)


## [building] Tear one whose range holds land: what falls outside goes with it
func _do_tear_range(player: String, a: Array):
	var b = _building(player, a[0])
	if b != null and main._demolishable(b, player):
		main._tear_down(b)
