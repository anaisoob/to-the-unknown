extends RefCounted
## SettlementManager (horizons/ai/aiplayer/settlementmanager.py) of one AI settlement: its
## land, village builder and production builder, its goals, taxes and upgrade rights.
## Village goals here: CommunityGoal, FaithGoal, EducationGoal, TentGoal, FireStationGoal,
## DoctorGoal, HygieneGoal (the port's own: the merchants' public bath); the production chains' goals are in production.gd.

const Geom := preload("res://scripts/ai/geom.gd")
const VillageBuilder := preload("res://scripts/ai/villagebuilder.gd")
const ProductionBuilder := preload("res://scripts/ai/productionbuilder.gd")
const Production := preload("res://scripts/ai/production.gd")
const ResourceManager := preload("res://scripts/ai/resourcemanager.gd")
const TradeManager := preload("res://scripts/ai/trademanager.gd")

# personality/default.py SettlementManager: taxes (sailors, pioneers, settlers, citizens,
# merchants) and upgrade rights (sailors .. merchants) by the settlement's state; the fork
# never let its citizens move up (they were the highest tier then): here they may, in "final"
const INITIAL_TAXES := [0.5, 0.8, 0.8, 0.8, 0.8]
const INITIAL_UPGRADES := [false, false, false, false, false]
const TAX_PREFIXES := {
	"early": [[0.9, 0.8, 0.8, 0.8, 0.8], [false, false, false, false, false]],
	"no_school": [[0.9, 0.8, 0.8, 0.8, 0.8], [true, true, false, false, false]],
	"school": [[0.9, 1.0, 0.8, 0.8, 0.8], [false, false, false, false, false]],
	"final": [[0.9, 1.0, 1.0, 0.8, 0.8], [true, true, true, true, false]],
}
# goals: [name, default_priority, residences_required, min_tier]
const COMMUNITY_GOAL := ["CommunityGoal", 900, 0, 0]
const FAITH_GOAL := ["FaithGoal", 700, 10, 0]
const EDUCATION_GOAL := ["EducationGoal", 300, 10, 1]
const TENT_GOAL := ["TentGoal", 480, 0, 0]
const FIRE_STATION_GOAL := ["FireStationGoal", 690, 5, 1]
const DOCTOR_GOAL := ["DoctorGoal", 650, 5, 2]
const HYGIENE_GOAL := ["HygieneGoal", 600, 10, 4]  # the bath comes with the merchants
const TRADING_SHIP_GOAL := ["TradingShipGoal", 550, 0, 0]
const COMBAT_SHIP_GOAL := ["CombatShipGoal", 560, 0, 0]  # alarm_priority 1000 (NavyPlanner)
const COMBAT_SHIP_ALARM_PRIORITY := 1000
const FOUND_FEEDER_ISLAND_GOAL := ["FoundFeederIslandGoal", 650, 16, 0]
# FoundFeederIslandGoal: a feeder island is needed below this many free 3x3 squares in
# the settlement, and a feeder island with fewer is no longer of use
const FEEDER_ISLAND_REQUIREMENT_CUTOFF := 30
const USABLE_FEEDER_ISLAND_CUTOFF := 30
const NO_FARM_ROOM_TICKS := 10 * 60 * 16  # how long a farm without room keeps asking for a feeder island
const PRODUCTION_LEVEL_MULTIPLIER := 1.1
const NEW_SETTLEMENT_SETTLER_RATIO := 0.5
# AbstractFireStation / AbstractDoctor: build one once this share of its tents is built
const FIRE_STATION_FRACTION := 0.4
const DOCTOR_FRACTION := 0.4

var tools_held := false  # the goal of now lacks only tools that are kept for something else (difficulty.can_spend_tools)
var ai
var land_manager
var settlement: Dictionary
var village_builder
var production_builder
var production  # the production goals (production.gd)
var resource_manager
var trade_manager
var need_materials := false
var founded_tick := 0  # when the AI took this settlement (saved; an older save: long ago)
var last_build_tick := 0  # the last building it placed (build); saved, an older save: the load
var tool_chain_stuck_since := -1  # since when a building of the tool chain has had no spot (production ToolsGoal)
var field_replaced_tick := -1000000  # production._replace_surplus_field (the port's)
var no_farm_room_tick := -1000000  # production.build_farm found no room for a farm (the port's)


