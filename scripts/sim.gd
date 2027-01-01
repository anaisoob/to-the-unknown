extends RefCounted
## The simulation, ported from UH: the scheduler (16 ticks per second), the settlement
## (area, shared storage, gold, running costs), production lines, settlers (happiness,
## taxes, inhabitants) and collectors. No drawing here; the view listens to the signals.

signal inventory_changed
signal settlement_founded(st: Dictionary)
signal building_changed(b: Dictionary)
signal building_removed(b: Dictionary)  # it still stands during the call
signal mine_empty(b: Dictionary)  # MineEmpty
signal new_disaster(b: Dictionary, kind: Dictionary)  # NewDisaster: every building it takes
signal unit_added(u: Dictionary)
signal unit_removed(u: Dictionary)
signal settler_ruined(b: Dictionary)
signal settler_level_changed(b: Dictionary)
signal ship_added(ship: Dictionary)
signal trader_added(ship: Dictionary)
signal message(id: String, point: Vector2i, values: Dictionary)
signal custom_message(text: String, point: Vector2i)  # MessageWidget.add_custom
signal diplomacy_changed(old_state: String, new_state: String, a: String, b: String)
signal settlement_range_changed(st: Dictionary, cells: Array)  # SettlementRangeChanged: tiles it got
signal player_level_changed(level: int)
signal tier_reached(owner: String, level: int)  # any player's (Player.notify_settler_reached_level)
signal unit_working(u: Dictionary)   # a collector begins working (its sound)
signal resource_produced(b: Dictionary, produced: Dictionary)  # ResourceProduced

const TICKS_PER_SECOND := 16             # GAME_SPEED.TICKS_PER_SECOND
const TICK_RATES := [8, 16, 32, 48, 64, 96, 128, 176, 320]  # GAME_SPEED.TICK_RATES
const WORK_DURATION := 16                # COLLECTORS.DEFAULT_WORK_DURATION
const WAIT_TICKS := 32                   # COLLECTORS.DEFAULT_WAIT_TICKS
const MONTH := 30 * TICKS_PER_SECOND     # GAME.INGAME_TICK_INTERVAL
const STRAIGHT_TICKS := 12               # MovingObject.get_unit_velocity defaults
const DIAGONAL_TICKS := 17
const GOLD := "1"
const HAPPINESS := "14"
const TAX_MIN := 0.5                     # SETTLER.TAX_SETTINGS_MIN / MAX / STEP
const TAX_MAX := 1.5
const TAX_STEP := 0.1
const UPGRADE_TICKS := TICKS_PER_SECOND  # SettlerUpgradeData: a one-second production
const MAX_PATH_COST := 160 * STRAIGHT_TICKS
const LOW_PRODUCTIVITY := 0.25            # ProductivityLowStatus.threshold
const LOW_GRACE := 15 * TICKS_PER_SECOND  # Producer.initialize: FullUtilization at first
const STATISTICAL_WINDOW := 1000         # PRODUCTION.STATISTICAL_WINDOW (ticks)
const FIELDS_FOR_FULL_UTILIZATION := 8   # FieldUtilization.max_fields_possible
const BEACH_EDGE_COST := 4  # UH world: a boat's step over half sand counts like four

var world: Dictionary
var tick := 0
var calls := {}            # tick -> Array of Callables
var rng := RandomNumberGenerator.new()
# Players (horizons/player.py): {"id" (the owner name, the combat code's owners), "name",
# "color", "gold", "settler_level", "max_tier_notified", "ai"}. LOCAL is the first human
# player's id (every game of one player; the host's in a game of several). `me` is this
# computer's player (Player.is_local_player): only what it is told and shown depends on it,
# never the rules (every computer of a game must reach the same game). `player`, gold,
# settler_level and max_tier_notified below are me's (the code written for one player).
const LOCAL := "player"
var me := LOCAL
var players: Array = []
var player: Dictionary  # me's
var gold: int:
	get:
		return int(player.gold)
	set(v):
		player.gold = v
# Settlements (horizons/world/settlement.py), one per island (BuildableSingleFromShip:
# ISLAND_ALREADY_SETTLED): {"id", "owner" (a player id), "island", "name", "inventory"
# (res -> amount), "limit" (per resource, sum of its storages' capacity), "area"
# (Vector2i -> true), "tax" and "perms" (per tier), "trade" (the trade post: slots,
# income, expenses, history)}, in founding order.
var settlements: Array = []
var island_of := {}        # Vector2i -> island index (set by the view)
var area := {}             # Vector2i -> true: me's land (his settlements' tiles), for the interface
var claimed := {}          # Vector2i -> settlement: the tiles of every player's settlements
var next_settlement := 0
var NO_SETTLEMENT := {"inventory": {}, "limit": 0}  # a storage outside every settlement (should not be)
## Tests and code written for one settlement: the local player's first settlement's storage.
var inventory: Dictionary:
	get:
		var st = first_settlement()
		return st.inventory if st != null else NO_SETTLEMENT.inventory
var storage_limit: int:
	get:
		var st = first_settlement()
		return int(st.limit) if st != null else 0


## This computer's player's (or that owner's) first settlement, or null.
func first_settlement(owner := me):
	for st in settlements:
		if st.owner == owner:
			return st
	return null


## A new player (Player.__init).
func add_player(id: String, name: String, color: int, ai := false) -> Dictionary:
	var p := {"id": id, "name": name, "color": color, "gold": int(world.start.gold),
		"settler_level": 0, "max_tier_notified": false, "ai": ai}
	players.append(p)
	if id == me or players.size() == 1:
		player = p
	return p


## Which player this computer plays (a game of several players: each its own). The
## simulation is the same on every computer; what it tells (messages) and the land the
## interface builds on are this player's.
func set_me(id: String) -> void:
	me = id
	var p = player_by_id(id)
	if p != null:
		player = p
	area.clear()
	for c in claimed:
		if str(claimed[c].owner) == me:
			area[c] = true


## A human player (not an AI, not the pirate or the trader): the rules the fork has for the
## player hold for every one of them in a game of several players.
func is_human(id: String) -> bool:
	var p = player_by_id(id)
	return p != null and not bool(p.get("ai", false))


# --- Diplomacy (horizons/world/diplomacy.py) ---------------------------------------------
# Two players are allies, enemies or (neither) neutral; a pair is kept once, as "a|b" with
# the ids sorted. The pirate is at war with everybody (Pirate.__init__: add_enemy_pair with
# every player, notify=False) and never deals.
var allies := {}   # "a|b" -> true
var enemies := {}  # "a|b" -> true


static func _pair(a: String, b: String) -> String:
	return "%s|%s" % [a, b] if a < b else "%s|%s" % [b, a]


func _state(key: String) -> String:
	return "enemy" if enemies.has(key) else ("ally" if allies.has(key) else "neutral")


func are_allies(a: String, b: String) -> bool:
	return a == b or allies.has(_pair(a, b))


func are_enemies(a: String, b: String) -> bool:
	if a == b or a == "" or b == "":
		return false
	return a == "pirate" or b == "pirate" or enemies.has(_pair(a, b))


func are_neutral(a: String, b: String) -> bool:
	return a != b and not are_allies(a, b) and not are_enemies(a, b)


## can_trade (not specified w.r.t. game play in the fork): anybody not at war.
func can_trade(a: String, b: String) -> bool:
	return a == b or not are_enemies(a, b)


## add_ally_pair / add_enemy_pair / add_neutral_pair: a change is told to everybody
## (IngameGui notify_change: DIPLOMACY_STATUS_<OLD>_<NEW>).
func set_diplomacy(a: String, b: String, state: String) -> void:
	if a == b or a == "pirate" or b == "pirate":
		return
	var key := _pair(a, b)
	var old := _state(key)
	if old == state:
		return
	allies.erase(key)
	enemies.erase(key)
	if state == "ally":
		allies[key] = true
	elif state == "enemy":
		enemies[key] = true
	diplomacy_changed.emit(old, state, a, b)


func player_by_id(id: String):
	for p in players:
		if p.id == id:
			return p
	return null


## Who pays and earns for a settlement (null: the first player, as for tests).
func owner_of(st) -> Dictionary:
	var p = player_by_id(str(st.get("owner", LOCAL)) if st != null else LOCAL)
	return p if p != null else players[0]


## The owner of a building: its settlement's ("" for trees outside, fish, deposits ...).
func building_owner(b: Dictionary) -> String:
	var st = settlement_of(b)
	return str(st.owner) if st != null else ""


## Messages are this computer's player's (ingame messages: owner.is_local_player); a point
## in another player's settlement is not told.
func notify(id: String, point: Vector2i, values: Dictionary) -> void:
	var st = settlement_at(point)
	if st == null or st.owner == me:
		message.emit(id, point, values)
var buildings: Array = []  # dictionaries shared with the view (kind, origin, ...)
var by_kind := {}  # kind -> the buildings of that kind, in the order of buildings
# a grid of the buildings by their origin (BUCKET tiles a side), for the collectors' reach;
# bseq numbers the buildings in the order of buildings (new ones last)
const BUCKET := 8
const MAX_BUILDING_SIDE := 6
var _bgrid := {}
var _next_bseq := 0
var units: Array = []
var roads: Dictionary      # the view's Vector2i -> road action
var path_cells := {}       # main square tiles, walkable like trails
var object_at: Callable    # Vector2i -> what stands there or null, set by the view
var walkable: Callable     # Vector2i -> bool, set by the view
var land: Callable         # Vector2i -> bool
var water: Callable        # Vector2i -> bool, where boats go
var beach_edge: Callable   # Vector2i -> bool, half sand (UH BEACH_EDGE)
var next_unit := 0
var next_costs := 0        # tick of the next running costs (for saving)
var settler_level: int:  # me's highest tier so far (Player.settler_level)
	get:
		return int(player.settler_level)
	set(v):
		player.settler_level = v
var max_tier_notified: bool:
	get:
		return bool(player.max_tier_notified)
	set(v):
		player.max_tier_notified = v
var level_max := 0       # the highest tier ported (world.tier_names)
var ships: Array = []
var sea: Callable          # Vector2i -> bool, where ships sail (UH world.water)
var trader                 # trader.gd: the free trader and the warehouse's trade slots
var animals                # animals.gd: wild animals and the hunters
var traffic                # traffic.gd: ships keep clear of each other
var shipyard               # shipyard.gd: the boat builder's orders
var disasters              # disasters.gd: fire breaking out, spreading, put out
var combat                 # combat.gd: cannons, health, the pirate's ships
var pirate                 # pirate.gd: the pirate (his ships are in combat.pirates)
var routes                 # traderoute.gd: the ships' trade routes
var explore                # explore.gd: the unexplored map (what each human player has seen)
var name_rng := RandomNumberGenerator.new()  # ship names (own stream)
var _storage_list = null   # _storages(), rebuilt after buildings change
var _provided_cache := {}  # kind -> provided(), see there
var path_cache := {}
var change_id := 0         # counts every change of buildings, objects and roads (AI caches)       # "moves from-id to-id" -> path, cleared by paths_changed()
var names_used: Array = []
var city_rng := RandomNumberGenerator.new()  # its own stream (ship names stay as they were)


func _init(world_data: Dictionary, road_map: Dictionary) -> void:
	world = world_data
	roads = road_map
	level_max = world.tier_names.size() - 1
	rng.seed = 1
	trader = preload("res://scripts/trader.gd").new(self, 1)
	animals = preload("res://scripts/animals.gd").new(self, 1)
	traffic = preload("res://scripts/traffic.gd").new(self)
	shipyard = preload("res://scripts/shipyard.gd").new(self)
	combat = preload("res://scripts/combat.gd").new(self, 1)
	pirate = preload("res://scripts/pirate.gd").new(self, 1)
	combat.sunk.connect(pirate.on_sunk)  # a bound method: no reference cycle through a lambda
	routes = preload("res://scripts/traderoute.gd").new(self)
	disasters = preload("res://scripts/disasters.gd").new(self, 1)
	disasters.start()
	explore = preload("res://scripts/explore.gd").new(self)
	name_rng.seed = 1 + 31
	city_rng.seed = 1 + 51
	add_player(LOCAL, "", 0)
	next_costs = MONTH
	add_call(_pay_running_costs, MONTH)


## Dictionaries compare by content in Godot; objects here are told apart by identity.
static func erase_same(list: Array, item) -> void:
	for i in list.size():
		if is_same(list[i], item):
			list.remove_at(i)
			return


## erase_same for a list kept in the order of a number of its items (bseq, oseq): found by
## halving (a tree cut on a map of 7000 objects looked through them all, ~3 ms a tree).
static func erase_sorted(list: Array, item: Dictionary, key: String) -> void:
	var n := int(item[key])
	var lo := 0
	var hi := list.size()
	while lo < hi:
		var mid := (lo + hi) / 2
		if int(list[mid][key]) < n:
			lo = mid + 1
		else:
			hi = mid
	if lo < list.size() and is_same(list[lo], item):
		list.remove_at(lo)
	else:
		erase_same(list, item)  # (not in that order after all: as before)


static func weighted(r: RandomNumberGenerator, weights: Dictionary) -> String:
	var total := 0.0
	for w in weights.values():
		total += float(w)
	var x := r.randf() * total
	for name in weights:
		x -= float(weights[name])
		if x < 0:
			return name
	return weights.keys()[-1]


# --- scheduler -------------------------------------------------------------------

## Calls due in the same tick run in the order they were added; call_seq numbers them
## all, and the buildings and collectors keep the number of their pending call
## (last_call_seq right after add_call) so a loaded game adds them in that order again.
var call_seq := 0
var last_call_seq := 0


func add_call(c: Callable, run_in: int) -> void:
	var at := tick + maxi(run_in, 1)
	if not calls.has(at):
		calls[at] = []
	calls[at].append(c)
	last_call_seq = call_seq
	call_seq += 1


var measure_calls := false  # the slow frame log (perflog.gd): what each call costs
var call_costs := {}         # "script.method" -> [calls, usec, longest usec, what the longest walk did on arrival]
const LONG_CALL_USEC := 15000  # a call this long is written out with what it was about
var long_calls := []         # [name, usec, about, parts] of this frame's long calls (perflog.gd)
var call_parts := {}         # what part of the running call took how long (filled while measuring)


static func _call_name(c: Callable) -> String:
	var o = c.get_object()
	var script = o.get_script() if o != null else null
	var file: String = script.resource_path.get_file().get_basename() if script != null else "?"
	var m := str(c.get_method())
	if m == "_walk_step":
		return "walking"
	return "%s.%s" % [file, m]


## For the slow frame log: the building, unit or ship a call was about.
func _about(c: Callable) -> String:
	var o = c.get_object()
	if o != null and o.has_method("handle_settlements"):  # a computer player's tick
		return "computer player %s" % str(o.player.get("name", ""))
	for a in c.get_bound_arguments():
		if a is Dictionary and (a.has("kind") or a.has("type")):
			var what := str(a.get("kind", a.get("type", "")))
			if a.has("set"):
				what += " " + str(a.set)
			if a.has("level"):
				what += " level %d" % int(a.level)
			if a.has("origin"):
				what += " at %s" % str(a.origin)
			elif a.has("cell"):
				what += " at %s" % str(a.cell)
			var owner = a.get("owner")
			if owner == null and a.has("origin") and a.origin is Vector2i:
				var st = settlement_at(a.origin)
				owner = st.owner if st != null else ""
			return what + " of %s" % str(owner)
		if a is Dictionary and a.has("line"):  # a production line
			return "line %s" % str(a.line.get("produces", {}))
	return ""


## Adds the time since t to a part of the call being measured; returns the time now.
func part_done(name: String, t: int) -> int:
	var now := Time.get_ticks_usec()
	call_parts[name] = int(call_parts.get(name, 0)) + now - t
	return now


func step() -> void:
	tick += 1
	if _square_recheck:
		_recheck_squares()
	var due: Array = calls.get(tick, [])
	calls.erase(tick)
	for c in due:
		if not measure_calls:
			c.call()
			continue
		call_parts.clear()
		var t0 := Time.get_ticks_usec()
		c.call()
		var used := Time.get_ticks_usec() - t0
		var key := _call_name(c)
		if used > LONG_CALL_USEC:
			long_calls.append([key, used, _about(c), call_parts.duplicate()])
		var e: Array = call_costs.get(key, [0, 0, 0, ""])
		e = [e[0] + 1, e[1] + used, e[2], e[3]]
		if used > int(e[2]):  # the longest one, for a walk with what it did on arrival
			e[2] = used
			if key == "walking":
				var ba: Array = c.get_bound_arguments()
				var who: Dictionary = ba[0]
				e[3] = "%s %s %s" % [who.get("type", who.get("unit", "?")), str(ba[3]), str(who.get("owner", ""))]
		call_costs[key] = e


# --- settlement ------------------------------------------------------------------

func data(b: Dictionary) -> Dictionary:
	return world.buildings[b.kind]


func size_of(b: Dictionary) -> Vector2i:
	var s: Array = data(b).size
	if int(b.get("rot", 45)) in [135, 315]:  # Building.position: turned buildings swap sides
		return Vector2i(int(s[1]), int(s[0]))
	return Vector2i(int(s[0]), int(s[1]))


func cells_of(b: Dictionary) -> Array:
	var out := []
	var s := size_of(b)
	for dx in s.x:
		for dy in s.y:
			out.append(b.origin + Vector2i(dx, dy))
	return out


func rect_distance2(origin: Vector2i, size: Vector2i, p: Vector2i) -> int:
	var dx := maxi(maxi(origin.x - p.x, 0), p.x - (origin.x + size.x - 1))
	var dy := maxi(maxi(origin.y - p.y, 0), p.y - (origin.y + size.y - 1))
	return dx * dx + dy * dy


func rects_distance2(a: Dictionary, b: Dictionary) -> int:
	var sa := size_of(a)
	var sb := size_of(b)
	var dx := maxi(maxi(a.origin.x - (b.origin.x + sb.x - 1), 0), b.origin.x - (a.origin.x + sa.x - 1))
	var dy := maxi(maxi(a.origin.y - (b.origin.y + sb.y - 1), 0), b.origin.y - (a.origin.y + sa.y - 1))
	return dx * dx + dy * dy


## Island tiles within the radius of the storage buildings form the settlement
## (Island.assign_settlement: only tiles of its own island that are nobody's: land once
## claimed stays with its settlement while one of its buildings reaches it). Each expanding
## building belongs to the settlement it was built in (b.st_id). all: every settlement
## claims, in founding order (a new or an old game); else only the new building's, and land
## a building that went gave up is nobody's until another one is built.
func _update_area(added = null, all := false) -> void:
	var before := claimed.duplicate()
	if added != null and not all:
		# a building more takes no land from anybody: only its own reach is new (the whole
		# recount took ~160 ms with 1000 buildings, a stall at each storage tent, 2026-12-27)
		var st = settlement_by_id(int(added.get("st_id", -1))) if added.has("st_id") else null
		if st != null:
			if is_storage(added):
				st.limit += int(data(added).capacity)
			for p in _building_reach(added, st):
				_claim_tile(p, st)
	else:
		_recount_area(before, all)
	_other_changes += 1
	change_id += 1  # the settlements' land changes: what belongs to them, collectors' reach
	_range_cache.clear()
	_range_homes.clear()
	inventory_changed.emit()
	# SettlementRangeChanged: the tiles each settlement got (in founding order, tiles in
	# the order it claimed them)
	var got := {}
	for p in claimed:
		if not before.has(p) or not is_same(before[p], claimed[p]):
			var id := int(claimed[p].id)
			if not got.has(id):
				got[id] = []
			got[id].append(p)
	for st in settlements:
		if got.has(int(st.id)):
			if explore.enabled:
				explore.land_claimed(got[int(st.id)], str(st.owner))
			settlement_range_changed.emit(st, got[int(st.id)])


func _recount_area(before: Dictionary, all: bool) -> void:
	var reach := {}  # settlement id -> the tiles its buildings reach
	area.clear()
	claimed.clear()
	for st in settlements:
		st.area = {}
		st.limit = 0
		reach[int(st.id)] = _reach(st)
	for p in before:
		if reach.get(int(before[p].id), {}).has(p):
			_claim_tile(p, before[p])
	if all:
		for st in settlements:
			for p in reach[int(st.id)]:
				_claim_tile(p, st)


## Tear.additional_removals_after_tear: the settlement's tiles that go with an expanding
## building (no other one reaches them, nor a whole deposit it reaches a part of).
func land_lost_with(b: Dictionary) -> Array:
	if not data(b).expands or not b.has("st_id"):
		return []
	var st = settlement_by_id(int(b.st_id))
	if st == null:
		return []
	var kept := {}
	for o in buildings:
		if data(o).expands and int(o.get("st_id", -1)) == int(st.id) and not is_same(o, b):
			kept.merge(_building_reach(o, st))
	var own := {}
	for c in cells_of(b):
		own[c] = true
	var out := []
	for p in st.area:
		if kept.has(p) or own.has(p):
			continue
		var o = object_at.call(p) if object_at.is_valid() else null
		if o != null and _whole(o) and cells_of(o).any(func(c): return kept.has(c)):
			continue
		out.append(p)
	return out


## Deposits (and the pit, the mine on one) belong to a settlement as a whole.
func _whole(o: Dictionary) -> bool:
	return o.kind in DEPOSITS or world.buildings.get(o.kind, {}).get("mine_for") != null


func _reach(st: Dictionary) -> Dictionary:
	var out := {}
	for b in buildings:
		if not data(b).expands or int(b.get("st_id", -1)) != int(st.id):
			continue  # BUILDINGS.EXPAND_RANGE: warehouse, storage tent, lookout
		if is_storage(b):
			st.limit += int(data(b).capacity)
		out.merge(_building_reach(b, st))
	return out


