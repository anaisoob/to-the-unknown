extends RefCounted
## AIPlayer (horizons/ai/aiplayer/__init__.py) of our fork, ported step by step. So far:
## the ships, the SettlementFounder (choose an island, horizons/ai/aiplayer/
## settlementfounder.py) and the FoundSettlement mission (sail there, build the warehouse
## from the ship, unload; mission/foundsettlement.py). The village and production come
## next (SettlementManager).

const Geom := preload("res://scripts/ai/geom.gd")
const LandManager := preload("res://scripts/ai/landmanager.gd")
const SettlementManager := preload("res://scripts/ai/settlementmanager.gd")
const VillageBuilder := preload("res://scripts/ai/villagebuilder.gd")
const TICK_INTERVAL := 32        # AIPlayer.tick_interval
const TICK_LONG_INTERVAL := 128  # AIPlayer.tick_long_interval
const BUILD_DISTANCE := 5        # BUILDINGS.BUILD.MAX_BUILDING_SHIP_DISTANCE

# personality/default.py SettlementFounder
const ISLAND_SIZE_SEQUENCE := [500, 300, 150]
const ENEMY_SETTLEMENT_PENALTY := 200
const COMPACT_EMPIRE_IMPORTANCE := 100
const EXTRA_WAREHOUSE_DISTANCE := 1
const NEARBY_ENEMY_PENALTY := 100
const EXTRA_ENEMY_ISLAND_DISTANCE := 1
const MIN_RAW_CLAY := 100
const MAX_RAW_CLAY := 300
const RAW_CLAY_IMPORTANCE := 0.3
const NO_RAW_CLAY_PENALTY := 100
const MIN_RAW_IRON := 100
const MAX_RAW_IRON := 300
const RAW_IRON_IMPORTANCE := 0.05
const NO_RAW_IRON_PENALTY := 30
const MIN_NEW_ISLAND_GOLD := 8000
const MIN_NEW_ISLAND_TOOLS := 5
const MIN_IRON_ISLAND_TOOLS := 12  # mine, smeltery, toolmaker, charcoal burner, lumberjack and storage
const MIN_NEW_ISLAND_BOARDS := 17
const MIN_NEW_ISLAND_FOOD := 10
# the most loaded on a ship for a new settlement (PrepareFoundationShip)
const MAX_NEW_ISLAND_TOOLS := 30
const MAX_NEW_ISLAND_BOARDS := 30
const MAX_NEW_ISLAND_FOOD := 30
const MIN_FEEDER_ISLAND_AREA := 400
const MIN_NEW_FEEDER_ISLAND_GOLD := 4000
const MAX_NEW_FEEDER_ISLAND_TOOLS := 30
const MAX_NEW_FEEDER_ISLAND_BOARDS := 30
# personality/default.py FoundSettlement
const TOO_CLOSE_PENALTY_THRESHOLD := 3
const TOO_CLOSE_CONSTANT_PENALTY := 100.0
const TOO_CLOSE_LINEAR_PENALTY := 0.0
const LINEAR_WAREHOUSE_PENALTY := 1000.0
const MAX_OPTIONS := 10
# personality InternationalTradeManager
const LITTLE_MONEY := 3000         # below it the AI really needs money from selling
const BUY_COEFFICIENT_RICH := 30   # value of a bought ton with more gold than that
const BUY_COEFFICIENT_POOR := 10

const RAW_CLAY := "20"
const RAW_IRON := "24"
const BOARDS := "4"
const FOOD := "5"
const TOOLS := "6"

var main
var sim
var player: Dictionary
var rng := RandomNumberGenerator.new()
var ship_states := {}     # ship id -> "idle" / "on_a_mission"
var islands := {}         # island index -> LandManager (islands it has or is founding on)
var missions: Array = []  # {"type": "found_settlement", "ship": id, "island": i, "coords": Vector2i};
# domestic_trade: {"ship", "source"/"dest": islands, "state": "to_source"/"to_dest"}
var settlement_managers: Array = []
var need_more_ships := false  # request_ship: a mission wants a ship (TradingShipGoal)
var need_feeder_island := false  # FoundFeederIslandGoal asked the founder for one
var strategy  # strategymanager.gd: the behaviour profile and diplomacy
var navy_planner  # navyplanner.gd: how many warships it wants
var combat_manager  # combatmanager.gd: its warships in combat, fleets and their missions
var need_more_combat_ships := true  # set by the navy planner (CombatShipGoal, CannonGoal)
const FRIGATE_CANNONS := 7  # goal/combatship.py: cannons in stock before a frigate is ordered


var cleanup  # cleanup.gd: tears what is not needed any more (Standard and Hard)
var difficulty  # difficulty.gd: easy (the fork's), standard (mirrors the player), hard


# PersonalityManager (personality/default.py, other.py): chosen at random when the game starts,
# saved; "other" builds larger settlements. Its own stream, the other choices stay as before.
const DO_NOTHING_LIKELIHOOD := 0.1  # DoNothingGoal: the share of ticks it builds nothing
var idle_rng := RandomNumberGenerator.new()
const PERSONALITIES := ["default", "other"]
const RANDOM_PERSONALITY := false  # true as in the fork: off until decided; --aipers sets one
var personality := "default"
static var why_trace := false  # --aiwhy (with --aitrace): why the founder does not found, per trace line
var why_found := {}  # reason -> AI ticks since the last trace line


func _why(reason: String) -> void:
	if why_trace:
		why_found[reason] = int(why_found.get(reason, 0)) + 1


static var goal_trace := {}  # --goaltrace=Goal,Goal: those goals' raw results are printed (AI tests)


func _init(view, p: Dictionary, seed: int, level := "easy", wanted := "") -> void:
	main = view
	sim = view.sim
	player = p
	rng.seed = seed
	idle_rng.seed = seed * 4241 + 43
	var personality_rng := RandomNumberGenerator.new()
	personality_rng.seed = seed * 6151 + 29
	if RANDOM_PERSONALITY:
		personality = PERSONALITIES[personality_rng.randi_range(0, PERSONALITIES.size() - 1)]
	if wanted in PERSONALITIES:
		personality = wanted
	difficulty = preload("res://scripts/ai/difficulty.gd").new(self, level)
	cleanup = preload("res://scripts/ai/cleanup.gd").new(self)
	strategy = preload("res://scripts/ai/strategymanager.gd").new(self, seed * 7919 + 17)
	navy_planner = preload("res://scripts/ai/navyplanner.gd").new(self)
	combat_manager = preload("res://scripts/ai/combatmanager.gd").new(self)
	sim.settlement_range_changed.connect(_on_settlement_range_changed)
	sim.building_removed.connect(_on_building_removed)
	sim.combat.flight_over.connect(_on_flight_over)
	sim.mine_empty.connect(_on_mine_empty)
	sim.new_disaster.connect(_on_new_disaster)


var position := 0  # its place among the AI players (start)

## The unexplored map (the port's own): an AI knows the whole map, so its first settlement waits
## until a human player has founded his (the human gets the first pick of the islands he found),
## but never longer than FIRST_WAIT + FIRST_WAIT_STEP a place among the AIs (game seconds).
const FIRST_WAIT := 120
const FIRST_WAIT_STEP := 20


## The unexplored map: no settlement of its own yet, no human has one and the wait is not over.
var _no_wait_until := 0  # a ship that waited for goods in vain: not again before this tick (not saved)
var _may_found_from := -1  # the tick the first founding was first allowed (not saved: a load waits again)


func waits_for_humans() -> bool:
	if not sim.explore.enabled or sim.tick >= (FIRST_WAIT + FIRST_WAIT_STEP * position) * sim.TICKS_PER_SECOND:
		return false
	for st in sim.settlements:
		if st.owner == player.id or sim.is_human(str(st.owner)):
			return false
	return not missions.any(func(m): return m.type in ["found_settlement", "prepare_foundation_ship"])


## AIPlayer.start: the AI players' ticks spread evenly over the interval.
func start(position: int, count: int) -> void:
	self.position = position
	sim.add_call(tick, TICK_INTERVAL * position / count + 1)
	# in step with a game started at tick 0, also after loading (every 128 ticks from there)
	var run_in := posmod(TICK_LONG_INTERVAL * position / count + 1 - sim.tick, TICK_LONG_INTERVAL)
	sim.add_call(tick_long, run_in if run_in > 0 else TICK_LONG_INTERVAL)


## tick_long: the reasoning not needed as often (StrategyManager: diplomacy).
func tick_long() -> void:
	sim.add_call(tick_long, TICK_LONG_INTERVAL)
	var t0 := Time.get_ticks_usec()
	strategy.tick()
	_measure("strategy (diplomacy)", t0)


func own_ships() -> Array:
	return sim.ships.filter(func(s): return s.get("owner") == player.id and not s.get("removed", false))


## The port's: at most this many trade ships per settlement (ffr seed 40: Hard ordered one
## after another with its gold, 48 trade ships at minute 158, and the bays filled with them).
const TRADE_SHIPS_PER_SETTLEMENT := 4
## Small settlements do not need them all: one a settlement (at least two), and one more for this many
## people (random map 104: Very easy with 27 people ordered ten in 20 minutes).
const PEOPLE_PER_TRADE_SHIP := 40

func trade_ship_count() -> int:
	var n := 0
	for s in own_ships():
		if not sim.combat.is_warship(s):
			n += 1
	return n


func may_order_trade_ship() -> bool:
	var have := trade_ship_count()
	var towns := settlement_managers.size()
	return have < maxi(2, towns) or (have < TRADE_SHIPS_PER_SETTLEMENT * towns
		and have < towns + difficulty.people(sim, str(player.id)) / PEOPLE_PER_TRADE_SHIP)


## The port's: an idle ship lying in a warehouse's bay sails a little way out, so the bay
## stays free for the ships that load and unload there (ffr seed 40: from minute 128 the
## bays were full of idle ships and the others found no way in).
const BAY_NEAR := BUILD_DISTANCE + 1   # this near a warehouse it lies in the bay
const BAY_OUT_MIN := 7.0               # where it waits: this far from the warehouse ...
const BAY_OUT_MAX := 10.0              # ... and at most this far
const BAY_RETRY := 60 * 16             # no place out there: it looks again a minute later

func _clear_bays() -> void:
	var houses: Array = []
	for id in ship_states:
		if ship_states[id] != "idle":
			continue
		var ship = sim_ship(id)
		if ship == null or ship.seg != null or ship.get("action", "") == "move" or ship.get("flight") != null \
				or sim.combat.is_attacking(ship) or sim.tick < int(ship.get("bay_retry_at", 0)):
			continue
		if houses.is_empty():
			houses = sim.warehouses()
		var here := Vector2(sim.ship_cell(ship))
		for w in houses:
			var centre := Vector2(w.origin + Vector2i.ONE)
			if here.distance_to(centre) > BAY_NEAR:
				continue
			var out := func(p: Vector2i) -> bool:
				var d := Vector2(p).distance_to(centre)
				return d >= BAY_OUT_MIN and d <= BAY_OUT_MAX and sim.traffic.on(p, ship) == null \
					and not sim.traffic.is_crowded(p, ship)
			if not sim.move_ship_to(ship, out, Callable(), sim.circle_bound(centre, BAY_OUT_MAX)):
				ship.bay_retry_at = sim.tick + BAY_RETRY
			break


## refresh_ships: new ships join the fleet as idle.
func refresh_ships() -> void:
	var added := false
	for s in own_ships():
		if not ship_states.has(s.id):
			ship_states[s.id] = "idle"
			need_more_ships = false  # the fork's refresh_ships runs when a ship is added
			added = true
			if sim.combat.is_warship(s):
				s.stance = "none"  # MovingWeaponHolder: NoneStance (the AI decides itself)
	for id in ship_states.keys():
		if sim_ship(id) == null:
			ship_states.erase(id)
	_cancel_missions_of_lost_ships()
	if added and navy_planner != null:
		navy_planner.update()  # need_more_combat_ships is up to the NavyPlanner


