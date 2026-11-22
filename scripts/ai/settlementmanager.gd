extends RefCounted
## SettlementManager (horizons/ai/aiplayer/settlementmanager.py) of one AI settlement: its
## land, village builder and production builder, its goals, taxes and upgrade rights.
## Goals ported so far: CommunityGoal (the main squares of the plan) and TentGoal; the
## production chains come next.

const VillageBuilder := preload("res://scripts/ai/villagebuilder.gd")
const ProductionBuilder := preload("res://scripts/ai/productionbuilder.gd")
const Production := preload("res://scripts/ai/production.gd")

# personality/default.py SettlementManager: taxes and upgrade rights of a new settlement
const INITIAL_TAXES := [0.5, 0.8, 0.8, 0.8, 0.8]        # sailors, pioneers, settlers, citizens, merchants
const INITIAL_UPGRADES := [false, false, false, false]
# goals: [name, default_priority, residences_required, min_tier]
const COMMUNITY_GOAL := ["CommunityGoal", 900, 0, 0]
const TENT_GOAL := ["TentGoal", 480, 0, 0]

var ai
var land_manager
var settlement: Dictionary
var village_builder
var production_builder
var production  # the production goals (production.gd)
var need_materials := false


func _init(owner_ai, lm, create := true) -> void:
	ai = owner_ai
	land_manager = lm
	settlement = lm.settlement
	# the village first: the land it does not use goes to production
	village_builder = VillageBuilder.new(self, create)
	production_builder = ProductionBuilder.new(self, create)
	production = Production.new(self)
	if create and not lm.feeder_island:
		_set_taxes_and_permissions(INITIAL_TAXES, INITIAL_UPGRADES)


func warehouse():
	return ai._warehouse_of(settlement)


func in_settlement(c: Vector2i) -> bool:
	return is_same(ai.sim.settlement_at(c), settlement)


func _set_taxes_and_permissions(taxes: Array, upgrades: Array) -> void:
	for level in settlement.tax.size():
		if level < taxes.size():
			ai.sim.set_tax(settlement, level, float(taxes[level]))
	for level in mini(upgrades.size(), settlement.perms.size()):
		ai.sim.set_upgrade_permission(settlement, level, bool(upgrades[level]))


func count_buildings(kind: String) -> int:
	return ai.sim.buildings.filter(func(b): return b.kind == kind and is_same(ai.sim.settlement_of(b), settlement)).size()


## Entities.buildings[...].have_resources: the settlement's goods and the owner's gold.
func have_resources(kind: String) -> bool:
	var costs: Dictionary = ai.main.world.trail_costs if kind == "trail" else ai.main.world.buildings[kind].costs
	return ai.sim.can_afford(costs, 1, settlement)


## BasicBuilder.execute: pay and place (rotation 45, as orientation 0).
func build(kind: String, origin: Vector2i) -> bool:
	if not ai.main.can_build(kind, origin, 45, true, ai.player.id):
		return false
	ai.sim.pay(ai.main.world.buildings[kind].costs, settlement)
	ai.main._place(kind, origin, 45, "", ai.player.id)
	return true


func build_road(c: Vector2i) -> bool:
	if ai.main.roads.has(c) or not in_settlement(c) or not ai.main._road_ok(c):
		return false
	ai.sim.pay(ai.main.world.trail_costs, settlement)
	ai.main._place_road(c)
	return true


## The goals that may run, each [priority, sequence, settlement manager, name].
func add_goals(goals: Array) -> void:
	var tents := count_buildings("tent")
	production.add_goals(goals, tents)
	for g in [COMMUNITY_GOAL, TENT_GOAL]:
		if int(ai.player.settler_level) < int(g[3]) or int(g[2]) > tents:
			continue  # Goal.can_be_activated
		if g[0] == "CommunityGoal" and not village_builder.village_building_missing("main_square"):
			continue
		if g[0] == "TentGoal" and village_builder.tent_queue.is_empty():
			continue
		goals.append([int(g[1]), goals.size(), self, str(g[0])])


## Goal.execute -> a GOAL_RESULT name (skip, block_settlement, block_all).
func execute_goal(name: String) -> String:
	var result := "skip"
	match name:
		"CommunityGoal":
			result = village_builder.build_village_building("main_square")
		"TentGoal":
			result = village_builder.build_tent()
		"BoardsGoal", "FoodGoal", "SignalFireGoal":
			result = production.execute(name)
	match result:  # Goal._translate_build_result
		"ok":
			return "block_all"
		"need_resources":
			return "block_settlement"
	return "skip"


func tick(goals: Array) -> void:
	need_materials = false
	add_goals(goals)


func save_state() -> Dictionary:
	return {"island": land_manager.island, "village": village_builder.save_state(),
		"production": production_builder.save_state()}


func load_state(d: Dictionary) -> void:
	village_builder.load_state(d.get("village", {}))
	production_builder.load_state(d.get("production", {}))