func _init(owner_ai, lm, create := true) -> void:
	ai = owner_ai
	land_manager = lm
	founded_tick = int(ai.sim.tick)
	last_build_tick = int(ai.sim.tick)
	settlement = lm.settlement
	# the village first: the land it does not use goes to production
	village_builder = VillageBuilder.new(self, create)
	resource_manager = ResourceManager.new(self)
	trade_manager = TradeManager.new(self)
	production_builder = ProductionBuilder.new(self, create)
	production = Production.new(self)
	if create and not lm.feeder_island:
		_set_taxes_and_permissions(INITIAL_TAXES, INITIAL_UPGRADES)


## handle_lost_area: another player took tiles it planned with: the lost area leaves the
## village, production and road areas; village sections whose main square is no longer
## possible go, as do the planned buildings and fields that are no longer possible (the
## village's unused space goes to production).
func handle_lost_area(coords_list: Array) -> void:
	land_manager.handle_lost_area(coords_list)
	village_builder.handle_lost_area(coords_list)
	production_builder.handle_lost_area(coords_list)
	production_builder.handle_new_area()


## Called when a building of the settlement goes (it still stands during the call).
func remove_building(b: Dictionary) -> void:
	if b.kind in ["tree", "ruin", "rubble", "ambient", "mountain"] or b.kind.ends_with("deposit"):
		return  # buildable_upon
	if village_builder.plan.has(b.origin):
		village_builder.remove_building(b)
	else:
		production_builder.remove_building(b)


func warehouse():
	return ai._warehouse_of(settlement)


func in_settlement(c: Vector2i) -> bool:
	return is_same(ai.sim.settlement_at(c), settlement)


func _set_taxes_and_permissions(taxes: Array, upgrades: Array) -> void:
	for level in settlement.tax.size():
		if level < taxes.size() and absf(float(settlement.tax[level]) - float(taxes[level])) > 1e-9:
			ai.sim.set_tax(settlement, level, float(taxes[level]))
	for level in mini(upgrades.size(), settlement.perms.size()):
		var allowed: bool = bool(upgrades[level]) and (ai.difficulty == null or ai.difficulty.may_upgrade(level))
		if bool(settlement.perms[level]) != allowed:
			ai.sim.set_upgrade_permission(settlement, level, allowed)


func _set_taxes_and_permissions_prefix(prefix: String) -> void:
	_set_taxes_and_permissions(TAX_PREFIXES[prefix][0], TAX_PREFIXES[prefix][1])


## refresh_taxes_and_upgrade_permissions: the first sailors upgrade one by one, then
## pioneers while there are bricks but no school, then everybody (or not while the
## settlement lacks building material).
func refresh_taxes_and_upgrade_permissions() -> void:
	for level in settlement.perms.size():  # what it was allowed before it was slowed down
		if bool(settlement.perms[level]) and not ai.difficulty.may_upgrade(level):
			ai.sim.set_upgrade_permission(settlement, level, false)
	if int(ai.player.settler_level) == 0:
		if _manual_upgrade(0, 1):
			_set_taxes_and_permissions_prefix("early")
	elif count_buildings("villageschool") == 0:
		# (the fork's: only while bricks are made; a village without clay let its first
		# sailors rise and then none: r37 seed 37, Hard's 45 sailors and 3 pioneers all game)
		var free_boards := int(settlement.inventory.get("4", 0)) - int(ai.main.world.buildings.villageschool.costs.get("4", 0))
		free_boards /= 2
		if free_boards > 0:
			_manual_upgrade(0, free_boards)
		_set_taxes_and_permissions_prefix("no_school")
	elif count_buildings("villageschool") > 0:
		if need_materials:
			_set_taxes_and_permissions_prefix("school")
		else:
			if not ai.difficulty.eases_taxes():
				_set_taxes_and_permissions_prefix("final")
			else:
				_set_taxes_and_permissions(_eased_taxes(TAX_PREFIXES["final"][0]), TAX_PREFIXES["final"][1])


# the port's: at the fork's full tax a settler house gains about as much happiness from its
# goods as the tax takes (its lines slow down as it fills), so it hardly ever passes the
# level-up mark (seed 9: 19 settler houses stuck at 45-65 for 40 minutes, all needs met, the
# citizens waiting for 25 houses at their tier). While most houses of a tier that may rise
# lack only happiness, that tier pays EASED_TAX.
const EASED_TAX := 0.6
const EASE_SHARE := 0.5