func _building_reach(b: Dictionary, st: Dictionary) -> Dictionary:
	var out := {}
	var r: int = int(data(b).radius)
	var s := size_of(b)
	for x in range(b.origin.x - r, b.origin.x + s.x + r):
		for y in range(b.origin.y - r, b.origin.y + s.y + r):
			var p := Vector2i(x, y)
			if rect_distance2(b.origin, s, p) <= r * r and land.call(p) and island_of.get(p, -1) == st.island:
				out[p] = true
	return out


const DEPOSITS := ["claydeposit", "mountain", "stonedeposit"]


func _claim_tile(p: Vector2i, st: Dictionary) -> void:
	if claimed.has(p):
		return
	claimed[p] = st
	st.area[p] = true
	if st.owner == me:
		area[p] = true
	# Island.assign_settlement: a deposit (or the pit, the mine on it) partly in reach belongs
	# to the settlement as a whole
	var o = object_at.call(p) if object_at.is_valid() else null
	if o != null and _whole(o):
		for c in cells_of(o):
			_claim_tile(c, st)


## Island.add_settlement: a new settlement of that player on the warehouse's island.
func found_settlement(island: int, owner := LOCAL) -> Dictionary:
	var tax := []
	var perms := []
	for i in world.tier_names.size():
		tax.append(1.0)          # Settlement.make_default_tax_settings
		perms.append(true)
	next_settlement += 1
	var st := {"id": next_settlement, "owner": owner, "island": island, "name": _city_name(), "inventory": {},
		"limit": 0, "area": {}, "tax": tax, "perms": perms, "trade": trader.new_post()}
	settlements.append(st)
	trader.fit_posts()
	settlement_founded.emit(st)
	return st


## The settlement a tile belongs to (World.get_settlement), or null.
## The port's: what a settlement's buildings and houses made and used in the last minutes of
## game time (not saved: after loading it starts again), for the goods' rates per minute.
const FLOW_MINUTES := 5
const TICKS_PER_MINUTE := 60 * TICKS_PER_SECOND
var flow_since := 0  # the tick it is counted from


func _flow(b: Dictionary, r: String, n: int, used: bool) -> void:
	var st = settlement_of(b)
	if st == null:
		return
	var m := tick / TICKS_PER_MINUTE
	if not st.has("flow"):
		st.flow = {}
	var flow: Dictionary = st.flow
	if not flow.has(m):
		for old in flow.keys():
			if int(old) <= m - FLOW_MINUTES:
				flow.erase(old)
		flow[m] = {}
	var bucket: Dictionary = flow[m]
	var e: Array = bucket.get(r, [0, 0])
	e[1 if used else 0] += n
	bucket[r] = e


## good -> [made, used] per minute of game time over the last FLOW_MINUTES; empty in the
## first half minute after a start or a load (too little to tell).
func flow_rates(st: Dictionary) -> Dictionary:
	var m := tick / TICKS_PER_MINUTE
	var start := maxi((m - FLOW_MINUTES + 1) * TICKS_PER_MINUTE, flow_since)
	var span := tick - start
	var out := {}
	if span < TICKS_PER_MINUTE / 2:
		return out
	var flow: Dictionary = st.get("flow", {})
	for k in flow:
		if int(k) <= m - FLOW_MINUTES:
			continue
		for r in flow[k]:
			var e: Array = out.get(r, [0.0, 0.0])
			e[0] += flow[k][r][0]
			e[1] += flow[k][r][1]
			out[r] = e
	for r in out:
		out[r] = [out[r][0] * TICKS_PER_MINUTE / span, out[r][1] * TICKS_PER_MINUTE / span]
	return out


func settlement_at(p: Vector2i):
	return claimed.get(p)


## The settlement of a building (null for trees outside, fish, deposits ...).
func settlement_of(b: Dictionary):
	return settlement_at(b.origin)


## World.get_islands_in_radius: the islands with land within the radius of a point.
func islands_near(p: Vector2i, radius: float) -> Array:
	var out := []
	var r := int(ceil(radius))
	for dx in range(-r, r + 1):
		for dy in range(-r, r + 1):
			var c := p + Vector2i(dx, dy)
			if island_of.has(c) and not int(island_of[c]) in out and Vector2(dx, dy).length() <= radius:
				out.append(int(island_of[c]))
	return out


## ShipOverviewTab._refresh_found_settlement_button: [can found, help text].
func found_settlement_state(ship: Dictionary) -> Array:
	var text := "The ship needs to be close to an island to found a settlement."
	for island in islands_near(ship_cell(ship), float(ship_data(ship).radius)):
		if settlement_on(island, str(ship.get("owner", LOCAL))) == null:
			return [true, "Build settlement"]
		text = "You already have a settlement on this island."
	return [false, text]


## That player's settlement on an island (one per player and island), or null.
func settlement_on(island: int, owner := LOCAL):
	for st in settlements:
		if int(st.island) == island and st.owner == owner:
			return st
	return null


func settlement_by_id(id: int):
	for st in settlements:
		if int(st.id) == id:
			return st
	return null


## Gold from the player, goods from the settlement (st null: the first one, for tests;
## no settlement at all: only gold can be paid).
func can_afford(costs: Dictionary, times := 1, st = null) -> bool:
	var inv: Dictionary = _inv(st)
	var money := int(owner_of(st).gold)
	for r in costs:
		var need: int = int(costs[r]) * times
		if (money if r == GOLD else int(inv.get(r, 0))) < need:
			return false
	return true


func pay(costs: Dictionary, st = null) -> void:
	var inv: Dictionary = _inv(st)
	var payer := owner_of(st)
	for r in costs:
		if r == GOLD:
			note_gold(payer, "build", -mini(int(payer.gold), int(costs[r])))
			payer.gold = maxi(0, int(payer.gold) - int(costs[r]))  # PositiveStorage: never below 0
		else:
			inv[r] = int(inv.get(r, 0)) - int(costs[r])
	inventory_changed.emit()


func _inv(st) -> Dictionary:
	if st != null:
		return st.inventory
	var first = first_settlement(LOCAL)  # a rule: the same on every computer
	return first.inventory if first != null else NO_SETTLEMENT.inventory


func note_gold(owner: Dictionary, what: String, amount: int) -> void:
	var id := str(owner.get("id", LOCAL))
	if not gold_flow.has(id):
		gold_flow[id] = {}
	gold_flow[id][what] = int(gold_flow[id].get(what, 0)) + amount


## Building.running_costs: cost_inactive while every line is paused, and for a boat
## builder without an order or with a paused one (Producer.is_active).
func running_cost(b: Dictionary) -> int:
	var d := data(b)
	var cost := int(d.running_cost)
	if cost == 0:
		return 0
	var active: bool = not b.get("tower_off", false)  # the port's: a defense tower switched off
	if not d.get("ship_lines", []).is_empty():
		var job = b.get("ship_job")
		active = job != null and not job.get("paused", false)
	elif not b.get("lines", []).is_empty():
		active = b.lines.any(func(p): return not p.get("paused", false))
	return cost if active else int(d.get("cost_inactive", cost))


## Every building's running costs from its owner (outside a settlement: the local player).
func _pay_running_costs() -> void:
	_unpaid_month()
	var due := {}  # player id -> his running costs (summed up first: 1000 buildings took ~7 ms)
	for kind in by_kind:
		if int(world.buildings[kind].running_cost) == 0:
			continue
		for b in by_kind[kind]:
			var cost := running_cost(b)
			if cost != 0:
				var id := str(owner_of(claimed.get(b.origin)).id)
				due[id] = int(due.get(id, 0)) + cost
	for payer in players:
		var cost := int(due.get(str(payer.id), 0))
		if cost > 0:
			# the player's gold is a PositiveStorage: what he cannot pay is not taken
			note_gold(payer, "running", -mini(int(payer.gold), cost))
			payer.gold = maxi(0, int(payer.gold) - cost)
	inventory_changed.emit()
	next_costs = tick + MONTH
	add_call(_pay_running_costs, MONTH)


# --- the port's: buildings stop when their running costs cannot be paid ---------------------
# (the fork's gold is a PositiveStorage: what could not be paid was simply not taken, so an
# empty treasury cost nothing). When a player's gold does not cover the month's running costs
# and his balance is negative, buildings stop until the balance is even: the defense towers
# first, then the production of goods his storage holds plenty of, then other production.
# Never stopped: services, houses, storages, and the production of what the houses need (and
# what that is made of) while its stock is low. What still cannot be paid is forgiven. The
# stopped buildings start again one a month, only when the balance stays even with it back,
# so that nothing goes off and on in turns; one making a needed good that runs low starts at
# once. The computer players follow the same rule. b.unpaid: what the rule switched off
# (line indices, or "tower" / "yard"); the player switching it himself takes it back.

const UNPAID_SHARE := 0.5  # stock below this share of the storage: low; at or above: plenty
const AI_CASH_BUFFER := 500       # a computer player builds up this much beyond a month's costs ...
const AI_OPERATING_MARGIN := 35   # ... with at least this surplus a month


func _unpaid_month() -> void:
	var due := {}      # player id -> the month's running costs
	var income := {}   # player id -> taxes of the last round and sales of the last month
	var payers := {}
	for kind in by_kind:
		var d: Dictionary = world.buildings[kind]
		var costs := int(d.running_cost) != 0
		if not costs and not d.get("settler", false):
			continue
		for b in by_kind[kind]:
			var payer := owner_of(claimed.get(b.origin))
			var id := str(payer.id)
			payers[id] = payer
			if costs:
				due[id] = int(due.get(id, 0)) + running_cost(b)
			income[id] = int(income.get(id, 0)) + int(b.get("last_tax", 0))
	for st in settlements:
		var trade: Array = trader.last_month(st.trade)
		var id := str(st.owner)
		# (not what was bought: a choice, as building; a month of buying tools stopped the
		# computer players' production though their taxes paid for it)
		income[id] = int(income.get(id, 0)) + int(trade[0])
	for p in players:  # (the order of the players: the same on every computer)
		var id := str(p.id)
		if not payers.has(id):
			continue
		var costs := int(due.get(id, 0))
		var balance := int(income.get(id, 0)) - costs
		# a computer player with an even balance and no gold stood still (it could not pay for
		# anything that would have helped it): it stops a little more until it has some again
		var needs_buffer := bool(p.get("ai", false)) and int(p.gold) < costs + AI_CASH_BUFFER
		if needs_buffer:
			balance -= AI_OPERATING_MARGIN
		if (needs_buffer or int(p.gold) < costs) and balance < 0:
			# one making a needed good that ran low starts even in a month short of gold
			balance -= _unpaid_restart_needed(p)
			_unpaid_stop(p, balance)
		else:
			_unpaid_resume(p, balance, int(p.gold) >= costs)


## What switching b off saves a month (0: nothing to switch off, or never switched off).
func _unpaid_saving(b: Dictionary) -> int:
	if b.has("unpaid") or b.has("removed"):
		return 0
	var d := data(b)
	var cost := running_cost(b)
	var off := int(d.get("cost_inactive", cost))
	if cost <= off:
		return 0
	if b.kind == "woodentower" or not d.get("ship_lines", []).is_empty():
		return cost - off
	return cost - off if _makes_goods(b) else 0


## A production building: a line of it makes goods that go to the storage (the services
## make faith, education ... or nothing).
func _makes_goods(b: Dictionary) -> bool:
	for p in b.get("lines", []):
		for r in p.line.produces:
			if bool(world.resources[r].get("inventory", false)):
				return true
	return false


## 0 towers, 1 production of goods in plenty, 2 other production, -1 never (needed now).
func _unpaid_group(b: Dictionary, needed: Dictionary) -> int:
	if b.kind == "woodentower":
		return 0
	if not data(b).get("ship_lines", []).is_empty():
		return 2
	var st = settlement_of(b)
	var plenty := true
	for p in b.lines:
		for r in p.line.produces:
			if not bool(world.resources[r].get("inventory", false)):
				continue
			if needed.has(r):
				return -1
			if st == null or int(st.inventory.get(r, 0)) < int(st.limit) * UNPAID_SHARE:
				plenty = false
	return 1 if plenty else 2


## The goods of st its houses need while they run low, and, while they run low too, what
## those are made of.
var _need_chain := {}  # good -> the goods its lines consume ("": the houses' needs)

func _needed_low(st) -> Dictionary:
	if _need_chain.is_empty():
		_need_chain[""] = {}
		var services := {}  # needs without a stock (get-together, faith)
		for line in world.buildings.tent.productions:
			for r in line.consumes:
				if not bool(world.resources[r].get("inventory", false)):
					services[r] = true
		for kind in world.buildings:  # ... need what the buildings that give them use: liquor, candles
			var lines: Array = world.buildings[kind].productions
			if lines.any(func(l): return l.produces.keys().any(func(r): return services.has(r))):
				for line in lines:
					for r in line.consumes:
						if bool(world.resources[r].get("inventory", false)):
							_need_chain[""][r] = true
		for kind in world.buildings:
			var d: Dictionary = world.buildings[kind]
			for line in d.productions:
				for r in line.consumes:
					if not bool(world.resources[r].get("inventory", false)):
						continue
					if d.get("settler", false):
						_need_chain[""][r] = true
					else:
						for g in line.produces:
							if not _need_chain.has(g):
								_need_chain[g] = {}
							_need_chain[g][r] = true
	var out := {}
	if st == null:
		return out
	var todo: Array = _need_chain[""].keys()
	while not todo.is_empty():
		var r: String = todo.pop_back()
		if out.has(r) or int(st.inventory.get(r, 0)) >= int(st.limit) * UNPAID_SHARE:
			continue
		out[r] = true
		todo.append_array(_need_chain.get(r, {}).keys())
	return out


func _unpaid_stop(p: Dictionary, balance: int) -> void:
	var needed := {}  # settlement id -> its needed goods
	var candidates := []
	for b in buildings:
		var saving := _unpaid_saving(b)
		if saving <= 0 or not is_same(owner_of(settlement_of(b)), p):
			continue
		var st = settlement_of(b)
		var sid := str(st.id) if st != null else ""
		if not needed.has(sid):
			needed[sid] = _needed_low(st)
		var group := _unpaid_group(b, needed[sid])
		if group >= 0:
			candidates.append([group, -saving, int(b.bseq), b])
	candidates.sort_custom(func(x, y): return x[0] < y[0] or (x[0] == y[0] and (x[1] < y[1] \
			or (x[1] == y[1] and x[2] < y[2]))))
	var first = null
	for c in candidates:
		if balance >= 0:
			break
		var b: Dictionary = c[3]
		_unpaid_switch(b, false)
		balance -= int(c[1])
		if first == null:
			first = b
	if first != null:
		p.unpaid_stopped_at = tick
		notify("BUILDINGS_UNPAID", first.origin, {})


## The stopped buildings of p that make a needed good running low start again; what that
## adds to the month's running costs.
func _unpaid_restart_needed(p: Dictionary) -> int:
	var added := 0
	var needed := {}
	for b in buildings:
		if not b.has("unpaid") or not is_same(owner_of(settlement_of(b)), p):
			continue
		var st = settlement_of(b)
		var sid := str(st.id) if st != null else ""
		if not needed.has(sid):
			needed[sid] = _needed_low(st)
		if _unpaid_group(b, needed[sid]) < 0:
			var before := running_cost(b)
			_unpaid_switch(b, true)
			notify("BUILDING_PAID_AGAIN", b.origin, {})
			added += running_cost(b) - before
	return added


## The stopped buildings of p: one making a needed good that runs low starts at once; else,
## when the month was paid, the first (other production, then plenty, then towers) whose
## cost keeps the balance even.
func _unpaid_resume(p: Dictionary, balance: int, paid: bool) -> void:
	balance -= _unpaid_restart_needed(p)
	var stopped := []
	var needed := {}
	for b in buildings:
		if not b.has("unpaid") or not is_same(owner_of(settlement_of(b)), p):
			continue
		var st = settlement_of(b)
		var sid := str(st.id) if st != null else ""
		if not needed.has(sid):
			needed[sid] = _needed_low(st)
		stopped.append([-_unpaid_group(b, needed[sid]), int(b.bseq), b])
	if not paid or stopped.is_empty():
		return
	stopped.sort_custom(func(x, y): return x[0] < y[0] or (x[0] == y[0] and x[1] < y[1]))
	for c in stopped:
		var b: Dictionary = c[2]
		if balance - (int(data(b).running_cost) - running_cost(b)) >= 0:
			_unpaid_switch(b, true)
			notify("BUILDING_PAID_AGAIN", b.origin, {})
			return


## Switches b off for want of gold (on false) or on again (true).
func _unpaid_switch(b: Dictionary, on: bool) -> void:
	if not on:
		var off := []
		if b.kind == "woodentower":
			if not b.get("tower_off", false):
				toggle_tower(b)
				off.append("tower")
		elif not data(b).get("ship_lines", []).is_empty():
			var job = b.get("ship_job")
			if job != null and not job.get("paused", false):
				shipyard.toggle_pause(b)
				off.append("yard")
		else:
			for i in b.lines.size():
				if not b.lines[i].get("paused", false):
					toggle_line(b, i)
					if b.lines[i].get("paused", false):
						off.append(i)
		b.unpaid = off
		building_changed.emit(b)
		return
	var was: Array = b.get("unpaid", [])
	b.erase("unpaid")
	for what in was:
		if str(what) == "tower":
			if b.get("tower_off", false):
				toggle_tower(b)
		elif str(what) == "yard":
			var job = b.get("ship_job")
			if job != null and job.get("paused", false):
				shipyard.toggle_pause(b)
		elif int(what) < b.lines.size() and b.lines[int(what)].get("paused", false):
			toggle_line(b, int(what))
	building_changed.emit(b)


## The player switches it himself: the rule lets go of it (line: only of that line; the
## others it switched off still start again by themselves).
func unpaid_release(b: Dictionary, line := -1) -> void:
	if not b.has("unpaid"):
		return
	if line >= 0:
		b.unpaid = b.unpaid.filter(func(w): return str(w) in ["tower", "yard"] or int(w) != line)
	if line < 0 or b.unpaid.is_empty():
		b.erase("unpaid")
	building_changed.emit(b)


func set_tax(st: Dictionary, level: int, value: float) -> void:
	st.tax[level] = snappedf(clampf(value, TAX_MIN, TAX_MAX), TAX_STEP)
	inventory_changed.emit()


## Of one settlement (Settlement.inhabitants), or of all of them.
func inhabitants(st = null) -> int:
	var n := 0
	for kind in by_kind:  # the houses only (the top bar asks every tenth of a second)
		if world.buildings[kind].settler:
			for b in by_kind[kind]:
				if st == null or is_same(settlement_of(b), st):
					n += int(b.inhabitants)
	return n


# --- inventories -----------------------------------------------------------------

func is_storage(b: Dictionary) -> bool:
	var st = data(b).storage  # "settlement" or the building's own limits (str() of those was slow)
	return st is String and st == "settlement"


## A storage building's settlement (its storage is the settlement's).
func _store(b: Dictionary) -> Dictionary:
	var st = settlement_of(b)
	return st if st != null else NO_SETTLEMENT


func amount(b: Dictionary, r: String) -> int:
	return int(_store(b).inventory.get(r, 0)) if is_storage(b) else int(b.inv.get(r, 0))


func limit(b: Dictionary, r: String) -> int:
	if is_storage(b):
		return int(_store(b).limit)
	return int(data(b).storage.get(r, 0)) + int(b.get("extra", {}).get(r, 0))


func alter(b: Dictionary, r: String, n: int) -> void:
	if is_storage(b):
		var st := _store(b)
		st.inventory[r] = clampi(int(st.inventory.get(r, 0)) + n, 0, int(st.limit))
		inventory_changed.emit()
		for s in _storages():  # the warehouse's own lines (community) use this storage
			if not s.lines.is_empty() and is_same(settlement_of(s), st):
				_check_production(s)
	else:
		b.inv[r] = clampi(int(b.inv.get(r, 0)) + n, 0, limit(b, r))
		_check_production(b)
		building_changed.emit(b)


func free_space(b: Dictionary, r: String) -> int:
	return limit(b, r) - amount(b, r)


## What a building gives to collectors: what it produces; storages give every
## tradeable good, the main square every good (UH MainSquare._load_provided_resources).
func provided(b: Dictionary) -> Array:
	var kind: String = b.kind
	if not _provided_cache.has(kind):  # it only depends on the building's data
		_provided_cache[kind] = _provided(b)
	return _provided_cache[kind]


func _provided(b: Dictionary) -> Array:
	if is_storage(b):
		if data(b).path:
			return world.resources.keys()
		return _storable()
	var out := []
	for p in data(b).productions:
		out.append_array(p.produces.keys())
	out.append_array(data(b).also_provides)  # Settler: fire, black death
	return out


## UH get_needed_resources: what it consumes (storages: what they provide) and has room for.
var _tradeable_goods := []


func _tradeable() -> Array:
	if _tradeable_goods.is_empty():
		_tradeable_goods = world.resources.keys().filter(func(r): return world.resources[r].tradeable)
	return _tradeable_goods


## What the storages take and give: the tradeable goods and (the port's) every good a farm or
## workshop makes, such as corn, spices or hops (in UH only the workshop using one fetched it,
## from a maker in its own reach). Not what fields, trees and houses give.
var _storable_goods := []


func _storable() -> Array:
	if _storable_goods.is_empty():
		var made := {}
		for k in world.buildings:
			var d: Dictionary = world.buildings[k]
			if d.field or d.settler or k == "tree":
				continue
			for p in d.productions:
				for r in p.produces:
					made[r] = true
		for r in world.resources:
			var res: Dictionary = world.resources[r]
			if res.tradeable or (made.has(r) and res.get("inventory", true) and not disasters.is_disaster_res(r)):
				_storable_goods.append(r)
	return _storable_goods