## The port's: with no trade ship left it wants a new one, whatever else goes on. The founder asks for
## one only while there is an island to settle, and the trade between its islands only when it has
## two: a player with one town lost its only ship and never ordered another, 50000 gold in hand, and
## its houses moved down for want of the cloth and bread it had fetched (random maps 94 and 95).
func _replace_last_ship() -> void:
	if not settlement_managers.is_empty() and trade_ship_count() == 0 and num_ships_being_built() == 0:
		request_ship()


func sim_ship(id):
	for s in sim.ships:
		if int(s.id) == int(id) and not s.get("removed", false):
			return s
	return null


var profile := {}  # UH_AI_PROFILE: section -> [calls, total usec, max usec]


func _measure(section: String, started: int) -> void:
	var t := Time.get_ticks_usec() - started
	var e: Array = profile.get(section, [0, 0, 0])
	profile[section] = [e[0] + 1, e[1] + t, maxi(e[2], t)]
	if sim.measure_calls and section != "tick":  # the slow frame log: the parts of a long tick
		sim.call_parts[section] = int(sim.call_parts.get(section, 0)) + t


## The port's: spread over the following ticks of the game, a settlement in each, then what is built,
## then the ships (all at once took 20-100 ms with three computer players of some size, a jerk of the
## view one and a half times a second). A game saved in between goes on with the next whole round.
func tick() -> void:
	sim.add_call(tick, TICK_INTERVAL)
	var t0 := Time.get_ticks_usec()
	refresh_ships()
	_replace_last_ship()
	_resume_interrupted_missions()
	var tf := Time.get_ticks_usec()
	_top_up_waiting_ships()
	settlement_founder_tick()
	handle_enemy_expansions()
	_measure("settlement founder", tf)
	difficulty.update()
	_measure("tick", t0)
	var goals := []
	var steps := []
	for sm in settlement_managers:
		steps.append(_settlement_step.bind(sm, goals))
	steps.append(handle_settlements.bind(goals))
	steps.append(_ships_step)
	for i in steps.size():
		sim.add_call(steps[i], mini(i + 1, TICK_INTERVAL - 1))


func _settlement_step(sm, goals: Array) -> void:
	var t0 := Time.get_ticks_usec()
	sm.tick(goals)
	_measure("goals update", t0)


func _ships_step() -> void:
	var t0 := Time.get_ticks_usec()
	var ts := t0
	special_domestic_trade_tick()
	_measure("special domestic trade", ts)
	var ti := Time.get_ticks_usec()
	_stop_trade_at_war()
	var tg := Time.get_ticks_usec()
	hold_new_ships()
	guard_trade_ships()
	_measure("trade guard", tg)
	leave_enemy_shores()
	international_trade_tick()
	_clear_bays()
	_measure("international trade", ti)
	var tc := Time.get_ticks_usec()
	combat_manager.tick()
	_measure("combat manager", tc)
	_measure("tick", t0)


## handle_settlements: every settlement's goals by priority; the first that builds
## something ends the tick (the AI must not look too fast); a goal short of goods blocks
## its settlement's other goals.
func handle_settlements(goals: Array) -> void:
	var t0 := Time.get_ticks_usec()
	var all_goals := goals.duplicate()
	if not difficulty.builds_now():
		goals = []
	goals = difficulty.adjust_goals(goals)
	if difficulty.builds_now():
		goals += _rescue_goals(all_goals, goals)
	# DoNothingGoal: above all others (a priority of about 1500, the others at most 1000)
	if idle_rng.randf() < DO_NOTHING_LIKELIHOOD:
		goals = []
	# sort(reverse=True) by (priority, sequence number)
	goals.sort_custom(func(a, b): return a[0] > b[0] or (a[0] == b[0] and a[1] > b[1]))
	var blocked := {}
	for g in goals:
		var sm = g[2]
		if blocked.has(sm) and not difficulty.may_run_after_block(str(g[3]), str(blocked[sm]), sm):
			continue
		var tg := Time.get_ticks_usec()
		var result: String = sm.execute_goal(g[3])
		_measure("execute " + str(g[3]), tg)
		if result == "skip":
			continue
		if result == "block_settlement":
			if not blocked.has(sm):
				blocked[sm] = g[3]
			if difficulty.lacks_materials(sm):
				sm.need_materials = true
			continue
		break
	_measure("goal execute", t0)
	var tt := Time.get_ticks_usec()
	for sm in settlement_managers:  # refresh taxes and upgrade permissions
		sm.refresh_taxes_and_upgrade_permissions()
	_measure("taxes", tt)
	tt = Time.get_ticks_usec()
	cleanup.tick()
	_measure("cleanup", tt)


## The safety net: a settlement that has built nothing for STUCK_AFTER while the AI has the
## gold for it gets back the goals the fixes' rules took away (the tool chain first, saving
## for an island, a new village holding the others back, Hard's waves of houses), until it
## places a building. The levels' own rules (the pace of the easier levels' houses) stay.
## (Rules that each made sense alone left AIs with thousands of gold building nothing for
## the rest of the game: seed 64 Standard, seed 66 Easy and Very easy without the trader.)
const STUCK_AFTER := 15 * 60 * 16
const STUCK_GOLD := 1000
func _rescue_goals(all_goals: Array, kept: Array) -> Array:
	if int(player.gold) < STUCK_GOLD:
		return []
	var have := {}
	for g in kept:
		have[[g[2], g[3]]] = true
	var out := []
	for g in all_goals:
		var sm = g[2]
		if sim.tick - sm.last_build_tick < STUCK_AFTER or have.has([sm, g[3]]):
			continue
		if g[3] == "TentGoal" and not difficulty.may_build_houses():
			continue
		if difficulty.stock_full(sm.settlement, difficulty.STOCK_GOALS.get(g[3], "")):
			continue  # (nothing is stuck where the goods are there)
		out.append(g)
	if not out.is_empty() and why_trace:
		_why("stuck: rescue goals")
	return out


# --- SettlementFounder -------------------------------------------------------------------

func island_bounds(i: int) -> Rect2i:
	var cs: Array = main.islands[i]
	var lo: Vector2i = cs[0]
	var hi: Vector2i = cs[0]
	for c in cs:
		lo = Vector2i(mini(lo.x, c.x), mini(lo.y, c.y))
		hi = Vector2i(maxi(hi.x, c.x), maxi(hi.y, c.y))
	return Rect2i(lo, hi - lo + Vector2i.ONE)


## Rect.distance: 0 if they touch or overlap, else the gap between the rectangles.
static func rect_distance(a: Rect2i, b: Rect2i) -> float:
	var dx := maxi(0, maxi(b.position.x - a.end.x + 1, a.position.x - b.end.x + 1))
	var dy := maxi(0, maxi(b.position.y - a.end.y + 1, a.position.y - b.end.y + 1))
	return sqrt(dx * dx + dy * dy)


var _deposits = null
var _island_values := {}  # island -> [sim.change_id, value] (__island_value_cache)


## _evaluate_island: [flat land not settled, utility value, clay available, iron available].
func evaluate_island(i: int) -> Array:
	# the value changes with the settlements and their land (island.last_change_id)
	var land := 0
	for st in sim.settlements:
		if int(st.island) == i:
			land += st.area.size()
	var key := [sim.settlements.size(), land, _own_warehouses()]
	var cached = _island_values.get(i)
	if cached != null and cached[0] == key:
		return cached[1]
	var value := _evaluate_island(i)
	_island_values[i] = [key, value]
	return value


func _own_warehouses() -> int:
	return sim.warehouses(player.id).size()


func _evaluate_island(i: int) -> Array:
	var flat := 0
	var settled := {}
	for c in main.islands[i]:
		if main._land(c):
			var st = sim.settlement_at(c)
			if st == null:
				flat += 1
			else:
				settled[st.id] = st
	var resources := {}
	if _deposits == null:  # the map's deposits (a pit or mine built on one removes it)
		_deposits = main.objects.filter(func(o): return o.kind in ["claydeposit", "mountain", "stonedeposit"])
	for o in _deposits:
		if not o.get("removed", false) and int(sim.island_of.get(o.origin, -1)) == i \
				and sim.settlement_at(o.origin) == null:
			for r in o.get("inv", {}):
				resources[r] = int(resources.get(r, 0)) + int(o.inv[r])
	var value := float(flat)
	var clay := int(resources.get(RAW_CLAY, 0))
	var iron := int(resources.get(RAW_IRON, 0))
	value += mini(clay, MAX_RAW_CLAY) * RAW_CLAY_IMPORTANCE
	if clay < MIN_RAW_CLAY:
		value -= NO_RAW_CLAY_PENALTY
	value += mini(iron, MAX_RAW_IRON) * RAW_IRON_IMPORTANCE
	if iron < MIN_RAW_IRON:
		value -= NO_RAW_IRON_PENALTY
	var here: Array = sim.settlements.filter(func(st): return int(st.island) == i)
	value -= here.size() * ENEMY_SETTLEMENT_PENALTY
	var box := island_bounds(i)
	for st in sim.settlements:
		if st.owner == player.id:
			var w = _warehouse_of(st)
			if w != null:
				value += COMPACT_EMPIRE_IMPORTANCE / (rect_distance(box, Rect2i(w.origin, sim.size_of(w))) + EXTRA_WAREHOUSE_DISTANCE)
		else:
			value -= NEARBY_ENEMY_PENALTY / (rect_distance(box, island_bounds(int(st.island))) + EXTRA_ENEMY_ISLAND_DISTANCE)
	return [flat, maxi(2, int(value)), clay >= MIN_RAW_CLAY, iron >= MIN_RAW_IRON]


func _warehouse_of(st: Dictionary):
	for w in sim.warehouses():
		if int(w.get("st_id", -1)) == int(st.id):
			return w
	return null


## Run the normal village planner on a private land manager, before a warehouse
## is placed. Its estimate counts actual planned residences after service buildings.
class VillagePreview:
	var ai
	var land_manager

	func warehouse():
		return null


## (Shared by all computer players of the game: it depends only on the island's free land, and a big
## island's plan takes 0.2 s.)
static var _village_rooms := {}  # island -> [its settlements and their land, houses]
static var _village_rooms_of := 0  # the game they belong to

func _estimated_village_houses(i: int) -> int:
	if _village_rooms_of != main.get_instance_id():
		_village_rooms_of = main.get_instance_id()
		_village_rooms.clear()
	var land := []
	for st in sim.settlements:
		if int(st.island) == i:
			land.append([int(st.id), st.area.size()])
	if _village_rooms.has(i) and _village_rooms[i][0] == land:
		return int(_village_rooms[i][1])
	var preview := VillagePreview.new()
	preview.ai = self
	preview.land_manager = LandManager.new(self, i)
	var state := rng.state  # a preview must not consume the actual village's random stream
	rng.seed = i + 1  # the same plan whoever asks first
	var village := VillageBuilder.new(preview)
	rng.state = state
	var houses := village.tent_queue.size()
	_village_rooms[i] = [land, houses]
	return houses