func _eased_taxes(taxes: Array) -> Array:
	var out := taxes.duplicate()
	var sim = ai.sim
	var count := {}
	var unhappy := {}
	var mark: float = sim._balance("happiness_level_up_requirement")
	for b in sim.of_kind("tent"):
		if not is_same(sim.settlement_of(b), settlement) or int(b.level) >= sim.level_max \
				or not bool(settlement.perms[b.level]):
			continue
		count[b.level] = int(count.get(b.level, 0)) + 1
		if sim.happiness(b) <= mark and sim.needs_met(b) and b.inhabitants >= sim.inhabitants_min(b):
			unhappy[b.level] = int(unhappy.get(b.level, 0)) + 1
	for level in count:
		if level < out.size() and int(unhappy.get(level, 0)) >= EASE_SHARE * int(count[level]):
			out[level] = minf(float(out[level]), EASED_TAX)
	return out


## _manual_upgrade: let houses of the tier that want to upgrade (their material wanted:
## "extra") do so, up to limit at a time. True if a new one got the right.
func _manual_upgrade(level: int, limit: int) -> bool:
	if not ai.difficulty.may_upgrade(level):
		return false
	var sim = ai.sim
	var st: Dictionary = settlement
	var houses: Array = sim.of_kind("tent").filter(func(b): return int(b.level) == level and b.has("extra") and is_same(sim.settlement_of(b), st))
	var upgrading := 0
	for b in houses:
		if settlement.perms[level] or b.get("manual_upgrade", false):
			upgrading += 1
			if upgrading >= limit:
				return false
	var any := false
	for b in houses:
		if not (settlement.perms[level] or b.get("manual_upgrade", false)):
			ai.sim.allow_house_upgrade(b)
			upgrading += 1
			any = true
			if upgrading >= limit:
				return true
	return any


## can_provide_resources: the village is complete (no tents left to build) and more than
## half of its houses are settlers' or better: it may supply a new settlement.
func can_provide_resources() -> bool:
	if not ai.has_clay():
		return true  # the port's: without clay no bricks, no settlers: a village with clay first
	if not village_builder.tent_queue.is_empty():
		return false
	var tents: Array = production.own_buildings("tent")
	var next_tier := int(ai.player.settler_level) + 1
	# A finished village cannot reach a tier requiring more houses than the whole
	# player has room for. The founder must add another village, even at early tiers.
	if next_tier < ai.sim.tier_houses.size() \
			and ai.sim.houses_from(str(ai.player.id), 0) < int(ai.sim.tier_houses[next_tier]):
		return true
	# the port's: a village with no room to grow, while the player has fewer houses than a
	# later tier needs, wants the next village now, before a feeder island (ffr seed 40: Easy
	# and Very easy on a middle-sized island, 17 houses, founded a feeder island first, spent
	# their gold on it and stayed under the citizens' 25 houses all game)
	if village_builder.grown_out and ai.sim.houses_from(str(ai.player.id), 0) < int(ai.sim.tier_houses.max()):
		return true
	var settlers := tents.filter(func(b): return int(b.level) >= 2).size()
	return settlers > tents.size() * NEW_SETTLEMENT_SETTLER_RATIO


func count_buildings(kind: String) -> int:
	return production.own_buildings(kind).size()  # kept per tick


## Entities.buildings[...].have_resources: the settlement's goods and the owner's gold.
func have_resources(kind: String) -> bool:
	var costs: Dictionary = ai.main.world.trail_costs if kind == "trail" else ai.main.world.buildings[kind].costs
	return ai.difficulty.can_spend_tools(self, kind, int(costs.get(ai.TOOLS, 0))) \
		and ai.sim.can_afford(costs, 1, settlement)


## Mine.get_loading_area: three tiles of one side, by its rotation; else the rectangle.
func loading_area(kind: String, r: Rect2i, rot: int) -> Rect2i:
	if kind != "mine":
		return r
	match rot:
		45:
			return Rect2i(r.position + Vector2i(0, 1), Vector2i(1, 3))
		135:
			return Rect2i(r.position + Vector2i(1, r.size.y - 1), Vector2i(3, 1))
		225:
			return Rect2i(r.position + Vector2i(r.size.x - 1, 1), Vector2i(1, 3))
	return Rect2i(r.position + Vector2i(1, 0), Vector2i(3, 1))


# BasicBuilder: these face as the place says (the sea, the mountain), the others at random
const ROTATIONS := [45, 135, 225, 315]
const NON_ROTATABLE := ["fisherman", "boatbuilder", "mine", "saltponds"]