func needed(b: Dictionary) -> Array:
	if shipyard.is_shipyard(b):
		return shipyard.needed(b)
	var consumed := []
	if is_storage(b):
		consumed = _storable()
	else:
		for p in b.lines:
			if p.get("paused", false):
				continue  # get_consumed_resources: only what the active lines use
			for r in p.line.consumes:
				if not r in consumed:
					consumed.append(r)
		if b.has("extra") and _upgrade_should_run(b):
			for r in b.extra:
				if not r in consumed:
					consumed.append(r)
	return consumed.filter(func(r): return free_space(b, r) > 0)


# --- buildings and production -----------------------------------------------------

## grown: trees of a new map start with their wood (ProducerComponent start_finished).
## start_inv: what a mine takes over from its deposit (Mine.get_prebuild_data), there
## before the first production check.
func add_building(b: Dictionary, grown := false, start_inv := {}) -> void:
	b.inv = {}
	for r in start_inv:
		b.inv[r] = int(start_inv[r])
	b.incoming = []
	b.level = 0
	b.lines = []
	_rebuild_lines(b)
	b.state = "idle"
	b.started = tick
	b.built_at = tick
	# an expanding building belongs to a settlement: a warehouse founds one of its owner
	# (b.owner, the local player if not given) if he has none on the island, the others
	# join the settlement they stand in
	if data(b).expands and not b.has("st_id"):
		var owner := str(b.get("owner", LOCAL))
		var st = settlement_at(b.origin)
		if b.kind == "warehouse":
			st = settlement_on(island_of.get(b.origin, -1), owner)
			if st == null:
				st = found_settlement(island_of.get(b.origin, -1), owner)
		if st != null:
			b.st_id = int(st.id)
	buildings.append(b)
	_index_building(b)
	_range_added(b)
	paths_changed(b.origin, data(b).path)
	if data(b).path:
		for c in cells_of(b):
			path_cells[c] = true
	if data(b).expands:
		_update_area(b)
	if grown:  # start_finished: every line has made its goods (a tree: wood and animal food)
		for line in data(b).productions:
			for r in line.produces:
				b.inv[r] = int(line.produces[r])
	refresh_health(b)
	if b.kind == "warehouse":
		combat.init_battery(b)
	if b.kind == "woodentower":
		combat.init_tower(b)
	if data(b).settler:
		_init_settler(b)
		refresh_health(b)
	_check_production(b)
	for unit_type in data(b).collectors:
		for i in int(data(b).collectors[unit_type]):
			_add_collector(unit_type, b)
	if data(b).field:
		# Field.initialize: once the first crop could be grown, warn if no farm reaches it
		var line: Dictionary = data(b).productions[0]
		add_call(_check_covered_by_farm.bind(b), roundi(float(line.time) * TICKS_PER_SECOND))
	if explore.enabled:
		explore.building_added(b, building_owner(b))


## The port's (his remark 2026-12-27: a ring of towers kept every ship away): a defense
## tower stands at least TOWER_SPACING tiles (centre to centre) from its owner's others.
const TOWER_SPACING := 12.0


## The port's: a defense tower switched off does not fire and costs its cost_inactive.
func toggle_tower(b: Dictionary) -> void:
	if b.kind != "woodentower":
		return
	if b.get("tower_off", false):
		b.erase("tower_off")
	else:
		b.tower_off = true
		b.erase("tower_target")
	building_changed.emit(b)
	inventory_changed.emit()


## A unit of the house is out fetching the good or bringing it back (a citizen gone to the
## tavern): its panel does not call it missing meanwhile.
func fetching(b: Dictionary, r: String) -> bool:
	for u in _units_by_home.get(int(b.id), []):
		if (u.job != null and u.job.res.has(r)) or int(u.inv.get(r, 0)) > 0:
			return true
	return false


func tower_too_close(kind: String, origin: Vector2i, owner: String) -> bool:
	if kind != "woodentower":
		return false
	var half := Vector2(int(world.buildings[kind].size[0]), int(world.buildings[kind].size[1])) / 2.0
	var c := Vector2(origin) + half
	for t in by_kind.get(kind, []):
		if not t.get("removed", false) and building_owner(t) == owner \
				and (Vector2(t.origin) + half).distance_to(c) < TOWER_SPACING:
			return true
	return false


func _check_covered_by_farm(b: Dictionary) -> void:
	if b.get("removed", false):
		return
	for kind in by_kind:  # the farms only (not every tree)
		if not world.buildings[kind].fields_only:
			continue
		for f in by_kind[kind]:
			if is_same(settlement_of(f), settlement_of(b)) and rects_distance2(f, b) <= int(data(f).radius) * int(data(f).radius):
				return
	notify("FIELD_NEEDS_FARM", b.origin, {})


func _index_building(b: Dictionary) -> void:
	if not by_kind.has(b.kind):
		by_kind[b.kind] = []
	by_kind[b.kind].append(b)
	b.bseq = _next_bseq
	_next_bseq += 1
	var k := Vector2i(floori(b.origin.x / float(BUCKET)), floori(b.origin.y / float(BUCKET)))
	if not _bgrid.has(k):
		_bgrid[k] = []
	_bgrid[k].append(b)


## The buildings whose origin lies within reach of rect r grown by margin tiles, in the
## order of buildings.
func _buildings_near(r: Rect2i, margin: int) -> Array:
	var lo := r.position - Vector2i(margin + MAX_BUILDING_SIDE, margin + MAX_BUILDING_SIDE)
	var hi := r.end + Vector2i(margin, margin)
	var out := []
	for bx in range(floori(lo.x / float(BUCKET)), floori(hi.x / float(BUCKET)) + 1):
		for by in range(floori(lo.y / float(BUCKET)), floori(hi.y / float(BUCKET)) + 1):
			out.append_array(_bgrid.get(Vector2i(bx, by), []))
	out.sort_custom(func(a, b): return int(a.bseq) < int(b.bseq))
	return out


## The buildings of a kind (do not change the list).
func of_kind(kind: String) -> Array:
	return by_kind.get(kind, [])


func remove_building(b: Dictionary) -> void:
	building_removed.emit(b)
	disasters.recover(b)  # Building.remove: a torn down building stops burning
	erase_sorted(buildings, b, "bseq")  # (all three in the order of bseq)
	if by_kind.has(b.kind):
		erase_sorted(by_kind[b.kind], b, "bseq")
	var k := Vector2i(floori(b.origin.x / float(BUCKET)), floori(b.origin.y / float(BUCKET)))
	if _bgrid.has(k):
		erase_sorted(_bgrid[k], b, "bseq")
	_range_removed(b)
	paths_changed(b.origin, data(b).path)
	b.removed = true
	if data(b).path:
		for c in cells_of(b):
			path_cells.erase(c)
	for u in _units_by_home.get(int(b.id), []).duplicate():  # (its units, in the order of units)
		if is_same(u.home, b):
			if u.job != null:
				erase_same(u.job.target.incoming, u)
			u.removed = true
			erase_same(units, u)
			erase_same(_units_by_home.get(int(u.home.id), []), u)
			unit_removed.emit(u)
	for u in b.incoming.duplicate():  # not those already on their way home from it
		if u.get("animal", false):
			animals.cancel(u)
		else:
			_cancel(u)
	if data(b).expands:
		_update_area()
		for st in settlements:  # adjust_limit: what does not fit any more is lost
			for r in st.inventory:
				st.inventory[r] = mini(int(st.inventory[r]), int(st.limit))


## The production lines of the building's level (settler needs change per tier).
func _rebuild_lines(b: Dictionary) -> void:
	var old: Array = b.lines
	b.lines = []
	for line in data(b).productions:
		if line.levels == null or int(b.level) in line.levels.map(func(l): return int(l)):
			var kept := old.filter(func(p): return is_same(p.line, line))
			if not kept.is_empty():  # Settler._update_level_data: lines of both levels go on
				b.lines.append(kept[0])
				continue
			b.lines.append({"line": line, "state": "idle", "started": tick, "time_factor": 1.0,
				"created": tick, "history": [[tick, "idle"]], "paused": false})


## UH Production: take the inputs, wait, store the outputs; a line stops while its
## outputs do not fit. Settlers (SettlerProduction) get their happiness at the start.
func _check_production(b: Dictionary) -> void:
	if b.get("removed", false):
		return
	if data(b).settler:
		_check_upgrade(b)
	# the port's: lines that wait for the same good take turns (a pastry shop's honeycomb goes
	# to sugar, then to candles), starting after the one that started last
	var turn := int(b.get("line_turn", 0))
	for k in b.lines.size():
		var i: int = (k + turn) % b.lines.size()
		var p: Dictionary = b.lines[i]
		if p.state == "producing":
			continue
		if p.get("paused", false):
			_set_line_state(b, i, "paused")
			continue
		var line: Dictionary = p.line
		var state := "producing"
		for r in line.produces:
			if free_space(b, r) < int(line.produces[r]):
				state = "full"
		if state == "producing":
			for r in line.consumes:
				if amount(b, r) < int(line.consumes[r]):
					state = "idle"
		if state == "producing" and line.consumes.has(CANDLES) and owner_level(b) < CANDLES_FROM:
			state = "idle"  # a pavilion keeps its candles until its owner needs them
		if state == "idle" and data(b).mine_for != null:
			# MineProducer: out of raw material for good, it switches itself off
			p.paused = true
			_set_line_state(b, i, "paused")
			notify("MINE_EMPTY", b.origin, {})
			mine_empty.emit(b)
			continue
		if state != "producing":
			_set_line_state(b, i, state)
			continue
		for r in line.consumes:
			_take(b, r, int(line.consumes[r]))
			_flow(b, r, int(line.consumes[r]), true)
		if data(b).settler:
			for r in line.produces:
				_put(b, r, int(line.produces[r]))
		p.started = tick
		if not data(b).settler:
			b.line_turn = (i + 1) % b.lines.size()
		_set_line_state(b, i, "producing")
		var ticks := roundi(float(line.time) * p.time_factor * TICKS_PER_SECOND)
		if b.kind == "pavilion" and line.produces.has(FAITH) and short_of_candles(b):
			ticks *= 2  # half the faith
		p.ends = tick + ticks
		add_call(_finish_production.bind(b, p), ticks)
		p.seq = last_call_seq


func _take(b: Dictionary, r: String, n: int) -> void:
	if is_storage(b):
		var st := _store(b)
		st.inventory[r] = int(st.inventory.get(r, 0)) - n
		inventory_changed.emit()
	else:
		b.inv[r] = int(b.inv.get(r, 0)) - n


func _put(b: Dictionary, r: String, n: int) -> void:
	if is_storage(b):
		var st := _store(b)
		st.inventory[r] = mini(int(st.inventory.get(r, 0)) + n, int(st.limit))
		inventory_changed.emit()
	else:
		b.inv[r] = mini(int(b.inv.get(r, 0)) + n, limit(b, r))


## Production._changed: the state history of the last STATISTICAL_WINDOW ticks.
func _record(p: Dictionary, s: String) -> void:
	var history: Array = p.history
	if not history.is_empty() and int(history[-1][0]) == tick:
		history[-1][1] = s
	else:
		history.append([tick, s])
	var first := _first_relevant(p)
	while history.size() > 1 and int(history[1][0]) < first:
		history.pop_front()


## Production._get_first_relevant_tick(ignore_pause): the window, longer by the pauses in it.
func _first_relevant(p: Dictionary) -> int:
	var first := tick - mini(STATISTICAL_WINDOW, tick - int(p.created))
	var history: Array = p.history
	for i in range(history.size() - 1, -1, -1):
		if history[i][1] != "paused":
			continue
		var next := int(history[i + 1][0]) if i + 1 < history.size() else tick
		if next <= first:
			break
		first -= next - int(history[i][0])
	return maxi(int(p.created), first)


## Fisher.get_non_paused_utilization: 1 while it is new, else how much it works when not paused.
func non_paused_utilization(b: Dictionary) -> float:
	if b.lines.is_empty():
		return 0.0
	var sum := 0.0
	for p in b.lines:
		if tick - int(p.created) < STATISTICAL_WINDOW * 1.5:
			return 1.0
		var first := _first_relevant(p)
		var history: Array = p.history
		var total := 0
		var producing := 0
		for i in history.size():
			if history[i][1] == "paused":
				continue
			var start := maxi(int(history[i][0]), first)
			var end := tick if i + 1 == history.size() else mini(int(history[i + 1][0]), tick)
			if end <= start:
				continue
			total += end - start
			if history[i][1] == "producing":
				producing += end - start
		sum += 0.0 if total == 0 else float(producing) / total
	return sum / b.lines.size()


## Production.get_state_history_times(False)[producing]: the part of the window spent producing.
func producing_share(p: Dictionary) -> float:
	var first := tick - mini(STATISTICAL_WINDOW, tick - int(p.created))
	var history: Array = p.history
	var total := 0
	var producing := 0
	for i in history.size():
		var start := maxi(int(history[i][0]), first)
		var end := tick if i + 1 == history.size() else mini(int(history[i + 1][0]), tick)
		if end <= start:
			continue
		total += end - start
		if history[i][1] == "producing":
			producing += end - start
	return 0.0 if total == 0 else float(producing) / total


## producing_share(p) > 0, without adding it all up.
func produced_lately(p: Dictionary) -> bool:
	var first := tick - mini(STATISTICAL_WINDOW, tick - int(p.created))
	var history: Array = p.history
	var end := tick
	for i in range(history.size() - 1, -1, -1):
		var start := int(history[i][0])
		if history[i][1] == "producing" and mini(end, tick) > maxi(start, first):
			return true
		if start <= first:
			return false  # what is older lies outside the window
		end = start
	return false


## Producer.capacity_utilization: Utilization (the lines' average) or, for a farm,
## FieldUtilization (its fields in range out of 8).
func utilization(b: Dictionary) -> float:
	if data(b).fields_only:
		var r: int = int(data(b).radius)
		var n := 0
		for f in _buildings_near(Rect2i(b.origin, size_of(b)), r):  # (not all buildings: trees)
			if data(f).field and rects_distance2(b, f) <= r * r:
				n += 1
		return clampf(n / float(FIELDS_FOR_FULL_UTILIZATION), 0.0, 1.0)
	if b.lines.is_empty():
		return 0.0
	var total := 0.0
	for p in b.lines:
		total += producing_share(p)
	return total / b.lines.size()


## ToggleActive (Production.pause): what a paused line is making waits with it.
func toggle_line(b: Dictionary, i: int) -> void:
	var p: Dictionary = b.lines[i]
	if p.get("paused", false) and data(b).mine_for != null and not p.has("left"):
		for r in p.line.consumes:
			if amount(b, r) < int(p.line.consumes[r]):
				if building_owner(b) == me:
					Audio.special("error")
				return  # MineProducer.set_active: an empty mine stays off
	p.paused = not p.get("paused", false)
	if p.paused:
		if p.state == "producing":
			p.left = maxi(1, int(p.ends) - tick)
			p.done_ticks = tick - int(p.started)
		_set_line_state(b, i, "paused")
	elif p.has("left"):
		p.started = tick - int(p.get("done_ticks", 0))
		_set_line_state(b, i, "producing")
		p.ends = tick + int(p.left)
		add_call(_finish_production.bind(b, p), int(p.left))
		p.seq = last_call_seq
		p.erase("left")
		p.erase("done_ticks")
	elif p.state == "paused":
		_set_line_state(b, i, "idle")
	_check_production(b)
	building_changed.emit(b)


## p is the line itself: after a level change the old lines' calls find nothing to finish.
func _finish_production(b: Dictionary, p: Dictionary) -> void:
	if b.get("removed", false) or not b.lines.any(func(q): return is_same(q, p)):
		return
	if p.state != "producing" or int(p.ends) != tick:  # it was paused meanwhile
		return
	var t := Time.get_ticks_usec()
	if not data(b).settler:
		for r in p.line.produces:
			_put(b, r, int(p.line.produces[r]))
		var st = settlement_of(b)
		if st != null:  # Settlement.settlement_building_production_finished
			if not st.has("produced"):
				st.produced = {}
			for r in p.line.produces:
				st.produced[r] = int(st.produced.get(r, 0)) + int(p.line.produces[r])
				_flow(b, r, int(p.line.produces[r]), false)
		if measure_calls:
			t = part_done("store goods", t)
		resource_produced.emit(b, p.line.produces)
		if measure_calls:
			t = part_done("resource_produced listeners", t)
	p.state = "idle"
	_record(p, "idle")
	_check_production(b)
	if measure_calls:
		t = part_done("next production", t)
	building_changed.emit(b)
	if measure_calls:
		part_done("building_changed listeners (view)", t)


func _set_line_state(b: Dictionary, i: int, s: String) -> void:
	if i >= b.lines.size():
		return
	var p: Dictionary = b.lines[i]
	if p.state == s:
		return
	p.state = s
	_record(p, s)
	_update_state(b)
	building_changed.emit(b)


## Producer._get_current_state, what the building shows: working if any line works (a tree:
## its first line, the growth).
func _update_state(b: Dictionary) -> void:
	var shown: Dictionary = b.lines[0]
	if b.kind != "tree":
		for s in ["producing", "full"]:
			var those: Array = b.lines.filter(func(p): return p.state == s)
			if not those.is_empty():
				shown = those[0]
				break
	# the work images go on from one good to the next (act without force_restart)
	if shown.state != "producing" or b.state != "producing" or b.kind == "tree":
		b.started = shown.started
	b.state = shown.state


# --- settlers (UH Settler, sailors and pioneers) ---------------------------------------

func _balance(key: String) -> float:
	return float(world.balance[key])


func _init_settler(b: Dictionary) -> void:
	b.inhabitants = int(data(b).inhabitants)
	b.level = 0
	b.last_tax = 0
	b.inv[HAPPINESS] = int(_balance("happiness_init_value"))
	b.next_month = tick + MONTH
	b.connected = true  # a month to build a main square in range
	add_call(_settler_month.bind(b), MONTH)
	b.month_seq = last_call_seq


## Houses without a main square lose the "no access" icon as soon as a path or square joins
## them (the fork waits for the next monthly check, which puzzled players: the port's own).
## Only that way round: a house cut off still gets the month to be joined again.
var _square_recheck := false


func _recheck_squares() -> void:
	_square_recheck = false
	for kind in by_kind:  # the houses only, in the order of buildings
		if world.buildings[kind].settler:
			for b in by_kind[kind]:
				if not b.get("connected", true) and main_square_reachable(b):
					b.connected = true


## UH Settler._check_main_square_in_range: a main square in range, reachable on trails.
func main_square_reachable(b: Dictionary) -> bool:
	var r: int = int(data(b).radius)
	for sq in of_kind("mainsquare"):  # the only kind people walk on (data.path)
		# BasicBuilding.get_buildings_in_range: its own settlement's only
		if rects_distance2(b, sq) <= r * r and is_same(settlement_of(sq), settlement_of(b)):
			if not find_path({"type": "SettlerCollector"}, b, sq).is_empty():
				return true
	return false


# --- storages no road joins to the warehouse (the port's own, user 2026-11-29) -------------
# They work as ever (one storage for the settlement, as in the fork): only a hint.

const UNCONNECTED_GRACE := 60 * 16  # ticks after it was built
var _connected_cache := {}          # settlement id -> [island_change, {storage building id: true}]


## Whether this computer's player is told about this storage tent: no way on roads and squares
## from the warehouse (nobody's job is hindered by it).
## The port's: a fisherman's fish grounds in its reach, and how many of them another
## fisherman (anybody's) reaches too: [all, shared]. Shared grounds are fished by both, and
## each gets less of them.
func fish_grounds(b: Dictionary) -> Array:
	var r := int(data(b).radius)
	var all := 0
	var shared := 0
	for f in _buildings_near(Rect2i(b.origin, size_of(b)), r):
		if f.kind != "fishdeposit" or rects_distance2(b, f) > r * r:
			continue
		all += 1
		for o in _buildings_near(Rect2i(f.origin, size_of(f)), r):
			if o.kind == "fisherman" and not is_same(o, b) and rects_distance2(o, f) <= r * r:
				shared += 1
				break
	return [all, shared]


## The port's: from the merchants on a pavilion needs candles (one every two minutes); without
## any in it (or burning) it gives half its faith.
const FAITH := "11"
const CANDLES := "56"
const CANDLES_FROM := 4  # the merchants (the citizens get the pastry shop and alvearies: a tier to build them)

## The tier of the building's owner.
func owner_level(b: Dictionary) -> int:
	var owner = player_by_id(building_owner(b))
	return int(owner.settler_level) if owner != null else 0


func short_of_candles(b: Dictionary) -> bool:
	var owner = player_by_id(building_owner(b))
	if owner == null or int(owner.settler_level) < CANDLES_FROM or int(b.inv.get(CANDLES, 0)) > 0:
		return false
	for p in b.lines:
		if p.line.consumes.has(CANDLES) and p.state == "producing":
			return false
	return true


## The port's: a field or pasture of the player's that no farm of his reaches lies unharvested
## (the fork shows nothing); a new one is given time for its farm to be built.
var _field_cache := {}  # field id -> [island_change, unreached]

