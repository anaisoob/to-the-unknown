extends RefCounted
## Trade routes (horizons/world/traderoute.py): a ship sails from warehouse to warehouse
## and loads (amount > 0) or unloads (amount < 0) goods at each. With "wait at load" /
## "wait at unload" it stays until everything could be moved. Only the player's own
## settlements in the port (no foreign trade posts).
##
## ship.route = {"waypoints": [{"wh": warehouse id, "res": {res: amount}}], "current",
## "enabled", "wait_load", "wait_unload", "transfer" (null or what is still to move while
## waiting), "epoch" (stops scheduled calls of an older start)}

const MAX_ENTRIES := 5        # RouteConfig.MAX_ENTRIES
const SLOTS_PER_ENTRY := 4    # RouteConfig.SLOTS_PER_ENTRY
const RETRY := 16             # on_route_warehouse_reached again after a second
const BLOCKED_RETRY := 5 * 16  # MoveNotPossible: again in 5 seconds

var sim:  # held weakly: the simulation owns this (no reference cycle)
	get:
		return _sim.get_ref()
var _sim: WeakRef


func _init(simulation) -> void:
	_sim = weakref(simulation)


## CreateRoute: the ship's route, made empty the first time.
func route(ship: Dictionary) -> Dictionary:
	if ship.get("route") == null:
		ship.route = {"waypoints": [], "current": -1, "enabled": false, "wait_load": false,
			"wait_unload": false, "transfer": null, "transfer_list": null, "epoch": 0}
	return ship.route


func enabled(ship: Dictionary) -> bool:
	return ship.get("route") != null and bool(ship.route.enabled)


func warehouse(wp: Dictionary):
	for w in sim.warehouses():
		if int(w.id) == int(wp.wh):
			return w
	return null


# --- editing (RouteConfigCommand) -------------------------------------------------------------

func append(ship: Dictionary, warehouse_id: int) -> void:
	route(ship).waypoints.append({"wh": warehouse_id, "res": {}})


func move_waypoint(ship: Dictionary, position: int, direction: String) -> void:
	var r := route(ship)
	var was_enabled: bool = r.enabled
	if was_enabled:
		disable(ship)
	var n: int = r.waypoints.size()
	if (position >= n - 1 and direction == "down") or (position == 0 and direction == "up"):
		if was_enabled:
			enable(ship)
		return
	var new_pos := position - 1 if direction == "up" else position + 1
	r.waypoints.insert(new_pos, r.waypoints.pop_at(position))
	if was_enabled:
		enable(ship)


func remove_waypoint(ship: Dictionary, position: int) -> void:
	var r := route(ship)
	var was_enabled: bool = r.enabled
	if was_enabled:
		disable(ship)
	if position < r.waypoints.size():
		r.waypoints.remove_at(position)
	if was_enabled:
		enable(ship)  # may fail with too few waypoints now


func toggle_load_unload(ship: Dictionary, position: int, res: String) -> void:
	var list: Dictionary = route(ship).waypoints[position].res
	if list.has(res):
		list[res] = -int(list[res])


func add_to_resource_list(ship: Dictionary, position: int, res: String, amount: int) -> void:
	route(ship).waypoints[position].res[res] = amount


func remove_from_resource_list(ship: Dictionary, position: int, res: String) -> void:
	route(ship).waypoints[position].res.erase(res)


func set_wait_at_load(ship: Dictionary, flag: bool) -> void:
	route(ship).wait_load = flag


func set_wait_at_unload(ship: Dictionary, flag: bool) -> void:
	route(ship).wait_unload = flag


# --- sailing ------------------------------------------------------------------------------------

func can_enable(ship: Dictionary) -> bool:
	var seen := {}
	for wp in route(ship).waypoints:
		seen[int(wp.wh)] = true
	return seen.size() > 1


func enable(ship: Dictionary) -> bool:
	if not can_enable(ship):
		return false
	var r := route(ship)
	r.enabled = true
	r.epoch = int(r.epoch) + 1
	move_to_next(ship)
	return true


func disable(ship: Dictionary) -> void:
	var r := route(ship)
	r.enabled = false
	r.epoch = int(r.epoch) + 1
	sim.stop_ship(ship)