## BasicBuilder.execute: pay and place. A square building any way round, others one of the
## two their orientation (0: 45 and 225, 1: 135 and 315) allows.
func build(kind: String, origin: Vector2i, orientation := 0) -> bool:
	if not ai.main.can_build(kind, origin, ROTATIONS[orientation], true, ai.player.id):
		return false
	var rot: int
	var size: Array = ai.main.world.buildings[kind].size
	if kind in NON_ROTATABLE:
		rot = ai.main.placing_rotation(kind, origin, 45)
	elif int(size[0]) == int(size[1]):
		rot = ROTATIONS[ai.main.view_rng.randi_range(0, 3)]
	else:
		rot = ROTATIONS[orientation + 2 * ai.main.view_rng.randi_range(0, 1)]
	ai.sim.pay(ai.main.world.buildings[kind].costs, settlement)
	ai.main._place(kind, origin, rot, "", ai.player.id)
	last_build_tick = int(ai.sim.tick)
	return true


func build_road(c: Vector2i) -> bool:
	if ai.main.roads.has(c) or not in_settlement(c) or not ai.main._road_ok(c):
		return false
	ai.sim.pay(ai.main.world.trail_costs, settlement)
	ai.main._place_road(c)
	return true


## get_ideal_production_level: what this settlement should make of a good - the needs
## of all the player's settlements, less what the others make and export themselves.
func ideal_production_level(res: String) -> float:
	var total := 0.0
	for o in ai.settlement_managers:
		total += o.production.requirement(res) * PRODUCTION_LEVEL_MULTIPLIER
		if not is_same(o, self):
			total -= o.production.production(res) + o.resource_manager.get_total_export(res) \
				- o.trade_manager.get_total_import(res)
	return maxf(0.0, total)


## FoundFeederIslandGoal: the settlement runs out of room, no feeder island with room
## yet, and an island for one exists.
func _need_feeder_island() -> bool:
	if short_of_farm_room():  # the port's: free squares, but none fits a farm
		return true
	return _no_squares_left()


## Lately no farm fitted (production.build_farm).
func short_of_farm_room() -> bool:
	return ai.sim.tick - no_farm_room_tick < NO_FARM_ROOM_TICKS


func _no_squares_left() -> bool:
	return int(production.count_available_squares(3, FEEDER_ISLAND_REQUIREMENT_CUTOFF)[1]) < FEEDER_ISLAND_REQUIREMENT_CUTOFF


func _have_feeder_island() -> bool:
	for o in ai.settlement_managers:
		if o.land_manager.feeder_island and int(o.production.count_available_squares(3,
				USABLE_FEEDER_ISLAND_CUTOFF)[1]) >= USABLE_FEEDER_ISLAND_CUTOFF:
			return true
	return false


## The goals that may run, each [priority, sequence, settlement manager, name].
func add_goals(goals: Array) -> void:
	var tents := count_buildings("tent")
	production.add_goals(goals, tents)
	# feeder islands have no village
	var village := [] if land_manager.feeder_island else [COMMUNITY_GOAL, FAITH_GOAL, EDUCATION_GOAL, TENT_GOAL,
		TRADING_SHIP_GOAL, COMBAT_SHIP_GOAL, FOUND_FEEDER_ISLAND_GOAL, FIRE_STATION_GOAL, DOCTOR_GOAL,
		HYGIENE_GOAL]
	# the port's: a village that has all the houses it will get (none left to build, no room
	# to grow) takes its services with fewer houses than the goals ask (fight-for-res seed 37:
	# Standard's village had room for 7 tents, the pavilion waits for 10, and it stayed at
	# the Sailors with 21000 gold for the whole game)
	var full: bool = village_builder.tent_queue.is_empty() and village_builder.grown_out
	for g in village:
		var min_tents := 1 if g[0] == "FaithGoal" and ai.difficulty.bootstrapping_tools(self) else int(g[2])
		if full and tents > 0:
			min_tents = mini(min_tents, tents)
		if int(ai.player.settler_level) < int(g[3]) or min_tents > tents:
			continue  # Goal.can_be_activated
		if g[0] == "CommunityGoal" and not village_builder.village_building_missing("main_square"):
			continue
		if g[0] == "FaithGoal" and not village_builder.village_building_missing("pavilion"):
			continue
		if g[0] == "EducationGoal" and (production.production("7") <= 0.0
				or not village_builder.village_building_missing("village_school")):
			continue
		if g[0] == "HygieneGoal" and not village_builder.village_building_missing("public_bath"):
			continue
		if g[0] == "TentGoal" and village_builder.tent_queue.is_empty() \
				and not village_builder.try_grow():
			continue
		if g[0] == "TradingShipGoal" and (ai.boat_builders().is_empty() or not ai.need_more_ships
				or not ai.may_order_trade_ship()
				or (ai.num_ships_being_built() > 0 and ai.rescue_yard() == null) or ai.navy_planner.blockaded()
				or not ai.difficulty.may_order_ship("HUKER_SHIP")):
			continue
		if g[0] == "CombatShipGoal" and (ai.boat_builders().is_empty() or not ai.need_more_combat_ships
				or ai.num_ships_being_built() > 0 or not _has_cannons() or not ai.difficulty.may_order_ship("FRIGATE")):
			continue
		if g[0] == "FoundFeederIslandGoal" and (not _need_feeder_island() or _have_feeder_island()
				or not ai.can_found_feeder_island()):
			continue
		if g[0] in ["FireStationGoal", "DoctorGoal"] and (production.production("7") <= 0.0
				or _service_locations(_service_purpose(g[0])).is_empty()):
			continue
		var priority := int(g[1])
		if g[0] == "CombatShipGoal" and ai.navy_planner.alarmed():
			priority = COMBAT_SHIP_ALARM_PRIORITY
		goals.append([priority, goals.size(), self, str(g[0])])