func field_unreached(b: Dictionary) -> bool:
	if b.kind == "tree" or building_owner(b) != me \
			or tick - int(b.get("built_at", -UNCONNECTED_GRACE)) < UNCONNECTED_GRACE:
		return false
	var st = settlement_of(b)
	var change := island_change(int(st.island)) if st != null else -1
	var kept = _field_cache.get(int(b.id))
	if kept != null and kept[0] == change:
		return kept[1]
	var unreached := true
	for f in _buildings_near(Rect2i(b.origin, size_of(b)), int(world.buildings.farm.radius)):
		if data(f).fields_only and building_owner(f) == me:
			var r := int(data(f).radius)
			if rects_distance2(f, b) <= r * r:
				unreached = false
				break
	_field_cache[int(b.id)] = [change, unreached]
	return unreached


func storage_warned(b: Dictionary) -> bool:
	if building_owner(b) != me or tick - int(b.get("built_at", -UNCONNECTED_GRACE)) < UNCONNECTED_GRACE:
		return false
	return not _connected_storages(settlement_of(b)).has(int(b.id))


func _connected_storages(st: Dictionary) -> Dictionary:
	var change := island_change(int(st.island))
	var kept = _connected_cache.get(int(st.id))
	if kept != null and kept[0] == change:
		return kept[1]
	var by_cell := {}
	var queue := []
	for s in _storages():
		if is_same(settlement_of(s), st):
			for c in cells_of(s):
				by_cell[c] = int(s.id)
				if s.kind == "warehouse":
					queue.append(c)
	var out := {}
	var seen := {}
	var i := 0
	while i < queue.size():
		var c: Vector2i = queue[i]
		i += 1
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if seen.has(n):
				continue
			seen[n] = true
			if by_cell.has(n):
				out[by_cell[n]] = true
			elif roads.has(n) or path_cells.has(n):
				queue.append(n)
	_connected_cache[int(st.id)] = [change, out]
	return out


## The status icon of a building (horizons/world/status.py), highest priority first.
func status_of(b: Dictionary) -> String:
	var disaster: String = disasters.status_of(b)
	if disaster != "":
		return disaster                # FireStatusIcon, priority 3000
	if b.kind == "storagetent":
		return "not_connected" if storage_warned(b) else ""
	if building_owner(b) != me:  # ConcreteObject.has_status_icon
		return ""
	if b.has("unpaid"):
		return "unpaid"  # the port's: stopped for want of gold
	if b.kind in SHORT_OF_GOODS_ICON:
		return _short_of_goods_icon(b)
	if data(b).field:
		return "no_farm" if field_unreached(b) else ""
	if b.kind == "pavilion":
		return "no_candles" if short_of_candles(b) and tick - int(b.get("built_at", -LOW_GRACE)) >= LOW_GRACE else ""
	var condition := condition_of(b)
	if condition == "low_productivity" and not _low_while_working(b):
		return ""
	return condition


## The port's, for the player's icon only (the computer players judge as the fork): a
## building switched on again does not show low productivity for the time it was paused,
## and gets LOW_GRACE as a new one does (the fork's icon came at once and stayed for half a
## minute while the first goods were on their way).
func _low_while_working(b: Dictionary) -> bool:
	if data(b).fields_only or b.lines.is_empty():
		return true
	var resumed := -LOW_GRACE
	for p in b.lines:
		var h: Array = p.history
		for i in range(h.size() - 1, 0, -1):
			if h[i - 1][1] == "paused" and h[i][1] != "paused":
				resumed = maxi(resumed, int(h[i][0]))
				break
	if tick - resumed < LOW_GRACE:
		return false
	var total := 0.0
	for p in b.lines:
		total += _working_share(p)
	return total / b.lines.size() < LOW_PRODUCTIVITY


## The port's: buildings the fork shows no icons for (their output waits for the residents,
## so "full" and low productivity say nothing) that still need goods brought: the "!" when
## they mostly lacked them, the ZZZ when switched off.
const SHORT_OF_GOODS_ICON := ["tavern"]

func _short_of_goods_icon(b: Dictionary) -> String:
	if b.lines.is_empty():
		return ""
	if b.lines.all(func(p): return p.get("paused", false)):
		return "decommissioned"
	if tick - int(b.get("built_at", -LOW_GRACE)) < LOW_GRACE:
		return ""
	var total := 0.0
	for p in b.lines:
		if _resumed_lately(p):
			return ""
		total += _working_share(p, ["producing", "full"])
	return "low_productivity" if total / b.lines.size() < LOW_PRODUCTIVITY else ""


func _resumed_lately(p: Dictionary) -> bool:
	var h: Array = p.history
	for i in range(h.size() - 1, 0, -1):
		if h[i - 1][1] == "paused" and h[i][1] != "paused":
			return tick - int(h[i][0]) < LOW_GRACE
	return false


## producing_share without the time the line was paused (with good: the share of those states).
func _working_share(p: Dictionary, good := ["producing"]) -> float:
	var first := tick - mini(STATISTICAL_WINDOW, tick - int(p.created))
	var history: Array = p.history
	var total := 0
	var producing := 0
	for i in history.size():
		if history[i][1] == "paused":
			continue
		var start := maxi(int(history[i][0]), first)
		var end := tick if i + 1 == history.size() else mini(int(history[i + 1][0]), tick)
		if end <= start:
			continue
		total += end - start
		if history[i][1] in good:
			producing += end - start
	return 1.0 if total == 0 else float(producing) / total


## The same for anybody's building (the AI looks at its own).
func condition_of(b: Dictionary) -> String:
	if not data(b).status_icons:
		return ""
	if data(b).settler:
		if happiness(b) < _balance("happiness_inhabitants_decrease_limit"):
			return "unhappy"           # SettlerUnhappyStatus, priority 1700
		if not b.get("connected", true):
			return "no_main_square"    # SettlerNotConnectedStatus, 1700
		return ""
	if b.state == "full":
		return "full"                  # InventoryFullStatus, 1200: no line works, one is full
	var paused: bool = not b.lines.is_empty() and b.lines.all(func(p): return p.get("paused", false))
	if paused or (b.get("ship_job") != null and b.ship_job.get("paused", false)):
		return "decommissioned"        # DecommissionedStatus, 800
	# ProductivityLowStatus, 400: producers below 25 %; new ones count as full for 15 s
	if not data(b).productions.is_empty() and tick - int(b.get("built_at", -LOW_GRACE)) >= LOW_GRACE \
			and utilization(b) < LOW_PRODUCTIVITY:
		return "low_productivity"
	return ""


func happiness(b: Dictionary) -> int:
	return clampi(int(b.inv.get(HAPPINESS, 0)), 0, limit(b, HAPPINESS))


func inhabitants_max(b: Dictionary) -> int:
	return int(world.tiers[b.level][1])


## The previous tier's maximum (uhdbaccessor.get_tier_inhabitants_min).
func inhabitants_min(b: Dictionary) -> int:
	return 0 if b.level == 0 else int(world.tiers[b.level - 1][1])


func can_level_up(b: Dictionary) -> bool:
	return happiness(b) > _balance("happiness_level_up_requirement") and b.inhabitants >= inhabitants_min(b) \
			and not disasters.burning(b) and needs_met(b) and tier_open(b)


## The port's rule (not the fork's): a tier opens to a player's houses only once that many of
## them live at the tier below or higher (index: the tier moved up to). So a town grows at a
## tier before it rises further, instead of one house racing ahead.
const TIER_HOUSES := [0, 0, 10, 25, 25]
var tier_houses: Array = TIER_HOUSES.duplicate()  # a copy (the const is read-only); tests of one quarter: none
var _houses_count := {}  # owner -> [tick, houses per tier]

func tier_open(b: Dictionary) -> bool:
	var to := int(b.level) + 1
	return to >= tier_houses.size() or houses_from(building_owner(b), int(b.level)) >= int(tier_houses[to])


## A player's houses at this tier or higher (counted once a tick).
func houses_from(owner: String, level: int) -> int:
	var c = _houses_count.get(owner)
	if c == null or int(c[0]) != tick:
		var per := []
		per.resize(world.tier_names.size())
		per.fill(0)
		for h in by_kind.get("tent", []):
			if building_owner(h) == owner and not h.get("removed", false):
				per[clampi(int(h.level), 0, per.size() - 1)] += 1
		c = [tick, per]
		_houses_count[owner] = c
	var n := 0
	for t in range(level, c[1].size()):
		n += int(c[1][t])
	return n


## The public buildings a house's residents cannot reach: for each good of its lines that only
## a building gives (faith, education, ...), that building's kind when none of the settlement's
## stands within the house's reach (shown on its panel).
func providers_out_of_reach(b: Dictionary) -> Array:
	var out := []
	var r := int(data(b).radius)
	for p in b.lines:
		for res in p.line.consumes:
			if res in _storable():
				continue  # (from a storage too)
			var kinds := _provider_kinds(res)
			if kinds.is_empty() or kinds[0] in out:
				continue
			var near := kinds.any(func(k): return of_kind(k).any(func(x): return not x.get("removed", false) \
					and is_same(settlement_of(x), settlement_of(b)) and rects_distance2(b, x) <= r * r))
			if not near:
				out.append(kinds[0])
	return out


var _provider_kinds_cache := {}


## The kinds that give a good that is not traded: those producing it, or (community) the main
## square, which hands out the settlement's.
func _provider_kinds(res: String) -> Array:
	if not _provider_kinds_cache.has(res):
		var kinds := []
		for k in world.buildings:
			var d: Dictionary = world.buildings[k]
			if d.settler or (d.storage is String and d.storage == "settlement"):
				continue
			if d.productions.any(func(p): return p.produces.has(res)):
				kinds.append(k)
		if kinds.is_empty() and world.buildings.has("mainsquare"):
			kinds.append("mainsquare")
		_provider_kinds_cache[res] = kinds
	return _provider_kinds_cache[res]


## The port's rule: a house whose residents lack a good of the tier below (what they needed
## to move up) for DECLINE_MONTHS months in a row moves down a tier; its panel warns before.
const DECLINE_MONTHS := 6
var _last_decline_note := -MONTH
var _last_few_note := -MONTH
var declines := {}  # owner -> {good: houses moved down lacking it} (--tiertimes)
# --tiertimes, how much a decline costs: the houses that ever moved down, each house's best tier,
# and per owner the house-months spent below that best (not saved: test runs only)
var declined_houses := {}  # owner -> {building id: true}
var best_level := {}       # building id -> highest tier it reached
var below_best_months := {}  # owner -> house-months below the house's best tier


func keeps_tier(b: Dictionary) -> bool:
	return tier_lacking(b).is_empty()


## The goods of the tier below that the house lacks (what it needed to move up; needs_met's
## test). A line of the new tier gets NEED_WINDOW to begin (its good may still be on its way).
func tier_lacking(b: Dictionary) -> Array:
	var out := []
	var below := int(b.level) - 1
	if below < 0:
		return out
	var goods := {}
	for line in data(b).productions:
		if line.levels == null or below in line.levels.map(func(l): return int(l)):
			for r in line.consumes:
				goods[r] = true
	for p in b.lines:
		if not p.line.consumes.keys().any(func(r): return goods.has(r)):
			continue
		if tick - int(p.get("created", 0)) < NEED_WINDOW or _need_met(b, p):
			continue
		for r in p.line.consumes:
			if not r in out:
				out.append(r)
	return out


## Months left before the house moves down (-1: it is not lacking anything).
func decline_months_left(b: Dictionary) -> int:
	if int(b.get("lacking_months", 0)) == 0:
		return -1
	return maxi(1, DECLINE_MONTHS - int(b.lacking_months))


## The houses still missing before this house's next tier opens (0: open).
func tier_houses_missing(b: Dictionary) -> int:
	var to := int(b.level) + 1
	if to >= tier_houses.size():
		return 0
	return maxi(0, int(tier_houses[to]) - houses_from(building_owner(b), int(b.level)))


## The port's rule (not the fork's): a house moves up only while every need of its tier is
## met, each good used within NEED_WINDOW (else happiness from the other goods sufficed, and
## a tier's new needs did not hold anybody up).
const NEED_WINDOW := 2 * MONTH

func needs_met(b: Dictionary) -> bool:
	for p in b.lines:
		if not _need_met(b, p):
			return false
	return true


## The goods a house lacks to move up (those of needs_met).
func needs_missing(b: Dictionary) -> Array:
	var out := []
	for p in b.lines:
		if not _need_met(b, p):
			for r in p.line.consumes:
				if not r in out:
					out.append(r)
	return out


func _need_met(b: Dictionary, p: Dictionary) -> bool:
	if p.state == "full":  # so happy that it waits: met while the good is there
		return p.line.consumes.keys().all(func(r): return amount(b, r) >= int(p.line.consumes[r]))
	var history: Array = p.history  # ("full" there says nothing: it may have lacked the good)
	for i in range(history.size() - 1, -1, -1):
		if history[i][1] == "producing":  # now, or until the next entry began
			return i + 1 == history.size() or tick - int(history[i + 1][0]) <= NEED_WINDOW
		if tick - int(history[i][0]) > NEED_WINDOW:
			return false
	return false


## Upgrade material is only collected while the residents are happy enough (upstream #997).
## Upgrading is allowed for every tier below the highest (make_default_upgrade_permissions).
func _upgrade_should_run(b: Dictionary) -> bool:
	var st = settlement_of(b)
	# the settlement's permission, or this house's own (ToggleActive of its upgrade
	# production, as the AI's SettlementManager._manual_upgrade does)
	return can_level_up(b) and b.level < level_max and st != null \
			and (st.perms[b.level] or b.get("manual_upgrade", false))


## Settlement.set_upgrade_permissions: the houses of this tier stop or start collecting
## their upgrade material (Settler._update_upgrade_production).
## One house may upgrade although its tier may not (the AI's manual upgrade).
func allow_house_upgrade(b: Dictionary) -> void:
	b.manual_upgrade = true
	_check_production(b)


func set_upgrade_permission(st: Dictionary, level: int, allowed: bool) -> void:
	st.perms[level] = allowed
	for kind in by_kind:  # the houses only, in the order of buildings (not every tree)
		if world.buildings[kind].settler:
			for b in by_kind[kind]:
				if b.level == level and is_same(settlement_of(b), st):
					_check_production(b)
	inventory_changed.emit()


func _check_upgrade(b: Dictionary) -> void:
	if not b.has("extra") or b.get("upgrading", false) or not _upgrade_should_run(b):
		return
	for r in b.extra:
		if int(b.inv.get(r, 0)) < int(b.extra[r]):
			return
	b.upgrading = true
	b.upgrade_at = tick + UPGRADE_TICKS
	for r in b.extra:
		b.inv[r] = int(b.inv.get(r, 0)) - int(b.extra[r])
	add_call(_level_up.bind(b), UPGRADE_TICKS)
	b.upgrade_seq = last_call_seq


func _set_level(b: Dictionary, level: int) -> void:
	best_level[int(b.id)] = maxi(int(best_level.get(int(b.id), 0)), level)
	b.level = level
	refresh_health(b)
	b.erase("extra")
	b.erase("upgrading")
	b.erase("manual_upgrade")  # the new tier's upgrade waits for the permission again
	b.inhabitants = mini(b.inhabitants, inhabitants_max(b))
	_rebuild_lines(b)
	b.inv[HAPPINESS] = int(_balance("happiness_init_value"))
	var weights: Array = world.units.SettlerCollector.level_weights
	for u in units:
		if is_same(u.home, b) and level < weights.size():
			u.set = weighted(rng, weights[level])
	settler_level_changed.emit(b)
	building_changed.emit(b)
	inventory_changed.emit()
	_check_production(b)


func _level_up(b: Dictionary) -> void:
	if not b.get("removed", false):
		_set_level(b, b.level + 1)
		player_reached_level(owner_of(settlement_of(b)), b.level, b.origin)


## Player.notify_settler_reached_level: a settler (or a scenario, change_tier) reached a tier.
func player_reached_level(p: Dictionary, level: int, origin: Vector2i) -> void:
	if level > int(p.settler_level):
		p.settler_level = level
		trader.fit_posts()  # more trade slots
		for o in buildings:
			if not data(o).settler and building_owner(o) == str(p.id):
				refresh_health(o)
		tier_reached.emit(str(p.id), level)
		if p.id == me:
			message.emit("SETTLER_LEVEL_UP", origin, {"level": level + 1})
			player_level_changed.emit(settler_level)


func _settler_month(b: Dictionary) -> void:
	if b.get("removed", false):
		return
	b.connected = main_square_reachable(b)
	if not b.connected:
		notify("NO_MAIN_SQUARE_IN_RANGE", b.origin, {})
	_pay_tax(b)
	_inhabitant_check(b)
	if b.get("removed", false):
		return
	_level_check(b)
	if not b.get("removed", false):
		b.next_month = tick + MONTH
		add_call(_settler_month.bind(b), MONTH)
		b.month_seq = last_call_seq


## EasySettings.tax_multiplier: the AI players, whatever their difficulty level.
const AI_TAX_MULTIPLIER := 1.5


func _pay_tax(b: Dictionary) -> void:
	var happiness_modifier := 0.5 + happiness(b) / 70.0
	var inhabitants_modifier := float(b.inhabitants) / inhabitants_max(b)
	var st = settlement_of(b)
	var setting: float = st.tax[b.level] if st != null else 1.0
	var taxes: float = float(world.tiers[b.level][0]) * setting * happiness_modifier * inhabitants_modifier
	var earner := owner_of(st)
	if bool(earner.get("ai", false)):
		taxes *= AI_TAX_MULTIPLIER
	b.last_tax = roundi(taxes)
	earner.gold = int(earner.gold) + b.last_tax
	note_gold(earner, "taxes", b.last_tax)
	var difference := 1.0 - setting
	var decrease := roundi(10 * difference - 6 * absf(difference)) - 6
	alter(b, HAPPINESS, decrease)
	inventory_changed.emit()


func _inhabitant_check(b: Dictionary) -> void:
	var change := 0
	if happiness(b) > _balance("happiness_inhabitants_increase_requirement") and b.inhabitants < inhabitants_max(b):
		change = 1
	elif happiness(b) < _balance("happiness_inhabitants_decrease_limit") and b.inhabitants > 1:
		change = -1
	if change != 0:
		# Producer.alter_production_time: more people use up their goods faster
		var factor := 6.0 / 7.0 * log(1.5 * (b.inhabitants + 1.2))
		for p in b.lines:
			p.time_factor = factor
		b.inhabitants += change
		building_changed.emit(b)
		inventory_changed.emit()


## UH level_check: happy settlers collect upgrade material (the next tier's slots),
## unhappy ones (or too few) move down a tier; sailors move out and leave a ruin.
func _level_check(b: Dictionary) -> void:
	if int(best_level.get(int(b.id), 0)) > int(b.level):
		below_best_months[building_owner(b)] = int(below_best_months.get(building_owner(b), 0)) + 1
	if int(b.level) > 0 and not keeps_tier(b):
		b.lacking_months = int(b.get("lacking_months", 0)) + 1
		if int(b.lacking_months) >= DECLINE_MONTHS:
			b.erase("lacking_months")
			if building_owner(b) == me and tick - _last_decline_note >= MONTH:
				_last_decline_note = tick  # one message for a street that lacks the same good
				var lacking: Array = tier_lacking(b)
				var names: Array = lacking.map(func(r): return str(world.resources[r].name))
				# goods_ids: the message shows their icons too (ui.add_message)
				notify("SETTLERS_MOVED_DOWN", b.origin, {"goods": ", ".join(names), "goods_ids": lacking})
			var why: Dictionary = declines.get(building_owner(b), {})
			for r in tier_lacking(b):
				why[r] = int(why.get(r, 0)) + 1
			declines[building_owner(b)] = why
			if not declined_houses.has(building_owner(b)):
				declined_houses[building_owner(b)] = {}
			declined_houses[building_owner(b)][int(b.id)] = true
			_set_level(b, b.level - 1)
			return
	else:
		b.erase("lacking_months")
	if can_level_up(b):
		if b.level >= level_max:
			var p := owner_of(settlement_of(b))
			if not p.max_tier_notified:
				p.max_tier_notified = true
				if p.id == me:
					message.emit("MAX_TIER_REACHED", b.origin, {})
			return
		if not b.has("extra"):
			b.extra = data(b).upgrade.get(str(b.level + 1), {}).duplicate()
		_check_production(b)
		return
	if happiness(b) < _balance("happiness_level_down_limit") or b.inhabitants < inhabitants_min(b):
		if b.level == 0:
			notify("SETTLERS_MOVED_OUT", b.origin, {})
			settler_ruined.emit(b)
		else:
			# the port's: the fork moved them down without a word (after the black death too)
			if b.inhabitants < inhabitants_min(b) and building_owner(b) == me and tick - _last_few_note >= MONTH:
				_last_few_note = tick
				var plague: bool = tick - int(b.get("plague_deaths_at", -10 * MONTH)) < 3 * MONTH
				notify("SETTLERS_MOVED_DOWN_PLAGUE" if plague else "SETTLERS_MOVED_DOWN_FEW", b.origin, {})
			_set_level(b, b.level - 1)


# --- collectors (UH Collector, BuildingCollector, Storage/Settler/Field/Fisher) -------

## The image sets of a building's collector: those of its owner's tier (the settlers' own
## collectors change with their house, _set_level).
func unit_weights(unit_type: String, home: Dictionary) -> Dictionary:
	var unit: Dictionary = world.units[unit_type]
	if data(home).settler or unit.level_weights.size() < 2:
		return unit.weights
	var p = player_by_id(building_owner(home))
	var level: int = int(p.settler_level) if p != null else int(players[0].settler_level)
	return unit.level_weights[clampi(level, 0, unit.level_weights.size() - 1)]


func _add_collector(unit_type: String, home: Dictionary) -> void:
	next_unit += 1
	var u := {"id": next_unit, "type": unit_type, "home": home, "cell": home.origin,
		"job": null, "inv": {}, "visible": false, "seg": null, "action": "idle", "facing": 0,
		"set": weighted(rng, unit_weights(unit_type, home)), "born": tick + 1}
	_unit_joins(u)
	unit_added.emit(u)
	schedule_search(u, 1)