## Stops the route's waiting and retries without disabling it (a flight takes over).
func pause(ship: Dictionary) -> void:
	if ship.get("route") != null:
		ship.route.epoch = int(ship.route.epoch) + 1


func next_destination(ship: Dictionary, advance: bool):
	var r := route(ship)
	if not r.enabled or r.waypoints.size() < 2:
		return null
	if advance:
		r.current = posmod(int(r.current) + 1, r.waypoints.size())
	return r.waypoints[int(r.current)]


func _centre(w: Dictionary) -> Vector2:
	return Vector2(w.origin) + Vector2(sim.size_of(w) - Vector2i.ONE) / 2.0


## move_to_next_route_warehouse
func move_to_next(ship: Dictionary, advance := true) -> void:
	var wp = next_destination(ship, advance)
	if wp == null:
		return
	if advance:  # what was still to move belongs to the station it left (also after a restart)
		route(ship).transfer = null
		route(ship).transfer_list = null
	var w = warehouse(wp)
	if w == null:  # the warehouse is gone (shot down): the route cannot go on
		disable(ship)
		return
	var epoch: int = ship.route.epoch
	var c := _centre(w)
	var radius := float(sim.ship_data(ship).radius)
	if Vector2(sim.ship_cell(ship)).distance_to(c) <= radius and ship.seg == null:
		# already there: a second later, not at once (a ship in reach of two warehouses of
		# its route would go back and forth between them without end)
		sim.add_call(on_reached.bind(ship, epoch), RETRY)
		return
	# searched towards the warehouse (A*), not out in every direction: the same length
	var path: Array = sim.sea_path_near(sim.ship_cell(ship), c, radius)
	if not path.is_empty():
		var r: float = sim.near_radius  # (wider when the bay is full: a re-route looks there too)
		ship.next_goal = func(p: Vector2i) -> bool: return Vector2(p).distance_to(c) <= r
	if path.is_empty() or not sim.move_ship_path(ship, path, on_reached.bind(ship, epoch)):
		if not ship.route.has("blocked_since"):  # (not saved: told again 30 s after a load)
			ship.route.blocked_since = sim.tick
		sim.add_call(func():
			if _current(ship, epoch):
				move_to_next(ship, false), BLOCKED_RETRY)
		return
	ship.route.erase("blocked_since")


func _current(ship: Dictionary, epoch: int) -> bool:
	return not ship.get("removed", false) and ship.get("route") != null \
			and bool(ship.route.enabled) and int(ship.route.epoch) == epoch


## on_route_warehouse_reached: move the goods, wait if asked to, then sail on.
func on_reached(ship: Dictionary, epoch: int) -> void:
	if not _current(ship, epoch):
		return
	var r := route(ship)
	var wp: Dictionary = r.waypoints[int(r.current)]
	var w = warehouse(wp)
	var st = sim.settlement_of(w) if w != null else null
	if st == null:
		disable(ship)
		return
	var list: Dictionary = wp.res
	var todo: Dictionary = list
	if r.transfer != null:
		todo = _still_to_move(list, r.get("transfer_list"), r.transfer)
	# no messages from the second try on
	var status := _transfer(ship, st, todo, list, r.transfer != null)
	if (not status.space and r.wait_unload) or (not status.goods and r.wait_load):
		r.transfer = _left_of(list, r.get("transfer_list"), r.transfer, todo, status.remaining)
		r.transfer_list = list.duplicate()
		sim.add_call(on_reached.bind(ship, epoch), RETRY)
	else:
		r.transfer = null
		r.transfer_list = null
		move_to_next(ship)


## What is left of the list as it is now, for every good in it: its amount less all that
## moved of it on this stop (before this try and in it), so that a later change of the amount
## counts from what really moved (a good done already is kept too: lowered and raised again
## it was moving it twice). before/remaining: the state before this try (null: the first).
static func _left_of(list: Dictionary, before, remaining, todo: Dictionary, after: Dictionary) -> Dictionary:
	var out := {}
	for res in list:
		var now := int(list[res])
		var moved := 0
		if before != null and remaining != null and before.has(res):
			var was := int(before[res])
			if was != 0 and (was < 0) == (now < 0):  # turned load/unload: counts in full
				moved = was - int(remaining.get(res, 0))
		elif before == null and remaining != null and remaining.has(res):  # a 0.1 save: only what was left
			var left := int(remaining[res])
			if left == 0 or (left < 0) == (now < 0):
				moved = now - left
		moved += int(todo.get(res, 0)) - int(after.get(res, todo.get(res, 0)))
		out[res] = now - moved
	return out