## The island of the first town: with room for the citizens' houses, else at least the Settlers', a
## free one before one shared with another computer player, and with clay (bricks for the Settlers);
## without the Free Trader, of those as big, first one that has iron too: no tools are made without.
## (Random map 76: Standard drew two islands with room for 11 and 12 houses and stayed at 100 people.)
func _first_island():
	var settlers := int(sim.tier_houses[2])
	var citizens := int(sim.tier_houses[3])
	var wishes := [[citizens, true, false], [citizens, false, false], [settlers, true, false], [settlers, false, false]]
	if sim.trader.ships.is_empty():
		wishes = [[citizens, true, true], [citizens, true, false], [settlers, true, true], [settlers, true, false],
			[citizens, false, false], [settlers, false, false]]
	for w in wishes:  # [houses, clay, iron]
		for only_free in [true, false]:
			var island = choose_island(ISLAND_SIZE_SEQUENCE.back(), only_free, w[1], w[2], w[0])
			if island != null:
				# (rather than a small one it waits to see how much room is left on a big one)
				var small: bool = w[0] < citizens and range(main.islands.size()).any(
						func(i): return _heading_for(i) and _estimated_village_houses(i) >= citizens)
				return null if small else island
	return null


## Another computer player's ship is on its way to found a town there. (Those that started later but
## nearer took the spot before it came: on random map 83 Hard turned round three times and ended on
## an island with room for two houses.)
const HEADING_TIME := 4 * 60 * 16  # a ship longer on its way no longer keeps the island for itself
func _heading_for(i: int) -> bool:
	for other in main.ais:
		if not is_same(other, self) and other.missions.any(func(m): return m.type == "found_settlement" \
				and int(m.island) == i and sim.tick - int(m.get("since", 0)) < HEADING_TIME):
			return true
	return false


const MIN_VILLAGE_HOUSES := 8

## The houses a further village must have room for: MIN_VILLAGE_HOUSES, or fewer when they are all the
## next tier still lacks (random map 93: three houses made Standard's 24 enough for the Merchants).
func village_room() -> int:
	var next_tier := int(player.settler_level) + 1
	var lacks := 0
	if next_tier < sim.tier_houses.size():
		lacks = int(sim.tier_houses[next_tier]) - int(sim.houses_from(str(player.id), 0))
	return mini(lacks, MIN_VILLAGE_HOUSES) if lacks > 0 else MIN_VILLAGE_HOUSES


## _choose_island: a random big enough island, chance by its value (only_free: where
## nobody has a settlement and no other computer player's ship is on its way to found one; for the
## first town never one with such a ship on its way: how much room it leaves shows once it lands).
## village: a further village, only where village_room() houses fit (random map 93: Easy's second one
## had two houses, cost it 135 gold a month, and it had no gold and 46 people all game).
func choose_island(min_land: int, only_free := false, require_clay := false, require_iron := false, min_houses := 0,
		beside_humans = null, village := false):
	var beside: bool = difficulty.settles_beside_humans() if beside_humans == null else bool(beside_humans)
	var room := village_room() if village else 0
	var options := []
	for i in main.islands.size():
		if islands.has(i) or only_free and sim.settlements.any(func(st): return int(st.island) == i):
			continue
		if (only_free or settlement_managers.is_empty()) and _heading_for(i):
			continue
		if not beside and sim.settlements.any(func(st): return int(st.island) == i and sim.is_human(str(st.owner))):
			continue
		var e := evaluate_island(i)
		if int(e[0]) < min_land or (require_clay and not bool(e[2])) or (require_iron and not bool(e[3])):
			continue
		if village and int(e[0]) < ISLAND_SIZE_SEQUENCE[0] and _estimated_village_houses(i) < room:
			continue  # (an island with more free land has room for them: no need to plan it)
		var houses := 0
		if require_clay or require_iron or min_houses > 0:
			houses = _estimated_village_houses(i)
		if houses >= min_houses:
			options.append([int(e[1]), i, mini(houses, int(sim.tier_houses.max()))])
	if options.is_empty():
		return null
	if require_clay or require_iron or min_houses > 0:
		# Above the tier thresholds, the original island score decides.
		var capacity: int = options.map(func(o): return o[2]).max()
		options = options.filter(func(o): return o[2] == capacity)
	var total := 0
	for o in options:
		total += int(o[0])
	var choice := rng.randi_range(0, total - 1)
	if difficulty.picks_best_island():
		# Pick the best island by land, deposits, neighbours and distance; break ties by seed.
		var value: int = options.map(func(o): return o[0]).max()
		var best: Array = options.filter(func(o): return o[0] == value)
		return best[choice % best.size()][1]
	for o in options:
		if choice <= int(o[0]):
			return o[1]
		choice -= int(o[0])
	return null


## _have_settlement_starting_resources: the player's gold, and the goods on the ship and
## (if given) in the settlement together. A feeder island needs less gold and no food
## (have_feeder_island_starting_resources takes the normal minimum boards and tools; the
## personality's feeder minimums are unused in the fork).
func have_starting_resources(ship, st = null, feeder := false) -> bool:
	if int(player.gold) < (MIN_NEW_FEEDER_ISLAND_GOLD if feeder else MIN_NEW_ISLAND_GOLD):
		return false
	var tools := MIN_IRON_ISLAND_TOOLS if not feeder and difficulty.needs_iron_settlement() else MIN_NEW_ISLAND_TOOLS
	var need := {BOARDS: MIN_NEW_ISLAND_BOARDS, FOOD: MIN_NEW_ISLAND_FOOD, TOOLS: tools}
	if feeder:
		need.erase(FOOD)
	for r in need:
		var have := 0
		if ship != null:
			have += int(ship.inv.get(r, 0))
		if st != null:
			var sm = _manager_of(st)
			have += difficulty.spare_tools(sm) if r == TOOLS and sm != null else int(st.inventory.get(r, 0))
		if have < int(need[r]):
			return false
	return true


## The port's (Hard): with the gold to spare and its villages under way, it takes a free
## island before the others do, while its villages still grow (seed 10: Hard had one
## settlement until minute 100, Easy three by minute 90, and Hard ended with two islands and
## as many people as Easy; its gold piled up with nothing left to settle).
const LAND_GRAB_GOLD := 15000
const LAND_GRAB_TENTS := 30
## The port's: a small village (rouver seed 40: 31 houses on Hard's island) grabs land at
## half its houses and with the gold of a founding, else it is full only when the free
## islands are gone; the ship then waits at its warehouse for the boards.
const SMALL_VILLAGE := 40
const LAND_GRAB_MIN_HOUSES := 20
func _hard_land_grab(island: int) -> bool:
	if not difficulty.grabs_land() or int(player.gold) < MIN_NEW_ISLAND_GOLD:
		return false
	if sim.settlements.any(func(st): return int(st.island) == island):
		return false  # only an island where nobody lives
	# the port's: an island with room for a village (random seed 56: Hard grabbed one with
	# room for 3 houses at minute 10, spent its gold on it and stayed at 100 people all game)
	if _estimated_village_houses(island) < LAND_GRAB_MIN_HOUSES:
		return false
	var small := false
	for sm in settlement_managers:
		if sm.land_manager.feeder_island:
			continue
		var tents: int = sm.count_buildings("tent")
		var plan: int = tents + sm.village_builder.tent_queue.size()
		var need := LAND_GRAB_TENTS
		if plan < SMALL_VILLAGE:
			small = true
			need = mini(need, (plan + 1) / 2)
		if tents < need:
			return false
	return small or int(player.gold) >= LAND_GRAB_GOLD


## The port's: a clay pit of its own, or clay on one of its islands (else no bricks: no
## settlers, no school, and the fork's AI waited for them for ever).
var _clay_at := [-1, false]  # [tick, has_clay] (asked for every goal)

func has_clay() -> bool:
	if int(_clay_at[0]) != sim.tick:
		_clay_at = [sim.tick, _has_clay()]
	return bool(_clay_at[1])


func _has_clay() -> bool:
	if _deposits == null:
		_deposits = main.objects.filter(func(o): return o.kind in ["claydeposit", "mountain", "stonedeposit"])
	for sm in settlement_managers:
		if sm.count_buildings("claypit") > 0:
			return true
		for o in _deposits:
			if o.kind == "claydeposit" and not o.get("removed", false) \
					and int(sim.island_of.get(o.origin, -1)) == int(sm.land_manager.island):
				return true
	return settlement_managers.is_empty()


## _want_another_village: not while a village settlement is still growing.
func want_another_village() -> bool:
	for sm in settlement_managers:
		if not sm.land_manager.feeder_island and not sm.can_provide_resources():
			return false
	return true


## can_found_feeder_island: an island not ours yet with enough free land.
func can_found_feeder_island() -> bool:
	for i in main.islands.size():
		if not islands.has(i) and int(evaluate_island(i)[0]) >= MIN_FEEDER_ISLAND_AREA:
			return true
	return false


## An idle ship to carry goods or found a settlement, in the order of ids: a merchant ship
## first, a warship only when no other is idle (the fork takes the first idle ship, so its
## frigates sailed with goods and none was left to guard the trade ships).
func idle_cargo_ship(ids: Array):
	var warship = null
	for id in ids:
		if ship_states.get(id, "") != "idle":
			continue
		var s = sim_ship(id)
		if s == null:
			continue
		if not sim.combat.is_warship(s):
			return s
		if warship == null:
			warship = s
	return warship


## found_feeder_island: FoundFeederIslandGoal lets the founder know.
func found_feeder_island() -> void:
	if can_found_feeder_island():
		need_feeder_island = true


