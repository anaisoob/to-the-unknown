extends RefCounted
## SettlementManager (horizons/ai/aiplayer/settlementmanager.py) of one AI settlement: its
## land, village builder and production builder, its goals, taxes and upgrade rights.
## Goals ported so far: CommunityGoal (the main squares of the plan) and TentGoal; the
## production chains come next.

const VillageBuilder := preload("res://scripts/ai/villagebuilder.gd")
const ProductionBuilder := preload("res://scripts/ai/productionbuilder.gd")
const Production := preload("res://scripts/ai/production.gd")
const ResourceManager := preload("res://scripts/ai/resourcemanager.gd")

# personality/default.py SettlementManager: taxes (sailors, pioneers, settlers, citizens,
# merchants) and upgrade rights (sailors .. citizens) by the settlement's state
const INITIAL_TAXES := [0.5, 0.8, 0.8, 0.8, 0.8]
const INITIAL_UPGRADES := [false, false, false, false]
const TAX_PREFIXES := {
	"early": [[0.9, 0.8, 0.8, 0.8, 0.8], [false, false, false, false]],
	"no_school": [[0.9, 0.8, 0.8, 0.8, 0.8], [true, true, false, false]],
	"school": [[0.9, 1.0, 0.8, 0.8, 0.8], [false, false, false, false]],
	"final": [[0.9, 1.0, 1.0, 0.8, 0.8], [true, true, true, false]],
}
# goals: [name, default_priority, residences_required, min_tier]
const COMMUNITY_GOAL := ["CommunityGoal", 900, 0, 0]
const FAITH_GOAL := ["FaithGoal", 700, 10, 0]
const EDUCATION_GOAL := ["EducationGoal", 300, 10, 1]
const TENT_GOAL := ["TentGoal", 480, 0, 0]

var ai
var land_manager
var settlement: Dictionary
var village_builder
var production_builder
var production  # the production goals (production.gd)
var resource_manager
var need_materials := false


func _init(owner_ai, lm, create := true) -> void:
	ai = owner_ai
	land_manager = lm
	settlement = lm.settlement
	# the village first: the land it does not use goes to production
	village_builder = VillageBuilder.new(self, create)
	production_builder = ProductionBuilder.new(self, create)
	production = Production.new(self)
	resource_manager = ResourceManager.new(self)
	if create and not lm.feeder_island:
		_set_taxes_and_permissions(INITIAL_TAXES, INITIAL_UPGRADES)


func warehouse():
	return ai._warehouse_of(settlement)


func in_settlement(c: Vector2i) -> bool:
	return is_same(ai.sim.settlement_at(c), settlement)


func _set_taxes_and_permissions(taxes: Array, upgrades: Array) -> void:
	for level in settlement.tax.size():
		if level < taxes.size() and absf(float(settlement.tax[level]) - float(taxes[level])) > 1e-9:
			ai.sim.set_tax(settlement, level, float(taxes[level]))
	for level in mini(upgrades.size(), settlement.perms.size()):
		if bool(settlement.perms[level]) != bool(upgrades[level]):
			ai.sim.set_upgrade_permission(settlement, level, bool(upgrades[level]))


func _set_taxes_and_permissions_prefix(prefix: String) -> void:
	_set_taxes_and_permissions(TAX_PREFIXES[prefix][0], TAX_PREFIXES[prefix][1])


## refresh_taxes_and_upgrade_permissions: the first sailors upgrade one by one, then
## pioneers while there are bricks but no school, then everybody (or not while the
## settlement lacks building material).
func refresh_taxes_and_upgrade_permissions() -> void:
	if int(ai.player.settler_level) == 0:
		if _manual_upgrade(0, 1):
			_set_taxes_and_permissions_prefix("early")
	elif production.production("7") > 1e-9 and count_buildings("villageschool") == 0:
		var free_boards := int(settlement.inventory.get("4", 0)) - int(ai.main.world.buildings.villageschool.costs.get("4", 0))
		free_boards /= 2
		if free_boards > 0:
			_manual_upgrade(0, free_boards)
		_set_taxes_and_permissions_prefix("no_school")
	elif count_buildings("villageschool") > 0:
		_set_taxes_and_permissions_prefix("school" if need_materials else "final")


## _manual_upgrade: let houses of the tier that want to upgrade (their material wanted:
## "extra") do so, up to limit at a time. True if a new one got the right.
func _manual_upgrade(level: int, limit: int) -> bool:
	var sim = ai.sim
	var st: Dictionary = settlement
	var houses: Array = sim.buildings.filter(func(b): return b.kind == "tent" and int(b.level) == level and b.has("extra") and is_same(sim.settlement_of(b), st))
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


func count_buildings(kind: String) -> int:
	return production.own_buildings(kind).size()  # kept per tick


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
	for g in [COMMUNITY_GOAL, FAITH_GOAL, EDUCATION_GOAL, TENT_GOAL]:
		if int(ai.player.settler_level) < int(g[3]) or int(g[2]) > tents:
			continue  # Goal.can_be_activated
		if g[0] == "CommunityGoal" and not village_builder.village_building_missing("main_square"):
			continue
		if g[0] == "FaithGoal" and not village_builder.village_building_missing("pavilion"):
			continue
		if g[0] == "EducationGoal" and (production.production("7") <= 0.0
				or not village_builder.village_building_missing("village_school")):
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
		"FaithGoal":
			result = village_builder.build_village_building("pavilion")
		"EducationGoal":
			result = village_builder.build_village_building("village_school")
		"TentGoal":
			result = village_builder.build_tent()
		"BoardsGoal", "FoodGoal", "SignalFireGoal", "BricksGoal", "ClayDepositCoverageGoal", "TextileGoal",\
				"EnlargeCollectorAreaGoal", "ImproveCollectorCoverageGoal":
			result = production.execute(name)
	match result:  # Goal._translate_build_result
		"ok":
			return "block_all"
		"need_resources":
			return "block_settlement"
	return "skip"


func tick(goals: Array) -> void:
	need_materials = false
	var t0 := Time.get_ticks_usec()
	production.manage_production()  # _start_general_tick
	ai._measure("manage production", t0)
	add_goals(goals)


## The settlement's storage as a building for sim.free_space (its common inventory).
func settlement_storage() -> Dictionary:
	return warehouse()


func save_state() -> Dictionary:
	return {"island": land_manager.island, "village": village_builder.save_state(),
		"production": production_builder.save_state()}


func load_state(d: Dictionary) -> void:
	village_builder.load_state(d.get("village", {}))
	production_builder.load_state(d.get("production", {}))