## While the ship waits: what is still to move by the station's list as it is now. A good added
## meanwhile, or turned from load to unload, counts in full; a changed amount less what moved
## already; a removed one not at all. before: the list when `remaining` was left of it (null:
## a save from before 2026-12-08, only what was left then).
static func _still_to_move(list: Dictionary, before, remaining: Dictionary) -> Dictionary:
	var out := {}
	for res in list:
		var now := int(list[res])
		if now == 0:
			continue
		if before == null:
			var left := int(remaining.get(res, 0))
			if left != 0 and (left < 0) == (now < 0):
				out[res] = left
			continue
		var was := int(before.get(res, 0))
		if was == 0 or (was < 0) != (now < 0):
			out[res] = now
			continue
		var still := now - (was - int(remaining.get(res, 0)))
		if still != 0 and (still < 0) == (now < 0):
			out[res] = still
	return out


## _transfer_resources: {goods (the settlement had all to load), space (it took all to
## unload), remaining}. At another player's warehouse the ship buys and sells through its
## trade post (sell_resource / buy_resource); a permanent error counts as done.
func _transfer(ship: Dictionary, st: Dictionary, todo: Dictionary, list: Dictionary, quiet := false) -> Dictionary:
	var foreign := str(st.owner) != str(ship.get("owner", sim.LOCAL))
	var status := {"goods": true, "space": true, "remaining": todo.duplicate()}
	var keys: Array = todo.keys()
	keys.sort_custom(func(a, b): return int(a) < int(b))
	for res in keys:
		var amount: int = int(todo[res])
		if amount == 0:
			continue
		var wanted: int = int(list.get(res, 0))
		if amount > 0 and foreign:
			sim.trader.last_error_permanent = false
			var bought: int = sim.trader.post_sells_to_ship(st, ship, res, amount, quiet)
			if sim.trader.last_error_permanent:
				bought = amount  # waiting does not make sense
			if bought < int(status.remaining[res]) and _ship_free_for(ship, res) > 0 \
					and int(ship.inv.get(res, 0)) < wanted:
				status.goods = false
			status.remaining[res] = int(status.remaining[res]) - bought
		elif amount < 0 and foreign:
			sim.trader.last_error_permanent = false
			var sold: int = sim.trader.post_buys_from_ship(st, ship, res, -amount, quiet)
			if sim.trader.last_error_permanent:
				sold = -amount
			if sold < -int(status.remaining[res]) and int(ship.inv.get(res, 0)) > 0:
				status.space = false
			status.remaining[res] = int(status.remaining[res]) + sold
		elif amount > 0:  # load from the own settlement onto the ship
			amount = mini(amount, int(st.inventory.get(res, 0)))
			# goods still on board count: load only up to the route's amount
			if int(ship.inv.get(res, 0)) + amount > wanted:
				amount = maxi(0, wanted - int(ship.inv.get(res, 0)))
			var moved: int = sim.transfer_with(ship, st, res, -amount) if amount > 0 else 0
			if moved < int(status.remaining[res]) and _ship_free_for(ship, res) > 0 \
					and int(ship.inv.get(res, 0)) < wanted:
				status.goods = false
			status.remaining[res] = int(status.remaining[res]) - moved
		else:  # unload from the ship into the settlement
			amount = mini(-amount, int(ship.inv.get(res, 0)))
			amount = mini(amount, int(st.limit) - int(st.inventory.get(res, 0)))
			var moved: int = sim.transfer_with(ship, st, res, amount) if amount > 0 else 0
			if moved < -int(status.remaining[res]) and int(ship.inv.get(res, 0)) > 0:
				status.space = false
			status.remaining[res] = int(status.remaining[res]) + moved
	return status