## SettlementFounder.tick: an idle ship founds a settlement (a feeder island first when
## one is needed) when the player has the goods, or first fetches them from a settlement
## that can spare them; without any ship it asks for one (the boat builder).
func settlement_founder_tick() -> void:
	if waits_for_humans():
		_why("waits for humans")
		return
	if settlement_managers.is_empty():
		# the port's: the easier levels think a little before their first island, so Hard,
		# which sails at once for the best one, is not beaten to it (quattro seed 40: Easy,
		# Very easy and Standard settled the three best before it, and Hard was left the
		# smallest island, 31 houses against 50-60)
		if _may_found_from < 0:
			_may_found_from = sim.tick
		if sim.tick - _may_found_from < difficulty.first_island_delay() * sim.TICKS_PER_SECOND:
			_why("first island delay")
			return
	# the port's: a trade ship only. A frigate (2 slots, 60 tons) took the boards and food and
	# had no room for the tools, so its loading failed again each tick (seed 10: Hard from
	# minute 80 without a second village, its gold piling up to 400000)
	var ship = null
	var any_trade_ship := false
	for id in ship_states:
		var s = sim_ship(id)
		if s == null or sim.combat.is_warship(s):
			continue
		any_trade_ship = true
		if ship_states[id] == "idle":
			ship = s
			break
	if difficulty.starting_village() != null:
		_why("a new village is still starting")
		return  # the port's: one at a time (difficulty.starting_village)
	if ship == null and any_trade_ship:
		_why("trade ships busy")
		return  # all its trade ships are in use
	var island = null
	if difficulty.feeder_first() and need_feeder_island and not can_found_feeder_island():
		if missions.any(func(m): return m.type in ["found_settlement", "prepare_foundation_ship"]):
			_why("feeder: a ship on its way")
			return  # a ship may already be on its way to the last suitable island
		need_feeder_island = false  # the intended island may have been taken in the meantime
	# Below Hard, a village whose houses are all built founds another village before a
	# feeder island (the port's: seed 6, Standard's feeder took the big free island at
	# minute 75 after waiting 40 minutes for its goods, and its 31 houses never grew again)
	var feeder: bool = need_feeder_island and (difficulty.feeder_first() or not want_another_village())
	if feeder and difficulty.defers_feeder():
		feeder = false
		_why("feeder deferred: too few houses")
	# Standard and Hard: an island where somebody lives only when no free one is as big; Easy
	# and Very easy only when there is no free one at all (the last look below)
	var ways := [true, false] if difficulty.settles_shared_islands() else [true]
	var sizes: Array = [MIN_FEEDER_ISLAND_AREA] if difficulty.feeder_first() and feeder else ISLAND_SIZE_SEQUENCE
	if settlement_managers.is_empty():
		island = _first_island()
		if island == null and range(main.islands.size()).any(_heading_for):
			_why("waits to see where the others land")
			return
	if difficulty.needs_iron_settlement() and _try_iron_expansion(ship, ways):
		_why("iron settlement")
		return
	var next_tier := int(player.settler_level) + 1
	if island == null and not feeder and difficulty.settles_for_houses() and sim.trader.ships.is_empty() \
			and next_tier < sim.tier_houses.size() and sim.houses_from(str(player.id), 0) < int(sim.tier_houses[next_tier]) \
			and want_another_village():  # only when housing is what holds the next tier back
		# When housing is the limit, prefer a village with actual residence slots
		# instead of simply another island with a lot of flat terrain.
		for only_free in ways:
			island = choose_island(ISLAND_SIZE_SEQUENCE.back(), only_free, false, false, village_room())
			if island != null:
				break
	if island == null and not feeder and not has_clay():  # the port's: a village with clay first
		for only_free in ways:
			island = choose_island(ISLAND_SIZE_SEQUENCE.back(), only_free, true, false)
			if island != null:
				break
	var village: bool = not feeder and not settlement_managers.is_empty()
	for min_size in sizes:
		for only_free in ways:
			if island == null:
				island = choose_island(min_size, only_free, false, false, 0, null, village)
	if island == null and difficulty.shares_islands_last():
		for min_size in sizes:
			if island == null:
				island = choose_island(min_size, false, false, false, 0, false, village)
	if island == null:
		_why("no island")
		return
	if missions.any(func(m): return m.type in ["found_settlement", "prepare_foundation_ship"]):
		_why("founding under way")
		return  # one at a time: a ship may be loading at a warehouse (up to PREPARE_TRIES)
	if feeder:
		if have_starting_resources(ship, null, true):
			if ship == null:
				request_ship()
			else:
				_found_settlement(int(island), ship, true)
			_why("feeder: sails or orders a ship")
			return
		for sm in settlement_managers:
			if have_starting_resources(ship, sm.settlement, true):
				if ship == null:
					request_ship()
				else:
					start_prepare_foundation_ship(sm, ship, true)
				_why("feeder: fetches goods or orders a ship")
				return
		_why("feeder: lacks goods")
		return
	var grab := not want_another_village() and _hard_land_grab(int(island))
	if not want_another_village() and not grab:
		_why("no new village wanted")
		return
	if have_starting_resources(ship):
		if ship == null:
			request_ship()
		else:
			_found_settlement(int(island), ship, false)
		_why("sails or orders a ship")
		return
	for sm in settlement_managers:
		if not sm.can_provide_resources() and not grab:
			continue
		if have_starting_resources(ship, sm.settlement):
			if ship == null:
				request_ship()
			else:
				start_prepare_foundation_ship(sm, ship)
			_why("fetches goods or orders a ship")
			return
	# the port's: the ship waits at the warehouse and takes the goods as they come (rouver
	# seed 40: Hard's houses used every board from minute 8 to 28, it never had the 17 a
	# founding needs at once, and the free islands were taken meanwhile)
	if ship != null and int(player.gold) >= MIN_NEW_ISLAND_GOLD and sim.tick >= _no_wait_until:
		for sm in settlement_managers:
			if not sm.land_manager.feeder_island and (grab or sm.can_provide_resources()):
				start_prepare_foundation_ship(sm, ship)
				_why("a ship waits for goods")
				return
	_why("lacks goods")


## An empire without iron can found an ore settlement once it needs another
## village or reaches the Settlers, before waiting for higher tiers.
func _try_iron_expansion(ship, ways: Array) -> bool:
	if missions.any(func(m): return m.type in ["found_settlement", "prepare_foundation_ship"]):
		return true
	var island = null
	for only_free in ways:
		island = choose_island(ISLAND_SIZE_SEQUENCE.back(), only_free, true, true)
		if island != null:
			break
	if island == null:
		for only_free in ways:
			island = choose_island(ISLAND_SIZE_SEQUENCE.back(), only_free, false, true)
			if island != null:
				break
	if island == null:
		return false
	if have_starting_resources(ship):
		if ship == null:
			request_ship()
		else:
			_found_settlement(int(island), ship, false)
		return true
	for sm in settlement_managers:
		if have_starting_resources(ship, sm.settlement):
			if ship == null:
				request_ship()
			else:
				start_prepare_foundation_ship(sm, ship, false)
			return true
	return false  # nothing started: a feeder island or another village may still go first


func _found_settlement(island: int, ship: Dictionary, feeder: bool) -> void:
	var lm = LandManager.new(self, island, true) if feeder else _land_manager(island)
	islands[island] = lm
	start_found_settlement(ship, lm, find_warehouse_location(ship, lm))


# --- PrepareFoundationShip -----------------------------------------------------------------

## The ship sails to the settlement's warehouse and loads what a new settlement needs.
func start_prepare_foundation_ship(sm, ship: Dictionary, feeder := false) -> void:
	var w = sm.warehouse()
	if w == null:
		return
	var m := {"type": "prepare_foundation_ship", "ship": int(ship.id), "island": sm.land_manager.island,
		"coords": w.origin, "feeder": feeder}
	missions.append(m)
	ship_states[ship.id] = "on_a_mission"
	_sail_to_prepare(m)


func _sail_to_prepare(m: Dictionary) -> void:
	m.erase("loading")
	var ship = sim_ship(m.ship)
	if ship == null:
		_prepare_done(m, false)
		return
	var path := _approach(ship, m.coords)
	if path.is_empty() and Vector2(sim.ship_cell(ship)).distance_to(Vector2(m.coords)) <= PREPARE_NEAR:
		_reached_warehouse(m)  # the port's: it lies there already (seed 4: no way to where it
		return  # was, so "Move not possible" and a new try every tick)
	if not _move_mission(m, ship, path):
		_prepare_done(m, false)  # 'Move not possible'


## _load_foundation_resources, then success if the ship alone now has enough.
func _reached_warehouse(m: Dictionary) -> void:
	var ship = sim_ship(m.ship)
	if ship == null or not missions.has(m):
		return
	var st = sim.settlement_on(int(m.island), player.id)
	if st != null:
		var most := _foundation_most(m)
		for r in ship.inv.keys():  # the port's: what is left of a trade first goes ashore, else
			if not most.has(r):  # its slots keep the boards and tools out for ever
				sim.transfer_with(ship, st, r, int(ship.inv[r]))
		_load_foundation(ship, st, most)
	var ready := have_starting_resources(ship, null, bool(m.get("feeder", false)))
	if not ready and st != null and int(m.get("tries", 0)) < PREPARE_TRIES:
		# the port's: it waits at the warehouse and loads again (seed 10: Hard's boards went
		# into its buildings while the ship sailed, so the loading failed again and again for
		# 23 minutes with up to 70000 gold, and Easy took the big free island meanwhile)
		m.tries = int(m.get("tries", 0)) + 1
		_wait_loading(m)
		return
	m.erase("loading")
	if not ready:
		_no_wait_until = sim.tick + PREPARE_PAUSE * sim.TICKS_PER_SECOND
	_prepare_done(m, ready)


func _foundation_most(m: Dictionary) -> Dictionary:
	if m.get("feeder", false):
		return {BOARDS: MAX_NEW_FEEDER_ISLAND_BOARDS, TOOLS: MAX_NEW_FEEDER_ISLAND_TOOLS}
	return {BOARDS: MAX_NEW_ISLAND_BOARDS, FOOD: MAX_NEW_ISLAND_FOOD, TOOLS: MAX_NEW_ISLAND_TOOLS}


func _load_foundation(ship: Dictionary, st, most: Dictionary) -> void:
	var sm = _manager_of(st)
	for r in most:
		var n: int = int(ship.inv.get(r, 0)) - int(most[r])
		if r == TOOLS and n < 0 and sm != null:
			n = maxi(n, -difficulty.spare_tools(sm))  # the tool chain's tools stay
		if n != 0:
			sim.transfer_with(ship, st, r, n)


## The port's: a ship waiting at a warehouse for a new settlement's goods takes them each AI
## tick, before the villages build: else the houses use every board between two loadings.
func _top_up_waiting_ships() -> void:
	for m in missions.duplicate():
		if m.type != "prepare_foundation_ship" or not m.has("loading"):
			continue
		var ship = sim_ship(m.ship)
		var st = sim.settlement_on(int(m.island), player.id)
		if ship == null or st == null or ship.get("flight") != null or _has_mission_voyage(m, ship) \
				or Vector2(sim.ship_cell(ship)).distance_to(Vector2(m.coords)) > PREPARE_NEAR:
			continue
		_load_foundation(ship, st, _foundation_most(m))
		if have_starting_resources(ship, null, bool(m.get("feeder", false))):
			m.erase("loading")
			_prepare_done(m, true)


const PREPARE_WAIT := 30   # seconds between two loadings at the warehouse
const PREPARE_TRIES := 20  # at most ten minutes
const PREPARE_PAUSE := 300  # seconds after a vain wait before a ship waits for goods again
const PREPARE_NEAR := 8    # tiles from the warehouse: the ship still lies there


## The next loading in PREPARE_WAIT seconds; m.loading names it, so a voyage or flight in
## between (which clears it) or an older call does nothing.
func _wait_loading(m: Dictionary) -> void:
	var id := int(m.get("load_id", 0)) + 1
	m.load_id = id
	m.loading = id
	sim.add_call(func(): _load_again(m, id), PREPARE_WAIT * sim.TICKS_PER_SECOND)


func _load_again(m: Dictionary, id: int) -> void:
	if not missions.has(m) or int(m.get("loading", -1)) != id:
		return
	m.erase("loading")
	var ship = sim_ship(m.ship)
	if ship == null or ship.get("flight") != null or _has_mission_voyage(m, ship) \
			or Vector2(sim.ship_cell(ship)).distance_to(Vector2(m.coords)) > PREPARE_NEAR:
		return  # it sailed or fled meanwhile: its voyage or the flight's end goes on
	_reached_warehouse(m)


func _manager_of(st):
	for sm in settlement_managers:
		if is_same(sm.settlement, st):
			return sm
	return null


func _prepare_done(m: Dictionary, success: bool) -> void:
	missions.erase(m)
	if ship_states.has(m.ship):
		ship_states[m.ship] = "idle"
	if success:
		settlement_founder_tick()  # report_success: found the settlement at once


# The first look at every island, made while the game loads (prepare): kept while nothing
# is built or torn down, so the first AI tick does not stall the game.
var _prepared := {}  # island -> [sim.change_id, LandManager, warehouse spots]


func prepare() -> void:
	refresh_ships()
	for s in own_ships():
		sim.prepare_sea_search(sim.ship_cell(s))
	for i in main.islands.size():
		evaluate_island(i)
		if settlement_managers.is_empty():
			_estimated_village_houses(i)
		var lm := LandManager.new(self, i)
		_prepared[i] = [sim.change_id, lm, _find_warehouse_spots(lm)]


func _land_manager(island: int):
	var p = _prepared.get(island)
	if p != null and p[0] == sim.change_id:
		return p[1]
	return LandManager.new(self, island)


func _warehouse_spots(lm) -> Array:
	var p = _prepared.get(lm.island)
	_prepared.erase(lm.island)
	if p != null and p[0] == sim.change_id and is_same(p[1], lm):
		return p[2]
	return _find_warehouse_spots(lm)


func _find_warehouse_spots(lm) -> Array:
	var spots := []
	for c in lm.cells():
		if main.can_build("warehouse", c, 45, false, player.id, null, false):
			spots.append(c)
	return spots