func _unit_data(u: Dictionary) -> Dictionary:
	return world.units[u.type]


func _colleagues(u: Dictionary) -> Array:
	# collectors filling the same inventory (the same home, or storages of one settlement)
	var out := []
	var homes := [u.home]
	if is_storage(u.home):
		var st = settlement_of(u.home)
		homes = _storages().filter(func(s): return is_same(s, u.home) or is_same(settlement_of(s), st))
	for home in homes:
		for o in _units_by_home.get(int(home.id), []):
			if o.job != null and not is_same(o, u):
				out.append(o)
	return out


## {good: what the colleagues already go to fetch}
func _registered(u: Dictionary) -> Dictionary:
	var out := {}
	for c in _colleagues(u):
		for r in c.job.res:
			out[r] = int(out.get(r, 0)) + int(c.job.res[r])
	return out


var _units_by_home := {}  # building id -> its collectors, in the order of units


func _unit_joins(u: Dictionary) -> void:
	units.append(u)
	var id := int(u.home.id)
	if not _units_by_home.has(id):
		_units_by_home[id] = []
	_units_by_home[id].append(u)


func _available(target: Dictionary, r: String, u: Dictionary) -> int:
	if not r in provided(target):
		return 0
	if disasters.is_disaster_res(r) and not _unit_data(u).recovers:
		# our fix of a UH bug: the doctor's herb carrier took the black death out of a
		# house without healing it, so the doctor's healer never found it
		return 0
	var taken := 0
	for c in target.incoming:
		if not is_same(c, u):
			taken += int(c.job.res.get(r, 0))
	return amount(target, r) - taken


## registered: what the colleagues already go to fetch, per resource (null: count it here).
func _job_amount(u: Dictionary, target: Dictionary, r: String, registered_by = null) -> int:
	var available := _available(target, r, u)
	if available <= 0:
		return 0
	var registered := 0
	if registered_by != null:
		registered = int(registered_by.get(r, 0))
	else:
		registered = int(_registered(u).get(r, 0))
	var home_free := free_space(u.home, r) - registered
	var own_free: int = int(_unit_data(u).limit) - int(u.inv.get(r, 0))
	return maxi(0, mini(available, mini(home_free, own_free)))


var _range_cache := {}  # "home id|unit type" -> [a collector of it, buildings in range, in order]


## The buildings a collector may go to (_in_range), kept up to date as buildings come and
## go and made anew when a settlement grows (the fork keeps its providers in range so).
func _targets_in_range(u: Dictionary) -> Array:
	var key := "%d|%s" % [int(u.home.id), str(u.type)]
	var c = _range_cache.get(key)
	if c != null:
		return c[1]
	var r: int = int(data(u.home).radius)
	var out := _buildings_near(Rect2i(u.home.origin, size_of(u.home)), r).filter(func(t): return _in_range(u, t))
	_range_cache[key] = [u, out]
	var bucket := _range_bucket(u.home.origin)
	if not _range_homes.has(bucket):
		_range_homes[bucket] = []
	_range_homes[bucket].append(key)
	return out


## The keys of _range_cache by their home's place (RANGE_BUCKET tiles a side): a building
## that comes or goes is only in reach of the homes near it (each looked through all keys of
## a big map, ~3 ms for every tree cut).
const RANGE_BUCKET := 16
var _range_homes := {}  # bucket -> keys of _range_cache
var _max_radius := -1


func _range_bucket(c: Vector2i) -> Vector2i:
	return Vector2i(floori(c.x / float(RANGE_BUCKET)), floori(c.y / float(RANGE_BUCKET)))


## The keys of the homes that may reach b (within the largest radius of any building).
func _range_keys_near(b: Dictionary) -> Array:
	if _max_radius < 0:
		for d in world.buildings.values():
			_max_radius = maxi(_max_radius, int(d.get("radius", 0)))
	var size := size_of(b)
	var reach := _max_radius + MAX_BUILDING_SIDE
	var lo := _range_bucket(b.origin - Vector2i(reach, reach))
	var hi := _range_bucket(b.origin + size + Vector2i(reach, reach))
	var out := []
	for bx in range(lo.x, hi.x + 1):
		for by in range(lo.y, hi.y + 1):
			out.append_array(_range_homes.get(Vector2i(bx, by), []))
	return out


func _range_added(b: Dictionary) -> void:
	for key in _range_keys_near(b):  # a new building comes last in buildings, so last in the lists
		var c = _range_cache.get(key)
		if c == null or c[0].home.get("removed", false):
			continue
		if _in_range(c[0], b):
			c[1].append(b)


func _range_removed(b: Dictionary) -> void:
	for key in _range_keys_near(b):
		var c = _range_cache.get(key)
		if c == null:
			continue
		if is_same(c[0].home, b):
			_range_cache.erase(key)
			erase_same(_range_homes[_range_bucket(b.origin)], key)
		elif not c[1].is_empty():
			erase_sorted(c[1], b, "bseq")  # (each list in the order of buildings)


var _tree_grid = null  # [change_id, trees in the order of buildings, cell bucket -> indices]
const TREE_BUCKET := 16


## The trees whose origin lies within r of c, in the order of buildings (as a walk through
## all buildings would find them), from a grid of buckets.
func trees_near(c: Vector2i, r: int) -> Array:
	if _tree_grid == null or _tree_grid[0] != change_id:
		var trees := buildings.filter(func(b): return b.kind == "tree")
		var grid := {}
		for i in trees.size():
			var k := Vector2i(floori(trees[i].origin.x / float(TREE_BUCKET)), floori(trees[i].origin.y / float(TREE_BUCKET)))
			if not grid.has(k):
				grid[k] = []
			grid[k].append(i)
		_tree_grid = [change_id, trees, grid]
	var trees: Array = _tree_grid[1]
	var grid: Dictionary = _tree_grid[2]
	var lo := Vector2i(floori((c.x - r) / float(TREE_BUCKET)), floori((c.y - r) / float(TREE_BUCKET)))
	var hi := Vector2i(floori((c.x + r) / float(TREE_BUCKET)), floori((c.y + r) / float(TREE_BUCKET)))
	var found := []
	for bx in range(lo.x, hi.x + 1):
		for by in range(lo.y, hi.y + 1):
			for i in grid.get(Vector2i(bx, by), []):
				if Vector2(trees[i].origin).distance_squared_to(Vector2(c)) <= r * r:
					found.append(i)
	found.sort()
	return found.map(func(i): return trees[i])


func _in_range(u: Dictionary, target: Dictionary) -> bool:
	if is_same(target, u.home) or target.get("removed", false):
		return false
	var home_st = settlement_of(u.home)
	var target_st = settlement_at(target.origin)
	if target_st != null and not is_same(target_st, home_st):
		return false  # another settlement's building (its providers are its own)
	if is_storage(target) and is_storage(u.home):
		return false  # same inventory
	var allowed = _unit_data(u).allowed
	if allowed != null and not data(target).id in allowed:
		return false  # RestrictedPickup
	if target.kind == "tree" and target_st == null:
		return false  # only the settlement's trees belong to the player
	if data(u.home).fields_only and not data(target).field:
		return false  # Farm.get_providers: only its fields
	var r: int = int(data(u.home).radius)
	return rects_distance2(u.home, target) <= r * r


## The goods a building's collectors fetch for which nothing within its radius provides
## (no storage of its settlement, no producer): its panel says so (a tavern far from any
## storage stood idle without a word). Range and settlement as _in_range.
func unsupplied(b: Dictionary) -> Array:
	var d := data(b)
	var r: int = int(d.radius)
	if r <= 0 or d.collectors.is_empty() or d.fields_only or is_storage(b) or b.get("lines", []).is_empty():
		return []
	var wanted := {}
	for line in d.productions:
		for res in line.consumes:
			if res != CANDLES or owner_level(b) >= CANDLES_FROM:  # (a sailors' pavilion needs none)
				wanted[res] = true
	if wanted.is_empty():
		return []
	var st = settlement_of(b)
	for t in _buildings_near(Rect2i(b.origin, size_of(b)), r):
		if is_same(t, b) or t.get("removed", false) or rects_distance2(b, t) > r * r:
			continue
		var t_st = settlement_at(t.origin)
		if t_st != null and not is_same(t_st, st):
			continue
		if t.kind == "tree" and t_st == null:
			continue
		if is_storage(t):
			return []
		for line in data(t).productions:
			for res in line.produces:
				wanted.erase(res)
		if wanted.is_empty():
			return []
	return wanted.keys()


func _search_job(u: Dictionary) -> void:
	if u.get("removed", false):
		return
	if _unit_data(u).get("hunts", false):  # HunterCollector: animals, not buildings
		animals.hunter_search(u)
		return
	if _unit_data(u).recovers and not disasters.affects_settlement(settlement_of(u.home)):
		schedule_search(u, WAIT_TICKS)  # DisasterRecoveryCollector: nothing to do
		return
	var jobs := []
	var home: Dictionary = u.home
	var stored: Dictionary = home.inv
	var limits = null  # a storage: one limit for all goods
	var wanted: Array
	if is_storage(home) and not shipyard.is_shipyard(home):  # needed(), spelled out
		var st := _store(home)
		stored = st.inventory
		limits = int(st.limit)
		wanted = _storable().filter(func(r): return limits - int(stored.get(r, 0)) > 0)
	else:
		wanted = needed(home)
	if not wanted.is_empty():
		# _job_amount, with what is the same for all targets taken out of the loop
		var registered := _registered(u)
		var own_limit := int(_unit_data(u).limit)
		var recovers: bool = _unit_data(u).recovers
		var room := {}  # wanted good -> what this collector could bring home at most
		for r in wanted:
			var free: int = free_space(home, r) if limits == null else limits - int(stored.get(r, 0))
			var n := mini(free - int(registered.get(r, 0)), own_limit - int(u.inv.get(r, 0)))
			if n > 0 and (recovers or not disasters.is_disaster_res(r)):
				room[r] = n
		var offers := {}  # kind -> the wanted goods it provides (most buildings are trees)
		for target in (_targets_in_range(u) if not room.is_empty() else []):
			var kind: String = target.kind
			var offer = offers.get(kind)
			if offer == null:
				var gives := provided(target)
				offer = room.keys().filter(func(r): return r in gives)
				offers[kind] = offer
			if offer.is_empty():
				continue
			var has: Dictionary = _store(target).inventory if is_storage(target) else target.inv
			var res := {}
			for r in offer:
				var n := int(has.get(r, 0))
				if n <= 0:
					continue
				for c in target.incoming:
					if not is_same(c, u):
						n -= int(c.job.res.get(r, 0))
				n = mini(n, room[r])
				if n > 0:
					res[r] = n
			if not res.is_empty():
				jobs.append({"target": target, "res": res})
	_sort_jobs(u, jobs)
	for job in jobs:
		var path := find_path(u, u.home, job.target)
		if not path.is_empty():
			u.job = job
			job.target.incoming.append(u)
			u.visible = true
			_walk(u, path, "move", _begin_working.bind(u))
			if is_storage(home):
				_note_use(u, _job_use(u))
			return
	if is_storage(home):
		_note_use(u, 0.0)
	schedule_search(u, WAIT_TICKS)


## BuildingCollector.begin_current_job: how full the collector will be, of the goods' mean.
func _job_use(u: Dictionary) -> float:
	var target: Dictionary = u.job.target
	var limit := int(_unit_data(u).limit)
	var total := 0.0
	for r in u.job.res:
		var most := limit
		if is_storage(target):
			most = mini(most, int(_store(target).limit))
		else:
			most = mini(most, int(data(target).storage.get(r, 0)) + int(target.get("extra", {}).get(r, 0)))
		if most > 0:
			total += int(u.job.res[r]) / float(most)
	return total / maxi(1, u.job.res.size())


## BuildingCollector._job_history (the storages' collectors): [tick, how full], when it changes.
func _note_use(u: Dictionary, use: float) -> void:
	var history: Array = u.get("history", [])
	if not history.is_empty() and absf(float(history[-1][1]) - use) <= 1e-9:
		return
	history.append([tick, use])
	u.history = history
	var first: int = tick - _use_length(u)
	while history.size() > 1 and int(history[1][0]) < first:
		history.pop_front()


const USE_WINDOW := 1000  # COLLECTORS.STATISTICAL_WINDOW


## BuildingCollector.get_utilization_history_length
func _use_length(u: Dictionary) -> int:
	return mini(USE_WINDOW, tick - int(u.get("born", tick)))


## StorageBuilding.get_utilization_history_length: that of its first collector.
func collector_use_length(b: Dictionary) -> int:
	var units: Array = _units_by_home.get(int(b.id), [])
	return 0 if units.is_empty() else _use_length(units[0])


## StorageBuilding.get_collector_utilization: how busy its collectors were lately (0 to 1).
func collector_utilization(b: Dictionary) -> float:
	var units: Array = _units_by_home.get(int(b.id), [])
	if units.is_empty():
		return 0.0
	var total := 0.0
	for u in units:
		var length := _use_length(u)
		if length <= 0:
			continue
		var first := tick - length
		var history: Array = u.get("history", [])
		var sum := 0.0
		for i in history.size():
			var start := maxi(int(history[i][0]), first)
			var end: int = int(history[i + 1][0]) if i + 1 < history.size() else tick
			if end > start:
				sum += (end - start) * float(history[i][1])
		total += sum / length
	return total / units.size()