## CombatShipGoal._has_cannons: the boat builder's settlement has a frigate's cannons.
func _has_cannons() -> bool:
	var b: Dictionary = ai.boat_builders()[0]
	return int(ai.sim.settlement_of(b).inventory.get("40", 0)) >= ai.FRIGATE_CANNONS


## Goal.execute -> a GOAL_RESULT name (skip, block_settlement, block_all).
func execute_goal(name: String) -> String:
	var result := "skip"
	tools_held = false
	match name:
		"CommunityGoal":
			result = village_builder.build_village_building("main_square")
		"FaithGoal":
			result = village_builder.build_village_building("pavilion")
		"EducationGoal":
			result = village_builder.build_village_building("village_school")
		"HygieneGoal":
			result = village_builder.build_village_building("public_bath")
		"TentGoal":
			result = village_builder.build_tent()
		"FireStationGoal", "DoctorGoal":
			result = _build_service(_service_purpose(name))
		"TradingShipGoal":  # execute returns nothing: like a build, it ends the tick
			ai.build_ship()
			result = "ok"
		"CombatShipGoal":
			ai.build_combat_ship()
			result = "ok"
		"FoundFeederIslandGoal":  # the founder looks for a feeder island, the village waits
			# (deferred below Hard while the AI has few houses: then it holds nothing back)
			if not ai.difficulty.defers_feeder():
				ai.found_feeder_island()
			# the port's: asked only because no farm fits, the village goes on growing meanwhile
			result = "need_resources" if not ai.difficulty.feeder_first() and _no_squares_left() \
					and not ai.difficulty.defers_feeder() else "skip"
		"BoardsGoal", "FoodGoal", "MeatGoal", "SignalFireGoal", "BricksGoal", "ClayDepositCoverageGoal", "TextileGoal", "GetTogetherGoal", "SaltGoal", "TobaccoProductsGoal", "BeerGoal",\
				"ToolsGoal", "CannonGoal", "CoastalTowerGoal", "MountainCoverageGoal", "StoneDepositCoverageGoal", "BoatBuilderGoal",\
				"EnlargeCollectorAreaGoal", "ImproveCollectorCoverageGoal", "StorageSpaceGoal", "FeederFoodGoal",\
				"FeederTextileGoal", "FeederLiquorGoal", "FeederSaltGoal", "FeederTobaccoProductsGoal", "FeederBeerGoal",\
				"BreadGoal", "FeederMeatGoal", "FeederBreadGoal", "CandlesGoal":
			result = production.execute(name)
	if ai.goal_trace.has(name):
		print("goaltrace min %.1f %s sm%d %s -> %s" % [ai.sim.tick / 960.0, ai.player.id, ai.settlement_managers.find(self), name, result])
	match result:  # Goal._translate_build_result
		"ok":
			return "block_all"
		"need_resources":  # (not for tools kept for something else: the other goals go on)
			return "skip" if tools_held else "block_settlement"
	return "skip"