# --- FoundSettlement ---------------------------------------------------------------------

## find_warehouse_location: up to MAX_OPTIONS random spots where a warehouse may stand;
## the one nearest the village area (not too close) that the ship can reach.
func find_warehouse_location(ship: Dictionary, lm):
	var spots := _warehouse_spots(lm)
	if spots.is_empty():
		return null
	spots.sort_custom(func(a, b): return a.x < b.x or (a.x == b.x and a.y < b.y))
	var sample := []
	var pool := spots.duplicate()
	for k in mini(pool.size(), MAX_OPTIONS):
		var j := rng.randi_range(0, pool.size() - 1)
		sample.append(pool[j])
		pool.remove_at(j)
	var options := []
	for c in sample:
		var cost := 0.0
		for v in lm.village:
			var d := Vector2(v - c).length()
			if d < TOO_CLOSE_PENALTY_THRESHOLD:
				cost += TOO_CLOSE_CONSTANT_PENALTY + TOO_CLOSE_LINEAR_PENALTY / (d + 1.0)
			else:
				cost += d
		for st in sim.settlements:
			if st.owner == player.id:
				var w = _warehouse_of(st)
				if w != null:
					cost += Geom.distance_rect_tuple(Rect2i(w.origin, sim.size_of(w)), Vector2(c)) * LINEAR_WAREHOUSE_PENALTY
		options.append([cost, c])
	options.sort_custom(func(a, b): return a[0] < b[0])
	for o in options:
		if not _approach(ship, o[1], Vector2i.ONE, false).is_empty():
			return o[1]
	return null


## A sea path for the ship to within the building distance of the warehouse's middle.
## (widen false: the ship is to build a warehouse there, so it must end within BUILD_DISTANCE)
func _approach(ship: Dictionary, coords: Vector2i, middle := Vector2i.ONE, widen := true) -> Array:
	var centre := Vector2(coords + middle)
	var path: Array = sim.sea_path_near(sim.ship_cell(ship), centre, BUILD_DISTANCE, 40000, widen)
	var r: float = sim.near_radius  # (wider when the bay is full: a re-route looks there too)
	ship.next_goal = func(p: Vector2i) -> bool: return Vector2(p).distance_to(centre) <= r
	return path


# --- other players' settlements taking land it planned with (AIPlayer) -------------------

var settlement_expansions: Array = []  # [tile, settlement id]: other players' new land since the last tick


## _on_settlement_range_changed: another player's new tiles, for the next tick.
func _on_settlement_range_changed(st: Dictionary, cells: Array) -> void:
	if str(st.owner) == str(player.id):
		return
	for c in cells:
		settlement_expansions.append([c, int(st.id)])


## handle_enemy_expansions: land it planned with on an island where it has (or is founding)
## a settlement went to another player: the settlement's plans give it up, a foundation
## mission to that island is cancelled (and another island chosen).
func handle_enemy_expansions() -> void:
	if settlement_expansions.is_empty():
		return
	var change_lists := {}  # island -> [tiles], in the order the land was taken
	var order := []
	for e in settlement_expansions:
		var st = sim.settlement_by_id(int(e[1]))
		if st == null or not islands.has(int(st.island)):
			continue
		var island := int(st.island)
		if not change_lists.has(island):
			change_lists[island] = []
			order.append(island)
		change_lists[island].append(e[0])
	settlement_expansions = []
	for island in order:
		var lm = islands[island]
		var affects_us := false
		for c in change_lists[island]:
			if lm.production.has(c) or lm.village.has(c):
				affects_us = true
				break
		if not affects_us:
			continue
		var sm = settlement_manager_on(island)
		if sm == null:
			_handle_enemy_settling_on_our_chosen_island(island)
		else:
			sm.handle_lost_area(change_lists[island])


func _handle_enemy_settling_on_our_chosen_island(island: int) -> void:
	for m in missions:
		if m.type == "found_settlement" and int(m.island) == island:
			var ship = sim_ship(m.ship)
			if ship != null:
				sim.stop_ship(ship)  # ShipMission.cancel
			_mission_failed(m)
			settlement_founder_tick()
			return


func start_found_settlement(ship: Dictionary, lm, coords) -> void:
	if coords == null:
		islands.erase(lm.island)  # report_failure: no possible warehouse location
		return
	var m := {"type": "found_settlement", "ship": int(ship.id), "island": lm.island, "coords": coords, "since": int(sim.tick)}
	missions.append(m)
	ship_states[ship.id] = "on_a_mission"
	_sail_to_warehouse_area(m)


func _sail_to_warehouse_area(m: Dictionary) -> void:
	var ship = sim_ship(m.ship)
	if ship == null:
		_mission_failed(m)
		return
	var path := _approach(ship, m.coords, Vector2i.ZERO, false)  # the fork's sails to the corner tile
	if not _move_mission(m, ship, path):
		_mission_failed(m)


## _reached_destination_area: build the warehouse from the ship and unload everything.
func _reached_destination_area(m: Dictionary) -> void:
	var ship = sim_ship(m.ship)
	if ship == null or not missions.has(m):
		return
	var coords: Vector2i = m.coords
	if not main.can_build("warehouse", coords, 45, true, player.id, ship):
		_mission_failed(m)  # not enough goods, or the spot was taken meanwhile
		return
	sim.pay_from_ship(ship, main.world.buildings.warehouse.costs)
	main._place("warehouse", coords, 45, "", player.id)
	var st = sim.settlement_on(int(m.island), player.id)
	islands[int(m.island)].settlement = st
	if st != null:  # _unload_all_resources
		for r in ship.inv.keys():
			sim.transfer_with(ship, st, r, int(ship.inv[r]))
	missions.erase(m)
	ship_states[ship.id] = "idle"
	if st != null:  # report_success: the settlement gets its manager
		settlement_managers.append(SettlementManager.new(self, islands[int(m.island)]))
		if islands[int(m.island)].feeder_island:
			need_feeder_island = false


func _mission_failed(m: Dictionary) -> void:
	missions.erase(m)
	islands.erase(int(m.island))
	if ship_states.has(m.ship):
		ship_states[m.ship] = "idle"


# --- buildings that go (AIPlayer.notify_mine_empty, notify_new_disaster, remove_building) ----

func _own_manager_of(b: Dictionary):
	if sim.building_owner(b) != str(player.id):
		return null
	var st = sim.settlement_of(b)
	for sm in settlement_managers:
		if is_same(sm.settlement, st):
			return sm
	return null


func _on_building_removed(b: Dictionary) -> void:
	var sm = _own_manager_of(b)
	if sm != null:
		sm.remove_building(b)


## A tick later: the mine's own line is being worked on.
func _on_mine_empty(b: Dictionary) -> void:
	if _own_manager_of(b) != null:
		sim.add_call(tear.bind(b), 1)


func _on_new_disaster(b: Dictionary, kind: Dictionary) -> void:
	if _own_manager_of(b) != null:
		sim.add_call(_handle_disaster.bind(b, kind), 1)


## SettlementManager.handle_disaster: without a fire station / doctor in reach the building
## goes before the disaster spreads.
func _handle_disaster(b: Dictionary, kind: Dictionary) -> void:
	var sm = _own_manager_of(b) if not b.get("removed", false) else null
	if sm == null:
		return
	var radius := int(main.world.buildings[kind.rescue].radius)
	for r in sm.production.own_buildings(kind.rescue):
		if sim.rects_distance2(r, b) <= radius * radius:
			return
	tear(b)


func tear(b: Dictionary) -> void:
	if not b.get("removed", false):
		main._tear_down(b)


# --- DomesticTrade -----------------------------------------------------------------------

func settlement_manager_on(island: int):
	for sm in settlement_managers:
		if int(sm.land_manager.island) == island:
			return sm
	return null


## mission/domestictrade.py: the ship sails to the source's warehouse, loads what was put
## aside for the destination, sails there and unloads everything.
func start_domestic_trade(source, dest, ship: Dictionary) -> void:
	var m := {"type": "domestic_trade", "ship": int(ship.id), "source": int(source.land_manager.island),
		"dest": int(dest.land_manager.island), "state": "to_source"}
	missions.append(m)
	ship_states[ship.id] = "on_a_mission"
	_sail_domestic(m)


func _sail_domestic(m: Dictionary) -> void:
	var ship = sim_ship(m.ship)
	var sm = settlement_manager_on(int(m.source if m.state == "to_source" else m.dest))
	var w = null if sm == null else sm.warehouse()
	if ship == null or w == null:
		_trade_done(m)
		return
	var path := _approach(ship, w.origin)
	if not _move_mission(m, ship, path):
		_trade_done(m)  # 'First/Second move not possible'


func _reached_domestic(m: Dictionary) -> void:
	var ship = sim_ship(m.ship)
	if ship == null or not missions.has(m):
		return
	var source = settlement_manager_on(int(m.source))
	var dest = settlement_manager_on(int(m.dest))
	if source == null or dest == null:
		_trade_done(m)
		return
	if m.state == "to_source":
		var loaded: bool = _special_load(source, dest, ship) if m.type == "special_domestic_trade" \
			else source.trade_manager.load_resources(dest, ship)
		if loaded:
			m.state = "to_dest"
			_sail_domestic(m)
		else:
			_trade_done(m)  # 'No need for the ship at the source warehouse'
		return
	for r in ship.inv.keys():  # _unload_all_resources
		sim.transfer_with(ship, dest.settlement, r, int(ship.inv[r]))
	_trade_done(m)


# --- SpecialDomesticTradeManager ------------------------------------------------------------

## What the destination lacks of its stock levels and the source has beyond its own:
## [value, amount, price, res] (_add_route and SpecialDomesticTrade._load_resources).
func _special_options(source, dest, ship: Dictionary) -> Array:
	var out := []
	var src_inv: Dictionary = source.settlement.inventory
	var dst_inv: Dictionary = dest.settlement.inventory
	var src_req: Dictionary = source.resource_manager.resource_requirements
	for res in dest.resource_manager.resource_requirements:
		var limit := int(dest.resource_manager.resource_requirements[res])
		if int(dst_inv.get(res, 0)) >= limit:
			continue  # the destination does not need it
		if int(src_inv.get(res, 0)) <= int(src_req.get(res, 0)):
			continue  # no surplus at the source
		var price := float(main.world.resources[res].value)  # db.get_res_value
		var amount := mini(int(sim.ship_data(ship).limit), mini(limit - int(dst_inv.get(res, 0)),
			int(src_inv.get(res, 0)) - int(src_req.get(res, 0))))
		out.append([amount * price, amount, price, res])
	return out


func _special_mission_exists(source, dest) -> bool:
	for m in missions:
		if m.type == "special_domestic_trade" and int(m.source) == int(source.land_manager.island) \
				and int(m.dest) == int(dest.land_manager.island):
			return true
	return false


## SpecialDomesticTradeManager._add_route: the first idle ship carries goods once between
## the pair of settlements where the most value is needed (one route per direction).
func special_domestic_trade_tick() -> void:
	var ship = idle_cargo_ship(ship_states.keys())
	if ship == null:
		return
	var final := []  # [value, source id, dest id, source, dest]
	for source in settlement_managers:
		for dest in settlement_managers:
			if is_same(source, dest) or _special_mission_exists(source, dest):
				continue
			var options := _special_options(source, dest, ship)
			if options.is_empty():
				continue
			var total_amount := 0
			var total_value := 0.0
			for o in options:  # (the fork lets this go negative once the ship is full)
				var amount := mini(int(o[1]), int(sim.ship_data(ship).limit) - total_amount)
				total_value += amount * float(o[2])
				total_amount += amount
			final.append([total_value, int(source.settlement.id), int(dest.settlement.id), source, dest])
	if final.is_empty():
		return
	var best = final[0]
	for f in final:  # max() of (value, source, destination)
		if f[0] > best[0] or (f[0] == best[0] and (f[1] > best[1] or (f[1] == best[1] and f[2] > best[2]))):
			best = f
	var m := {"type": "special_domestic_trade", "ship": int(ship.id), "source": int(best[3].land_manager.island),
		"dest": int(best[4].land_manager.island), "state": "to_source"}
	missions.append(m)
	ship_states[ship.id] = "on_a_mission"
	_sail_domestic(m)