func _sort_jobs(u: Dictionary, jobs: Array) -> void:
	var order: String = _unit_data(u).job_order
	if order == "random":
		for i in range(jobs.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var t = jobs[i]
			jobs[i] = jobs[j]
			jobs[j] = t
		return
	# for_storage_collector: clogged targets first, then near, then what we lack most;
	# fewest_available_and_distance (the default): near, then what we lack most
	var key := func(job: Dictionary) -> Array:
		var full := 0
		var lowest := 1 << 30
		for r in job.res:
			if free_space(job.target, r) == 0:
				full += 1
			lowest = mini(lowest, amount(u.home, r))
		return [-full if order == "storage" else 0, rects_distance2(u.home, job.target), lowest,
				int(job.target.bseq)]  # the rest in the order they were built (sort_custom is not stable)
	if jobs.size() < 2:
		return
	for job in jobs:
		job.key = key.call(job)  # once per job, not per comparison
	jobs.sort_custom(func(a, b):
		var ka: Array = a.key
		var kb: Array = b.key
		for i in 4:
			if ka[i] != kb[i]:
				return ka[i] < kb[i]
		return false)
	for job in jobs:
		job.erase("key")


## The next job search of a collector; its tick is saved.
func schedule_search(u: Dictionary, run_in: int) -> void:
	u.search_at = tick + maxi(run_in, 1)
	add_call(_search_job.bind(u), run_in)
	u.call_seq = last_call_seq


func _begin_working(u: Dictionary) -> void:
	u.action = "work"
	unit_working.emit(u)
	u.work_at = tick + WORK_DURATION
	add_call(_finish_working.bind(u), WORK_DURATION)
	u.call_seq = last_call_seq


func _finish_working(u: Dictionary) -> void:
	if u.job == null or u.get("removed", false):
		return
	var target: Dictionary = u.job.target
	erase_same(target.incoming, u)
	if target.kind == "fishdeposit":  # FishDeposit.remove_incoming_collector
		target.last_usage_tick = tick
	# reconsider: there may be more now than when we started
	var res := {}
	var registered := _registered(u)
	for r in needed(u.home):
		var n := _job_amount(u, target, r, registered)
		if n > 0:
			res[r] = n
	if not res.is_empty():
		u.job.res = res
	for r in u.job.res:
		var got := mini(int(u.job.res[r]), maxi(0, _available(target, r, u)))  # pickup_resources
		u.job.res[r] = got
		u.inv[r] = int(u.inv.get(r, 0)) + got
		alter(target, r, -got)
	if _unit_data(u).recovers:  # DisasterRecoveryCollector: the fire is out
		disasters.recover(target)
	var back: Array = u.job.path.duplicate()
	back.reverse()
	_walk(u, back, "move_full" if _carrying(u) else "move", _reached_home.bind(u))


func _carrying(u: Dictionary) -> bool:
	for r in u.inv:
		if int(u.inv[r]) > 0:
			return true
	return false


func _reached_home(u: Dictionary) -> void:
	for r in u.inv:
		var n: int = int(u.inv[r])
		if n > 0 and not u.home.get("removed", false):
			alter(u.home, r, mini(n, free_space(u.home, r)))
	u.inv = {}
	_end_job(u)


func _end_job(u: Dictionary) -> void:
	u.job = null
	u.visible = false
	u.seg = null
	u.cell = u.home.origin
	u.action = "idle"
	schedule_search(u, WAIT_TICKS)


## The target went away (BuildingCollector.cancel): walk back home with empty hands.
func _cancel(u: Dictionary) -> void:
	erase_same(u.job.target.incoming, u)
	var working: bool = u.action == "work"
	var back: Array = u.job.get("path", []).duplicate()
	u.job = null
	u.inv = {}
	if not working and u.get("walk_path") != null:  # ends the step it is in, then turns round
		back = u.walk_path.slice(0, int(u.walk_i) + 1)
	elif not working:
		back = []
	back.reverse()
	u.walk_id = int(u.get("walk_id", 0)) + 1  # stops the walk in progress
	if back.is_empty():
		_end_job(u)
		return
	var done := _end_job.bind(u)
	u.action = "move"
	u.walk_done = done.get_method()
	if working:
		_walk_step(u, back, 0, done, u.walk_id)
		return
	var wait := maxi(1, int(u.walk_at) - tick)
	_remember_step(u, back, 0, wait)
	add_call(_walk_step.bind(u, back, 0, done, u.walk_id), wait)
	u.call_seq = last_call_seq


## Stops a walk at the end of the step it is in.
func finish_step(u: Dictionary, done: Callable) -> void:
	var at: Array = [u.walk_path[int(u.walk_i)]]
	var wait := maxi(1, int(u.walk_at) - tick)
	u.walk_id = int(u.get("walk_id", 0)) + 1
	_remember_step(u, at, 0, wait)
	add_call(_walk_step.bind(u, at, 0, done, u.walk_id), wait)


# --- walking -------------------------------------------------------------------------

func _walk(u: Dictionary, path: Array, action: String, done: Callable) -> void:
	if u.get("job") != null and action == "move":
		u.job.path = path
	u.action = action
	u.walk_id = int(u.get("walk_id", 0)) + 1
	# only the name (for saving): the callable, bound to this very dictionary, would make
	# a reference cycle that is never freed
	u.walk_done = done.get_method()
	_walk_step(u, path, 0, done, u.walk_id)


const FACING := {Vector2i(1, 0): 0, Vector2i(1, -1): 45, Vector2i(0, -1): 90, Vector2i(-1, -1): 135,
	Vector2i(-1, 0): 180, Vector2i(-1, 1): 225, Vector2i(0, 1): 270, Vector2i(1, 1): 315}


func _walk_step(u: Dictionary, path: Array, i: int, done: Callable, walk_id: int) -> void:
	if u.walk_id != walk_id or u.get("removed", false):
		return
	if explore.enabled and u.has("owner") and traffic.sails(u):
		explore.ship_at(u, path[i])
	if int(u.get("hold_until", 0)) > tick:  # MovingWeaponHolder.stop_for: firing, it waits
		u.cell = path[i]
		u.seg = null
		_remember_step(u, path, i, int(u.hold_until) - tick)
		add_call(_walk_step.bind(u, path, i, done, walk_id), int(u.hold_until) - tick)
		u.call_seq = last_call_seq
		return
	if i > 0 and u.get("step_check", "") == "attack":  # add_conditional_callback: every tile
		u.cell = path[i]
		u.seg = null
		if combat.on_step(u):
			return  # it took over (the walk was stopped or replaced)
	if i + 1 >= path.size():
		u.cell = path[-1]
		u.seg = null
		u.walk_path = null
		if traffic.sails(u):
			traffic.claim(u)
		done.call()
		return
	if traffic.sails(u) and not combat.fights.is_empty():  # our addition: round fights
		var steered = combat.steer(u, path, i)
		if steered == null:  # no way round, the fight just ahead: wait
			u.cell = path[i]
			u.seg = null
			traffic.claim(u)
			var pause: int = traffic.RETRY * TICKS_PER_SECOND
			_remember_step(u, path, i, pause)
			add_call(_walk_step.bind(u, path, i, done, walk_id), pause)
			u.call_seq = last_call_seq
			return
		if not is_same(steered, path):
			path = steered
			i = 0
	if traffic.sails(u):
		var way: Array = traffic.way_on(u, path, i)
		if way.is_empty():  # taken, and no way around: wait
			u.cell = path[i]
			u.seg = null
			traffic.claim(u)
			var wait: int = traffic.RETRY * TICKS_PER_SECOND
			_remember_step(u, path, i, wait)
			add_call(_walk_step.bind(u, path, i, done, walk_id), wait)
			u.call_seq = last_call_seq
			return
		if not is_same(way, path):
			path = way
			i = 0
			if path.size() == 1:  # it may stay here (another place of its goal)
				u.cell = path[0]
				u.seg = null
				u.walk_path = null
				traffic.claim(u)
				done.call()
				return
	var a: Vector2i = path[i]
	var b: Vector2i = path[i + 1]
	var speed: Array = u.get("ticks", [STRAIGHT_TICKS, DIAGONAL_TICKS])
	var ticks: int = speed[1] if a.x != b.x and a.y != b.y else speed[0]
	u.cell = a
	u.seg = [a, b, tick, ticks]
	if traffic.sails(u):
		traffic.claim(u)
	# FIFE getAngleBetween: atan2(-dy, dx) on map coordinates
	var facing = FACING.get(b - a)
	u.facing = facing if facing != null else posmod(roundi(rad_to_deg(atan2(-(b.y - a.y), b.x - a.x))), 360)
	_remember_step(u, path, i + 1, ticks)
	add_call(_walk_step.bind(u, path, i + 1, done, walk_id), ticks)
	u.call_seq = last_call_seq


## Where a walk goes on, for saving: the path, the next step and its tick.
func _remember_step(u: Dictionary, path: Array, i: int, run_in: int) -> void:
	u.walk_path = path
	u.walk_i = i
	u.walk_at = tick + maxi(run_in, 1)


## Storage and settler collectors use trails (and the main square) from building to
## building, boats the water, the others walk across the land; nobody walks through
## buildings.
## Something that walking depends on changed (trails, buildings, objects): the stored
## paths may be wrong now.
var _island_changes := {}  # island -> how often something on it changed
var _other_changes := 0    # changes not on one island (the sea, settlements' land, loading)


## Like change_id, for what depends on one island only.
func island_change(island: int) -> int:
	return int(_island_changes.get(island, 0)) + _other_changes


func paths_changed(at = null, road := true) -> void:
	change_id += 1  # the AI's caches of spots and areas start again
	_square_recheck = true
	var island := -1 if at == null else int(island_of.get(at, -1))
	if island >= 0:
		_island_changes[island] = int(_island_changes.get(island, 0)) + 1
	else:
		_other_changes += 1
	if island < 0:
		path_cache.clear()
	else:  # only the paths of this island; those on roads only if roads changed
		path_cache.erase(-1)
		path_cache.erase("water")
		path_cache.erase(island)
		if road:
			path_cache.erase("roads %d" % island)
	_storage_list = null  # called whenever buildings come or go


## The storage buildings, in the order of `buildings`.
func _storages() -> Array:
	if _storage_list == null:  # (by kind: most of the thousands of buildings are trees)
		_storage_list = []
		for kind in by_kind:
			if not by_kind[kind].is_empty() and is_storage(by_kind[kind][0]):
				_storage_list.append_array(by_kind[kind])
		_storage_list.sort_custom(func(a, b): return int(a.bseq) < int(b.bseq))
	return _storage_list


## Paths between two buildings are kept until the map changes: the search is deterministic,
## so the result is the same, but a search that finds no way can take tens of ms (the
## collectors ask every 2 s, which made the view stutter).
func find_path(u: Dictionary, from: Dictionary, to: Dictionary, longest := MAX_PATH_COST) -> Array:
	var key = null
	var kept: Dictionary
	if from.has("id") and to.has("id"):
		var moves: String = _unit_data(u).moves
		var island := int(island_of.get(from.origin, -1))
		var part = "water" if moves == "water" else (("roads %d" % island) if moves == "roads" and island >= 0 else island)
		if not path_cache.has(part):
			path_cache[part] = {}
		kept = path_cache[part]
		key = "%s %d %d" % [moves, int(from.id), int(to.id)]
		if kept.has(key):
			return kept[key].duplicate()
	var started := Time.get_ticks_usec()
	var path := _search_path(u, from, to, longest)
	measure_path("land_path", started)
	if key != null:
		kept[key] = path.duplicate()
	return path


func _search_path(u: Dictionary, from: Dictionary, to: Dictionary, longest := MAX_PATH_COST) -> Array:
	var starts := cells_of(from)
	var goals := {}
	for c in loading_cells(to):
		goals[c] = true
	var moves: String = _unit_data(u).moves
	var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	if moves != "roads":
		dirs += [Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]
	var known := {}  # cell -> passable, each cell asked once per search
	# A*: the octile distance to the goals' bounding box (never more than the real cost,
	# and consistent, so the first goal taken from the heap is on a cheapest path)
	var g0: Vector2i = goals.keys()[0]
	var g1: Vector2i = g0
	for gc in goals:
		g0 = Vector2i(mini(g0.x, gc.x), mini(g0.y, gc.y))
		g1 = Vector2i(maxi(g1.x, gc.x), maxi(g1.y, gc.y))
	var diagonal := moves != "roads"
	var start_set := {}
	for s in starts:
		start_set[s] = true
	var prev := {}
	var cost := {}
	var heap := []
	for s in starts:
		cost[s] = 0
		prev[s] = null
		_heap_push(heap, [_path_estimate(s, g0, g1, diagonal), s, 0])
	var found = null
	var popped := 0
	while not heap.is_empty():
		var item: Array = _heap_pop(heap)
		var c: Vector2i = item[1]
		if item[2] > cost[c]:
			continue
		popped += 1
		if popped == LONG_SEARCH and _closed_in(goals, start_set, dirs, moves, known):
			return []
		if goals.has(c):
			found = c
			break
		for d in dirs:
			var n: Vector2i = c + d
			var ok: bool
			if goals.has(n):
				ok = true
			elif start_set.has(n):
				ok = false
			else:
				var k = known.get(n)
				ok = k if k != null else _passable(n, moves, known)
				if ok and d.x != 0 and d.y != 0:  # no squeezing past corners
					var side_a: Vector2i = c + Vector2i(d.x, 0)
					var side_b: Vector2i = c + Vector2i(0, d.y)
					ok = (_passable(side_a, moves, known) or start_set.has(side_a) or goals.has(side_a)) and \
							(_passable(side_b, moves, known) or start_set.has(side_b) or goals.has(side_b))
			if not ok:
				continue
			var step_cost: int = DIAGONAL_TICKS if d.x != 0 and d.y != 0 else STRAIGHT_TICKS
			if moves == "water" and beach_edge.call(n):
				step_cost *= BEACH_EDGE_COST  # only where they must: leaving or reaching the fisher
			var nc: int = item[2] + step_cost
			var whole: int = nc + _path_estimate(n, g0, g1, diagonal)
			if whole > longest:
				continue
			if not cost.has(n) or cost[n] > nc:
				cost[n] = nc
				prev[n] = c
				_heap_push(heap, [whole, n, nc])
	if found == null:
		return []
	var path := []
	var p = found
	while p != null:
		path.append(p)
		p = prev[p]
	path.reverse()
	return path


## Mine.get_loading_area: a mine on a mountain is reached by its entrance, three tiles of one
## side by its rotation; any other building by each of its tiles.
func loading_cells(b: Dictionary) -> Array:
	if b.get("kind", "") != "mine" or not b.has("rot"):
		return cells_of(b)
	var s := size_of(b)
	var r := Rect2i(b.origin + Vector2i(0, 1), Vector2i(1, 3))
	match int(b.rot):
		135:
			r = Rect2i(b.origin + Vector2i(1, s.y - 1), Vector2i(3, 1))
		225:
			r = Rect2i(b.origin + Vector2i(s.x - 1, 1), Vector2i(1, 3))
		315:
			r = Rect2i(b.origin + Vector2i(1, 0), Vector2i(3, 1))
	var out := []
	for x in range(r.position.x, r.end.x):
		for y in range(r.position.y, r.end.y):
			out.append(Vector2i(x, y))
	return out


const LONG_SEARCH := 100       # tiles after which a search looks whether there is a way at all
const CLOSED_IN_LIMIT := 300


## Whether the goals lie in a small pocket without the starts (a search would look through
## the whole island first). Corners are not checked: what is closed in without is so with.
func _closed_in(goals: Dictionary, start_set: Dictionary, dirs: Array, moves: String, known: Dictionary) -> bool:
	var queue := goals.keys()
	var seen := goals.duplicate()
	var i := 0
	while i < queue.size():
		var c: Vector2i = queue[i]
		i += 1
		for d in dirs:
			var n: Vector2i = c + d
			if seen.has(n):
				continue
			if start_set.has(n):
				return false
			if not _passable(n, moves, known):
				continue
			seen[n] = true
			queue.append(n)
			if queue.size() > CLOSED_IN_LIMIT:
				return false
	return true


static func _path_estimate(n: Vector2i, g0: Vector2i, g1: Vector2i, diagonal: bool) -> int:
	var dx := maxi(0, maxi(g0.x - n.x, n.x - g1.x))
	var dy := maxi(0, maxi(g0.y - n.y, n.y - g1.y))
	if not diagonal:
		return STRAIGHT_TICKS * (dx + dy)
	return DIAGONAL_TICKS * mini(dx, dy) + STRAIGHT_TICKS * absi(dx - dy)


## Whether a path search may step on n (asked once per cell and search: known).
func _passable(n: Vector2i, moves: String, known: Dictionary) -> bool:
	var k = known.get(n)
	if k != null:
		return k
	var ok: bool
	match moves:
		"roads":
			ok = roads.has(n) or path_cells.has(n)
		"water":
			ok = water.call(n)
		_:
			ok = walkable.call(n)
	known[n] = ok
	return ok


static func _heap_push(heap: Array, item: Array) -> void:
	heap.append(item)
	var i := heap.size() - 1
	while i > 0:
		var parent := (i - 1) / 2
		if heap[parent][0] <= heap[i][0]:
			break
		var t = heap[parent]
		heap[parent] = heap[i]
		heap[i] = t
		i = parent


static func _heap_pop(heap: Array) -> Array:
	var top: Array = heap[0]
	var end: Array = heap.pop_back()
	if heap.is_empty():
		return top
	heap[0] = end
	var i := 0
	while true:
		var smallest := i
		for c in [2 * i + 1, 2 * i + 2]:
			if c < heap.size() and heap[c][0] < heap[smallest][0]:
				smallest = c
		if smallest == i:
			break
		var t = heap[smallest]
		heap[smallest] = heap[i]
		heap[i] = t
		i = smallest
	return top


# --- ships (UH Ship: the player's huker) -------------------------------------------------

## The player's ship (unit: HUKER_SHIP, FRIGATE), or with unit_data = world.trader a ship
## of the free trader. Every ship gets a name (ShipNameComponent).
func add_ship(cell: Vector2i, cargo: Dictionary, id := -1, unit_data := {}, unit := "HUKER_SHIP",
		name := "", owner := LOCAL) -> Dictionary:
	var own := unit_data.is_empty()
	var pirate := unit == "PIRATE_SHIP"  # combat.add_pirate keeps it
	if own:
		unit_data = world.ship_units[unit]
	next_unit += 1
	var v: float = float(unit_data.velocity)
	# Ship.get_unit_velocity: ticks per straight tile from the yaml, the diagonal sqrt(2) longer
	var ship := {"id": next_unit if id < 0 else id, "cell": cell, "inv": cargo.duplicate(), "seg": null,
		"facing": 0, "action": "idle", "ticks": [int(v), roundi(v * 17 / 12)], "visible": true,
		"unit": unit if own or pirate else "TRADER_SHIP", "name": name if name != "" else _ship_name()}
	names_used.append(ship.name)
	traffic.claim(ship)
	for r in ship.inv:
		ship.inv[r] = int(ship.inv[r])
	if own:
		combat.init_ship(ship, owner)
		ships.append(ship)
		explore.ship_at(ship, cell)
		ship_added.emit(ship)
	elif not pirate:
		trader_added.emit(ship)
	return ship


## NamedComponent.get_default_name: an unused name, else a used one with a number.
## NamedComponent.get_default_name: a random name (citynames for_player).
func _city_name() -> String:
	var names: Array = world.city_names
	if names.is_empty():
		return "Settlement"
	var free := names.filter(func(n): return not n in names_used)
	var name: String = free[city_rng.randi_range(0, free.size() - 1)] if not free.is_empty() \
			else names[city_rng.randi_range(0, names.size() - 1)]
	if free.is_empty():
		var i := 2
		while "%s %d" % [name, i] in names_used:
			i += 1
		name = "%s %d" % [name, i]
	names_used.append(name)
	return name


func _ship_name() -> String:
	var names: Array = world.ship_names
	var free := names.filter(func(n): return not n in names_used)
	if not free.is_empty():
		return free[name_rng.randi_range(0, free.size() - 1)]
	var name: String = names[name_rng.randi_range(0, names.size() - 1)]
	var i := 2
	while "%s %d" % [name, i] in names_used:
		i += 1
	return "%s %d" % [name, i]


func ship_data(ship: Dictionary) -> Dictionary:
	return world.trader if ship.get("trader", false) else world.ship_units[ship.get("unit", "HUKER_SHIP")]


## Where the ship is now (the tile it is leaving while it moves).
func ship_cell(ship: Dictionary) -> Vector2i:
	return ship.seg[1] if ship.seg != null else ship.cell


## A tile another ship lies on is out of reach (force: no matter, for loaded games).
func move_ship(ship: Dictionary, target: Vector2i, arrived := Callable(), force := false, avoid := []) -> bool:
	if not force and (traffic.on(target, ship) != null or (not traffic.is_boat(ship) and traffic.is_crowded(target, ship))):
		return false  # (beside another ship: one lay in the other; the callers try a tile further)
	var path := sea_path(ship_cell(ship), target) if avoid.is_empty() else sea_path_avoiding(ship_cell(ship), target, avoid)
	if path.is_empty():
		return false
	ship.erase("goal")
	ship.erase("end_checked")  # as in move_ship_path
	path = traffic.clear_course(ship, path)
	ship.erase("step_check")
	ship.action = "move"
	ship.target = target
	var done := func():
		ship.action = "idle"
		ship.erase("target")
		if arrived.is_valid():
			arrived.call()
	if ship.seg == null:
		_walk(ship, path, "move", done)
		return true
	# mid-step: finish the step it is on (path starts at its end), then take the new course;
	# starting at once would skip the rest of the step (clicking again sailed faster)
	ship.walk_id = int(ship.get("walk_id", 0)) + 1
	var remaining: int = int(ship.seg[2]) + int(ship.seg[3]) - tick
	_remember_step(ship, path, 0, remaining)
	add_call(_walk_step.bind(ship, path, 0, done, ship.walk_id), remaining)
	return true


## A ship's voyage for saving (move_ship): where it goes and the walk under way, or null.
func save_voyage(ship: Dictionary):
	if ship.get("walk_path") == null or not ship.has("target"):
		return null
	var e := {"target": _v(ship.target), "path": ship.walk_path.map(_v), "i": ship.walk_i,
		"at": int(ship.walk_at) - tick, "cell": _v(ship.cell), "facing": ship.facing}
	if ship.seg != null:
		e.seg = [_v(ship.seg[0]), _v(ship.seg[1]), int(ship.seg[2]) - tick, ship.seg[3]]
	return e


## The saved voyage goes on (as move_ship's arrival: idle, then arrived).
## MovingObject.save: the step a ship is in, and which way it looks; a new course takes up
## at the step's end (see move_ship).
func save_step(ship: Dictionary) -> Dictionary:
	var e := {"facing": ship.facing}
	if ship.seg != null:
		e.seg = [_v(ship.seg[0]), _v(ship.seg[1]), int(ship.seg[2]) - tick, ship.seg[3]]
	return e


func load_step(ship: Dictionary, e) -> void:
	if e == null:
		return
	ship.facing = int(e.facing)
	if not e.has("seg"):
		return
	ship.seg = [_p(e.seg[0]), _p(e.seg[1]), tick + int(e.seg[2]), int(e.seg[3])]
	ship.cell = ship.seg[0]
	traffic.claim(ship)
	stop_ship(ship)  # it ends there unless a course follows


func load_voyage(ship: Dictionary, e: Dictionary, arrived: Callable) -> void:
	ship.action = "move"
	ship.target = _p(e.target)
	ship.cell = _p(e.cell)
	ship.facing = int(e.get("facing", 0))
	if e.has("seg"):
		ship.seg = [_p(e.seg[0]), _p(e.seg[1]), tick + int(e.seg[2]), int(e.seg[3])]
	traffic.claim(ship)
	var done := func():
		ship.action = "idle"
		ship.erase("target")
		if arrived.is_valid():
			arrived.call()
	var path: Array = e.path.map(_p)
	ship.walk_id = int(ship.get("walk_id", 0)) + 1
	ship.walk_done = done.get_method()
	_remember_step(ship, path, int(e.i), int(e.at))
	add_call(_walk_step.bind(ship, path, int(e.i), done, ship.walk_id), int(e.at))


## Ship.stop: it ends the step it is on and lies still there.
func stop_ship(ship: Dictionary) -> void:
	ship.walk_id = int(ship.get("walk_id", 0)) + 1
	ship.erase("step_check")
	ship.erase("target")
	ship.action = "idle"
	if ship.seg == null:
		return
	var walk: int = ship.walk_id
	var end: Vector2i = ship.seg[1]
	add_call(func():
		if ship.walk_id == walk and ship.seg != null:
			ship.cell = end
			ship.seg = null
			if explore.enabled and ship.has("owner") and traffic.sails(ship):
				explore.ship_at(ship, end), int(ship.seg[2]) + int(ship.seg[3]) - tick)


## Move to the nearest sea tile for which goal(tile) holds (UH: a move to a Circle or an
## Annulus). False if there is none within reach (MoveNotPossible).
## `within`: a rect outside which goal never holds (circle_bound); with no sea tile in it
## for which goal holds, the search is not made (the same result, at once).
func move_ship_to(ship: Dictionary, goal: Callable, arrived := Callable(), within := Rect2i()) -> bool:
	var path := sea_path_to(ship_cell(ship), goal, 40000, within)
	if path.is_empty():
		return false
	ship.next_goal = goal
	return move_ship_path(ship, path, arrived)


## move_ship with a path already found. ship.next_goal (a tile is good or not): where else it
## may end when another ship lies at its end by then (the fork's blocked callbacks).
func move_ship_path(ship: Dictionary, path: Array, arrived := Callable()) -> bool:
	ship.goal = ship.get("next_goal")
	ship.erase("next_goal")
	ship.erase("end_checked")  # a new voyage looks again whether its end is taken (traffic.way_on)
	path = traffic.clear_course(ship, path)
	ship.action = "move"
	ship.target = path[-1]
	var done := func():
		ship.action = "idle"
		ship.erase("target")
		ship.erase("step_check")
		if arrived.is_valid():
			arrived.call()
	if ship.seg == null:
		_walk(ship, path, "move", done)
		return true
	ship.walk_id = int(ship.get("walk_id", 0)) + 1
	var remaining: int = int(ship.seg[2]) + int(ship.seg[3]) - tick
	_remember_step(ship, path, 0, remaining)
	add_call(_walk_step.bind(ship, path, 0, done, ship.walk_id), remaining)
	return true


## Dijkstra over the sea from a to the nearest tile where goal holds (at most `limit` tiles
## looked at).
func sea_path_to(a: Vector2i, goal: Callable, limit := 40000, within := Rect2i()) -> Array:
	var started := Time.get_ticks_usec()
	# with `within`: an A* towards it (the whole sea was searched: up to 200 ms on a big
	# map), else the search made ahead from a (prepare_sea_search) or Dijkstra
	# a far voyage into `within`: the C++ grid's way (the A* in GDScript took 30-40 ms for a
	# way across the map, twice when the end was taken), else the searches above
	var search := func(g: Callable) -> Array:
		if within.has_area():
			var far := _sea_path_grid(a, within, g)
			if not far.is_empty():
				return far
		if not within.has_area() or _sea_floods.has(a) or _sea_mask.is_empty() or not _sea_rect.has_point(a):
			return _sea_path_to(a, g, limit)
		return _sea_path_to_packed(a, g, limit, Vector2.ZERO, -1.0, within)
	var path: Array = search.call(goal) if _goal_possible(goal, within) else []
	if _end_taken(a, path):
		# (no free tile in `within`: no search of the whole sea for one, as in sea_path_near)
		var free_goal := _free_goal(a, goal)
		var free: Array = search.call(free_goal) if _goal_possible(free_goal, within) else []
		if not free.is_empty() or traffic.on(path[-1], traffic.on(a)) != null:
			path = free  # (a crowded end is better than none)
	measure_path("sea_path_to", started)
	return path


func _sea_path_to(a: Vector2i, goal: Callable, limit: int) -> Array:
	var flood = _sea_floods.get(a)
	if flood != null:
		var order: Array = flood[0]
		for i in mini(order.size(), limit):
			if goal.call(order[i]):
				return _path_back(flood[1], order[i])
		return []
	if not _sea_mask.is_empty() and _sea_rect.has_point(a):
		return _sea_path_to_packed(a, goal, limit)
	var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
		Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]
	var prev := {a: null}
	var cost := {a: 0}
	var heap := []
	_heap_push(heap, [0, a, 0])
	var found = null
	var seen := 0
	while not heap.is_empty() and seen < limit:
		var item: Array = _heap_pop(heap)
		var c: Vector2i = item[1]
		if item[2] > cost[c]:
			continue
		seen += 1
		if goal.call(c):
			found = c
			break
		for d in dirs:
			var n: Vector2i = c + d
			if not sea.call(n):
				continue
			if d.x != 0 and d.y != 0 and not (sea.call(c + Vector2i(d.x, 0)) and sea.call(c + Vector2i(0, d.y))):
				continue
			var nc: int = item[2] + (17 if d.x != 0 and d.y != 0 else 12)
			if not cost.has(n) or cost[n] > nc:
				cost[n] = nc
				prev[n] = c
				_heap_push(heap, [nc, n, nc])
	if found == null:
		return []
	var path := []
	var p = found
	while p != null:
		path.append(p)
		p = prev[p]
	path.reverse()
	return path


## The rect of the tiles within r of c (for move_ship_to's `within`).
static func circle_bound(c: Vector2, r: float) -> Rect2i:
	var x0 := floori(c.x - r)
	var y0 := floori(c.y - r)
	return Rect2i(x0, y0, ceili(c.x + r) - x0 + 1, ceili(c.y + r) - y0 + 1)