## Inventory.get_free_space_for on a ship.
func _ship_free_for(ship: Dictionary, res: String) -> int:
	return sim.ship_free_for(ship, res)


## Ship.get_status with a route: "Trade route: going to / waiting at <settlement>".
func status_text(ship: Dictionary) -> String:
	var r := route(ship)
	var wp = r.waypoints[int(r.current)] if int(r.current) >= 0 and int(r.current) < r.waypoints.size() else null
	var w = warehouse(wp) if wp != null else null
	var st = sim.settlement_of(w) if w != null else null
	var where: String = st.name if st != null else "?"
	var text: String
	if ship.get("action", "") == "move":
		text = Lang.t("Trade route: going to {location}", {"location": where})
	else:
		text = Lang.t("Trade route: waiting at {position}", {"position": where})
	var full := full_note(ship)
	return text + ("\n" + full if full != "" else "")


## The port's: the goods to unload at the route's current stop that its storage has no room
## for, as a line for the player ("": none). The ship sailed on full without a word.
## The port's: also when the ship has found no way to its stop for BLOCKED_NOTE (its bay full
## of ships): it waited without a word and the route seemed broken.
const BLOCKED_NOTE := 30 * 16

func full_note(ship: Dictionary) -> String:
	if not enabled(ship):
		return ""  # (route() would give the ship an empty route)
	var r := route(ship)
	if int(r.current) < 0 or int(r.current) >= r.waypoints.size():
		return ""
	var wp = r.waypoints[int(r.current)]
	var w = warehouse(wp)
	var st = sim.settlement_of(w) if w != null else null
	if st == null:
		return ""
	if r.has("blocked_since") and sim.tick - int(r.blocked_since) >= BLOCKED_NOTE:
		return Lang.t("The ship cannot reach the warehouse in {location}: its harbour is full of ships.",
				{"location": st.name})
	var full := []
	for res in wp.res:
		if int(wp.res[res]) < 0 and int(ship.inv.get(res, 0)) > 0 \
				and int(st.inventory.get(res, 0)) >= int(st.limit):
			full.append(str(sim.world.resources[res].name))
	if full.is_empty():
		return ""
	return Lang.t("The storage in {location} is full: no room for {goods}.",
			{"location": st.name, "goods": ", ".join(full)})


# --- saving (TradeRoute.save / load) ---------------------------------------------------------

func save_route(ship: Dictionary):
	if ship.get("route") == null:
		return null
	var r: Dictionary = ship.route
	return {"waypoints": r.waypoints, "current": r.current, "enabled": r.enabled,
		"wait_load": r.wait_load, "wait_unload": r.wait_unload, "transfer": r.transfer,
		"transfer_list": r.get("transfer_list")}


## After the ships and buildings are there; fleeing: the flight takes the route up again.
func load_route(ship: Dictionary, d) -> void:
	if d == null:
		return
	var r := route(ship)
	r.waypoints = []
	for wp in d.waypoints:
		var res := {}
		for k in wp.res:
			res[str(k)] = int(wp.res[k])
		r.waypoints.append({"wh": int(wp.wh), "res": res})
	r.current = int(d.current)
	r.wait_load = bool(d.wait_load)
	r.wait_unload = bool(d.wait_unload)
	r.transfer = null
	r.transfer_list = null
	if d.transfer != null:
		r.transfer = {}
		for k in d.transfer:
			r.transfer[str(k)] = int(d.transfer[k])
	if d.get("transfer_list") != null:
		r.transfer_list = {}
		for k in d.transfer_list:
			r.transfer_list[str(k)] = int(d.transfer_list[k])
	var on: bool = bool(d.enabled)
	var flight = ship.get("flight")
	if on and flight != null and str(flight.get("resume_kind", "")) == "route":
		r.enabled = true  # Ship._end_flight takes it up again
	elif on and r.transfer != null:
		r.enabled = true  # waiting at a warehouse: try the transfer again
		r.epoch = int(r.epoch) + 1
		sim.add_call(on_reached.bind(ship, int(r.epoch)), RETRY)
	elif on:
		r.current = int(r.current) - 1
		enable(ship)