## SpecialDomesticTrade._load_resources: the most valuable first.
func _special_load(source, dest, ship: Dictionary) -> bool:
	var options := _special_options(source, dest, ship)
	if options.is_empty():
		return false
	# sort(reverse=True) by (value, amount, resource id)
	options.sort_custom(func(a, b): return a[0] > b[0] or (a[0] == b[0] and (a[1] > b[1]
		or (a[1] == b[1] and int(a[3]) > int(b[3])))))
	for o in options:
		if int(o[1]) > 0:
			sim.transfer_with(ship, source.settlement, o[3], -int(o[1]))
	return true


# --- InternationalTradeManager -----------------------------------------------------------

func _international_mission_exists(st: Dictionary, sm) -> bool:
	for m in missions:
		if m.type == "international_trade" and int(m.settlement) == int(st.id) \
				and int(m.source) == int(sm.land_manager.island):
			return true
	return false


## The trade post's {res: limit} of what it sells (or buys), in slot order.
func _trade_list(st: Dictionary, selling: bool) -> Dictionary:
	var out := {}
	for sl in st.trade.slots:
		if sl != null and bool(sl.selling) == selling:
			out[str(sl.res)] = int(sl.limit)
	return out


func _price(res: String) -> int:  # db.get_res_value * TRADER.PRICE_MODIFIER_BUY/SELL (1.0)
	return int(float(main.world.resources[res].value) * sim.trader.PRICE_MODIFIER)


## InternationalTradeManager._add_route: the first idle ship goes to another player's
## settlement to sell one good there and/or buy one good, at most one route between a
## pair of settlements; where the most value is.
func international_trade_tick() -> void:
	var ship = idle_cargo_ship(ship_states.keys())
	if ship == null:
		return
	var options := []  # [settlement, sm, [[total price, amount, res, selling], ...]]
	for st in sim.settlements:
		if str(st.owner) == str(player.id) or _warehouse_of(st) == null:
			continue  # no routes of this kind between the AI's own settlements
		if not sim.can_trade(str(player.id), str(st.owner)):
			continue  # at war (the fork's AI sails there all the same)
		var their_inv: Dictionary = st.inventory
		var their_gold := int(sim.owner_of(st).gold)
		for sm in settlement_managers:
			if _international_mission_exists(st, sm):
				continue
			var my_inv: Dictionary = sm.settlement.inventory
			var req: Dictionary = sm.resource_manager.resource_requirements
			var opts := []
			var buy_list := _trade_list(st, false)
			for res in buy_list:  # we sell to the other player
				if not req.has(res):
					continue  # not a well-known resource
				if int(buy_list[res]) <= int(their_inv.get(res, 0)):
					continue  # they aren't actually buying it
				if int(my_inv.get(res, 0)) <= int(req[res]):
					continue  # unable to sell it
				var price := _price(res)
				var amount := mini(mini(int(my_inv.get(res, 0)) - int(req[res]), int(buy_list[res]) - int(their_inv.get(res, 0))),
					mini(int(sim.ship_data(ship).limit), their_gold / price))
				opts.append([amount * price, amount, res, true])
			var sell_list := _trade_list(st, true)
			for res in sell_list:  # we buy from the other player
				if not req.has(res):
					continue
				if int(sell_list[res]) >= int(their_inv.get(res, 0)):
					continue  # they aren't actually selling it
				if int(my_inv.get(res, 0)) >= int(req[res]):
					continue  # we don't want to buy it
				var price := _price(res)
				var amount := mini(mini(int(req[res]) - int(my_inv.get(res, 0)), int(their_inv.get(res, 0)) - int(sell_list[res])),
					mini(int(sim.ship_data(ship).limit), int(player.gold) / price))
				opts.append([amount * price, amount, res, false])
			if not opts.is_empty():
				options.append([st, sm, opts])
	if options.is_empty():
		return
	# sorted(options.items()): by the other settlement, then ours
	options.sort_custom(func(a, b): return int(a[0].id) < int(b[0].id) or (int(a[0].id) == int(b[0].id)
		and int(a[1].settlement.id) < int(b[1].settlement.id)))
	var coefficient := BUY_COEFFICIENT_RICH if int(player.gold) > LITTLE_MONEY else BUY_COEFFICIENT_POOR
	var best = null  # [value, bought, sold, st, sm]; sorted(reverse=True)[0]: the first of the highest
	for o in options:
		var best_buy = null   # the largest amount
		var best_sale = null  # the most expensive sale
		for e in o[2]:
			if e[3]:
				if best_sale == null or best_sale[0] < e[0]:
					best_sale = e
			elif best_buy == null or best_buy[1] < e[1]:
				best_buy = e
		var value: float = (best_sale[0] if best_sale != null else 0) + (best_buy[1] if best_buy != null else 0) * coefficient
		if best == null or value > best[0]:
			best = [value, best_buy[2] if best_buy != null else "", best_sale[2] if best_sale != null else "", o[0], o[1]]
	var m := {"type": "international_trade", "ship": int(ship.id), "source": int(best[4].land_manager.island),
		"settlement": int(best[3].id), "bought": best[1], "sold": best[2],
		"state": "to_mine" if best[2] != "" else "to_other"}
	missions.append(m)
	ship_states[ship.id] = "on_a_mission"
	_sail_international(m)


## A war ends the trade under way: the ship brings what it has on board home (the fork's
## AI goes on trading with its enemy).
func _stop_trade_at_war() -> void:
	for m in missions.duplicate():
		if m.type != "international_trade" or m.state == "returning" or not missions.has(m):
			continue
		var other = sim.settlement_by_id(int(m.settlement))
		if other == null or sim.can_trade(str(player.id), str(other.owner)):
			continue
		var ship = sim_ship(m.ship)
		if m.state == "to_mine":
			if ship != null:
				sim.stop_ship(ship)
			_trade_done(m)
		else:
			m.state = "returning"
			_sail_international(m)