## Whether a sea tile in `within` (no rect: anywhere) may be a goal.
## sea_path_to a tile within radius of centre (Circle: the fork's ship.move to a circle is
## an A* too), searched towards it. When the bay is full of ships the way may end up to
## CROWDED_BAY_EXTRA further out (not with widen false: a ship that is to build there);
## near_radius tells the caller the circle the way ends in, for the ship's next_goal.
var near_radius := 0.0
func sea_path_near(a: Vector2i, centre: Vector2, radius: float, limit := 40000, widen := true) -> Array:
	var started := Time.get_ticks_usec()
	near_radius = radius
	var goal := func(p): return Vector2(p).distance_to(centre) <= radius
	var path := []
	# the search made ahead from a (prepare_sea_search) where there is one, else the A*
	var search := func(g: Callable) -> Array:
		if _sea_floods.has(a) or _sea_mask.is_empty() or not _sea_rect.has_point(a):
			return _sea_path_to(a, g, limit)
		return _sea_path_to_packed(a, g, limit, centre, radius)
	if _goal_possible(goal, circle_bound(centre, radius)):
		path = _sea_path_near_grid(a, centre, radius, goal)
		if path.is_empty():
			path = search.call(goal)
		if _end_taken(a, path):
			# a tile clear of the other ships; where none is free (a small bay full of ships)
			# the crowded end, as in sea_path_to: the search for a free one would fail, and it
			# would cost a whole search of the sea each time
			var free_goal := _free_goal(a, goal)
			if _goal_possible(free_goal, circle_bound(centre, radius)):
				var free: Array = _sea_path_near_grid(a, centre, radius, free_goal)  # (far: as the first)
				if free.is_empty():
					free = search.call(free_goal)
				if not free.is_empty() or traffic.on(path[-1], traffic.on(a)) != null:
					path = free
			elif traffic.on(path[-1], traffic.on(a)) != null:
				# the bay is full: the first tile clear of ships a little further out, beside
				# the others (ffr seed 40: from minute 128 every bay of the AIs' warehouses was
				# full of idle ships, no voyage found its way, and Hard's 28 trade ships lay
				# idle for 20 minutes while its houses moved down for meat)
				var me = traffic.on(a)
				var wide := radius + CROWDED_BAY_EXTRA
				var beside := func(p: Vector2i) -> bool:
					return Vector2(p).distance_to(centre) <= wide and traffic.on(p, me) == null
				path = []
				if widen and _goal_possible(beside, circle_bound(centre, wide)):
					path = _sea_path_near_grid(a, centre, wide, beside)
					if path.is_empty():
						path = search.call(beside)
					if not path.is_empty():
						near_radius = wide
	measure_path("sea_path_near", started)
	return path


## A far voyage (a ship across the map: the A* in GDScript took up to 130 ms): the C++
## grid's way to the circle's sea tile nearest to the ship, up to the first tile of the
## circle on it. [] when it is near, or there is no such way (the search above then).
const NEAR_BY_GRID := 40
const CROWDED_BAY_EXTRA := 4  # tiles further out a ship ends when the warehouse's bay is full
func _sea_path_near_grid(a: Vector2i, centre: Vector2, radius: float, goal: Callable) -> Array:
	if Vector2(a).distance_to(centre) - radius < NEAR_BY_GRID:
		return []
	return _sea_path_grid(a, circle_bound(centre, radius), goal, false)


## The C++ grid's way to the goal tile of the box nearest to a, cut at its first goal tile;
## [] when a is within NEAR_BY_GRID of the box (unless the caller checked that itself) or
## there is no such way.
func _sea_path_grid(a: Vector2i, box: Rect2i, goal: Callable, check_near := true) -> Array:
	var g := _sea_grid
	if g == null or not g.is_in_boundsv(a) or g.is_point_solid(a):
		return []
	if check_near:
		var gx := maxi(maxi(box.position.x - a.x, a.x - (box.end.x - 1)), 0)
		var gy := maxi(maxi(box.position.y - a.y, a.y - (box.end.y - 1)), 0)
		if Vector2(gx, gy).length() < NEAR_BY_GRID:
			return []
	var best = null
	for y in range(box.position.y, box.end.y):
		for x in range(box.position.x, box.end.x):
			var c := Vector2i(x, y)
			if g.is_in_boundsv(c) and not g.is_point_solid(c) and goal.call(c) \
					and (best == null or Vector2(c).distance_squared_to(Vector2(a)) < Vector2(best).distance_squared_to(Vector2(a))):
				best = c
	if best == null:
		return []
	var path := Array(g.get_id_path(a, best))
	if path.is_empty() or path[-1] != best:
		return []
	for i in path.size():
		if goal.call(path[i]):
			return path.slice(0, i + 1)
	return path


## A ship ends its course on a tile no other ship stands on, nor beside it: a ship is longer
## than its tile, and two moored side by side at a warehouse lay one in the other.
func _end_taken(a: Vector2i, path: Array) -> bool:
	if path.size() <= 1:
		return false
	var me = traffic.on(a)
	return traffic.on(path[-1], me) != null or (me != null and not traffic.is_boat(me) and traffic.is_crowded(path[-1], me))


func _free_goal(a: Vector2i, goal: Callable) -> Callable:
	var me = traffic.on(a)
	if me != null and not traffic.is_boat(me):
		return func(p: Vector2i) -> bool: return goal.call(p) and not traffic.is_crowded(p, me)
	return func(p: Vector2i) -> bool: return goal.call(p) and traffic.on(p, me) == null


func _goal_possible(goal: Callable, within: Rect2i) -> bool:
	if within.has_area():
		for y in range(within.position.y, within.end.y):
			for x in range(within.position.x, within.end.x):
				var c := Vector2i(x, y)
				if sea.call(c) and goal.call(c):
					return true
		return false
	return true


## _sea_path_to over packed arrays (the same search: the same heap, the same order of the
## directions, so the same path), several times faster than over dictionaries.
## With radius >= 0 an A* towards the circle (centre, radius) that is the goal: the
## heap holds cost + the straight distance to the circle (x 12, never more than the way
## there), so the search goes towards it instead of through the whole sea; the path is
## as short. With a box (and no circle) the same towards that rect, outside which the
## goal never holds.
func _sea_path_to_packed(a: Vector2i, goal: Callable, limit: int, centre := Vector2.ZERO, radius := -1.0,
		box := Rect2i()) -> Array:
	if radius >= 0.0:  # the circle's box too: the larger of both estimates (both never too much)
		box = circle_bound(centre, radius)
	var towards_box := box.has_area()
	var bx0 := box.position.x
	var by0 := box.position.y
	var bx1 := box.end.x - 1
	var by1 := box.end.y - 1
	var rx := _sea_rect.position.x
	var ry := _sea_rect.position.y
	var w := _sea_rect.size.x
	var h := _sea_rect.size.y
	var mask := _sea_mask
	var cost := PackedInt32Array()
	cost.resize(w * h)
	cost.fill(0x7fffffff)
	var prev := PackedInt32Array()
	prev.resize(w * h)
	var dx := [1, -1, 0, 0, 1, 1, -1, -1]
	var dy := [0, 0, 1, -1, 1, -1, 1, -1]
	var start := (a.y - ry) * w + a.x - rx
	cost[start] = 0
	prev[start] = -1
	var hc := PackedInt32Array()  # the heap: costs and cells side by side (_heap_push/_pop)
	var hi := PackedInt32Array()
	var d0 := Vector2(a).distance_to(centre) - radius
	var e0 := int(d0 * 12.0) if radius >= 0.0 and d0 > 0.0 else 0
	if towards_box:
		e0 = maxi(e0, _box_estimate(a.x, a.y, bx0, by0, bx1, by1))
	hc.append(e0)
	hi.append(start)
	var found := -1
	var seen := 0
	while not hc.is_empty() and seen < limit:
		# pop
		var c_cost := hc[0]
		var c := hi[0]
		var last := hc.size() - 1
		var end_c := hc[last]
		var end_i := hi[last]
		hc.resize(last)
		hi.resize(last)
		if last > 0:
			hc[0] = end_c
			hi[0] = end_i
			var i := 0
			while true:
				var smallest := i
				var l := 2 * i + 1
				if l < last and hc[l] < hc[smallest]:
					smallest = l
				if l + 1 < last and hc[l + 1] < hc[smallest]:
					smallest = l + 1
				if smallest == i:
					break
				var tc := hc[smallest]
				var ti := hi[smallest]
				hc[smallest] = hc[i]
				hi[smallest] = hi[i]
				hc[i] = tc
				hi[i] = ti
				i = smallest
		var cx := c % w
		var cy := c / w
		var ce := 0  # the heap holds cost + estimate: back to the cost
		if radius >= 0.0:
			var de := Vector2(cx + rx, cy + ry).distance_to(centre) - radius
			if de > 0.0:
				ce = int(de * 12.0)
		if towards_box:
			ce = maxi(ce, _box_estimate(cx + rx, cy + ry, bx0, by0, bx1, by1))
		c_cost -= ce
		if c_cost > cost[c]:
			continue
		seen += 1
		if goal.call(Vector2i(cx + rx, cy + ry)):
			found = c
			break
		for k in 8:
			var nx: int = cx + dx[k]
			var ny: int = cy + dy[k]
			if nx < 0 or ny < 0 or nx >= w or ny >= h or mask[ny * w + nx] == 0:
				continue
			var diagonal := k >= 4
			if diagonal and (mask[cy * w + nx] == 0 or mask[ny * w + cx] == 0):
				continue  # (both neighbours are inside the rect: nx, ny are)
			var nc := c_cost + (17 if diagonal else 12)
			var n := ny * w + nx
			if cost[n] > nc:
				cost[n] = nc
				prev[n] = c
				var fc := nc
				var ne := 0
				if radius >= 0.0:
					var dn := Vector2(nx + rx, ny + ry).distance_to(centre) - radius
					if dn > 0.0:
						ne = int(dn * 12.0)
				if towards_box:
					ne = maxi(ne, _box_estimate(nx + rx, ny + ry, bx0, by0, bx1, by1))
				fc += ne
				# push
				hc.append(fc)
				hi.append(n)
				var j := hc.size() - 1
				while j > 0:
					var parent := (j - 1) / 2
					if hc[parent] <= hc[j]:
						break
					var tc := hc[parent]
					var ti := hi[parent]
					hc[parent] = hc[j]
					hi[parent] = hi[j]
					hc[j] = tc
					hi[j] = ti
					j = parent
	if found < 0:
		return []
	var path := []
	var p := found
	while p >= 0:
		path.append(Vector2i(p % w + rx, p / w + ry))
		p = prev[p]
	path.reverse()
	return path


## The cheapest a way from (x, y) into the box (x0..x1, y0..y1) can be: straight steps 12,
## diagonal ones 17 (never more than the way, so the A* still finds a shortest one).
static func _box_estimate(x: int, y: int, x0: int, y0: int, x1: int, y1: int) -> int:
	var dx := maxi(maxi(x0 - x, x - x1), 0)
	var dy := maxi(maxi(y0 - y, y - y1), 0)
	return 12 * maxi(dx, dy) + 5 * mini(dx, dy)


var _sea_floods := {}  # start cell -> [cells in the order the search reaches them, prev]


## The whole search of sea_path_to from a, made ahead (e.g. while the game loads): the
## search reaches the cells in the same order whatever its goal, so a later sea_path_to
## from a only walks this order to its first goal (the same path, without the search).
func prepare_sea_search(a: Vector2i) -> void:
	var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
		Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]
	var prev := {a: null}
	var cost := {a: 0}
	var heap := []
	var order := []
	_heap_push(heap, [0, a, 0])
	while not heap.is_empty() and order.size() < 40000:
		var item: Array = _heap_pop(heap)
		var c: Vector2i = item[1]
		if item[2] > cost[c]:
			continue
		order.append(c)
		for d in dirs:
			var n: Vector2i = c + d
			if not sea.call(n):
				continue
			if d.x != 0 and d.y != 0 and not (sea.call(c + Vector2i(d.x, 0)) and sea.call(c + Vector2i(0, d.y))):
				continue
			var nc: int = item[2] + (17 if d.x != 0 and d.y != 0 else 12)
			if not cost.has(n) or cost[n] > nc:
				cost[n] = nc
				prev[n] = c
				_heap_push(heap, [nc, n, nc])
	if _sea_floods.size() >= 4:
		_sea_floods.erase(_sea_floods.keys()[0])
	_sea_floods[a] = [order, prev]


static func _path_back(prev: Dictionary, found: Vector2i) -> Array:
	var path := []
	var p = found
	while p != null:
		path.append(p)
		p = prev[p]
	path.reverse()
	return path


var path_profile := {}  # section -> [calls, total usec, max usec] (printed by --report)
## What the players' gold went on: {owner id: {what: sum}} (taxes, running, build, trade
## ...; spending negative). Not saved, for --aitrace.
var gold_flow := {}


func measure_path(section: String, started: int) -> void:
	var t := Time.get_ticks_usec() - started
	var e: Array = path_profile.get(section, [0, 0, 0])
	path_profile[section] = [e[0] + 1, e[1] + t, maxi(e[2], t)]


var _sea_grid: AStarGrid2D = null  # the sea for sea_path (C++), null: the GDScript search
var _sea_rect := Rect2i()          # the region of _sea_mask
var _sea_mask := PackedByteArray()  # 1 for a sea tile, row by row over _sea_rect


## The sea's tiles (static after the map is made) for sea_path's AStarGrid2D: 8 directions,
## no corner cutting past land, a straight step 1 and a diagonal one sqrt(2) (the
## GDScript search's 12 and 17), euclidean estimate.
func set_sea_grid(cells: Dictionary, region: Rect2i) -> void:
	var g := AStarGrid2D.new()
	g.region = region
	g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	g.default_compute_heuristic = AStarGrid2D.HEURISTIC_EUCLIDEAN
	g.default_estimate_heuristic = AStarGrid2D.HEURISTIC_EUCLIDEAN
	g.update()
	g.fill_solid_region(region, true)
	for c in cells:
		if region.has_point(c):
			g.set_point_solid(c, false)
	_sea_grid = g
	_sea_rect = region
	_sea_mask = PackedByteArray()
	_sea_mask.resize(region.size.x * region.size.y)
	for c in cells:
		if region.has_point(c):
			_sea_mask[(c.y - region.position.y) * region.size.x + c.x - region.position.x] = 1


var _avoid_grid: AStarGrid2D = null  # _sea_grid with the guns' waters dear (sea_path_avoiding)
var _avoid_key := ""
const AVOID_WEIGHT := 8.0          # a tile under shore guns costs this many plain ones
const AVOID_MARGIN := 3            # tiles past a gun's reach that are still dear


## sea_path round the waters of guns ([[middle, reach]], combat.shore_guns): a longer way
## when that keeps out of their reach, through them when there is no other (the port's own:
## the pirate keeps off warehouses and towers on his voyages).
func sea_path_avoiding(a: Vector2i, b: Vector2i, guns: Array) -> Array:
	if _sea_grid == null or guns.is_empty():
		return sea_path(a, b)
	var key := str(guns)
	if key != _avoid_key:
		_avoid_key = key
		var g := AStarGrid2D.new()
		g.region = _sea_rect
		g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		g.default_compute_heuristic = AStarGrid2D.HEURISTIC_EUCLIDEAN
		g.default_estimate_heuristic = AStarGrid2D.HEURISTIC_EUCLIDEAN
		g.update()
		g.fill_solid_region(_sea_rect, true)
		var w := _sea_rect.size.x
		for i in _sea_mask.size():
			if _sea_mask[i] == 1:
				g.set_point_solid(Vector2i(_sea_rect.position.x + i % w, _sea_rect.position.y + i / w), false)
		for gun in guns:
			var mid: Vector2 = gun[0]
			var r := float(gun[1]) + AVOID_MARGIN
			for x in range(floori(mid.x - r), ceili(mid.x + r) + 1):
				for y in range(floori(mid.y - r), ceili(mid.y + r) + 1):
					var c := Vector2i(x, y)
					if g.is_in_boundsv(c) and not g.is_point_solid(c) and Vector2(c).distance_to(mid) <= r:
						g.set_point_weight_scale(c, AVOID_WEIGHT)
		_avoid_grid = g
	var g2 := _avoid_grid
	if not sea.call(b) or not g2.is_in_boundsv(a) or g2.is_point_solid(a) or not g2.is_in_boundsv(b):
		return sea_path(a, b)
	return Array(g2.get_id_path(a, b))


## 8 directions over the sea, no corner cutting past land.
func sea_path(a: Vector2i, b: Vector2i) -> Array:
	var started := Time.get_ticks_usec()
	var path := _sea_path(a, b)
	measure_path("sea_path", started)
	return path


func _sea_path(a: Vector2i, b: Vector2i) -> Array:
	if not sea.call(b):
		return []
	var g := _sea_grid
	if g != null and g.is_in_boundsv(a) and not g.is_point_solid(a) and g.is_in_boundsv(b):
		return Array(g.get_id_path(a, b))
	var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
		Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]
	var prev := {a: null}
	var cost := {a: 0}
	var heap := []
	_heap_push(heap, [0, a, 0])  # [estimate, cell, cost so far]
	while not heap.is_empty():
		var item: Array = _heap_pop(heap)
		var c: Vector2i = item[1]
		if c == b:
			break
		if item[2] > cost[c]:
			continue
		for d in dirs:
			var n: Vector2i = c + d
			if not sea.call(n):
				continue
			if d.x != 0 and d.y != 0 and not (sea.call(c + Vector2i(d.x, 0)) and sea.call(c + Vector2i(0, d.y))):
				continue
			var nc: int = item[2] + (17 if d.x != 0 and d.y != 0 else 12)
			if not cost.has(n) or cost[n] > nc:
				cost[n] = nc
				prev[n] = c
				_heap_push(heap, [nc + roundi(Vector2(n).distance_to(Vector2(b)) * 12), n, nc])
	if not prev.has(b):
		return []
	var path := []
	var p = b
	while p != null:
		path.append(p)
		p = prev[p]
	path.reverse()
	return path


## Distance from the ship to a building's rect (UH: ship.position.distance(rect)).
func ship_distance(ship: Dictionary, origin: Vector2i, size: Vector2i) -> float:
	return sqrt(rect_distance2(origin, size, ship_cell(ship)))


## This computer's player's first warehouse (whether he has settled at all), or null.
func warehouse():
	for b in buildings:
		if b.kind == "warehouse" and building_owner(b) == me:
			return b
	return null


## Every warehouse, in founding order (World.get_warehouses); owner "": everybody's.
func warehouses(owner := "") -> Array:
	var all: Array = of_kind("warehouse")  # (filtering every building was slow: the AI asks often)
	if owner == "":
		return all.duplicate()
	return all.filter(func(b): return building_owner(b) == owner)


## The warehouse nearest to a point (of that owner, "": anybody's), or null.
func nearest_warehouse(p: Vector2i, owner := ""):
	var best = null
	var best_d := 0
	for w in warehouses(owner):
		var d := rect_distance2(w.origin, size_of(w), p)
		if best == null or d < best_d:
			best = w
			best_d = d
	return best


## Ship.get_tradeable_warehouses: an own warehouse within the ship's radius (the nearest);
## null if none.
func warehouse_near(ship: Dictionary):
	var w = nearest_warehouse(ship_cell(ship), str(ship.get("owner", LOCAL)))
	if w != null and ship_distance(ship, w.origin, size_of(w)) <= float(ship_data(ship).radius):
		return w
	return null


## Ship.get_tradeable_warehouses + TradeTab.get_nearest_partner: the nearest warehouse
## within the ship's radius, its owner's or another player's (World.get_warehouses with
## include_tradeable: not at war); null if none.
func trade_partner_near(ship: Dictionary):
	var owner := str(ship.get("owner", LOCAL))
	var best = null
	var best_d := 0
	for w in warehouses():
		if not can_trade(owner, building_owner(w)):
			continue  # at war: no trade (shiptabs / World.get_warehouses include_tradeable)
		var d := rect_distance2(w.origin, size_of(w), ship_cell(ship))
		if best == null or d < best_d:
			best = w
			best_d = d
	if best != null and ship_distance(ship, best.origin, size_of(best)) <= float(ship_data(ship).radius):
		return best
	return null


func ship_at_warehouse(ship: Dictionary) -> bool:
	return warehouse_near(ship) != null


## The settlement a ship trades with (its warehouse near), or null.
func ship_settlement(ship: Dictionary):
	var w = warehouse_near(ship)
	return settlement_of(w) if w != null else null


## Ship -> settlement storage (n < 0: the other way), as much as fits.
## False: nothing could be moved.
func transfer(ship: Dictionary, r: String, n: int) -> bool:
	var st = ship_settlement(ship)
	return st != null and transfer_with(ship, st, r, n) > 0


## PositiveTotalNumSlotsStorage.get_free_space_for: a ship's limit is for all its goods
## together (huker: 120 tons on 4 slots); a good not on board needs a free slot.
func ship_free_for(ship: Dictionary, r: String) -> int:
	var total := 0
	var slots := 0
	for k in ship.inv:
		if int(ship.inv[k]) > 0:
			total += int(ship.inv[k])
			slots += 1
	if int(ship.inv.get(r, 0)) <= 0 and slots >= int(ship_data(ship).slots):
		return 0
	return maxi(0, int(ship_data(ship).limit) - total)