static func _service_purpose(goal: String) -> String:
	return "fire_station" if goal == "FireStationGoal" else "doctor"


## AbstractFireStation/AbstractDoctor.iter_potential_locations: the spots the village plan
## keeps for them (sections reached) where they can stand now.
func _service_locations(purpose: String) -> Array:
	var kind: String = village_builder.KIND[purpose]
	var out := []
	for c in village_builder.special_building_assignments.get(purpose, {}):
		if not village_builder.plan.has(c) or int(village_builder.plan[c][1]) > village_builder.current_section:
			continue
		var inside := true
		for c2 in Geom.cells(Rect2i(c, village_builder.size_of(purpose))):
			if not in_settlement(c2):
				inside = false
				break
		if inside and ai.main.can_build(kind, c, 45, false, ai.player.id):
			out.append(c)
	return out


## FireStationEvaluator/DoctorEvaluator and AbstractBuilding.build: the spot with the most
## of its planned tents built (at least the fraction), no road needed.
func _build_service(purpose: String) -> String:
	var kind: String = village_builder.KIND[purpose]
	if not have_resources(kind):
		return "need_resources"
	var fraction := FIRE_STATION_FRACTION if purpose == "fire_station" else DOCTOR_FRACTION
	var options := []
	for c in _service_locations(purpose):
		var assigned: Array = village_builder.special_building_assignments[purpose][c]
		var not_serviced := 0
		for r in assigned:
			if village_builder.plan.has(r) and village_builder.plan[r][0] == "residence":
				not_serviced += 1
		if not_serviced <= 0 or not_serviced < assigned.size() * fraction:
			continue
		options.append([not_serviced, options.size(), c])
	# sorted(..., reverse=True) keeps equal values in their order
	options.sort_custom(func(a, b): return a[0] > b[0] or (a[0] == b[0] and a[1] < b[1]))
	for o in options:
		if build(kind, o[2]):
			return "ok"
		return "unknown_error"
	return "impossible"


## tick (general settlement): _start_general_tick, the goals' update, _end_general_tick;
## a feeder island has no imports: it gives its spare production to the others.
func tick(goals: Array) -> void:
	need_materials = false
	var t0 := Time.get_ticks_usec()
	if land_manager.feeder_island:
		production.manage_production()  # _start_feeder_tick
		resource_manager.refresh()
		ai._measure("manage production", t0)
		add_goals(goals)
		t0 = Time.get_ticks_usec()
		resource_manager.replay_deep_low_priority_requests()  # _end_feeder_tick
		resource_manager.record_expected_exportable_production(ai.TICK_INTERVAL)
		resource_manager.manager_buysell()
		resource_manager.finish_tick()
		ai._measure("end tick", t0)
		return
	production.manage_production()  # _start_general_tick
	trade_manager.refresh()
	resource_manager.refresh()
	ai._measure("manage production", t0)
	add_goals(goals)
	t0 = Time.get_ticks_usec()
	trade_manager.finalize_requests()  # _end_general_tick
	trade_manager.organize_shipping()
	resource_manager.record_expected_exportable_production(ai.TICK_INTERVAL)
	resource_manager.manager_buysell()
	resource_manager.finish_tick()
	ai._measure("end tick", t0)


## The settlement's storage as a building for sim.free_space (its common inventory).
func settlement_storage() -> Dictionary:
	return warehouse()


func save_state() -> Dictionary:
	return {"island": land_manager.island, "village": village_builder.save_state(),
		"production": production_builder.save_state(), "resources": resource_manager.save_state(),
		"trade": trade_manager.save_state(), "no_farm_room": no_farm_room_tick,
		"field_replaced": field_replaced_tick, "founded": founded_tick,
		"tool_chain_stuck": tool_chain_stuck_since, "last_build": last_build_tick}


func load_state(d: Dictionary) -> void:
	village_builder.load_state(d.get("village", {}))
	production_builder.load_state(d.get("production", {}))
	resource_manager.load_state(d.get("resources", {}))
	trade_manager.load_state(d.get("trade", {}))
	no_farm_room_tick = int(d.get("no_farm_room", -1000000))
	field_replaced_tick = int(d.get("field_replaced", -1000000))
	founded_tick = int(d.get("founded", -1000000))
	tool_chain_stuck_since = int(d.get("tool_chain_stuck", -1))
	last_build_tick = int(d.get("last_build", ai.sim.tick))