## Idle warships lying under an enemy's shore guns sail to the nearest warehouse of their own
## out of reach of them, else just out of reach (the fork's stay until they are sunk: the
## AI's warships have no stance that would pull them back).
func leave_enemy_shores() -> void:
	var guns := []
	for id in ship_states:
		if ship_states[id] != "idle":
			continue
		var ship = sim_ship(id)
		if ship == null or not sim.combat.is_warship(ship) or ship.seg != null or ship.action == "move" \
				or sim.combat.is_attacking(ship):
			continue
		if guns.is_empty():
			guns = sim.combat.shore_guns(str(player.id))
			if guns.is_empty():
				return
		var here: Vector2 = sim.combat.pos(ship)
		if sim.combat.gun_covering(guns, here).is_empty():
			continue
		var homes := []
		for w in sim.warehouses(str(player.id)):
			var c := Vector2(w.origin)
			if sim.combat.gun_covering(guns.map(func(g): return [g[0], g[1] + BUILD_DISTANCE]), c).is_empty():
				homes.append([here.distance_to(c), int(w.id), w])
		homes.sort_custom(func(a, b): return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
		var sailing := false
		for h in homes:
			var path := _approach(ship, h[2].origin)
			if not path.is_empty() and sim.move_ship_path(ship, path):
				sailing = true
				break
		if not sailing:
			var safe = sim.combat.out_of_reach(guns, here)
			if safe != null:
				var at: Vector2 = safe
				sim.move_ship_to(ship, func(p: Vector2i) -> bool: return Vector2(p).distance_to(at) <= 1.0, Callable(), sim.circle_bound(at, 1.0))


## mission/internationaltrade.py: our warehouse (load what is sold), the other player's
## (sell, buy), back to ours (unload everything).
func _sail_international(m: Dictionary) -> void:
	var ship = sim_ship(m.ship)
	var sm = settlement_manager_on(int(m.source))
	var other = sim.settlement_by_id(int(m.settlement))
	var w = null
	if sm != null and other != null:
		w = _warehouse_of(other) if m.state == "to_other" else sm.warehouse()
	if ship == null or w == null:
		_trade_done(m)  # 'Unable to move to ...'
		return
	var path := _approach(ship, w.origin)
	if not _move_mission(m, ship, path):
		_trade_done(m)


## _get_max_sellable_amount: what the other settlement still buys (up to its buy limit),
## can pay for, and we have. The fork checks the stock the wrong way round (above the
## limit, where nothing is bought), so its AI never sells; fixed here (user, 2026-11-27).
func _max_sellable(m: Dictionary, other: Dictionary, available: int) -> int:
	var buy_list := _trade_list(other, false)
	var res: String = m.sold
	if not buy_list.has(res):
		return 0
	if int(buy_list[res]) <= int(other.inventory.get(res, 0)):
		return 0  # they aren't buying it any more
	if available <= 0:
		return 0
	return mini(mini(int(buy_list[res]) - int(other.inventory.get(res, 0)),
		int(sim.owner_of(other).gold) / _price(res)), available)


func _max_buyable(m: Dictionary, other: Dictionary, sm) -> int:
	var res: String = m.bought
	if res == "":
		return 0
	var sell_list := _trade_list(other, true)
	if not sell_list.has(res):
		return 0
	if int(sell_list[res]) >= int(other.inventory.get(res, 0)):
		return 0
	var needed := int(sm.resource_manager.resource_requirements.get(res, 0)) - int(sm.settlement.inventory.get(res, 0))
	if needed <= 0:
		return 0
	return mini(mini(int(other.inventory.get(res, 0)) - int(sell_list[res]),
		int(player.gold) / _price(res)), needed)


func _reached_international(m: Dictionary) -> void:
	var ship = sim_ship(m.ship)
	if ship == null or not missions.has(m):
		return
	var sm = settlement_manager_on(int(m.source))
	var other = sim.settlement_by_id(int(m.settlement))
	if sm == null or other == null:
		_trade_done(m)
		return
	match m.state:
		"to_mine":  # _reached_my_settlement
			var available := maxi(0, int(sm.settlement.inventory.get(m.sold, 0))
				- int(sm.resource_manager.resource_requirements.get(m.sold, 0)))
			var sellable := _max_sellable(m, other, available)
			if sellable <= 0:
				if m.bought == "":
					_trade_done(m)  # 'No resources need to be sold nor bought'
					return
			else:
				sim.transfer_with(ship, sm.settlement, m.sold, -sellable)  # move_resource
			m.state = "to_other"
			_sail_international(m)
		"to_other":  # _reached_other_settlement
			if m.sold != "":
				var sellable := _max_sellable(m, other, int(ship.inv.get(m.sold, 0)))
				if sellable > 0:
					sim.trader.post_buys_from_ship(other, ship, m.sold, sellable, true)  # BuyResource
					if m.bought == "":
						_trade_done(m)  # 'Sold ...'
						return
			var buyable := _max_buyable(m, other, sm)
			if buyable <= 0:
				_trade_done(m)  # 'No resources can be bought'
				return
			sim.trader.post_sells_to_ship(other, ship, m.bought, buyable, true)  # SellResource
			m.state = "returning"
			_sail_international(m)
		_:  # _returned_to_my_settlement
			for r in ship.inv.keys():  # _unload_all_resources
				sim.transfer_with(ship, sm.settlement, r, int(ship.inv[r]))
			_trade_done(m)


## report_success / report_failure: the ship is idle again.
func _trade_done(m: Dictionary) -> void:
	missions.erase(m)
	if ship_states.has(m.ship):
		ship_states[m.ship] = "idle"


# --- Trade ships in war (the port's; the fork's sail on until they are sunk) ---------------
# A trade ship that sees a hostile warship near the way ahead turns back to its nearest
# warehouse and waits until the way is clear. Waiting too long it gets desperate: Hard sends
# an idle warship along, Standard only sometimes, Easy and Very easy never: it sails alone and
# takes the risk. Below Hard they look around less often, so it is sometimes too late.

const TRADE_MISSIONS := ["domestic_trade", "special_domestic_trade", "international_trade"]
const GUARD_SIGHT := 30.0          # a hostile warship this near the ship ...
const GUARD_ROUTE := 18.0          # ... and this near its way ahead: back to port (its cannons reach 15)
const GUARD_AHEAD := 40            # path cells ahead that count as its way
const GUARD_CLEAR := 20.0          # none this near the way to the goal: it sails on
const GUARD_MIN_WAIT := 15 * 16    # ticks in port before it looks again
const GUARD_DESPERATE := 60 * 16   # ticks of waiting: it sails anyway
const GUARD_DESPERATE_LACKING := 30 * 16  # the same while the goal's houses lack goods
const GUARD_STANDARD_EVERY := 3    # below Hard only every 3rd AI tick
const GUARD_STANDARD_ESCORT := 4   # in 10: how often a desperate Standard sends an escort
const ESCORT_NEAR := 4.0


func _enemy_warships_near(at: Vector2, radius: float) -> Array:
	var out := []
	for s in sim.combat.warships_now():
		if s.get("removed", false) or sim.combat.max_range(s) <= 0 or not sim.combat.enemies(str(s.owner), str(player.id)):
			continue
		if sim.combat.pos(s).distance_to(at) <= radius:
			out.append(s)
	return out


## The hostile warships near the way ahead of a sailing ship (its next path cells).
func _threats_ahead(ship: Dictionary, seen: Array) -> Array:
	var out := []
	var path: Array = ship.get("walk_path", [])
	var from: int = int(ship.get("walk_i", 0))
	for e in seen:
		var at: Vector2 = sim.combat.pos(e)
		if at.distance_to(sim.combat.pos(ship)) <= GUARD_ROUTE:
			out.append(e)
			continue
		for i in range(from, mini(path.size(), from + GUARD_AHEAD), 2):
			if Vector2(path[i]).distance_to(at) <= GUARD_ROUTE:
				out.append(e)
				break
	return out


## No hostile warship near the straight way from a ship in port to its goal.
func _way_clear(here: Vector2, goal_at: Vector2) -> bool:
	for e in _enemy_warships_near(here, here.distance_to(goal_at) + GUARD_CLEAR):
		var at: Vector2 = sim.combat.pos(e)
		var t := 0.0
		var d := goal_at - here
		if d.length_squared() > 0.0:
			t = clampf((at - here).dot(d) / d.length_squared(), 0.0, 1.0)
		if (here + d * t).distance_to(at) <= GUARD_CLEAR:
			return false
	return true


## Where the mission sails now: the warehouse it is headed for (null: none).
func _mission_goal(m: Dictionary):
	if m.type == "international_trade":
		if m.state == "returning" or m.state == "to_mine":
			var own = settlement_manager_on(int(m.source))
			return null if own == null else own.warehouse()
		var st = sim.settlement_by_id(int(m.settlement))
		return null if st == null else _warehouse_of(st)
	var sm = settlement_manager_on(int(m.source if m.state == "to_source" else m.dest))
	return null if sm == null else sm.warehouse()


func guard_trade_ships() -> void:
	if difficulty.guards_now_and_then() and (sim.tick / TICK_INTERVAL) % GUARD_STANDARD_EVERY != 0:
		return
	if sim.combat.warships_now().is_empty() and not missions.any(func(m): return m.has("hide")):
		return  # (one that turned back sails again also when the last warship is gone)
	for m in missions.duplicate():
		if not missions.has(m):
			continue
		if m.type == "escort":
			_escort_tick(m)
			continue
		if not m.type in TRADE_MISSIONS:
			continue
		var ship = sim_ship(m.ship)
		if ship == null or ship.get("flight") != null or (sim.combat.is_warship(ship) and not m.has("hide")):
			continue  # (a warship turns back on its own: combat_manager._casual_combat)
		var here: Vector2 = sim.combat.pos(ship)
		if m.has("hide"):
			var waited: int = sim.tick - int(m.hide)
			if waited < GUARD_MIN_WAIT:
				continue
			var goal = _mission_goal(m)
			var clear := _enemy_warships_near(here, GUARD_CLEAR).is_empty() if goal == null \
				else _way_clear(here, Vector2(goal.origin))
			if clear:
				m.erase("hide")
				_sail(m)
			elif waited >= _desperate_after(m):
				m.erase("hide")
				m.brave = true  # this voyage it no longer turns back
				if difficulty.guards_home() and (not difficulty.guards_now_and_then()
						or (int(m.ship) + sim.tick / TICK_INTERVAL) % 10 < GUARD_STANDARD_ESCORT):
					_send_escort(ship)
				_sail(m)
			continue
		if m.get("brave", false) or not _has_mission_voyage(m, ship):
			continue
		var seen := _threats_ahead(ship, _enemy_warships_near(here, GUARD_SIGHT))
		if not seen.is_empty():
			_retreat(m, ship, seen)


## A trade ship nearly built stays on the slipway while hostile warships lie before the yard (some were
## sunk within a minute of their launch), but not for ever: a neighbour's may be at home there.
const YARD_HOLD := 5 * 60 * 16
const YARD_SIGHT := 20.0

func hold_new_ships() -> void:
	for b in boat_builders():
		var job = b.get("ship_job")
		if job == null or str(job.unit) != "HUKER_SHIP" or job.get("let_go", false):
			continue
		var held: bool = job.has("held")
		if not held and (job.get("paused", false) or not sim.shipyard.has_all_goods(job)):
			continue
		var watched := not _enemy_warships_near(Vector2(b.origin), YARD_SIGHT).is_empty()
		if not held and watched:
			job.held = sim.tick
			sim.shipyard.toggle_pause(b)
		elif held and (not watched or sim.tick - int(job.held) >= YARD_HOLD):
			job.erase("held")
			job.let_go = watched
			sim.shipyard.toggle_pause(b)


## A warship on a trade voyage or escorting turned back from stronger ones: its voyage waits
## at home as a trade ship's does (else it was sent on again at once and sailed to and fro
## under their guns until it sank); an escort's is over.
func warship_turned_back(ship: Dictionary) -> void:
	for m in missions.duplicate():
		if int(m.ship) != int(ship.id):
			continue
		if m.type == "escort":
			_trade_done(m)
		elif m.type in TRADE_MISSIONS:
			m.walk_id = int(ship.walk_id)
			m.hide = sim.tick


## Its voyage waited long enough and goes on past the enemy.
func sails_on(ship: Dictionary) -> bool:
	return missions.any(func(m): return int(m.ship) == int(ship.id) and m.get("brave", false) and not m.has("hide"))


func _desperate_after(m: Dictionary) -> int:
	if m.type != "international_trade":
		var dest = settlement_manager_on(int(m.dest))
		if dest != null and not dest.production.lacking_goods().is_empty():
			return GUARD_DESPERATE_LACKING
	return GUARD_DESPERATE


## Back to the nearest own warehouse not on the enemy's side, and wait there.
func _retreat(m: Dictionary, ship: Dictionary, seen: Array) -> void:
	var here: Vector2 = sim.combat.pos(ship)
	var homes := []
	for w in sim.warehouses(str(player.id)):
		var c := Vector2(w.origin)
		var safe := true
		for e in seen:
			if c.distance_to(sim.combat.pos(e)) < here.distance_to(sim.combat.pos(e)):
				safe = false
		homes.append([0 if safe else 1, here.distance_to(c), int(w.id), w])
	homes.sort_custom(func(a, b): return a[0] < b[0] or (a[0] == b[0] and (a[1] < b[1] or (a[1] == b[1] and a[2] < b[2]))))
	for h in homes:
		var path := _approach(ship, h[3].origin)
		if not path.is_empty() and sim.move_ship_path(ship, path, func(): pass):
			m.walk_id = int(ship.walk_id)
			m.hide = sim.tick
			if goal_trace.has("trade_guard"):
				print("trade guard min %.1f %s ship %s turns back (%s)" % [sim.tick / 960.0, player.id, ship.id, m.type])
			return


## An idle warship of ours (not in a fleet) sails along with the trade ship.
func _send_escort(ship: Dictionary) -> void:
	var best = null
	var ids: Array = ship_states.keys()
	ids.sort()
	for id in ids:
		if ship_states[id] != "idle":
			continue
		var w = sim_ship(id)
		if w == null or not sim.combat.is_warship(w) or combat_manager.in_fleet(w) or sim.combat.is_attacking(w):
			continue
		if best == null or sim.combat.pos(w).distance_to(sim.combat.pos(ship)) < sim.combat.pos(best).distance_to(sim.combat.pos(ship)):
			best = w
	if goal_trace.has("trade_guard"):
		var war := own_ships().filter(func(w): return sim.combat.is_warship(w))
		print("trade guard min %.1f %s ship %s desperate, escort %s (warships %d: in fleet %d, attacking %d, state %s)" % [
			sim.tick / 960.0, player.id, ship.id, "none" if best == null else str(best.id), war.size(),
			war.filter(func(w): return combat_manager.in_fleet(w)).size(),
			war.filter(func(w): return sim.combat.is_attacking(w)).size(),
			str(war.map(func(w): return ship_states.get(w.id, "?")))])
	if best == null:
		return
	var m := {"type": "escort", "ship": int(best.id), "guard": int(ship.id)}
	missions.append(m)
	ship_states[best.id] = "on_a_mission"
	_escort_tick(m)


## The escort keeps near the trade ship until its voyage ends (its guns fight on their own).
func _escort_tick(m: Dictionary) -> void:
	var w = sim_ship(m.ship)
	var guarded = sim_ship(m.guard)
	var on_way := false
	for t in missions:
		if t.type in TRADE_MISSIONS and int(t.ship) == int(m.guard):
			on_way = true
	if w == null or guarded == null or not on_way:
		if w != null and not sim.combat.is_attacking(w):
			sim.stop_ship(w)
		_trade_done(m)
		return
	if sim.combat.is_attacking(w):
		return
	var at: Vector2 = sim.combat.pos(guarded)
	if sim.combat.pos(w).distance_to(at) <= ESCORT_NEAR and w.action != "move":
		return
	if w.action == "move" and m.has("at") and Vector2(m.at[0], m.at[1]).distance_to(at) <= 2.0:
		return  # already on its way there
	m.at = [at.x, at.y]
	sim.move_ship_to(w, func(p: Vector2i) -> bool: return Vector2(p).distance_to(at) <= ESCORT_NEAR - 1, Callable(),
		sim.circle_bound(at, ESCORT_NEAR))


## ShipMission.cancel (the ship's remove listener): a lost ship fails its mission.
func _cancel_missions_of_lost_ships() -> void:
	for m in missions.duplicate():
		if sim_ship(m.ship) != null:
			continue
		match m.type:
			"domestic_trade", "special_domestic_trade", "international_trade", "escort":
				_trade_done(m)
			"prepare_foundation_ship":
				_prepare_done(m, false)
			_:
				_mission_failed(m)


# --- saving ------------------------------------------------------------------------------

## AIPlayer.request_ship
func request_ship() -> void:
	need_more_ships = true


# --- UnitBuilder ---------------------------------------------------------------------------

func boat_builders() -> Array:
	var out := []
	for sm in settlement_managers:
		out.append_array(sm.production.own_buildings("boatbuilder"))
	return out


## num_ships_being_built: the ships ordered at the boat builders (being built or queued).
func num_ships_being_built() -> int:
	var n := 0
	for b in boat_builders():
		n += Array(b.get("queue", [])).size() + (1 if b.get("ship_job") != null else 0)
	return n


## build_ship: a huker at the first boat builder (stranded: where its goods are).
func build_ship() -> void:
	var yard = rescue_yard()
	if yard == null:
		yard = boat_builders()[0]
	else:  # an order still waiting for gold elsewhere would take it from this one
		for b in boat_builders():
			var job = b.get("ship_job")
			if job != null and not is_same(b, yard) and int(job.remaining.get(sim.GOLD, 0)) > 0:
				sim.shipyard.cancel_current(b)
	sim.shipyard.order(yard, "HUKER_SHIP")


## The port's: settlements on two islands or more and no ship left. A new one needs sails, and when
## the weavers stand on the goods island and the yard in the village, no sails ever reached it
## (rouver seed 40: Very easy without a ship for an hour, its goods island full of beer and
## meat, its houses moving down for want of textile and liquor). Until it has a ship again it
## saves its gold for one, sells what was put aside for the other island and builds a second yard
## beside its weavers.
func stranded() -> bool:
	return settlement_managers.size() > 1 and own_ships().is_empty()


## Stranded: an idle yard in a settlement that has the goods for a huker or makes its cloth, or null.
func rescue_yard():
	if stranded():
		for b in boat_builders():
			if b.get("ship_job") == null and _has_ship_goods(sim.settlement_of(b)):
				return b
	return null


## The goods for a huker lie in this settlement. Cloth woven there counts too: the houses wear it
## as fast as it is made, and a yard beside the weaver gets its share, but the stores never hold
## enough to wait for (random map 84: 80 people and no ship for two hours beside free islands).
func _has_ship_goods(st: Dictionary) -> bool:
	for line in main.world.buildings["boatbuilder"].ship_lines:
		if line.unit == "HUKER_SHIP":
			return line.consumes.keys().all(func(r): return r == sim.GOLD or int(st.inventory.get(r, 0)) >= int(line.consumes[r]) \
				or (r == "3" and _weaves_cloth(st)))
	return false


func _weaves_cloth(st: Dictionary) -> bool:
	return settlement_managers.any(func(sm): return is_same(sm.settlement, st) and sm.production.production("3") > 0.0)


## The gold a stranded player saves: a huker's, and a yard's while none has the goods.
func rescue_gold() -> int:
	var d: Dictionary = main.world.buildings["boatbuilder"]
	var gold := 0
	for line in d.ship_lines:
		if line.unit == "HUKER_SHIP":
			gold = int(line.consumes.get(sim.GOLD, 0))
	return gold if rescue_yard() != null else gold + int(d.costs.get(sim.GOLD, 0))


## UnitBuilder.build_combat_ship: a frigate at the first boat builder.
func build_combat_ship() -> void:
	sim.shipyard.order(boat_builders()[0], "FRIGATE")


## num_combat_ships_being_built: the frigates ordered (being built or queued).
func num_combat_ships_being_built() -> int:
	var n := 0
	for b in boat_builders():
		n += Array(b.get("queue", [])).count("FRIGATE")
		var job = b.get("ship_job")
		if job != null and str(job.unit) == "FRIGATE":
			n += 1
	return n


func save_state() -> Dictionary:
	return {"player": player.id, "personality": personality, "rng": str(rng.state),
		"idle_rng": str(idle_rng.state), "ships": ship_states.duplicate(),
		"need_more_ships": need_more_ships, "need_feeder_island": need_feeder_island,
		"need_more_combat_ships": need_more_combat_ships,
		"islands": islands.values().map(func(lm): return lm.save_state()),
		"settlements": settlement_managers.map(func(sm): return sm.save_state()),
		"missions": missions.map(_save_mission), "strategy": strategy.save_state(),
		"combat": combat_manager.save_state(),
		"difficulty": difficulty.save_state(), "cleanup": cleanup.save_state(),
		"navy": navy_planner.save_state(),
		"expansions": settlement_expansions.map(func(e): return [e[0].x, e[0].y, e[1]])}


## Remember which movement belongs to the mission. Combat replaces the ship's
## walk ID even if the ship is still sailing when its attack ends.
func _move_mission(m: Dictionary, ship: Dictionary, path: Array) -> bool:
	if path.is_empty() or not sim.move_ship_path(ship, path, _arrival(m)):
		return false
	m.walk_id = int(ship.walk_id)
	return true


func _has_mission_voyage(m: Dictionary, ship: Dictionary) -> bool:
	return ship.has("target") and int(m.get("walk_id", -1)) == int(ship.get("walk_id", -2))


## Casual combat can replace a civilian voyage. After the attack or flight has
## ended, reissue an interrupted mission instead of leaving its ship busy forever.
func _resume_interrupted_missions() -> void:
	for m in missions.duplicate():
		var ship = sim_ship(m.ship)
		if ship == null or _has_mission_voyage(m, ship) or ship.get("flight") != null or sim.combat.is_attacking(ship):
			continue
		if m.type == "escort" or m.has("hide") or m.has("loading"):
			continue  # guard_trade_ships moves them on; a foundation ship loads at the warehouse
		if goal_trace.has("mission_recovery"):
			print("mission recovery min %.1f %s ship %s %s" % [sim.tick / 960.0, player.id, ship.id, m.type])
		_sail(m)


func _guard_state(m: Dictionary, e: Dictionary) -> void:
	if e.has("hide"):
		m.hide = int(e.hide)
	if e.get("brave", false):
		m.brave = true


## A mission and the voyage under way (the ship sails on exactly after loading).
func _save_mission(m: Dictionary) -> Dictionary:
	var e := {"type": m.type, "ship": m.ship}
	if m.type == "escort":
		e.guard = m.guard
		return e
	if m.has("hide"):
		e.hide = m.hide
	if m.get("brave", false):
		e.brave = true
	if m.type in ["domestic_trade", "special_domestic_trade"]:
		e.merge({"source": m.source, "dest": m.dest, "state": m.state})
	elif m.type == "international_trade":
		e.merge({"source": m.source, "settlement": m.settlement, "bought": m.bought, "sold": m.sold,
			"state": m.state})
	else:
		e.merge({"island": m.island, "coords": [m.coords.x, m.coords.y]})
		if m.get("feeder", false):
			e.feeder = true
		if m.has("since"):
			e.since = int(m.since)
		if m.has("tries"):
			e.tries = int(m.tries)
		if m.has("loading"):
			e.loading = true
	var ship = sim_ship(m.ship)
	if ship != null and _has_mission_voyage(m, ship):
		e.voyage = sim.save_voyage(ship)
	return e


## The arrival of a mission's voyage.
func _arrival(m: Dictionary) -> Callable:
	if m.has("hide"):
		return func(): pass  # in port, waiting (guard_trade_ships)
	match m.type:
		"domestic_trade", "special_domestic_trade":
			return func(): _reached_domestic(m)
		"international_trade":
			return func(): _reached_international(m)
		"prepare_foundation_ship":
			return func(): _reached_warehouse(m)
	return func(): _reached_destination_area(m)


## After loading: the saved voyage goes on; without one (older saves) the ship sails anew.
func _resume_mission(m: Dictionary, voyage) -> void:
	var ship = sim_ship(m.ship)
	if ship != null and (ship.get("flight") != null or sim.combat.is_attacking(ship)):
		return  # resume after the flight or attack
	if ship != null and voyage is Dictionary:
		sim.load_voyage(ship, voyage, _arrival(m))
		m.walk_id = int(ship.walk_id)
		return
	if m.has("hide"):
		return  # waiting in port (guard_trade_ships)
	_sail(m)


## A ship of ours fled from a warship and may go on: its mission sails on.
func _on_flight_over(ship: Dictionary) -> void:
	if str(ship.get("owner", "")) != str(player.id):
		return
	for m in missions:
		if int(m.ship) == int(ship.id):
			if m.type == "escort":
				return
			if m.has("hide"):  # back to port
				var seen := _enemy_warships_near(sim.combat.pos(ship), GUARD_CLEAR)
				m.erase("hide")
				_retreat(m, ship, seen)
				if not m.has("hide"):
					_sail(m)
				return
			_sail(m)
			return


func _sail(m: Dictionary) -> void:
	match m.type:
		"domestic_trade", "special_domestic_trade":
			_sail_domestic(m)
		"international_trade":
			_sail_international(m)
		"prepare_foundation_ship":
			_sail_to_prepare(m)
		_:
			_sail_to_warehouse_area(m)


## After the ships and buildings: the plans, and the missions under way sail on.
func load_state(d: Dictionary) -> void:
	rng.state = int(d.get("rng", rng.state))
	personality = str(d.get("personality", "default"))  # older saves knew only this one
	idle_rng.state = int(d.get("idle_rng", idle_rng.state))
	need_more_ships = bool(d.get("need_more_ships", false))
	need_feeder_island = bool(d.get("need_feeder_island", false))
	strategy.load_state(d.get("strategy", {}))
	need_more_combat_ships = bool(d.get("need_more_combat_ships", true))
	difficulty.load_state(d.get("difficulty", {}))
	cleanup.load_state(d.get("cleanup", {}))
	navy_planner.load_state(d.get("navy", {}))  # (older saves: it looks around again)
	settlement_expansions = d.get("expansions", []).map(func(e): return [Vector2i(int(e[0]), int(e[1])), int(e[2])])
	for id in d.get("ships", {}):
		ship_states[int(id)] = str(d.ships[id])
	for e in d.get("islands", []):
		var lm = LandManager.from_state(self, e)
		islands[lm.island] = lm
	for e in d.get("settlements", []):
		var lm = islands.get(int(e.island))
		if lm == null or lm.settlement == null:
			continue
		var sm = SettlementManager.new(self, lm, false)
		sm.load_state(e)
		settlement_managers.append(sm)
		if not d.has("idle_rng"):
			sm.production.resume_other_buildings()
	for e in d.get("missions", []):
		if str(e.type) == "escort":
			missions.append({"type": "escort", "ship": int(e.ship), "guard": int(e.guard)})
			continue
		if str(e.type) in ["domestic_trade", "special_domestic_trade"]:
			var t := {"type": str(e.type), "ship": int(e.ship), "source": int(e.source),
				"dest": int(e.dest), "state": str(e.state)}
			_guard_state(t, e)
			missions.append(t)
			_resume_mission(t, e.get("voyage"))
			continue
		if str(e.type) == "international_trade":
			var it := {"type": "international_trade", "ship": int(e.ship), "source": int(e.source),
				"settlement": int(e.settlement), "bought": str(e.bought), "sold": str(e.sold),
				"state": str(e.state)}
			_guard_state(it, e)
			missions.append(it)
			_resume_mission(it, e.get("voyage"))
			continue
		var m := {"type": str(e.type), "ship": int(e.ship), "island": int(e.island),
			"coords": Vector2i(int(e.coords[0]), int(e.coords[1]))}
		if e.get("feeder", false):
			m.feeder = true
		if e.has("since"):
			m.since = int(e.since)
		if e.has("tries"):
			m.tries = int(e.tries)
		missions.append(m)
		if e.get("loading", false):
			_wait_loading(m)  # it lies at the warehouse: it loads again
			continue
		_resume_mission(m, e.get("voyage"))
	combat_manager.load_state(d.get("combat", {}))