## transfer_to_storageholder between a ship and a settlement: n > 0 unloads, n < 0
## loads, as much as there is and fits (a free slot and the ship's limit for all goods).
## Returns the tons moved (positive either way).
func transfer_with(ship: Dictionary, st: Dictionary, r: String, n: int) -> int:
	var inv: Dictionary = st.inventory
	if n > 0:
		n = mini(n, mini(int(ship.inv.get(r, 0)), maxi(0, int(st.limit) - int(inv.get(r, 0)))))
	else:
		n = -mini(-n, mini(int(inv.get(r, 0)), ship_free_for(ship, r)))
	if n == 0:
		return 0
	ship.inv[r] = int(ship.inv.get(r, 0)) - n
	if int(ship.inv[r]) <= 0:
		ship.inv.erase(r)
	inv[r] = int(inv.get(r, 0)) + n
	inventory_changed.emit()
	return absi(n)


## ShipOverviewTab discard_res: everything on board goes overboard.
func discard_cargo(ship: Dictionary) -> void:
	ship.inv.clear()
	inventory_changed.emit()


## The warehouse is paid with the player's gold and the ship's goods.
## The ship's owner's gold.
func ship_owner(ship: Dictionary) -> Dictionary:
	var p = player_by_id(str(ship.get("owner", LOCAL)))
	return p if p != null else players[0]


func pay_from_ship(ship: Dictionary, costs: Dictionary) -> void:
	var payer := ship_owner(ship)
	for r in costs:
		if r == GOLD:
			note_gold(payer, "build", -mini(int(payer.gold), int(costs[r])))
			payer.gold = maxi(0, int(payer.gold) - int(costs[r]))
		else:
			ship.inv[r] = int(ship.inv.get(r, 0)) - int(costs[r])
			if int(ship.inv[r]) <= 0:
				ship.inv.erase(r)
	inventory_changed.emit()


func ship_can_afford(ship: Dictionary, costs: Dictionary) -> bool:
	var money := int(ship_owner(ship).gold)
	for r in costs:
		if (money if r == GOLD else int(ship.inv.get(r, 0))) < int(costs[r]):
			return false
	return true


# --- saving and loading (UH saves each object's state and its remaining ticks) -----------

static func _v(p: Vector2i) -> Array:
	return [p.x, p.y]


static func _p(a: Array) -> Vector2i:
	return Vector2i(int(a[0]), int(a[1]))


const BUILDING_FIELDS := ["health", "health_max", "weapons", "inv", "level", "inhabitants", "last_tax", "extra", "upgrading",
	"upgrade_at", "next_month", "connected", "queue", "ship_job", "next_job", "st_id",
	"last_usage_tick", "manual_upgrade", "month_seq", "upgrade_seq", "lacking_months", "line_turn", "plague_deaths_at", "tower_off", "unpaid"]


## The simulation part of a building (the view saves kind, set, origin, rotation).
func save_building(b: Dictionary) -> Dictionary:
	var out := {}
	for k in BUILDING_FIELDS:
		if b.has(k):
			out[k] = b[k]
	# with their state history (the statistics: productivity, the AI's coverage goals), in
	# ticks from now
	out.lines = b.lines.map(func(p): return {"state": p.state, "started": p.started,
			"ends": p.get("ends", 0), "time_factor": p.time_factor, "paused": p.get("paused", false),
			"left": p.get("left", 0), "done_ticks": p.get("done_ticks", 0),
			"seq": int(p.get("seq", -1)),
			"created": int(p.created) - tick, "history": p.history.map(func(h): return [int(h[0]) - tick, h[1]])})
	out.built_ago = int(b.get("built_at", tick)) - tick
	return out


func save_state() -> Dictionary:
	return {
		"tick": tick, "gold": int(players[0].gold), "tiers": level_max + 1,
		"rng": str(rng.state), "next_unit": next_unit, "next_costs": next_costs, "call_seq": call_seq,
		# a settlement is found again by a tile of its island (its warehouse's)
		# every player (LOCAL first); "gold" and "settler_level" above and below are the first
		# player's, as in saves of one player (the same on every computer of a game)
		"players": players.map(func(p): return p.duplicate()),
		"diplomacy": {"allies": allies.keys(), "enemies": enemies.keys()},
		"settlements": settlements.map(func(st): return {"id": st.id, "owner": st.owner, "name": st.name,
				"cell": _v(_settlement_cell(st)), "inventory": st.inventory, "tax": st.tax,
				"perms": st.perms, "produced": st.get("produced", {}), "trade": trader.save_post(st.trade), "area": _save_area(st)}),
		"next_settlement": next_settlement,
		"settler_level": int(players[0].settler_level), "max_tier_notified": bool(players[0].max_tier_notified),
		"units": units.map(_save_unit),
		"ships": ships.map(func(sh): return {"id": sh.id, "owner": sh.get("owner", LOCAL), "cell": _v(ship_cell(sh)),
				"inv": sh.inv, "target": _v(sh.target) if sh.has("target") else null,
				"unit": sh.unit, "name": sh.name, "combat": combat.save_ship(sh), "step": save_step(sh),
				"route": routes.save_route(sh)}),
		"combat": combat.save_state(),
		"pirate": pirate.save_state(),
		"name_rng": str(name_rng.state),
		"city_rng": str(city_rng.state),
		"trader": trader.save_state(),
		"animals": animals.save_state(),
		"animals_check": animals.next_check - tick,
		"disasters": disasters.save_state(),
		"explore": explore.save_state(),
	}


func _settlement_cell(st: Dictionary) -> Vector2i:
	for w in warehouses():
		if int(w.get("st_id", -1)) == int(st.id):
			return w.origin
	for p in island_of:
		if island_of[p] == st.island:
			return p
	return Vector2i.ZERO


## A saved settlement (or one made from an old save's single storage).
func _load_settlement(e: Dictionary, island: int) -> Dictionary:
	var st := {"id": int(e.get("id", 1)), "owner": str(e.get("owner", LOCAL)), "island": island, "name": str(e.get("name", "")),
		"inventory": {}, "limit": 0, "area": {}, "tax": [], "perms": [], "trade": trader.new_post()}
	for r in e.get("inventory", {}):
		st.inventory[r] = int(e.inventory[r])
	for r in e.get("produced", {}):
		if not st.has("produced"):
			st.produced = {}
		st.produced[r] = int(e.produced[r])
	names_used.append(st.name)
	var tax: Array = e.get("tax", [])
	var perms: Array = e.get("perms", [])
	for i in world.tier_names.size():  # older saves have fewer tiers
		st.tax.append(float(tax[i]) if i < tax.size() else 1.0)
		st.perms.append(bool(perms[i]) if i < perms.size() else true)
	if e.has("trade"):
		trader.load_post(st.trade, e.trade)
	if e.has("area"):
		st.saved_area = e.area
	settlements.append(st)
	trader.fit_posts()  # (an older save's three; the players are loaded first)
	return st


## Its land: x, y, x, y ...
func _save_area(st: Dictionary) -> Array:
	var out := []
	for p in st.area:
		out.append(p.x)
		out.append(p.y)
	return out


var _legacy_settlement = null  # an old save's storage, made a settlement after its buildings


## Before the buildings: clock, money, storage.
func load_state(d: Dictionary) -> void:
	calls.clear()
	tick = int(d.tick)
	flow_since = tick
	if d.has("players"):  # older saves: only the local player (the one made in _init)
		players = []
		for e in d.players:
			var p := add_player(str(e.id), str(e.get("name", "")), int(e.get("color", 0)), bool(e.get("ai", false)))
			p.settler_level = int(e.get("settler_level", 0))
			p.max_tier_notified = bool(e.get("max_tier_notified", false))
			p.gold = int(e.get("gold", 0))
	allies.clear()
	enemies.clear()
	for k in d.get("diplomacy", {}).get("allies", []):
		allies[str(k)] = true
	for k in d.get("diplomacy", {}).get("enemies", []):
		enemies[str(k)] = true
	players[0].gold = int(d.gold)  # the first player's (older saves: the only one)
	settlements = []
	_legacy_settlement = null
	if d.has("settlements"):
		for e in d.settlements:
			_load_settlement(e, int(island_of.get(_p(e.cell), -1)))
		next_settlement = int(d.next_settlement)
	else:  # a save from before several settlements: its one storage
		_legacy_settlement = {"id": 1, "name": str(d.get("settlement_name", "")),
			"inventory": d.inventory, "tax": d.tax, "perms": d.get("upgrade_permissions", [])}
	rng.state = int(d.rng)
	next_unit = int(d.next_unit)
	next_costs = int(d.next_costs)
	call_seq = int(d.get("call_seq", 0))
	explore.load_state(d.get("explore", {}))  # older saves: the whole map known
	players[0].settler_level = int(d.get("settler_level", 0))
	# a save from before a tier was ported has not reached the new highest tier
	var tiers: int = int(d.get("tiers", d.get("tax", []).size()))
	players[0].max_tier_notified = bool(d.get("max_tier_notified", false)) and tiers == level_max + 1
	trader.fit_posts()
	add_call(_pay_running_costs, next_costs - tick)


## The calls of the buildings and collectors being loaded, [key, sequence, callable, due
## tick, owner, field]: added in finish_load in the order they were first scheduled (key:
## their saved call number; older saves: the tick they were scheduled in, collectors
## last), so calls due in the same tick run in the same order as in the saved game.
var _load_calls = null
const LOAD_LAST := 1 << 60


## seq: the saved call number (-1: none saved), else fallback orders it.
func _add_load_call(seq: int, fallback: int, c: Callable, due: int, owner: Dictionary, field: String) -> void:
	if _load_calls == null:
		add_call(c, due - tick)
		owner[field] = last_call_seq
	else:
		_load_calls.append([seq if seq >= 0 else fallback, _load_calls.size(), c, due, owner, field])


func _flush_load_calls() -> void:
	if _load_calls == null:
		return
	_load_calls.sort_custom(func(x, y): return x[0] < y[0] or (x[0] == y[0] and x[1] < y[1]))
	for e in _load_calls:
		add_call(e[2], int(e[3]) - tick)
		e[4][e[5]] = last_call_seq
	_load_calls = null


# --- health by tier (the port's own, user 2026-11-29; the fork has one for all tiers) ------

const HEALTH_BY_TIER := [1.0, 1.25, 1.5, 2.0, 2.5]  # sailors ... merchants
const TOWER_HEALTH_BY_TIER := [1.0, 1.0, 4.0 / 3.0, 5.0 / 3.0, 5.0 / 3.0]  # no merchants' tower
const MIN_TIER_HEALTH := 1000  # fields, deposits and trees (10) are the same on all tiers


## A building's full health: by its owner's tier, a house's by its own.
func max_health(b: Dictionary) -> float:
	if b.has("health_max"):
		return float(b.health_max)
	return float(data(b).get("maxhealth", 0))


## After its tier changed (and for a new or loaded building): the same share as before.
func refresh_health(b: Dictionary) -> void:
	var base = data(b).get("maxhealth")
	if base == null:
		return
	var full := float(base)
	if full >= MIN_TIER_HEALTH and not b.get("shot_down", false):
		var level := int(b.get("level", 0))
		if not data(b).settler:
			var p = player_by_id(building_owner(b))
			level = int(p.settler_level) if p != null else 0
		var factors: Array = TOWER_HEALTH_BY_TIER if b.kind == "woodentower" else HEALTH_BY_TIER
		full *= factors[clampi(level, 0, factors.size() - 1)]
	var old := max_health(b)
	if b.has("health") and old > 0.0:
		if old != full:
			b.health = float(b.health) * full / old
	else:
		b.health = full
	b.health_max = full


func restore_building(b: Dictionary, d: Dictionary) -> void:
	if _load_calls == null:
		_load_calls = []
	for k in BUILDING_FIELDS:
		if d.has(k):
			b[k] = d[k]
	b.level = int(b.get("level", 0))
	var inv := {}
	for r in b.get("inv", {}):
		inv[r] = int(b.inv[r])
	b.inv = inv
	if b.has("inhabitants"):
		b.inhabitants = int(b.inhabitants)
	b.incoming = []
	b.lines = []
	# older saves: the statistics start again, no low-productivity icon at once
	b.built_at = tick + int(d.get("built_ago", 0))
	if b.kind == "warehouse":
		combat.init_battery(b)
	if b.kind == "woodentower":
		combat.init_tower(b)
	_rebuild_lines(b)
	for i in mini(b.lines.size(), d.lines.size()):
		var p: Dictionary = b.lines[i]
		var saved: Dictionary = d.lines[i]
		p.state = saved.state
		p.started = int(saved.started)
		p.time_factor = float(saved.time_factor)
		p.ends = int(saved.ends)
		p.paused = bool(saved.get("paused", false))
		if int(saved.get("left", 0)) > 0:
			p.left = int(saved.left)
			p.done_ticks = int(saved.get("done_ticks", 0))
		if saved.has("history"):  # older saves: the statistics start again
			p.history = saved.history.map(func(h): return [tick + int(h[0]), str(h[1])])
			p.created = tick + int(saved.get("created", 0))
		else:
			p.history = [[tick, p.state]]
		if p.state == "producing":
			_add_load_call(int(saved.get("seq", -1)), int(p.started), _finish_production.bind(b, p), int(p.ends), p, "seq")
	b.state = "idle"
	b.started = tick
	if not b.lines.is_empty():
		_update_state(b)
	buildings.append(b)
	_index_building(b)
	_range_added(b)
	paths_changed(b.origin, data(b).path)
	if data(b).path:
		for c in cells_of(b):
			path_cells[c] = true
	if shipyard.is_shipyard(b):
		b.queue = Array(b.get("queue", []))
		shipyard.restore(b)
	if data(b).settler:
		_add_load_call(int(b.get("month_seq", -1)), int(b.next_month) - MONTH, _settler_month.bind(b), int(b.next_month), b, "month_seq")
		if b.get("upgrading", false):
			_add_load_call(int(b.get("upgrade_seq", -1)), int(b.upgrade_at) - UPGRADE_TICKS, _level_up.bind(b), int(b.upgrade_at), b, "upgrade_seq")


## A collector as UH saves it (Collector.save, MovingObject.save): waiting for its next
## search, walking out or home (path, next step, cargo), or working at the target.
## A hunter out for an animal is saved at home (the animals reload without their hunter).
func _save_unit(u: Dictionary) -> Dictionary:
	var e := {"id": u.id, "type": u.type, "set": u.set, "home": u.home.id, "inv": u.inv,
		"phase": "home", "seq": int(u.get("call_seq", -1))}
	if is_storage(u.home):
		e.born = int(u.get("born", tick)) - tick
		e.history = u.get("history", []).map(func(h): return [int(h[0]) - tick, h[1]])
	var hunter: bool = _unit_data(u).get("hunts", false)
	var done := ""
	if u.get("walk_path") != null and u.has("walk_done"):
		done = str(u.walk_done)
	if u.job == null:
		if u.has("search_at"):
			e.phase = "wait"
			e.at = int(u.search_at) - tick
	elif u.action == "work" and not hunter and u.has("work_at"):
		e.phase = "work"
		e.at = int(u.work_at) - tick
	elif done == "_reached_home" or (done == "_begin_working" and not hunter):
		e.phase = "walk"
		e.done = done
		e.path = u.walk_path.map(_v)
		e.i = u.walk_i
		e.at = int(u.walk_at) - tick
		e.cell = _v(u.cell)
		e.facing = u.facing
		e.action = u.action
		if u.seg != null:
			e.seg = [_v(u.seg[0]), _v(u.seg[1]), int(u.seg[2]) - tick, u.seg[3]]
	if e.phase in ["work", "walk"]:
		# the hunter's animal is gone once he walks home: nothing to find again
		var gone: bool = hunter or (done == "_reached_home" and u.job.target.get("removed", false))
		e.job = {"target": -1 if gone else u.job.target.id, "res": u.job.res,
			"path": u.job.get("path", []).map(_v)}
	return e


func _load_unit(u: Dictionary, su: Dictionary, by_id: Dictionary) -> void:
	var phase: String = su.get("phase", "home")  # older saves: everybody at home
	var job = null
	if su.has("job"):
		var tid := int(su.job.target)
		var target = null
		if tid == -1:
			target = {"kind": "", "origin": Vector2i.ZERO, "incoming": [], "removed": true}
		elif by_id.has(tid) and not by_id[tid].get("removed", false):
			target = by_id[tid]
		if target == null:
			phase = "home"
		else:
			var res := {}
			for r in su.job.res:
				res[r] = int(su.job.res[r])
			job = {"target": target, "res": res, "path": su.job.path.map(_p)}
	var inv := {}
	for r in su.inv:
		if int(su.inv[r]) > 0:
			inv[r] = int(su.inv[r])
	match phase:
		"wait":
			u.search_at = tick + maxi(int(su.at), 1)
			_add_load_call(int(su.get("seq", -1)), LOAD_LAST, _search_job.bind(u), tick + maxi(int(su.at), 1), u, "call_seq")
		"work":
			u.job = job
			job.target.incoming.append(u)
			u.inv = inv
			u.visible = true
			if not job.path.is_empty():
				u.cell = job.path[-1]
			u.action = "work"
			u.work_at = tick + maxi(int(su.at), 1)
			_add_load_call(int(su.get("seq", -1)), LOAD_LAST, _finish_working.bind(u), tick + maxi(int(su.at), 1), u, "call_seq")
		"walk":
			u.job = job
			if su.done == "_begin_working":
				job.target.incoming.append(u)
			u.inv = inv
			u.visible = true
			u.cell = _p(su.cell)
			u.facing = int(su.facing)
			u.action = su.action
			if su.has("seg"):
				u.seg = [_p(su.seg[0]), _p(su.seg[1]), tick + int(su.seg[2]), int(su.seg[3])]
			var path: Array = su.path.map(_p)
			var done := Callable(self, su.done).bind(u)
			u.walk_id = 1
			u.walk_done = done.get_method()
			_remember_step(u, path, int(su.i), int(su.at))
			_add_load_call(int(su.get("seq", -1)), LOAD_LAST, _walk_step.bind(u, path, int(su.i), done, 1), tick + maxi(int(su.at), 1), u, "call_seq")
		_:  # what it carries goes home with it
			for r in inv:
				alter(u.home, r, mini(inv[r], free_space(u.home, r)))
			schedule_search(u, WAIT_TICKS)


## After all buildings: the settlement, the collectors, the ships.
func finish_load(d: Dictionary, by_id: Dictionary) -> void:
	var whs: Array = buildings.filter(func(b): return b.kind == "warehouse")
	if _legacy_settlement != null and not whs.is_empty():
		var st := _load_settlement(_legacy_settlement, int(island_of.get(whs[0].origin, -1)))
		if st.name == "":  # a save from before the names
			st.name = _city_name()
		next_settlement = 1
	_legacy_settlement = null
	# saves from before several players: an expanding building belongs to the settlement
	# on its island
	for b in buildings:
		if data(b).expands and not b.has("st_id"):
			for st in settlements:
				if int(st.island) == int(island_of.get(b.origin, -1)):
					b.st_id = int(st.id)
					break
	var all := false  # older saves do not hold the land: claimed anew in founding order
	for st in settlements:
		if st.has("saved_area"):
			for i in range(0, st.saved_area.size() - 1, 2):
				claimed[Vector2i(int(st.saved_area[i]), int(st.saved_area[i + 1]))] = st
			st.erase("saved_area")
		else:
			all = true
	_update_area(null, all)
	for b in buildings:
		_check_production(b)
	for su in d.units:
		var home: Dictionary = by_id[int(su.home)]
		var unit: Dictionary = world.units[su.type]
		if not unit.level_weights.any(func(w): return w.has(su.set)):  # its images are gone
			su.set = weighted(rng, unit.weights)
		var u := {"id": int(su.id), "type": su.type, "home": home, "cell": home.origin,
			"job": null, "inv": {}, "visible": false, "seg": null, "action": "idle", "facing": 0,
			"set": su.set, "born": tick + int(su.get("born", 0))}
		if su.has("history"):
			u.history = su.history.map(func(h): return [tick + int(h[0]), float(h[1])])
		_unit_joins(u)
		_load_unit(u, su, by_id)
		unit_added.emit(u)
	for b in buildings:
		refresh_health(b)  # (saves from before the health by tier)
		if b.has("health") and float(b.health) < max_health(b):  # HealthComponent.load: counts as just hit
			combat.resume_repairs(b)
	_flush_load_calls()
	for ss in d.ships:
		var ship := add_ship(_p(ss.cell), {}, int(ss.id), {}, ss.get("unit", "HUKER_SHIP"), ss.get("name", ""),
				str(ss.get("owner", LOCAL)))
		for r in ss.inv:
			ship.inv[r] = int(ss.inv[r])
		combat.load_ship(ship, ss.get("combat", {}))
		load_step(ship, ss.get("step"))
		if ss.target != null:
			move_ship(ship, _p(ss.target), Callable(), true)
		routes.load_route(ship, ss.get("route"))
	combat.load_state(d.get("combat", {}))
	pirate.load_state(d.get("pirate", {}))
	combat.finish_load(d.ships + d.get("combat", {}).get("pirates", []))
	if d.has("name_rng"):
		name_rng.state = int(d.name_rng)
	if d.has("city_rng"):
		city_rng.state = int(d.city_rng)
	animals.load_state(d.get("animals", []))
	animals.start(maxi(1, int(d.get("animals_check", 1))))
	disasters.load_state(d.get("disasters", {}), by_id)
	if d.has("trader"):
		trader.load_state(d.trader)
	else:
		trader.start()  # a save from before the trader
	next_unit = int(d.next_unit)
	_add_missing_collectors()
	inventory_changed.emit()


## A save from before a building got collectors (the pavilion its carrier for candles).
func _add_missing_collectors() -> void:
	for b in buildings:
		for unit_type in data(b).collectors:
			var have: int = _units_by_home.get(int(b.id), []).filter(func(u): return u.type == unit_type).size()
			for i in int(data(b).collectors[unit_type]) - have:
				_add_collector(unit_type, b)
