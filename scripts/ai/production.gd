extends RefCounted
## The production goals of an AI settlement with their building evaluators: boards,
## food, signal fire, bricks and clay coverage, textile, get-together (sugar cane field,
## farm, distillery, tavern), collector area and coverage (horizons/ai/aiplayer/goal,
## building/*.py). The chains (chain.gd) compare the required production per tick with
## the capacity of the buildings there are.

const Geom := preload("res://scripts/ai/geom.gd")
const Chain := preload("res://scripts/ai/chain.gd")

# personality/default.py
const BOARDS_GOAL := ["BoardsGoal", 950, 0, 0]
const FOOD_GOAL := ["FoodGoal", 800, 0, 0]
const SIGNAL_FIRE_GOAL := ["SignalFireGoal", 750, 0, 0]
const BRICKS_GOAL := ["BricksGoal", 350, 0, 1]
const TEXTILE_GOAL := ["TextileGoal", 520, 0, 1]
const GET_TOGETHER_GOAL := ["GetTogetherGoal", 250, 10, 2]
const GET_TOGETHER := "27"
const SALT_GOAL := ["SaltGoal", 230, 10, 2]
const SALT := "29"
const TOBACCO_PRODUCTS_GOAL := ["TobaccoProductsGoal", 220, 13, 2]
const TOBACCO_PRODUCTS := "32"
# the port's: the citizens' beer (hop field, farm, brewery), as the tobacco products
const BEER_GOAL := ["BeerGoal", 500, 13, 3]  # as the textile, above more houses: without it no merchants, and later no room
const BEER := "91"
const BOAT_BUILDER_GOAL := ["BoatBuilderGoal", 600, 16, 1]
const BB_ALIGNMENT_IMPORTANCE := 0.02        # BoatBuilderEvaluator
const TOOLS_GOAL := ["ToolsGoal", 150, 0, 2]
# the port's: the settlers' meat (pigsty or cattle run, farm, butchery) and the citizens'
# bread (corn field, farm, windmill, bakery), as the beer
const MEAT_GOAL := ["MeatGoal", 505, 0, 2]
const MEAT := "151"
const BREAD_GOAL := ["BreadGoal", 495, 13, 3]
const BREAD := "152"
# the port's: the pavilions' candles (chain.CANDLE_KINDS), Standard and Hard, from the citizens on
# (a tier before the merchants' pavilions need them)
const CANDLES_GOAL := ["CandlesGoal", 498, 0, 3]
const EASY_CANDLES_PRIORITY := 300  # Easy and Very easy: after their other chains
const CANDLES := "56"
const FAITH := "11"
const TOOLS := "6"
const DUMMY_TOOLS_REQUIREMENT := 0.001
const CANNON_GOAL := ["CannonGoal", 540, 0, 3]  # alarm_priority 990 (NavyPlanner)
const COASTAL_TOWER_GOAL := ["CoastalTowerGoal", 700, 0, 1]  # alarm_priority 980
const COASTAL_TOWER_ALARM_PRIORITY := 980
const TOWERS_AT_WAR := 2      # CoastalTowerGoal.towers: per settlement while at war
const TOWER_REACH := 15
const SEA_STEP := 2
const TOWER_COAST_DISTANCE := 3       # TowerEvaluator
const TOWER_BUILDING_IMPORTANCE := 10.0
const TOWER_DANGER_IMPORTANCE := 4.0
const TOWER_NEW_SEA_IMPORTANCE := 0.1
const TOWER_ALIGNMENT_IMPORTANCE := 0.5
const CANNON_ALARM_PRIORITY := 990
const CANNON := "40"
const DUMMY_CANNON_REQUIREMENT := 0.001  # one cannon foundry, while warships are wanted
const MOUNTAIN_COVERAGE_GOAL := ["MountainCoverageGoal", 200, 0, 2]
const STONE_DEPOSIT_COVERAGE_GOAL := ["StoneDepositCoverageGoal", 450, 0, 1]
const RAW_IRON := "24"
const STONE_DEPOSIT := "51"
# LandManager.refresh_resource_deposits: a raw good -> its deposit and the building on it
const DEPOSIT_KINDS := {"20": ["claydeposit", "claypit"], "24": ["mountain", "mine"],
	"51": ["stonedeposit", "stonepit"]}
const CB_ALIGNMENT_IMPORTANCE := 0.02        # CharcoalBurnerEvaluator
const CB_LUMBERJACK_DISTANCE_IMPORTANCE := 0.05
const CB_IRON_MINE_DISTANCE_IMPORTANCE := 0.1
const CB_DISTANCE_PENALTY := 2
const SM_ALIGNMENT_IMPORTANCE := 0.02        # SmelteryEvaluator
const SM_COLLECTOR_DISTANCE_IMPORTANCE := 0.4
const SM_CHARCOAL_BURNER_DISTANCE_IMPORTANCE := 0.1
const SM_DISTANCE_PENALTY := 2
const TM_ALIGNMENT_IMPORTANCE := 0.02        # ToolmakerEvaluator
const TM_SMELTERY_DISTANCE_IMPORTANCE := 0.4
const TM_LUMBERJACK_DISTANCE_IMPORTANCE := 0.1
const TM_CHARCOAL_BURNER_DISTANCE_IMPORTANCE := 0.4
const TM_DISTANCE_PENALTY := 2
const ST_ALIGNMENT_IMPORTANCE := 0.02        # StonemasonEvaluator
const ST_STONE_PIT_DISTANCE_IMPORTANCE := 0.3
const ST_DISTANCE_PENALTY := 2
const TEXTILE := "3"
const WOOL := "10"
const FARM_MAX_OPTIONS := 10  # FarmEvaluator (personality max_options)
const FARM_ALIGNMENT_IMPORTANCE := 0.001
const FARM_EXISTING_ROAD_IMPORTANCE := 0.005
const FARM_WASTED_SPACE_PENALTY := 0.02
const FARM_IMMEDIATE_CONNECTION_IMPORTANCE := 0.005
const FARM_IMMEDIATE_CONNECTION_ROAD := 3
const FARM_IMMEDIATE_CONNECTION_FREE := 1
const ADD_FIELD_VALUE := {"potatofield": 1.5, "pasture": 2.5, "sugarfield": 3.5, "tobaccofield": 3.5, "hopfield": 3.5,
	"pigsty": 2.5, "cattlerun": 2.5, "chickenrun": 1.5, "cornfield": 3.5, "alvearies": 3.5}  # ModifiedFieldEvaluator (pigsty, cattle run: the port's, as the pasture)
const REMOVE_UNUSED_FIELD_PENALTY := {"potatofield": 0.0, "pasture": 1.0, "sugarfield": 1.5, "tobaccofield": 1.5, "hopfield": 1.5,
	"pigsty": 1.0, "cattlerun": 1.0, "chickenrun": 0.0, "cornfield": 1.5, "alvearies": 1.5}
const WV_ALIGNMENT_IMPORTANCE := 0.02        # WeaverEvaluator
const WV_FARM_DISTANCE_IMPORTANCE := 0.3
const WV_DISTANCE_PENALTY := 2
const DS_ALIGNMENT_IMPORTANCE := 0.02        # DistilleryEvaluator
const DS_FARM_DISTANCE_IMPORTANCE := 0.3
const DS_DISTANCE_PENALTY := 2
const TC_ALIGNMENT_IMPORTANCE := 0.02        # TobacconistEvaluator
const TC_FARM_DISTANCE_IMPORTANCE := 0.3
const TC_DISTANCE_PENALTY := 2
const CLAY_DEPOSIT_COVERAGE_GOAL := ["ClayDepositCoverageGoal", 450, 0, 1]
const DUMMY_BRICKS_REQUIREMENT := 0.001
const BY_ALIGNMENT_IMPORTANCE := 0.02      # BrickyardEvaluator
const BY_COLLECTOR_DISTANCE_IMPORTANCE := 0.1
const BY_DISTANCE_PENALTY := 2
const DEPOSIT_ALIGNMENT_COEFFICIENT := 0.7  # ClayDepositCoverageGoal
const BRICKS := "7"
const CLAY := "21"
const RAW_CLAY := "20"
const PRODUCTION_LEVEL_MULTIPLIER := 1.1
const DUMMY_BOARDS_REQUIREMENT := 0.01
const LJ_ALIGNMENT_IMPORTANCE := 0.5
const LJ_NEW_TREE := 3
const LJ_SHARED_TREE := 1
const LJ_MIN_FOREST_VALUE := 30
const LJ_MAX_FOREST_VALUE := 100
const SF_ALIGNMENT_IMPORTANCE := 1.5
const FISHER_MAX_OPTIONS := 30
# BuildingEvaluator alignment
const ALIGNMENT_ROAD := 3
const ALIGNMENT_PRODUCTION_BUILDING := 1
const ALIGNMENT_OTHER_BUILDING := 1
const ALIGNMENT_EDGE := 1
# FisherSimulator / FisherEvaluator
const REFILL_CYCLE_IN_TILES := 12
const MOVE_TIME := 12
const FISH_RESPAWN_TIME := 480
const SIMULATION_TIME := 4800
const WORK_DURATION := 16
const WAIT_TICKS := 32
const TPS := 16

const BOARDS := "4"
const FOOD := "5"
const MOVES := [Vector2i(-1, 0), Vector2i(0, -1), Vector2i(0, 1), Vector2i(1, 0)]

var sm
var chains
var _cache := {}       # results that only change with the island (sim.change_id) or the plan
var _cache_key = null
var _tick_cache := {}  # results of this tick
var _tick_key = null


## A result kept until buildings, roads or the production plan change.
func _cached(name: String, f: Callable):
	var key := [sm.ai.sim.island_change(sm.land_manager.island), sm.production_builder.version]
	if key != _cache_key:
		_cache = {}
		_cache_key = key
	if not _cache.has(name):
		_cache[name] = f.call()
	return _cache[name]


## A result kept for this tick while nothing is built or torn down.
func _per_tick(name: String, f: Callable):
	var key := [sm.ai.sim.tick, sm.ai.sim.change_id]
	if key != _tick_key:
		_tick_cache = {}
		_tick_key = key
	if not _tick_cache.has(name):
		_tick_cache[name] = f.call()
	return _tick_cache[name]
var _problems: Array = []  # ImproveCollectorCoverageGoal: the buildings found in update
var _storage_problems: Array = []  # StorageSpaceGoal: the same for its extra storage
var _feeder_needed := {}  # res -> FeederChainGoal._needed_amount of this tick


func _init(settlement_manager) -> void:
	sm = settlement_manager
	chains = Chain.new(self)


func world() -> Dictionary:
	return sm.ai.main.world


func data(kind: String) -> Dictionary:
	return world().buildings[kind]


func size_of(kind: String) -> Vector2i:
	var s: Array = data(kind).size
	return Vector2i(int(s[0]), int(s[1]))


## AbstractBuilding.get_expected_production_level: one building's goods per tick.
func expected_production(kind: String, res: String) -> float:
	for line in data(kind).get("productions", []):
		if line.produces.has(res):
			return float(line.produces[res]) / float(line.time) / TPS
	return 0.0


## (Kept until a building or the land of its island changes: the trees alone took 2 ms each tick.)
func own_buildings(kind: String) -> Array:
	var change: int = sm.ai.sim.island_change(sm.land_manager.island)
	if change != _own_change:
		_own_change = change
		_own_cache = {}
	var out = _own_cache.get(kind)
	if out == null:
		out = _own_buildings(kind)
		_own_cache[kind] = out
	return out


var _own_cache := {}  # kind -> the settlement's buildings of it
var _own_change := -1  # sim.island_change() they were looked up at


func _own_buildings(kind: String) -> Array:
	var claimed: Dictionary = sm.ai.sim.claimed  # sim.settlement_of, without its calls: trees are 5000
	var out := []
	for b in sm.ai.sim.of_kind(kind):
		if is_same(claimed.get(b.origin), sm.settlement):
			out.append(b)
	return out


# the port's: from the settlers on bricks run short (windmills, breweries and the houses'
# upgrades all want them; one brickyard kept the bakeries waiting for half an hour): while
# fewer than BRICKS_LOW are in store and the gold is there, one brickyard more, up to MAX_BRICKYARDS
const BRICKS_LOW := 20
const MAX_BRICKYARDS := 3
const BRICKS_GOLD := 2000


func _bricks_wanted() -> float:
	if int(sm.ai.player.settler_level) < 2 or int(sm.settlement.inventory.get(BRICKS, 0)) >= BRICKS_LOW \
			or int(sm.ai.player.gold) < BRICKS_GOLD:
		return 0.0
	var yards := mini(own_buildings("brickyard").size() + 1, MAX_BRICKYARDS)
	return yards * expected_production("brickyard", BRICKS)


## get_resource_production_requirement: boards a dummy amount, food what the tents eat.
func requirement(res: String) -> float:
	return _per_tick("req " + res, func(): return _requirement(res))


func _requirement(res: String) -> float:
	if res == BOARDS:
		# Industry consumes boards as well as construction. Keep the basic construction
		# capacity in addition to what its existing workshops will use.
		var need := DUMMY_BOARDS_REQUIREMENT
		for kind in ["charcoalburner", "toolmaker", "cannonfoundry"]:
			for line in data(kind).productions:
				need += own_buildings(kind).size() * float(line.consumes.get(BOARDS, 0)) / float(line.time) / TPS
		return need
	if res == BRICKS:  # a dummy amount once there are pioneers
		if int(sm.ai.player.settler_level) <= 0:
			return 0.0
		return maxf(DUMMY_BRICKS_REQUIREMENT, _bricks_wanted())
	if res == TOOLS:  # a dummy amount once there are settlers
		return DUMMY_TOOLS_REQUIREMENT if int(sm.ai.player.settler_level) > 1 else 0.0
	if res == CANNON:  # a dummy amount while the navy planner wants warships
		return DUMMY_CANNON_REQUIREMENT if sm.ai.need_more_combat_ships else 0.0
	if res == CANDLES:  # the port's: what the pavilions burn
		if int(sm.ai.player.settler_level) < CANDLES_GOAL[3]:
			return 0.0
		var need := 0.0
		for line in data("pavilion").productions:
			if line.consumes.has(CANDLES):
				need += own_buildings("pavilion").size() * float(line.consumes[CANDLES]) / float(line.time) / TPS
		return need
	if res == LIQUOR:  # what the get-together needs
		return chains.get_ratio(LIQUOR, chains.chain(GET_TOGETHER)) * requirement(GET_TOGETHER)
	var total := 0.0
	for tent in own_buildings("tent"):
		for p in tent.get("lines", []):
			if p.line.consumes.has(res):
				# Plans from actual consumption. Reserve more capacity for bread, whose
				# fields, farm, mill and bakery lose throughput to collection and transport.
				var interval: float = float(p.line.time)
				if res != BREAD:
					interval *= float(p.get("time_factor", 1.0))
				total += float(p.line.consumes[res]) / interval / TPS
	return total


# the goods the settlement manager keeps a production chain for (get_resource_production)
const CHAIN_RESOURCES := ["4", "5", "3", "27", "7", "6", "32", "29", "40", "91", "151", "152", "56"]
const LIQUOR := "22"
# feeder islands (goal/feederchaingoal.py): their chains produce for the player's other
# settlements; priority = the personality's (FoodGoal, TextileGoal, LiquorGoal,
# FeederSaltGoal, FeederTobaccoProductsGoal) + FeederChainGoal.extra_priority 1
const FEEDER_EXTRA_PRIORITY := 1
const FEEDER_FOOD_GOAL := ["FeederFoodGoal", 800, 0, 0, "5"]
const FEEDER_TEXTILE_GOAL := ["FeederTextileGoal", 520, 0, 1, "3"]
const FEEDER_LIQUOR_GOAL := ["FeederLiquorGoal", 250, 0, 2, "22"]
const FEEDER_SALT_GOAL := ["FeederSaltGoal", 230, 0, 2, "29"]
const FEEDER_TOBACCO_PRODUCTS_GOAL := ["FeederTobaccoProductsGoal", 220, 0, 2, "32"]
const FEEDER_BEER_GOAL := ["FeederBeerGoal", 500, 0, 3, "91"]  # the port's: beer for a full village
const FEEDER_MEAT_GOAL := ["FeederMeatGoal", 505, 0, 2, "151"]  # and meat and bread
const FEEDER_BREAD_GOAL := ["FeederBreadGoal", 495, 0, 3, "152"]
# StorageSpaceGoal (an ImproveCollectorCoverageGoal): more storage tents on a feeder
# island while its storage is nearly full of food, textile or liquor
const STORAGE_SPACE_GOAL := ["StorageSpaceGoal", 825, 0, 0]
const MAX_REQUIRED_STORAGE_SPACE := 60
const FULL_STORAGE_THRESHOLD := 5


## get_resource_production: what the chain reserved (with imports); liquor as the share of
## the get-together chain (non-feeder settlements). Other goods: the buildings' capacity.
func production(res: String) -> float:
	if res == LIQUOR and not sm.land_manager.feeder_island:
		return production(GET_TOGETHER) * chains.get_ratio(LIQUOR, chains.chain(GET_TOGETHER))
	if (res in CHAIN_RESOURCES or res == LIQUOR) and chains.chain(res) != null:
		return chains.choice_final(chains.chain(res))
	return raw_production(res)


## The capacity there is: lumberjacks at their expected level, fishermen times their
## utilisation (AbstractFisher.get_production_level).
func raw_production(res: String) -> float:
	var total := 0.0
	for kind in world().buildings:
		if kind == "tent" or expected_production(kind, res) <= 0.0:
			continue
		for b in own_buildings(kind):
			var level := expected_production(kind, res)
			if kind == "fisherman":
				level *= sm.ai.sim.utilization(b)
			total += level
	return total


## ProductionChainGoal.update: reserve what the settlement needs (with imports), then
## whether more buildings are needed for it.
func _chain_goal_update(res: String) -> bool:
	var needed := goal_amount(res)
	chains.reserve(res, needed, true)
	return chains.need_to_build_more(res, needed)


## FeederChainGoal.update: reserve what the player's other settlements lack (no imports),
## see whether more buildings are needed, then give the capacity back for the exports.
func _feeder_goal_update(res: String) -> bool:
	var needed: float = sm.ideal_production_level(res)
	_feeder_needed[res] = needed
	chains.reserve(res, needed, false)
	var active: bool = chains.need_to_build_more(res, needed)
	chains.reserve(res, 0.0, false)
	return active


## FeederChainGoal.execute: reserved only while it builds.
func _feeder_goal_execute(res: String) -> String:
	var needed := float(_feeder_needed.get(res, 0.0))
	chains.reserve(res, needed, false)
	var result: String = chains.build(res, needed)
	chains.reserve(res, 0.0, false)
	return _chain_result(result)


## StorageSpaceGoal._need_more_storage
func _need_more_storage() -> bool:
	var st: Dictionary = sm.settlement
	var limit := int(st.limit)
	if limit >= MAX_REQUIRED_STORAGE_SPACE:
		return false
	for r in [FOOD, TEXTILE, LIQUOR]:
		if int(st.inventory.get(r, 0)) + FULL_STORAGE_THRESHOLD >= limit:
			return true
	return false


## StorageSpaceGoal.update: the coverage goal's problem buildings, or all production
## buildings when there are none.
func _storage_space_update() -> bool:
	if not _need_more_storage():
		return false
	_storage_problems = []
	if sm.production_builder.last_collector_improvement_road + COLLECTOR_IMPROVEMENT_ROAD_EXPIRES <= sm.ai.sim.tick:
		_storage_problems = problematic_buildings()
	if _storage_problems.is_empty():
		_storage_problems = production_buildings()
	return true


const GOALS := [BOARDS_GOAL, SIGNAL_FIRE_GOAL, COASTAL_TOWER_GOAL, ENLARGE_GOAL, IMPROVE_GOAL, BRICKS_GOAL, CLAY_DEPOSIT_COVERAGE_GOAL,
	STONE_DEPOSIT_COVERAGE_GOAL, MOUNTAIN_COVERAGE_GOAL, FOOD_GOAL, TEXTILE_GOAL, GET_TOGETHER_GOAL, SALT_GOAL,
	TOBACCO_PRODUCTS_GOAL, BEER_GOAL, MEAT_GOAL, BREAD_GOAL, CANDLES_GOAL, TOOLS_GOAL, CANNON_GOAL, BOAT_BUILDER_GOAL]
# SettlementManager.__init_goals on a feeder island (MedicalProducts left out: nothing
# but the doctor uses medical herbs, so its ideal level is always 0)
const FEEDER_GOALS := [BOARDS_GOAL, SIGNAL_FIRE_GOAL, COASTAL_TOWER_GOAL, ENLARGE_GOAL, IMPROVE_GOAL, BRICKS_GOAL, STORAGE_SPACE_GOAL,
	FEEDER_FOOD_GOAL, FEEDER_TEXTILE_GOAL, FEEDER_LIQUOR_GOAL, FEEDER_SALT_GOAL, FEEDER_TOBACCO_PRODUCTS_GOAL, FEEDER_BEER_GOAL,
	FEEDER_MEAT_GOAL, FEEDER_BREAD_GOAL]


# the port's: a chain whose good the houses lack (they move down a tier without it, sim
# DECLINE_MONTHS) comes before nearly everything else
const LACKING_PRIORITY := 400
const GOAL_GOOD := {"FoodGoal": "5", "TextileGoal": "3", "GetTogetherGoal": "27", "SaltGoal": "29",
	"TobaccoProductsGoal": "32", "BeerGoal": "91", "MeatGoal": "151", "BreadGoal": "152"}


# the port's: goods a village makes also for the player's other villages where no farm fits
# (no feeder island left or not yet founded); they fetch it by domestic trade
const FOR_OTHERS_GOODS := ["3", "29", "32", "91", "151", "152"]


## What a chain goal builds for: the settlement's own need and what the others lack.
func goal_amount(res: String) -> float:
	var own := requirement(res) * PRODUCTION_LEVEL_MULTIPLIER
	# the port's: houses lack it and the store is empty: the chain makes less than reckoned
	# (fields far from their farm, carriers on the way), so it builds for more
	if lacking_goods().has(res) and int(sm.settlement.inventory.get(res, 0)) < LACKING_EMPTY:
		own *= LACKING_MULTIPLIER
	return own + for_others(res)


const LACKING_MULTIPLIER := 1.4
const LACKING_EMPTY := 10


func for_others(res: String) -> float:
	if not res in FOR_OTHERS_GOODS or sm.land_manager.feeder_island:
		return 0.0
	return _per_tick("others " + res, func(): return _for_others(res))


func _for_others(res: String) -> float:
	var total := 0.0
	for o in sm.ai.settlement_managers:
		if is_same(o, sm) or o.land_manager.feeder_island or not o.short_of_farm_room():
			continue
		var ch = o.production.chains.chain(res)
		if ch == null:
			continue
		var own: float = o.production.chains.choice_final(ch) - o.production.chains.import_level(ch)
		total += maxf(0.0, o.production.requirement(res) * PRODUCTION_LEVEL_MULTIPLIER - own)
	return total


## The goods the houses of all the player's settlements lack (buy them first, never sell them).
func player_lacking() -> Dictionary:
	var out := {}
	for o in sm.ai.settlement_managers:
		out.merge(o.production.lacking_goods())
	return out


# the port's: with this much of one of these goods in the player's warehouses no more of its
# makers are built (an idle butchery looked like missing capacity: dozens were built)
const PLENTY := 60
const PLENTY_GOODS := ["3", "29", "32", "91", "151", "152"]


func plenty(res: String) -> bool:
	if not res in PLENTY_GOODS:
		return false
	var total := 0
	for o in sm.ai.settlement_managers:
		total += int(o.settlement.inventory.get(res, 0))
	return total >= PLENTY


## The goods the settlement's houses lack, so that they will move down a tier.
func lacking_goods() -> Dictionary:
	return _per_tick("lacking", _lacking_goods)


func _lacking_goods() -> Dictionary:
	var out := {}
	for tent in own_buildings("tent"):
		if int(tent.get("lacking_months", 0)) > 0:
			for r in sm.ai.sim.tier_lacking(tent):
				out[r] = true
	return out


func add_goals(goals: Array, tents: int) -> void:
	_problems = []
	var list: Array = FEEDER_GOALS if sm.land_manager.feeder_island else GOALS
	var stranded: bool = sm.ai.stranded()
	if stranded and sm.land_manager.feeder_island:
		list = list + [BOAT_BUILDER_GOAL]
	var lacking := lacking_goods()
	for r in player_lacking():  # what the others lack and this one makes for them
		if for_others(str(r)) > 0.0:
			lacking[r] = true
	# a village with all the houses it will get: the goals' tent counts as for its services
	var full: bool = tents > 0 and sm.village_builder.tent_queue.is_empty() and sm.village_builder.grown_out
	for g in list:
		var min_tier := 0 if sm.ai.difficulty.bootstrapping_tools(sm) and g[0] in ["ClayDepositCoverageGoal", "MountainCoverageGoal"] else int(g[3])
		var min_tents := mini(int(g[2]), tents) if full else int(g[2])
		var priority := int(g[1])
		# A small island village must be able to replace its last ship before it
		# can found another settlement and reach the next housing threshold.
		# Build where the replacement can be supplied without another ship.
		if g[0] == "BoatBuilderGoal" and min_tents > tents \
				and sm.ai.need_more_ships and sm.ai.ship_states.is_empty():
			if own_buildings("weaver").is_empty() and sm.ai.settlement_managers.any(func(other):
				return other.count_buildings("weaver") > 0 and not other.production._boat_builder_options().is_empty()):
				continue  # wait for the village that can supply sails for further ships
			var yard_costs: Dictionary = data("boatbuilder").costs.duplicate()
			for line in data("boatbuilder").ship_lines:
				if line.unit == "HUKER_SHIP":
					for r in line.consumes:
						yard_costs[r] = int(yard_costs.get(r, 0)) + int(line.consumes[r])
					break
			if sm.ai.sim.can_afford(yard_costs, 1, sm.settlement):
				min_tents = 0
				if not own_buildings("weaver").is_empty():
					priority += 1  # prefer an island that can keep making sails
		if int(sm.ai.player.settler_level) < min_tier or min_tents > tents:
			continue
		var t0 := Time.get_ticks_usec()
		var active := false
		match g[0]:
			"FeederFoodGoal", "FeederTextileGoal", "FeederSaltGoal", "FeederBeerGoal", "FeederMeatGoal", "FeederBreadGoal":
				priority += FEEDER_EXTRA_PRIORITY
				active = _feeder_goal_update(str(g[4]))
			"FeederLiquorGoal", "FeederTobaccoProductsGoal":  # can_be_activated: also bricks are made
				priority += FEEDER_EXTRA_PRIORITY  # (the port's: in any settlement of the player, as for beer)
				active = sm.ai.settlement_managers.any(func(o): return o.production.production(BRICKS) > 0.0) \
					and _feeder_goal_update(str(g[4]))
			"StorageSpaceGoal":
				active = _storage_space_update()
			"BoardsGoal":
				active = _chain_goal_update(BOARDS)
			"FoodGoal":
				active = _chain_goal_update(FOOD)
			"MeatGoal":
				active = _chain_goal_update(MEAT)
			"BreadGoal":
				active = _chain_goal_update(BREAD)
			"TextileGoal":
				active = _chain_goal_update(TEXTILE)
			"GetTogetherGoal":  # can_be_activated: also bricks are made
				active = production(BRICKS) > 0.0 and _chain_goal_update(GET_TOGETHER)
			"SaltGoal":
				active = _chain_goal_update(SALT)
			"TobaccoProductsGoal":
				active = _chain_goal_update(TOBACCO_PRODUCTS)
			"BeerGoal":
				active = _chain_goal_update(BEER)
			"CandlesGoal":  # once there are pavilions (Easy and Very easy: as merchants, lower)
				active = chains.candles_known() and not own_buildings("pavilion").is_empty() \
					and _chain_goal_update(CANDLES)
				if sm.ai.difficulty.candles_late():
					priority = EASY_CANDLES_PRIORITY
				elif lacking.has(FAITH):
					priority += LACKING_PRIORITY
			"SignalFireGoal":
				active = not sm.ai.sim.trader.ships.is_empty() and own_buildings("signalfire").is_empty()
			"BricksGoal":
				active = _chain_goal_update(BRICKS)
			"ClayDepositCoverageGoal":  # DepositCoverageGoal
				active = not have_deposit(RAW_CLAY) and not _free_deposits(RAW_CLAY).is_empty()
			"StoneDepositCoverageGoal":
				active = not have_deposit(STONE_DEPOSIT) and not _free_deposits(STONE_DEPOSIT).is_empty()
			"MountainCoverageGoal":
				active = not have_deposit(RAW_IRON) and not _free_deposits(RAW_IRON).is_empty()
			"BoatBuilderGoal":  # one for the whole player
				active = sm.ai.boat_builders().is_empty() or (stranded and sm.ai.rescue_yard() == null \
					and own_buildings("boatbuilder").is_empty() and sm.ai._has_ship_goods(sm.settlement))
			"ToolsGoal":  # can_be_activated: a raw iron deposit and bricks
				active = have_deposit(RAW_IRON) and (production(BRICKS) > 0.0 or sm.ai.difficulty.industrial_bootstrap(sm)) \
					and _chain_goal_update(TOOLS)
			"CoastalTowerGoal":  # at war: only with the tower's cannons in stock
				active = wants_tower() and int(sm.settlement.inventory.get(CANNON, 0)) >= int(data("woodentower").costs.get(CANNON, 0))
				if sm.ai.navy_planner.alarmed():
					priority = COASTAL_TOWER_ALARM_PRIORITY
			"CannonGoal":  # while warships are wanted, a raw iron deposit and bricks
				active = sm.ai.need_more_combat_ships and have_deposit(RAW_IRON) and production(BRICKS) > 0.0 \
					and _chain_goal_update(CANNON)
				if sm.ai.navy_planner.alarmed():
					priority = CANNON_ALARM_PRIORITY
			"EnlargeCollectorAreaGoal":
				active = enlarge_active()
			"ImproveCollectorCoverageGoal":
				if sm.production_builder.last_collector_improvement_road + COLLECTOR_IMPROVEMENT_ROAD_EXPIRES <= sm.ai.sim.tick:
					_problems = problematic_buildings()
					active = not _problems.is_empty()
		sm.ai._measure("update " + str(g[0]), t0)
		if active and plenty(str(g[4]) if g.size() > 4 else str(GOAL_GOOD.get(str(g[0]), ""))):
			active = false
		if active and lacking.has(GOAL_GOOD.get(str(g[0]), "")):
			priority += LACKING_PRIORITY
		if active:
			goals.append([priority, goals.size(), sm, str(g[0])])


## (A few ticks pass between a settlement's update and its building: one may be gone.)
static func _standing(list: Array) -> Array:
	return list.filter(func(b): return not b.get("removed", false))


func execute(name: String) -> String:
	match name:
		"BoardsGoal":
			return _chain_result(chains.build(BOARDS, requirement(BOARDS) * PRODUCTION_LEVEL_MULTIPLIER))
		"FoodGoal":
			if sm.ai.difficulty.bootstrapping_tools(sm) and not own_buildings("pasture").is_empty():
				var result := _bootstrap_food_field()
				if result != "skip":
					return result
			return _chain_result(chains.build(FOOD, requirement(FOOD) * PRODUCTION_LEVEL_MULTIPLIER))
		"MeatGoal":
			return _chain_result(chains.build(MEAT, goal_amount(MEAT)))
		"BreadGoal":
			return _chain_result(chains.build(BREAD, goal_amount(BREAD)))
		"TextileGoal":
			return _chain_result(chains.build(TEXTILE, goal_amount(TEXTILE)))
		"GetTogetherGoal":
			return _chain_result(chains.build(GET_TOGETHER, requirement(GET_TOGETHER) * PRODUCTION_LEVEL_MULTIPLIER))
		"SaltGoal":
			return _chain_result(chains.build(SALT, goal_amount(SALT)))
		"TobaccoProductsGoal":
			return _chain_result(chains.build(TOBACCO_PRODUCTS, goal_amount(TOBACCO_PRODUCTS)))
		"BeerGoal":
			return _chain_result(chains.build(BEER, goal_amount(BEER)))
		"CandlesGoal":
			return _chain_result(chains.build(CANDLES, goal_amount(CANDLES)))
		"SignalFireGoal":
			return build_best("signalfire", func(): return _signal_fire_options())
		"BricksGoal":
			var bricks := _chain_result(chains.build(BRICKS, requirement(BRICKS) * PRODUCTION_LEVEL_MULTIPLIER))
			if bricks == "impossible" and own_buildings("brickyard").is_empty() and not own_buildings("claypit").is_empty():
				bricks = _build_in_forest("brickyard", BRICKS)  # the first brickyard, also in the forest
			return bricks
		"ClayDepositCoverageGoal":
			return _improve_deposit_coverage(RAW_CLAY)
		"StoneDepositCoverageGoal":
			return _improve_deposit_coverage(STONE_DEPOSIT)
		"MountainCoverageGoal":
			return _improve_deposit_coverage(RAW_IRON)
		"ToolsGoal":
			if sm.ai.difficulty.bootstrapping_tools(sm):
				# Complete one working chain before spending tools on extra upstream capacity.
				# the port's: a building with no spot lets the next one go first (a smeltery far
				# from the storage fits once the charcoal burner stands, seed 11 Easy), then
				# it may take a lumberjack's planned forest (the mine: the road to it, which on random
				# map 88 Hard's own forest shut off, with smeltery and toolmaker idle for two hours)
				var missing := ["mine", "smeltery", "toolmaker", "charcoalburner"].filter(
						func(kind): return own_buildings(kind).is_empty())
				for kind in missing:
					var result := build_kind(kind, TOOLS)
					if result != "impossible":
						sm.tool_chain_stuck_since = -1
						return result
				for kind in missing:
					var result := _build_in_forest(kind)
					if result != "impossible":
						sm.tool_chain_stuck_since = -1
						return result
				if not missing.is_empty():
					if sm.tool_chain_stuck_since < 0:
						sm.tool_chain_stuck_since = int(sm.ai.sim.tick)
					return "impossible"
				sm.tool_chain_stuck_since = -1
			return _chain_result(chains.build(TOOLS, requirement(TOOLS) * PRODUCTION_LEVEL_MULTIPLIER))
		"CoastalTowerGoal":
			return build_best("woodentower", func(): return _tower_options())
		"CannonGoal":
			return _chain_result(chains.build(CANNON, requirement(CANNON) * PRODUCTION_LEVEL_MULTIPLIER))
		"BoatBuilderGoal":
			return _build_yard()
		"EnlargeCollectorAreaGoal":
			return enlarge_collector_area()
		"ImproveCollectorCoverageGoal":
			return improve_collector_coverage(_standing(_problems))
		"FeederFoodGoal":
			return _feeder_goal_execute(FOOD)
		"FeederTextileGoal":
			return _feeder_goal_execute(TEXTILE)
		"FeederLiquorGoal":
			return _feeder_goal_execute(LIQUOR)
		"FeederSaltGoal":
			return _feeder_goal_execute(SALT)
		"FeederTobaccoProductsGoal":
			return _feeder_goal_execute(TOBACCO_PRODUCTS)
		"FeederBeerGoal":
			return _feeder_goal_execute(BEER)
		"FeederMeatGoal":
			return _feeder_goal_execute(MEAT)
		"FeederBreadGoal":
			return _feeder_goal_execute(BREAD)
		"StorageSpaceGoal":
			return _extra_storage(_standing(_storage_problems))
	return "skip"


const MEAT_GRACE := 5 * 60 * TPS
const STARVED_SHARE := 0.5


## The port's: one of the settlement's makers of that kind (brewery, butchery, ...) has worked
## less than half its time since its grace ended, for want of its raw goods (not for a full
## storage): another one would only share the same fields. Without this, butcheries short of
## animals counted as little capacity and the AI built dozens of them instead of pens.
func starved_maker(kind: String) -> bool:
	var sim = sm.ai.sim
	for b in own_buildings(kind):
		if sim.tick - int(b.get("built_at", 0)) < MEAT_GRACE or b.lines.any(func(p): return p.state == "full"):
			continue
		var total := 0.0
		for line in b.lines:
			total += sim.producing_share(line)
		if total < STARVED_SHARE:
			return true
	return false


## What a butchery really makes of its capacity (the rest are the fork's full ones): all
## while it is new or its food waits for room in the storage, else what its two lines (pigs,
## cattle) work together: without animals nothing.
func _butchery_share(b: Dictionary) -> float:
	var sim = sm.ai.sim
	if sim.tick - int(b.get("built_at", 0)) < MEAT_GRACE or b.lines.any(func(p): return p.state == "full"):
		return 1.0
	var total := 0.0
	for line in b.lines:
		total += sim.producing_share(line)
	return minf(1.0, total)


## Where a butchery's carrier can walk to from the farm (no roads needed, but no way over
## fields and buildings), within the butchery's radius; what the plans will fill counts as
## closed.
func _farm_reach(farm: Dictionary) -> Dictionary:
	return _cached("reach %d" % int(farm.id), func(): return _find_farm_reach(farm))


func _find_farm_reach(farm: Dictionary) -> Dictionary:
	var main = sm.ai.main
	var own: Dictionary = {}
	for c in sm.ai.sim.cells_of(farm):
		own[c] = true
	var area := Rect2i(farm.origin, sm.ai.sim.size_of(farm)).grow(int(data("butchery").radius) + 2)
	var out := {}
	var queue: Array = own.keys()
	var is_open := func(c: Vector2i) -> bool:
		if not area.has_point(c) or not main._walkable(c):
			return false
		return main.roads.has(c) or (sm.production_builder.plan.get(c, "none") in ["none", "road"] \
				and str(sm.village_builder.plan.get(c, ["none"])[0]) in ["none", "road"])
	while not queue.is_empty():
		var c: Vector2i = queue.pop_back()
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if not own.has(n) and not out.has(n) and is_open.call(n):
				out[n] = true
				queue.append(n)
	return out


## Whether a butchery there gets at the farm's animals: in its radius, with a way to it.
func _butchery_reaches(r: Rect2i, farm: Dictionary) -> bool:
	var fr := Rect2i(farm.origin, sm.ai.sim.size_of(farm))
	if Geom.distance_rect_rect(r, fr) > float(data("butchery").radius):
		return false
	var reach := _farm_reach(farm)
	for c in Geom.cells(r):
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if not r.has_point(n) and reach.has(n):
				return true
	return false


## A farm whose animals a butchery gets or could get.
func _meat_farm(farm: Dictionary) -> bool:
	return _cached("meat farm %d" % int(farm.id), func(): return _find_meat_farm(farm))


func _find_meat_farm(farm: Dictionary) -> bool:
	if _served_farm(farm):
		return true
	for c in _spots("butchery"):
		if _butchery_reaches(Rect2i(c, size_of("butchery")), farm):
			return true
	return false


## The spots for pens by a farm of that sort; while a butchery starves by one it gets at, if there
## are any (random map 88: Easy's new pens stood out of reach of its three idle butcheries).
func _pen_spots(spots: Array, kind: String) -> Array:
	var radius := float(data("farm").radius)
	var farms: Array = own_buildings("farm").filter(_meat_farm)
	var by := func(some: Array) -> Array:
		return spots.filter(func(c): return some.any(func(f): return Geom.distance_rect_rect(Rect2i(c, size_of(kind)), \
				Rect2i(f.origin, sm.ai.sim.size_of(f))) <= radius))
	if starved_maker("butchery"):
		var served: Array = by.call(farms.filter(_served_farm))
		if not served.is_empty():
			return served
	return by.call(farms)


## Whether one of the butcheries gets at the farm's animals.
func _served_farm(farm: Dictionary) -> bool:
	return own_buildings("butchery").any(func(b): return _butchery_reaches(Rect2i(b.origin, sm.ai.sim.size_of(b)), farm))


const WAITING_ANIMALS := 4

## Farms whose animals wait for a butchery that none is near enough to be.
func unserved_meat_farms() -> Array:
	return own_buildings("farm").filter(func(f):
		return int(f.inv.get("35", 0)) + int(f.inv.get("36", 0)) >= WAITING_ANIMALS and not _served_farm(f))


# --- the bricks chain: brickyard <- clay pit <- clay deposit ------------------------------

## ProductionChainSubtree.build: the clay pits first while the clay does not reach the
## bricks needed (ratio 1:1), then a brickyard.
func _build_bricks() -> String:
	var need := requirement(BRICKS) * PRODUCTION_LEVEL_MULTIPLIER
	if production(CLAY) + 1e-7 <= need:
		var r := build_best("claypit", func(): return _clay_pit_options())
		if r != "skip":
			return r
	return build_best("brickyard", func(): return _brickyard_options())


## AbstractClayPit.iter_potential_locations: on the settlement's clay deposits with clay
## left, in a collector's reach; ClayPitEvaluator: nearest a collector.
func _clay_pit_options() -> Array:
	return _pit_options("claypit", RAW_CLAY)


## ClayPitEvaluator / StonePitEvaluator / IronMineEvaluator: on an own deposit with goods
## left, in a collector's reach; pits by the nearest collector, mines all alike (value 0).
func _pit_options(kind: String, res: String) -> Array:
	var options := []
	for d in own_buildings(DEPOSIT_KINDS[res][0]):
		if int(d.get("inv", {}).get(res, 0)) <= 0:
			continue
		var r := Rect2i(d.origin, size_of(kind))
		if not sm.production_builder.in_collector_reach(r):
			continue
		if kind == "mine":
			options.append([0.0, d.origin, true])
			continue
		var dist = _distance_to_nearest_collector(r, false)
		options.append([1.0 / (float(dist) + 1.0), d.origin, true])
	return options


## BoatBuilderEvaluator: on the coast with a collector in reach (required), near it and
## aligned.
## The first yard, or that of a player without a ship: where no place on the coast can be reached
## by road, planned forest gives way to it (random map 84: Very easy's three small islands had free places behind its own trees, and
## once its only ship was gone it stayed at 60 people). Tried every YARD_RETRY ticks.
const YARD_RETRY := 60 * 16

func _build_yard() -> String:
	var result := build_best("boatbuilder", _boat_builder_options)
	var pb = sm.production_builder
	if result != "impossible" or not (sm.ai.boat_builders().is_empty() or sm.ai.stranded()) \
			or sm.ai.sim.tick < pb.last_yard_try + YARD_RETRY:
		return result
	if production(TEXTILE) <= 0.0 and sm.ai.settlement_managers.any(func(other): return other.production.production(TEXTILE) > 0.0):
		return result  # better where its sails are woven
	pb.last_yard_try = sm.ai.sim.tick
	var trees: Array = pb.plan.keys().filter(func(c): return pb.plan[c] == "tree")
	for c in trees:
		pb.plan[c] = "none"
	pb.version += 1
	result = build_best("boatbuilder", _boat_builder_options)
	for c in trees:
		if pb.plan[c] == "none":
			pb.plan[c] = "tree"
	pb.version += 1
	return result


func _boat_builder_options() -> Array:
	var options := []
	var radius := float(data("boatbuilder").radius)
	for c in _spots("boatbuilder"):
		var r := Rect2i(c, size_of("boatbuilder"))
		var to_collector = _distance_to_nearest_collector(r, true, "boatbuilder")
		if to_collector == null:
			continue
		options.append([radius / float(to_collector) + rect_alignment(r) * BB_ALIGNMENT_IMPORTANCE, c, true])
	return options


func _charcoal_burner_options() -> Array:
	var options := []
	var radius := float(data("charcoalburner").radius)
	for place in _turned_spots("charcoalburner"):
		var c: Vector2i = place[0]
		var r := Rect2i(c, place[1])
		var to_collector = _distance_to_nearest_collector(r, true, "charcoalburner")
		if to_collector == null:
			continue
		var d := weighted_distance(to_collector, [[CB_LUMBERJACK_DISTANCE_IMPORTANCE, _distance_to_nearest(r, "charcoalburner", "lumberjack")],
				[CB_IRON_MINE_DISTANCE_IMPORTANCE, _distance_to_nearest(r, "charcoalburner", "mine")]], radius * CB_DISTANCE_PENALTY)
		options.append([radius / d + rect_alignment(r) * CB_ALIGNMENT_IMPORTANCE, c, true, place[2]])
	return options


func _smeltery_options() -> Array:
	var options := []
	var radius := float(data("smeltery").radius)
	for c in _spots("smeltery"):
		var r := Rect2i(c, size_of("smeltery"))
		var to_mine = _distance_to_nearest(r, "smeltery", "mine")
		var to_collector = _distance_to_nearest_collector(r, true, "smeltery")
		var to_burner = _distance_to_nearest(r, "smeltery", "charcoalburner")
		if to_collector == null and (to_burner == null or to_mine == null):
			continue
		var d := weighted_distance(to_mine, [[SM_COLLECTOR_DISTANCE_IMPORTANCE, to_collector],
				[SM_CHARCOAL_BURNER_DISTANCE_IMPORTANCE, to_burner]], radius * SM_DISTANCE_PENALTY)
		options.append([radius / d + rect_alignment(r) * SM_ALIGNMENT_IMPORTANCE, c, true])
	return options


func _toolmaker_options() -> Array:
	var options := []
	var radius := float(data("toolmaker").radius)
	for c in _spots("toolmaker"):
		var r := Rect2i(c, size_of("toolmaker"))
		var to_collector = _distance_to_nearest_collector(r, true, "toolmaker")
		if to_collector == null:
			continue
		var d := weighted_distance(to_collector, [[TM_SMELTERY_DISTANCE_IMPORTANCE, _distance_to_nearest(r, "toolmaker", "smeltery")],
				[TM_CHARCOAL_BURNER_DISTANCE_IMPORTANCE, _distance_to_nearest(r, "toolmaker", "charcoalburner")],
				[TM_LUMBERJACK_DISTANCE_IMPORTANCE, _distance_to_nearest(r, "toolmaker", "lumberjack")]], radius * TM_DISTANCE_PENALTY)
		options.append([radius / d + rect_alignment(r) * TM_ALIGNMENT_IMPORTANCE, c, true])
	return options


## CoastalTowerGoal.wants_tower: at war (NavyPlanner.at_war) with fewer towers than wanted.
func wants_tower() -> bool:
	return int(sm.ai.player.settler_level) >= int(COASTAL_TOWER_GOAL[3]) and sm.ai.navy_planner.at_war() \
		and own_buildings("woodentower").size() < TOWERS_AT_WAR


## missing_materials: the tower's materials (not gold) the settlement lacks while it wants
## one; they go to the top of its buy list (ResourceManager.manager_buysell).
func tower_materials_missing() -> Dictionary:
	if not wants_tower():
		return {}
	var out := {}
	var costs: Dictionary = data("woodentower").costs
	for r in costs:
		if r != "1" and int(sm.settlement.inventory.get(r, 0)) < int(costs[r]):
			out[r] = int(costs[r])
	return out


static func _centre(origin: Vector2i, size: Vector2i) -> Vector2i:  # Rect.center
	return Vector2i((2 * origin.x + size.x - 1) / 2, (2 * origin.y + size.y - 1) / 2)


## AbstractTower + TowerEvaluator: spots within 3 tiles of the sea; own buildings in its
## reach not covered by the warehouse's guns or a tower first, then the danger noted
## there, then sea not covered yet.
func _tower_options() -> Array:
	var sim = sm.ai.sim
	var size := size_of("woodentower")
	var guards := []  # [x, y, reach^2]
	var wh = sm.warehouse()
	if wh != null:
		var c := _centre(wh.origin, sim.size_of(wh))
		guards.append([c.x, c.y, sim.combat.BATTERY_RANGE * sim.combat.BATTERY_RANGE])
	for t in own_buildings("woodentower"):
		var c := _centre(t.origin, sim.size_of(t))
		guards.append([c.x, c.y, TOWER_REACH * TOWER_REACH])
	var guarded := func(px: float, py: float) -> bool:
		for g in guards:
			if (px - g[0]) ** 2 + (py - g[1]) ** 2 <= g[2]:
				return true
		return false
	var targets := []  # centres of the settlement's buildings that take cannon fire
	for b in sim.buildings:
		if is_same(sim.settlement_of(b), sm.settlement) and sim.combat.takes_cannon_fire(b):
			targets.append(_centre(b.origin, sim.size_of(b)))
	var reach2 := TOWER_REACH * TOWER_REACH
	var options := []
	for c in _spots("woodentower", false):
		if sim.tower_too_close("woodentower", c, str(sm.ai.player.id)):
			continue
		var near_coast := false
		for dx in range(-TOWER_COAST_DISTANCE, size.x + TOWER_COAST_DISTANCE):
			for dy in range(-TOWER_COAST_DISTANCE, size.y + TOWER_COAST_DISTANCE):
				if sim.sea.call(c + Vector2i(dx, dy)):
					near_coast = true
					break
			if near_coast:
				break
		if not near_coast:
			continue
		var centre := _centre(c, size)
		var buildings := 0
		for t in targets:
			if (t.x - centre.x) ** 2 + (t.y - centre.y) ** 2 <= reach2 and not guarded.call(t.x, t.y):
				buildings += 1
		var new_sea := 0
		for px in range(centre.x - TOWER_REACH, centre.x + TOWER_REACH + 1, SEA_STEP):
			for py in range(centre.y - TOWER_REACH, centre.y + TOWER_REACH + 1, SEA_STEP):
				if (px - centre.x) ** 2 + (py - centre.y) ** 2 <= reach2 and sim.sea.call(Vector2i(px, py)) \
						and not guarded.call(px, py):
					new_sea += 1
		if buildings == 0 and new_sea == 0:
			continue
		var danger: float = sm.ai.navy_planner.danger_near(Vector2(centre), TOWER_REACH, guarded)
		options.append([buildings * TOWER_BUILDING_IMPORTANCE + danger * TOWER_DANGER_IMPORTANCE
			+ new_sea * TOWER_NEW_SEA_IMPORTANCE + rect_alignment(Rect2i(c, size)) * TOWER_ALIGNMENT_IMPORTANCE,
			c, false])
	return options


## CannonFoundryEvaluator: as the toolmaker's, with the same personality values.
func _cannon_foundry_options() -> Array:
	var options := []
	var radius := float(data("cannonfoundry").radius)
	for c in _spots("cannonfoundry"):
		var r := Rect2i(c, size_of("cannonfoundry"))
		var to_collector = _distance_to_nearest_collector(r, true, "cannonfoundry")
		if to_collector == null:
			continue
		var d := weighted_distance(to_collector, [[TM_SMELTERY_DISTANCE_IMPORTANCE, _distance_to_nearest(r, "cannonfoundry", "smeltery")],
				[TM_CHARCOAL_BURNER_DISTANCE_IMPORTANCE, _distance_to_nearest(r, "cannonfoundry", "charcoalburner")],
				[TM_LUMBERJACK_DISTANCE_IMPORTANCE, _distance_to_nearest(r, "cannonfoundry", "lumberjack")]], radius * TM_DISTANCE_PENALTY)
		options.append([radius / d + rect_alignment(r) * TM_ALIGNMENT_IMPORTANCE, c, true])
	return options


func _stonemason_options() -> Array:
	var options := []
	var radius := float(data("stonemason").radius)
	for c in _spots("stonemason"):
		var r := Rect2i(c, size_of("stonemason"))
		var to_collector = _distance_to_nearest_collector(r, true, "stonemason")
		if to_collector == null:
			continue
		var d := weighted_distance(to_collector, [[ST_STONE_PIT_DISTANCE_IMPORTANCE, _distance_to_nearest(r, "stonemason", "stonepit")]],
				radius * ST_DISTANCE_PENALTY)
		options.append([radius / d + rect_alignment(r) * ST_ALIGNMENT_IMPORTANCE, c, true])
	return options


func _distance_to_nearest_collector(r: Rect2i, must_be_in_range := true, kind := ""):
	# (in squares: the same distances, without a rectangle and a square root per collector)
	var radius := int(data(kind).radius) if kind != "" else 0
	var sq: int = sm.production_builder.nearest_collector_sq(r, radius * radius if must_be_in_range else -1)
	return sqrt(float(sq)) if sq >= 0 else null


func _distance_to_nearest(r: Rect2i, kind: String, of_kind: String):
	var best = null
	for b in own_buildings(of_kind):
		var d := Geom.distance_rect_rect(r, Rect2i(b.origin, sm.ai.sim.size_of(b)))
		if d <= float(data(kind).radius):
			best = d if best == null or d < best else best
	return best


## BuildingEvaluator._weighted_distance
static func weighted_distance(main_component, others: Array, none_value: float) -> float:
	var weights := 0.0
	for o in others:
		weights += float(o[0])
	var result := (1.0 - weights) * (float(main_component) if main_component != null else none_value)
	for o in others:
		result += float(o[0]) * (float(o[1]) if o[1] != null else none_value)
	return result


func _brickyard_options() -> Array:
	var options := []
	var radius := float(data("brickyard").radius)
	for place in _turned_spots("brickyard"):
		var c: Vector2i = place[0]
		var r := Rect2i(c, place[1])
		var to_pit = _distance_to_nearest(r, "brickyard", "claypit")
		var to_collector = _distance_to_nearest_collector(r, true, "brickyard")
		if to_pit == null and to_collector == null:
			continue
		var d := weighted_distance(to_pit, [[BY_COLLECTOR_DISTANCE_IMPORTANCE, to_collector]], radius * BY_DISTANCE_PENALTY)
		options.append([radius / d + rect_alignment(r) * BY_ALIGNMENT_IMPORTANCE, c, true, place[2]])
	return options


## ProductionBuilder.have_deposit: a deposit of that good (or its pit) in the settlement.
func have_deposit(res: String) -> bool:
	for kind in DEPOSIT_KINDS.get(res, []):
		for b in own_buildings(kind):
			if int(b.get("inv", {}).get(res, 0)) > 0:
				return true
	return false


## The deposits of that good on the island that no settlement has yet.
func _free_deposits(res: String) -> Array:
	return _cached("free deposits " + res, func(): return _find_free_deposits(res))


func _find_free_deposits(res: String) -> Array:
	var kind: String = DEPOSIT_KINDS[res][0] if DEPOSIT_KINDS.has(res) else ""
	return sm.ai.main.objects.filter(func(o): return o.kind == kind and int(sm.ai.sim.island_of.get(o.origin, -1)) == sm.land_manager.island \
		and int(o.get("inv", {}).get(res, 0)) > 0 and sm.ai.sim.settlement_at(o.origin) == null)


## DepositCoverageGoal._improve_deposit_coverage: a storage tent nearest to a free deposit.
func _improve_deposit_coverage(res: String) -> String:
	if not sm.have_resources("storagetent"):
		return "need_resources"
	var deposits := _free_deposits(res)
	if deposits.is_empty():
		return "impossible"
	var pb = sm.production_builder
	var size := size_of("storagetent")
	var best = null
	var best_value := 0.0
	for c in _spots("storagetent", false):
		var r := Rect2i(c, size)
		var min_d = null
		for d in deposits:
			var dd := Geom.distance_rect_rect(r, Rect2i(d.origin, sm.ai.sim.size_of(d)))
			min_d = dd if min_d == null or dd < min_d else min_d
		var align := 0
		for t in outline_of(Geom.cells(r)):
			if sm.ai.main.ground.has(t) and (not pb.plan.has(t) or pb.plan[t] != "none"):  # not off the island
				align += 1
		var value: float = -(float(min_d) - align * DEPOSIT_ALIGNMENT_COEFFICIENT)
		if best == null or value > best_value:
			best = c
			best_value = value
	if best == null:
		return "impossible"
	if not sm.build("storagetent", best):
		return "unknown_error"
	pb.register(Geom.cells(Rect2i(best, size)), "reserved")
	pb.register([best], "storage")
	return "ok"


func _chain_result(r: String) -> String:
	return "skip" if r in ["all_built", "need_parent_first"] else r


## The capacity of the settlement's buildings of that kind for a good (per tick).
func production_of(kind: String, res: String) -> float:
	var level := expected_production(kind, res)
	if level <= 0.0:
		return 0.0
	var total := 0.0
	for b in own_buildings(kind):
		if kind == "butchery":
			total += level * _butchery_share(b)
		else:
			total += level * (sm.ai.sim.non_paused_utilization(b) if kind == "fisherman" else 1.0)
	return total


## AbstractBuilding.build of each kind the chains use.
func build_kind(kind: String, res: String) -> String:
	match kind:
		"lumberjack":
			return build_best("lumberjack", func(): return _lumberjack_options())
		"fisherman":
			return build_best("fisherman", func(): return _fisher_options())
		"claypit":
			return build_best("claypit", func(): return _clay_pit_options())
		"brickyard":
			return build_best("brickyard", func(): return _brickyard_options())
		"weaver":
			return build_best("weaver", func(): return _weaver_options())
		"distillery":
			return build_best("distillery", func(): return _distillery_options())
		"butchery":  # the port's meat chain
			return build_best("butchery", func(): return _butchery_options())
		"tobacconist":
			return build_best("tobacconist", func(): return _tobacconist_options())
		"brewery":
			return build_best("brewery", func(): return _brewery_options())
		"windmill":  # the port's bread: windmill and bakery by the farms with corn fields
			return build_best("windmill", func(): return _farm_goods_options("windmill", "cornfield",
					TC_FARM_DISTANCE_IMPORTANCE, TC_DISTANCE_PENALTY, TC_ALIGNMENT_IMPORTANCE))
		"bakery":
			return build_best("bakery", func(): return _farm_goods_options("bakery", "cornfield",
					TC_FARM_DISTANCE_IMPORTANCE, TC_DISTANCE_PENALTY, TC_ALIGNMENT_IMPORTANCE))
		"pastryshop":  # the port's candles: by the farms with alvearies
			return build_best("pastryshop", func(): return _farm_goods_options("pastryshop", "alvearies",
					TC_FARM_DISTANCE_IMPORTANCE, TC_DISTANCE_PENALTY, TC_ALIGNMENT_IMPORTANCE))
		"mine":
			return build_best("mine", func(): return _pit_options("mine", RAW_IRON))
		"stonepit":
			return build_best("stonepit", func(): return _pit_options("stonepit", STONE_DEPOSIT))
		"charcoalburner":
			return build_best("charcoalburner", func(): return _charcoal_burner_options())
		"smeltery":
			return build_best("smeltery", func(): return _smeltery_options())
		"toolmaker":
			return build_best("toolmaker", func(): return _toolmaker_options())
		"cannonfoundry":
			return build_best("cannonfoundry", func(): return _cannon_foundry_options())
		"stonemason":
			return build_best("stonemason", func(): return _stonemason_options())
		"saltponds":
			return build_best("saltponds", func(): return _salt_ponds_options())
		"tavern":  # AbstractVillageBuilding.build
			return sm.village_builder.build_village_building("tavern")
		"farm":
			return build_farm(FIELD_FOR.get(res, ""))
		"potatofield", "pasture", "sugarfield", "tobaccofield", "hopfield", "pigsty", "cattlerun", "chickenrun", "cornfield", "alvearies":
			return build_field(kind)
	return "impossible"


# --- AbstractBuilding.build --------------------------------------------------------------

## The evaluators from best to worst value; the first that is not impossible decides.
## options_of gives the evaluators: only called once the goods are there (the fork's
## AbstractBuilding.build checks have_resources first; the port evaluated every spot of a
## brickyard, 37 ms, also when it could not pay it).
func build_best(kind: String, options_of: Callable) -> String:
	if not sm.have_resources(kind):
		return "need_resources"
	var options: Array = options_of.call()
	options.sort_custom(func(a, b): return a[0] > b[0])
	for o in options:
		var result := _execute(kind, o)
		if result != "impossible":
			return result
	return "impossible"


## BuildingEvaluator.execute: goods for the building and its road, the road, the building.
func _execute(kind: String, option: Array) -> String:
	var origin: Vector2i = option[1]
	var pb = sm.production_builder
	var orientation: int = option[3] if option.size() > 3 else 0
	var size := size_of(kind) if orientation == 0 else _turned(size_of(kind))
	var rect := Rect2i(origin, size)
	var path = []
	if option[2]:  # need_collector_connection
		path = pb.road_to(sm.loading_area(kind, rect, sm.ai.main.placing_rotation(kind, origin)), rect)
		if path == null:
			return "impossible"
		var costs: Dictionary = data(kind).costs.duplicate()
		var new_tiles: int = path.filter(func(c): return not sm.ai.main.roads.has(c)).size()
		for r in world().trail_costs:
			costs[r] = int(costs.get(r, 0)) + int(world().trail_costs[r]) * new_tiles
		if not sm.ai.sim.can_afford(costs, 1, sm.settlement):
			return "need_resources"
		if not pb.build_road(path):
			return "impossible"
	if not sm.build(kind, origin, orientation):
		return "unknown_error"
	pb.register(Geom.cells(rect), "reserved")
	pb.register([origin], kind)
	if kind == "mine":
		pb.release_mine_way()
	if kind == "lumberjack":
		_plant_forest(origin)
	return "ok"


# --- candidate spots ---------------------------------------------------------------------

## _get_buildability_intersection: free in the production plan (or the coast), in the
## settlement, buildable; with a collector connection also in a collector's reach.
func _spots(kind: String, need_collector := true) -> Array:
	return _cached("spots %s %s" % [kind, need_collector], func(): return _find_spots(kind, need_collector))




## The tiles of the production plan by what may be built there (once per change):
## "plain": free in the plan, own settlement, flat land; "land": also no road and nothing
## that cannot be built upon (what the build rules ask of an ordinary building);
## "coast": free coast tiles of the settlement.
func free_tiles() -> Dictionary:
	return _cached("free tiles", _free_tiles)


func _free_tiles() -> Dictionary:
	var pb = sm.production_builder
	var main = sm.ai.main
	var coast: Dictionary = sm.land_manager.coast_cells()
	var plain := {}
	var land := {}
	var shore := {}
	for c in pb.plan:
		if not sm.in_settlement(c):
			continue
		if coast.has(c):
			if not main.roads.has(c):
				shore[c] = true
			continue
		if pb.plan[c] != "none" or not main._land(c):
			continue
		plain[c] = true
		var o = main.occupied.get(c)
		if not main.roads.has(c) and (o == null or main._buildable_upon(o)):
			land[c] = true
	return {"plain": plain, "land": land, "coast": shore}


## Free plan tiles in the settlement that are neither flat land nor coast (none on most
## islands; kept so the full rules see the same origins as before).
func _free_other(free: Dictionary) -> Array:
	var pb = sm.production_builder
	var out := []
	for c in pb.plan:
		if pb.is_free(c) and sm.in_settlement(c) and not free.plain.has(c) and not free.coast.has(c):
			out.append(c)
	return out


## iter_potential_locations: [origin, size, orientation], a building that is not square also
## the other way round (orientation 1).
func _turned_spots(kind: String) -> Array:
	var size := size_of(kind)
	var out := _spots(kind).map(func(c): return [c, size, 0])
	if size.x != size.y:
		out.append_array(_cached("spots turned " + kind, func(): return _find_spots(kind, true, true)).map(
			func(c): return [c, _turned(size), 1]))
	return out


static func _turned(size: Vector2i) -> Vector2i:
	return Vector2i(size.y, size.x)


func _find_spots(kind: String, need_collector: bool, turned := false) -> Array:
	var pb = sm.production_builder
	var size := _turned(size_of(kind)) if turned else size_of(kind)
	var d := data(kind)
	# an ordinary building: every tile free flat land; coastal, ocean and mine buildings
	# keep the full build rules
	var simple: bool = not d.get("coast", false) and not d.get("ocean", false) and d.get("mine_for") == null
	var free := free_tiles()
	var out := []
	# the origin must be free itself: simple buildings need flat free land there, the others
	# a free plan tile (flat or coast)
	var keys: Array = free.land.keys() if simple else free.plain.keys() + free.coast.keys() + _free_other(free)
	keys.sort()
	# simple: free land along x from each tile (a spot fits where every row has room for it;
	# the same test as each tile, without looking at every tile of every spot)
	var runs: Dictionary = _cached("land runs", _land_runs) if simple else {}
	for c in keys:
		if not pb.is_free(c):
			continue
		var ok := true
		if simple:
			for dy in size.y:
				if int(runs.get(c + Vector2i(0, dy), 0)) < size.x:
					ok = false
					break
		else:
			for c2 in Geom.cells(Rect2i(c, size)):
				if not pb.is_free(c2) or not sm.in_settlement(c2):
					ok = false
					break
		if not ok or (not simple and not sm.ai.main.can_build(kind, c, 45, false, sm.ai.player.id)):
			continue
		if need_collector and not pb.in_collector_reach(Rect2i(c, size)):
			continue
		out.append(c)
	return out


## The free land tiles (free_tiles().land) in a row from each one along x, itself counted.
func _land_runs() -> Dictionary:
	var land: Dictionary = free_tiles().land
	var keys := land.keys()
	keys.sort()  # by x, then y: the right neighbour comes later
	var runs := {}
	for i in range(keys.size() - 1, -1, -1):
		var c: Vector2i = keys[i]
		runs[c] = 1 + int(runs.get(c + Vector2i(1, 0), 0))
	return runs


func alignment(outline: Array) -> int:
	var pb = sm.production_builder
	var a := 0
	for c in outline:
		if sm.land_manager.roads.has(c):
			a += ALIGNMENT_ROAD
		elif pb.plan.has(c):
			if pb.plan[c] != "none":
				a += ALIGNMENT_PRODUCTION_BUILDING
		elif sm.in_settlement(c):
			var o = sm.ai.main.occupied.get(c)
			if o != null and not sm.ai.main._buildable_upon(o):
				a += ALIGNMENT_OTHER_BUILDING
		else:
			a += ALIGNMENT_EDGE
	return a


## alignment(outline_of(Geom.cells(r))), the same sum without building the lists (the spot
## scoring of a big feeder island asked it ~2000 times in a row: 34 ms).
func rect_alignment(r: Rect2i) -> int:
	var pb_plan: Dictionary = sm.production_builder.plan
	var roads: Dictionary = sm.land_manager.roads
	var main = sm.ai.main
	var occupied: Dictionary = main.occupied
	var claimed: Dictionary = sm.ai.sim.claimed
	var own = sm.settlement
	var a := 0
	var w := r.size.x
	var h := r.size.y
	for i in 2 * (w + h):
		var c: Vector2i
		if i < w:
			c = Vector2i(r.position.x + i, r.position.y - 1)
		elif i < 2 * w:
			c = Vector2i(r.position.x + i - w, r.position.y + h)
		elif i < 2 * w + h:
			c = Vector2i(r.position.x - 1, r.position.y + i - 2 * w)
		else:
			c = Vector2i(r.position.x + w, r.position.y + i - 2 * w - h)
		if roads.has(c):
			a += ALIGNMENT_ROAD
		elif pb_plan.has(c):
			if pb_plan[c] != "none":
				a += ALIGNMENT_PRODUCTION_BUILDING
		elif is_same(claimed.get(c), own):
			var o = occupied.get(c)
			if o != null and not main._buildable_upon(o):
				a += ALIGNMENT_OTHER_BUILDING
		else:
			a += ALIGNMENT_EDGE
	return a


## The tiles around a set of tiles (sharing a side).
static func outline_of(cells: Array) -> Array:
	var inside := {}
	for c in cells:
		inside[c] = true
	var out := {}
	for c in cells:
		for m in MOVES:
			if not inside.has(c + m):
				out[c + m] = true
	return out.keys()


## Rect.get_radius_coordinates: the tiles within the radius of the rectangle (not itself
## unless include_self).
static var _radius_offsets := {}  # [size, radius, include_self] -> offsets from the origin


static func radius_cells(r: Rect2i, radius: int, include_self := false) -> Array:
	var out := []
	for o in radius_offsets(r.size, radius, include_self):
		out.append(r.position + o)
	return out


## radius_cells of a rectangle at the origin (kept): add the rectangle's position.
static func radius_offsets(size: Vector2i, radius: int, include_self := false) -> Array:
	var key := [size, radius, include_self]
	if not _radius_offsets.has(key):
		_radius_offsets[key] = _radius_cells(Rect2i(Vector2i.ZERO, size), radius, include_self)
	return _radius_offsets[key]


static func _radius_cells(r: Rect2i, radius: int, include_self: bool) -> Array:
	var out := []
	for x in range(r.position.x - radius, r.end.x + radius):
		for y in range(r.position.y - radius, r.end.y + radius):
			var p := Vector2i(x, y)
			if not include_self and r.has_point(p):
				continue
			if Geom.distance_rect_rect_sq(r, Rect2i(p, Vector2i.ONE)) <= radius * radius:
				out.append(p)
	return out


## The port's: a tool chain building (or the first brickyard) with no free spot may stand in
## a lumberjack's planned forest (the trees there are cut; seed 3 Easy: a clay pit, no room
## for its brickyard, no bricks ever). On a small island the fields and forests took all the
## room before the Settlers opened the smeltery (seed 3, Hard: no 4 x 4 spot, no tools ever).
func _build_in_forest(kind: String, res := TOOLS) -> String:
	var pb = sm.production_builder
	var forest := []
	for c in pb.plan:
		if pb.plan[c] == "tree":
			forest.append(c)
	if forest.is_empty():
		return "impossible"
	pb.register(forest, "none")
	var result := build_kind(kind, res)
	if result != "ok":
		pb.register(forest, "tree")
	else:
		pb.register(forest.filter(func(c): return pb.plan.get(c) == "none"), "tree")
	return result


# --- LumberjackEvaluator -----------------------------------------------------------------

func _lumberjack_options() -> Array:
	var pb = sm.production_builder
	var radius := int(data("lumberjack").radius)
	var size := size_of("lumberjack")
	var coast: Dictionary = sm.land_manager.coast_cells()
	var options := []
	var plan: Dictionary = pb.plan
	var offsets: Array = radius_offsets(size, radius)  # (no array of tiles per spot: was 36 ms)
	for c in _spots("lumberjack"):
		var area := 0
		for o in offsets:
			var t: Vector2i = c + o
			var purpose = plan.get(t)
			if purpose != null and not coast.has(t):
				if purpose == "none":
					area += LJ_NEW_TREE
				elif purpose == "tree":
					area += LJ_SHARED_TREE
		area = mini(area, LJ_MAX_FOREST_VALUE)
		if area < LJ_MIN_FOREST_VALUE:
			continue
		options.append([area + alignment(_outline_at(c, size, radius)) * LJ_ALIGNMENT_IMPORTANCE, c, true])
	return options


static var _outlines := {}  # [size, radius] -> the outline of the reach, from the origin


func _outline_at(c: Vector2i, size: Vector2i, radius: int) -> Array:
	var key := [size, radius]
	if not _outlines.has(key):
		_outlines[key] = outline_of(radius_cells(Rect2i(Vector2i.ZERO, size), radius, true))
	var out := []
	for o in _outlines[key]:
		out.append(c + o)
	return out


## LumberjackEvaluator.execute: the free tiles in its reach become forest - the trees
## there are kept, the empty settlement tiles get young trees while the gold lasts.
func _plant_forest(origin: Vector2i) -> void:
	var pb = sm.production_builder
	var main = sm.ai.main
	var coast: Dictionary = sm.land_manager.coast_cells()
	var forest := []
	for t in radius_cells(Rect2i(origin, size_of("lumberjack")), int(data("lumberjack").radius)):
		if not pb.plan.has(t) or pb.plan[t] != "none" or coast.has(t):
			continue
		var o = main.occupied.get(t)
		if o != null and o.kind == "tree":
			forest.append(t)
		elif sm.in_settlement(t) and o == null and not main.roads.has(t):
			if not sm.ai.sim.can_afford(data("tree").costs, 1, sm.settlement):
				break
			if main._plant_tree(t, sm.ai.player.id):  # it pays from the settlement there
				forest.append(t)
	pb.register(forest, "tree")


# --- FisherEvaluator ---------------------------------------------------------------------

## The fish a fisherman at c would reach (kept for good: fish deposits never move).
func fish_near(c: Vector2i) -> Array:
	if not _fish_near_cache.has(c):
		_fish_near_cache[c] = _fish_near(c)
	return _fish_near_cache[c]


var _fish_deposits = null  # the map's fish (they never move)
var _fish_near_cache := {}


## World.fish_indexer.get_buildings_in_range(coords): the fish within the fisher's radius
## of the point (not of the whole building), nearest first, then by top, bottom, left,
## right (BuildingIndex sorts its tuples so).
func _fish_near(c: Vector2i) -> Array:
	var radius := int(data("fisherman").radius)
	if _fish_deposits == null:
		_fish_deposits = sm.ai.main.objects.filter(func(o): return o.kind == "fishdeposit")
	var found := []
	for o in _fish_deposits:
		var r := Rect2i(o.origin, size_of("fishdeposit"))
		var d := Geom.distance_rect_rect_sq(Rect2i(c, Vector2i.ONE), r)
		if d <= radius * radius:
			found.append([d, r.position.y, r.end.y - 1, r.position.x, r.end.x - 1, o])
	found.sort_custom(func(a, b):
		for i in 5:
			if a[i] != b[i]:
				return a[i] < b[i]
		return false)
	return found.map(func(e): return e[5])


func _fisher_options() -> Array:
	var spots := _spots("fisherman")
	var pool := spots.duplicate()
	var sample := []
	for i in mini(pool.size(), FISHER_MAX_OPTIONS):
		var j: int = sm.ai.rng.randi_range(0, pool.size() - 1)
		sample.append(pool[j])
		pool.remove_at(j)
	var options := []
	var r_size := size_of("fisherman")
	for c in sample:
		var tiles_used := 0.0
		var value := 0.0
		var last_usable: int = sm.ai.sim.tick - 60 * TPS
		var bodies := {}  # the waters its tiles touch
		for t in Geom.cells(Rect2i(c, r_size)):
			bodies[sm.ai.main.shallow_water_body(t)] = true
		for f in fish_near(c):  # the indexer's order: nearest to the origin first
			if int(f.get("last_usage_tick", -1000000)) > last_usable:
				continue  # the fish deposit seems to be in use already
			if not bodies.has(sm.ai.main.shallow_water_body(f.origin)):
				continue  # in another water: out of its reach
			var d := Geom.distance_rect_rect(Rect2i(c, r_size), Rect2i(f.origin, size_of("fishdeposit"))) + 1.0
			if tiles_used >= REFILL_CYCLE_IN_TILES:
				value += minf(1.0, (3 * REFILL_CYCLE_IN_TILES - tiles_used) / d) / 10.0
			else:
				value += minf(1.0, (REFILL_CYCLE_IN_TILES - tiles_used) / d)
			tiles_used += d
			if tiles_used >= 3 * REFILL_CYCLE_IN_TILES:
				break
		if value < 1.5:
			continue
		options.append([value, c, true])
	return options


# --- SignalFireEvaluator -----------------------------------------------------------------

func _signal_fire_options() -> Array:
	var wh = sm.warehouse()
	if wh == null:
		return []
	var radius := int(data("signalfire").radius)
	var in_reach := {}
	for t in radius_cells(Rect2i(wh.origin, sm.ai.sim.size_of(wh)), radius):
		in_reach[t] = true
	var options := []
	for c in _spots("signalfire", false):
		if not in_reach.has(c):
			continue
		var sea := 0
		for t in radius_cells(Rect2i(c, Vector2i.ONE), radius):
			if sm.ai.main.sea_cells.has(t):
				sea += 1
		var outline := outline_of([c])
		options.append([sea + alignment(outline) * SF_ALIGNMENT_IMPORTANCE, c, false])
	return options


# --- farms and fields (building/farm.py, building/field.py) ------------------------------

const FIELD_FOR := {"5": "potatofield", "10": "pasture", "18": "sugarfield", "31": "tobaccofield", "90": "hopfield",
	"36": "pigsty", "35": "cattlerun", "43": "cornfield", "60": "alvearies"}  # AbstractFarm.get_purpose
const FIELD_POS := [Vector2i(0, 0), Vector2i(0, 1), Vector2i(0, 2), Vector2i(1, 0), Vector2i(1, 1),
	Vector2i(1, 2), Vector2i(2, 0), Vector2i(2, 1), Vector2i(2, 2)]
const FIELD_OFFSETS := [Vector2i(-3, -3), Vector2i(-3, 0), Vector2i(-3, 3), Vector2i(0, -3), Vector2i(0, 3),
	Vector2i(3, -3), Vector2i(3, 0), Vector2i(3, 3),
	Vector2i(-4, -3), Vector2i(-4, 0), Vector2i(-4, 3), Vector2i(-3, -4), Vector2i(-3, 4), Vector2i(0, -4),
	Vector2i(0, 4), Vector2i(3, -4), Vector2i(3, 4), Vector2i(4, -3), Vector2i(4, 0), Vector2i(4, 3),
	Vector2i(-4, -4), Vector2i(-4, 4), Vector2i(4, -4), Vector2i(4, 4)]
const ROAD_CONFIGS := [Vector2i(0, -1), Vector2i(0, 3), Vector2i(-1, 0), Vector2i(3, 0)]


## _refresh_unused_fields: the planned spots of that field kind still free of buildings.
func unused_fields(kind: String) -> Array:
	return _cached("unused " + kind, func(): return _unused_fields(kind))


func _unused_fields(kind: String) -> Array:
	var pb = sm.production_builder
	var main = sm.ai.main
	var out := []
	var keys: Array = pb.plan.keys()
	keys.sort()
	for c in keys:
		if pb.plan[c] != kind:
			continue
		var usable := true
		for d in FIELD_POS:
			var t: Vector2i = c + d
			if not main.ground.has(t):
				usable = false
				break
			var o = main.occupied.get(t)
			if o != null and not main._buildable_upon(o):
				usable = false
				break
		if usable:
			out.append(c)
	return out


## FarmOptionCache: 3x3 field spots, farm spots (also in a collector's reach), road spots.
func _farm_cache() -> Dictionary:
	return _cached("farm", _make_farm_cache)


func _make_farm_cache() -> Dictionary:
	var pb = sm.production_builder
	var field_spots := {}
	var keys: Array = pb.plan.keys()
	var plain: Dictionary = free_tiles().plain
	for c in keys:
		var ok := true
		for d in FIELD_POS:
			if not plain.has(c + d):
				ok = false
				break
		if ok:
			field_spots[c] = true
	var farm_spots := {}
	for c in field_spots:
		if pb.in_collector_reach(Rect2i(c, Vector2i(3, 3))):
			farm_spots[c] = true
	var road_spots := plain.duplicate()
	for c in sm.land_manager.roads:
		road_spots[c] = true
	var raw := _farm_raw_options(farm_spots, field_spots, road_spots)
	var max_fields := 0
	for o in raw:
		max_fields = maxi(max_fields, int(o[0]))
	return {"field": field_spots, "farm": farm_spots, "road": road_spots, "raw": raw, "max_fields": max_fields}


func max_fields_per_farm() -> int:
	return int(_farm_cache().max_fields)


## _get_raw_options: farm spots with a straight road of 9 on one side and their likely
## number of fields; [fields, origin, road config].
func _farm_raw_options(farm_spots: Dictionary, field_spots: Dictionary, road_spots: Dictionary) -> Array:
	var row3 := {}
	var col3 := {}
	for c in farm_spots:
		var r := 1
		if field_spots.has(c + Vector2i(-3, 0)):
			r += 1
		if field_spots.has(c + Vector2i(3, 0)):
			r += 1
		row3[c] = r
		var k := 1
		if field_spots.has(c + Vector2i(0, -3)):
			k += 1
		if field_spots.has(c + Vector2i(0, 3)):
			k += 1
		col3[c] = k
	var road_row3 := {}
	var road_col3 := {}
	for c in road_spots:
		if road_spots.has(c + Vector2i(2, 0)) and road_spots.has(c + Vector2i(1, 0)):
			road_row3[c] = true
		if road_spots.has(c + Vector2i(0, 2)) and road_spots.has(c + Vector2i(0, 1)):
			road_col3[c] = true
	var road_row9 := {}
	for c in road_row3:
		if road_row3.has(c + Vector2i(-3, 0)) and road_row3.has(c + Vector2i(3, 0)):
			road_row9[c] = true
	var road_col9 := {}
	for c in road_col3:
		if road_col3.has(c + Vector2i(0, -3)) and road_col3.has(c + Vector2i(0, 3)):
			road_col9[c] = true
	var raw := []
	var sorted_spots := farm_spots.keys()
	sorted_spots.sort()
	for c in sorted_spots:
		var row_score: int = int(row3[c]) - 1
		if road_row9.has(c + Vector2i(0, -1)):
			var score := row_score + int(row3.get(c + Vector2i(0, -4), 0)) + int(row3.get(c + Vector2i(0, 3), 0))
			if score > 0:
				raw.append([score, c, 0])
		if road_row9.has(c + Vector2i(0, 3)):
			var score := row_score + int(row3.get(c + Vector2i(0, -3), 0)) + int(row3.get(c + Vector2i(0, 4), 0))
			if score > 0:
				raw.append([score, c, 1])
		var col_score: int = int(col3[c]) - 1
		if road_col9.has(c + Vector2i(-1, 0)):
			var score := col_score + int(col3.get(c + Vector2i(-4, 0), 0)) + int(col3.get(c + Vector2i(3, 0), 0))
			if score > 0:
				raw.append([score, c, 2])
		if road_col9.has(c + Vector2i(3, 0)):
			var score := col_score + int(col3.get(c + Vector2i(-3, 0), 0)) + int(col3.get(c + Vector2i(4, 0), 0))
			if score > 0:
				raw.append([score, c, 3])
	return raw


## AbstractFarm.get_evaluators + build: the best farm plans (most fields) and changing an
## unused field's kind; the first that is not impossible is built.
func build_farm(field_kind: String) -> String:
	if field_kind == "":
		return "need_resources"
	var cache := _farm_cache()
	var buckets := []
	for i in 9:
		buckets.append([])
	for o in cache.raw:
		buckets[mini(int(o[0]), 8)].append(o)
	var left := FARM_MAX_OPTIONS
	var chosen := []
	for i in range(8, 0, -1):
		if buckets[i].size() > left:
			var pool: Array = buckets[i].duplicate()
			for k in left:
				var j: int = sm.ai.rng.randi_range(0, pool.size() - 1)
				chosen.append(pool[j])
				pool.remove_at(j)
			left = 0
		else:
			chosen.append_array(buckets[i])
			left -= buckets[i].size()
		if left == 0:
			break
	var options := []  # [value, type, data]
	var positive := _positive_alignment()
	for o in chosen:
		var e = _farm_evaluator(o[1], ROAD_CONFIGS[o[2]], int(cache.max_fields), field_kind, cache, positive)
		if e != null:
			options.append(e)
	for kind in FIELDS_KINDS:
		if kind == field_kind:
			continue
		for c in (_pen_spots(unused_fields(kind), field_kind) if field_kind in PENS else unused_fields(kind)):
			options.append([ADD_FIELD_VALUE[field_kind] - REMOVE_UNUSED_FIELD_PENALTY.get(kind, 0.0), "modify", c])
	options.sort_custom(func(a, b): return a[0] > b[0])
	if options.is_empty():  # no room for a farm with fields, no field to change: a feeder island
		sm.no_farm_room_tick = sm.ai.sim.tick
		return _replace_surplus_field(field_kind)
	# the port's: room first, then the goods; "need_resources" for a farm that has no room made the
	# whole settlement wait (seed 2 Easy: full island, textile and meat waited, no tavern for 80 min)
	if not sm.have_resources("farm"):
		# lately every plan failed at building (the plans' cache is coarser): no waiting for goods
		return "impossible" if sm.short_of_farm_room() else "need_resources"
	for e in options:
		var r := _execute_farm_option(e, field_kind)
		if r != "impossible":
			return r
	sm.no_farm_room_tick = sm.ai.sim.tick  # every plan failed: as full as no plan at all
	return _replace_surplus_field(field_kind)


# the port's: the good each field ends up as, and how much of it in store counts as a surplus
const REPLACE_FIELD_TICKS := 3 * 60 * TPS
const REPLACE_LACKING_TICKS := 60 * TPS
const FIELD_FINAL := {"potatofield": ["5", 150], "chickenrun": ["5", 150], "pasture": ["3", 60],
	"sugarfield": ["22", 60], "tobaccofield": ["32", 60], "hopfield": ["91", 60], "cornfield": ["152", 60],
	"pigsty": ["151", 60], "cattlerun": ["151", 60], "alvearies": ["56", 30]}  # pens too: seed 8 sat on 295 meat without room for corn


## The port's: no room for another farm. A field whose good the player has plenty of gives
## its place to the wanted one (hops, corn, tobacco), so a full island still makes what its
## houses need. "impossible" when there is none.
func _replace_surplus_field(field_kind: String) -> String:
	if not FIELD_FINAL.has(field_kind):
		return "impossible"
	if not sm.have_resources(field_kind):
		return "need_resources"
	var wanted: String = FIELD_FINAL[field_kind][0]
	# one at a time: the stock must follow; a good the houses lack waits less (seed 6: Hard's
	# meat, 0 from minute 90, lost every turn to the hop fields, whose swap needs no boards, and
	# its houses fell from 1060 to 722 people)
	var since: int = sm.ai.sim.tick - sm.field_replaced_tick
	if since < REPLACE_LACKING_TICKS or (since < REPLACE_FIELD_TICKS and not lacking_goods().has(wanted)):
		return "impossible"
	# a swap before its turn takes only a field whose good is in store twice over (at 45 s and
	# the plain surplus the swaps chased each other: seed 3 lost its candles, Easy's game its
	# liquor and salt)
	var surplus := 1 if since >= REPLACE_FIELD_TICKS else 2
	var stock := {}
	for o in sm.ai.settlement_managers:
		for r in o.settlement.inventory:
			stock[r] = int(stock.get(r, 0)) + int(o.settlement.inventory[r])
	# pens whose animals no butchery gets, with no room for one near them, first: they feed nobody
	if not field_kind in PENS:
		var idle := _idle_pens()
		if not idle.is_empty():
			return _swap_field(idle[0], field_kind)
	var kinds: Array = FIELD_FINAL.keys()
	kinds.sort()
	for kind in kinds:
		var e: Array = FIELD_FINAL[kind]
		if kind == field_kind or e[0] == wanted or int(stock.get(e[0], 0)) < int(e[1]) * surplus \
				or lacking_goods().has(e[0]):
			continue
		var fields: Array = _swappable(own_buildings(kind), field_kind)
		if fields.is_empty():
			continue
		return _swap_field(fields[0], field_kind)
	if not own_buildings(field_kind).is_empty() or surplus > 1:
		return "impossible"
	# none of the wanted field at all (seed 10: no corn, so no mill, no bakery, no merchants):
	# the kind with the most fields gives up one, as long as it keeps one and its own good
	# is not short too
	var best: Array = []
	for kind in kinds:
		var e: Array = FIELD_FINAL[kind]
		if kind == field_kind or e[0] == wanted or int(stock.get(e[0], 0)) < SWAP_KEEP_STOCK:
			continue
		var fields: Array = own_buildings(kind)
		if fields.size() >= 2 and not _swappable(fields, field_kind).is_empty() \
				and (best.is_empty() or fields.size() > best.size()):
			best = _swappable(fields, field_kind)
	if best.is_empty():
		return "impossible"
	return _swap_field(best[0], field_kind)


func _idle_pens() -> Array:
	var farms := unserved_meat_farms()
	if farms.is_empty() or not _butchery_options().is_empty():
		return []
	var radius := float(data("farm").radius)
	var near := func(pen: Dictionary, f: Dictionary) -> bool:
		return Geom.distance_rect_rect(Rect2i(pen.origin, sm.ai.sim.size_of(pen)), Rect2i(f.origin, sm.ai.sim.size_of(f))) <= radius
	var served: Array = own_buildings("farm").filter(_served_farm)
	var out := []
	for kind in PENS:
		for pen in own_buildings(kind):
			if farms.any(func(f): return near.call(pen, f)) and not served.any(func(f): return near.call(pen, f)):
				out.append(pen)
	return out


const SWAP_KEEP_STOCK := 20  # the good of a field given up without a surplus: at least this in store


## The fields that may become this kind: a pen only where a butchery gets its animals.
func _swappable(fields: Array, field_kind: String) -> Array:
	if not field_kind in PENS:
		return fields
	return fields.filter(func(f): return not _pen_spots([f.origin], field_kind).is_empty())


func _swap_field(f: Dictionary, field_kind: String) -> String:
	var c: Vector2i = f.origin
	sm.ai.tear(f)
	if not sm.build(field_kind, c):
		return "unknown_error"
	sm.production_builder.register([c], field_kind)
	sm.field_replaced_tick = sm.ai.sim.tick
	return "ok"


const PENS := ["pigsty", "cattlerun"]
const FIELDS_KINDS := ["potatofield", "pasture", "sugarfield", "tobaccofield", "hopfield", "pigsty", "cattlerun", "chickenrun",
	"cornfield", "alvearies"]


func _positive_alignment() -> Dictionary:
	var out := {}
	for c in sm.land_manager.coast_cells():
		out[c] = true
	for c in sm.land_manager.roads:
		out[c] = true
	for c in sm.village_builder.plan:
		out[c] = true
	for c in sm.production_builder.plan:
		if sm.production_builder.plan[c] != "none":
			out[c] = true
	return out


## FarmEvaluator.create: the road row, up to 8 fields at the field offsets, the farm.
func _farm_evaluator(farm: Vector2i, road: Vector2i, min_fields: int, field_kind: String, cache: Dictionary,
		positive: Dictionary):
	var plan := {}
	var existing_roads := 0
	for k in range(-3, 6):
		var c := farm + (Vector2i(k, road.y) if road.x == 0 else Vector2i(road.x, k))
		if not cache.road.has(c):
			return null
		plan[c] = "road"
		if sm.land_manager.roads.has(c):
			existing_roads += 1
	var fields := 0
	for off in FIELD_OFFSETS:
		if fields >= 8:
			break
		var c: Vector2i = farm + off
		if not cache.field.has(c):
			continue
		var fits := true
		for d in FIELD_POS:
			if plan.has(c + d):
				fits = false
				break
		if not fits:
			continue
		fields += 1
		for d in FIELD_POS:
			plan[c + d] = "reserved"
		plan[c] = field_kind
	if fields < min_fields:
		return null
	for d in FIELD_POS:
		plan[farm + d] = "reserved"
	plan[farm] = "farm"
	var alignment := 0
	var lo := Vector2i(1 << 30, 1 << 30)
	var hi := Vector2i(-(1 << 30), -(1 << 30))
	for c in plan:
		lo = Vector2i(mini(lo.x, c.x), mini(lo.y, c.y))
		hi = Vector2i(maxi(hi.x, c.x), maxi(hi.y, c.y))
		for m in MOVES:
			if not plan.has(c + m) and positive.has(c + m):
				alignment += 1
	var immediate := 0
	for k in [-4, 6]:
		var c := farm + (Vector2i(k, road.y) if road.x == 0 else Vector2i(road.x, k))
		if sm.land_manager.roads.has(c):
			immediate += FARM_IMMEDIATE_CONNECTION_ROAD
		elif sm.production_builder.plan.get(c, "") == "none":
			immediate += FARM_IMMEDIATE_CONNECTION_FREE
	var extra_space := (hi.x - lo.x + 1) * (hi.y - lo.y + 1) - 9 * (fields + 2)
	var value := fields + existing_roads * FARM_EXISTING_ROAD_IMPORTANCE + alignment * FARM_ALIGNMENT_IMPORTANCE \
			- extra_space * FARM_WASTED_SPACE_PENALTY + immediate * FARM_IMMEDIATE_CONNECTION_IMPORTANCE
	return [value, "farm", [farm, plan]]


## FarmEvaluator.execute / ModifiedFieldEvaluator.execute.
func _execute_farm_option(e: Array, field_kind: String) -> String:
	var pb = sm.production_builder
	if e[1] == "modify":  # build the wanted field on an unused spot of another kind
		var c: Vector2i = e[2]
		if not sm.have_resources(field_kind):
			return "need_resources"
		if not sm.build(field_kind, c):
			return "unknown_error"
		pb.register([c], field_kind)
		return "ok"
	var farm: Vector2i = e[2][0]
	var plan: Dictionary = e[2][1]
	pb.version += 1
	var old := {}
	for c in plan:
		if plan[c] != "road":
			old[c] = pb.plan.get(c)
			pb.plan[c] = plan[c]
	var path = pb.road_to(Rect2i(farm, size_of("farm")), Rect2i(farm, size_of("farm")))
	var undo := func():
		pb.version += 1
		for c in old:
			if old[c] == null:
				pb.plan.erase(c)
			else:
				pb.plan[c] = old[c]
	if path == null:
		undo.call()
		return "impossible"
	var costs: Dictionary = data("farm").costs.duplicate()
	var new_tiles: int = path.filter(func(c): return not sm.ai.main.roads.has(c)).size()
	for r in world().trail_costs:
		costs[r] = int(costs.get(r, 0)) + int(world().trail_costs[r]) * new_tiles
	if not sm.ai.sim.can_afford(costs, 1, sm.settlement):
		undo.call()
		return "need_resources"
	if not pb.build_road(path) or not sm.build("farm", farm):
		undo.call()
		return "unknown_error"
	pb.version += 1  # the road strip is not kept free: the fork's execute leaves it out
	return "ok"


## Use an existing farm's empty field plots to produce food without spending tools
## on a new farm or fisherman during the first settlement's tool bootstrap.
func _bootstrap_food_field() -> String:
	var result := build_field("potatofield")
	if result != "need_parent_first":
		return result
	for kind in FIELDS_KINDS:
		if kind == "potatofield":
			continue
		var spots := unused_fields(kind)
		if not spots.is_empty():
			return _execute_farm_option([0.0, "modify", spots[0]], "potatofield")
	return "skip"


## AbstractField.build: the first unused spot of its kind, else the farm must come first.
func build_field(kind: String) -> String:
	var spots := unused_fields(kind)
	if spots.is_empty():
		return "need_parent_first"
	if kind in PENS:
		spots = _pen_spots(spots, kind)
		if spots.is_empty():
			return "impossible"  # no butchery could get the animals there
	if not sm.have_resources(kind):
		return "need_resources"
	if not sm.build(kind, spots[0]):
		return "unknown_error"
	sm.production_builder.register([spots[0]], kind)
	return "ok"


# --- WeaverEvaluator ---------------------------------------------------------------------

func _weaver_options() -> Array:
	return _farm_goods_options("weaver", "pasture", WV_FARM_DISTANCE_IMPORTANCE, WV_DISTANCE_PENALTY,
			WV_ALIGNMENT_IMPORTANCE)


## DistilleryEvaluator: as the weaver, by the farms with sugar cane fields.
func _distillery_options() -> Array:
	return _farm_goods_options("distillery", "sugarfield", DS_FARM_DISTANCE_IMPORTANCE, DS_DISTANCE_PENALTY,
			DS_ALIGNMENT_IMPORTANCE)


## The butchery (the port's): as the distillery, by the farms with a pigsty or cattle run.
func _butchery_options() -> Array:
	var kinds := ["pigsty", "cattlerun"]
	var farms: Array = unserved_meat_farms()
	if farms.is_empty():
		farms = own_buildings("farm").filter(func(f): return _farm_has(f, kinds))
	# animals never go through the storage: only where the carrier gets to a farm with pens
	return _farm_goods_options("butchery", kinds, DS_FARM_DISTANCE_IMPORTANCE, DS_DISTANCE_PENALTY,
			DS_ALIGNMENT_IMPORTANCE).filter(func(o): return farms.any(func(f):
				return _butchery_reaches(Rect2i(o[1], size_of("butchery")), f)))


## TobacconistEvaluator: as the weaver, by the farms with tobacco fields.
func _tobacconist_options() -> Array:
	return _farm_goods_options("tobacconist", "tobaccofield", TC_FARM_DISTANCE_IMPORTANCE, TC_DISTANCE_PENALTY,
			TC_ALIGNMENT_IMPORTANCE)


## The brewery (the port's): as the tobacconist, by the farms with hop fields.
func _brewery_options() -> Array:
	return _farm_goods_options("brewery", "hopfield", TC_FARM_DISTANCE_IMPORTANCE, TC_DISTANCE_PENALTY,
			TC_ALIGNMENT_IMPORTANCE)


## SaltPondsEvaluator: every coast spot in a collector's reach, valued by its alignment.
func _salt_ponds_options() -> Array:
	var options := []
	for c in _spots("saltponds"):
		options.append([float(rect_alignment(Rect2i(c, size_of("saltponds")))), c, true])
	return options


## A building that works up a farm's goods: near a collector (required) and a farm with
## fields of that kind in the farm's reach.
func _farm_goods_options(kind: String, field_kind, farm_importance: float, penalty: float,
		alignment_importance: float) -> Array:
	var options := []
	var radius := float(data(kind).radius)
	var farms: Array = own_buildings("farm").filter(func(f): return _farm_has(f, field_kind))
	# the farms' rectangles as numbers, distances in squares (the same nearest farm in reach)
	var boxes := PackedInt32Array()
	for f in farms:
		var fs: Vector2i = sm.ai.sim.size_of(f)
		boxes.append_array([f.origin.x, f.origin.y, f.origin.x + fs.x - 1, f.origin.y + fs.y - 1])
	var reach_sq := int(data(kind).radius) * int(data(kind).radius)
	var size := size_of(kind)
	for c in _spots(kind):
		var r := Rect2i(c, size)
		var best_sq := -1
		for i in range(0, boxes.size(), 4):
			var dx := maxi(0, maxi(c.x - boxes[i + 2], boxes[i] - (c.x + size.x - 1)))
			var dy := maxi(0, maxi(c.y - boxes[i + 3], boxes[i + 1] - (c.y + size.y - 1)))
			var sq := dx * dx + dy * dy
			if sq <= reach_sq and (best_sq < 0 or sq < best_sq):
				best_sq = sq
		var to_farm = sqrt(float(best_sq)) if best_sq >= 0 else null
		var to_collector = _distance_to_nearest_collector(r, true, kind)
		if to_collector == null:
			continue
		var d := weighted_distance(to_collector, [[farm_importance, to_farm]], radius * penalty)
		options.append([radius / d + rect_alignment(r) * alignment_importance, c, true])
	return options


func _farm_has(f: Dictionary, field_kind) -> bool:  # a kind or a list of kinds
	var r := int(data("farm").radius)
	for k in (field_kind if field_kind is Array else [field_kind]):
		for p in own_buildings(k):
			if sm.ai.sim.rects_distance2(f, p) <= r * r:
				return true
	return false


# --- FisherSimulator ---------------------------------------------------------------------

const SIM_MOVE_TIME := 12
const SIM_FISH_RESPAWN := 480
const SIM_TIME := 4800


## The catch per tick of fishermen at these spots over five minutes.
func _simulate_fishers(fishers: Array) -> float:
	if fishers.is_empty():
		return 0.0
	var fish_at := {}
	# a binary heap of [key, fisher origin]; the key orders by tick, then by the origin as
	# Vector2i compares (x, then y) - the order the fork's heapq of (tick, coords) gives
	var heap := []
	var sim = sm.ai.sim
	for c in fishers:
		for f in fish_near(c):
			fish_at[f.origin] = 0
		sim._heap_push(heap, [_fisher_key(0, c), c])
	var caught := 0
	while true:
		var e: Array = sim._heap_pop(heap)
		var c: Vector2i = e[1]
		var t: int = int(e[0]) >> 20
		if t > SIM_TIME:
			break
		var found := false
		for f in fish_near(c):
			if int(fish_at[f.origin]) > t:
				continue
			var dist := Vector2(f.origin - c).length()
			var move := SIM_MOVE_TIME * roundi(dist)
			fish_at[f.origin] = t + move + WORK_DURATION + SIM_FISH_RESPAWN
			if t + 2 * move + WORK_DURATION <= SIM_TIME:
				caught += 1
			sim._heap_push(heap, [_fisher_key(t + 2 * move + WORK_DURATION + WAIT_TICKS, c), c])
			found = true
			break
		if not found:
			sim._heap_push(heap, [_fisher_key(t + WAIT_TICKS, c), c])
	return float(caught) / SIM_TIME


static func _fisher_key(t: int, c: Vector2i) -> int:
	return (t << 20) + ((c.x + 512) << 10) + (c.y + 512)


## AbstractFisher.get_expected_cost: what the best new fisherman would add to the catch.
func best_fisher_extra_level() -> float:
	var options := _fisher_options()
	if options.is_empty():
		return 0.0
	options.sort_custom(func(a, b): return a[0] > b[0])
	# every fisher it has counts (the fork's AIPlayer.fishers was always empty)
	var existing: Array = own_buildings("fisherman").map(func(b): return b.origin)
	return _simulate_fishers(existing + [options[0][1]]) - _simulate_fishers(existing)


# --- ProductionBuilder.manage_production -------------------------------------------------

## The settlement's production buildings (not houses, fields, trees, deposits, storages).
func production_buildings() -> Array:
	return _cached("production buildings", _production_buildings)


# ProductionBuilder.production_building_classes (not the village buildings, the stone pit nor
# the stonemason), and the port's butchery
const PRODUCTION_KINDS := ["fisherman", "lumberjack", "farm", "claypit", "brickyard", "weaver", "distillery",
	"mine", "smeltery", "toolmaker", "charcoalburner", "tobacconist", "saltponds", "cannonfoundry", "butchery", "brewery",
	"windmill", "bakery", "pastryshop"]


func _production_buildings() -> Array:
	var out := []
	for kind in PRODUCTION_KINDS:
		for b in sm.ai.sim.by_kind.get(kind, []):
			if b.has("lines") and is_same(sm.ai.sim.settlement_of(b), sm.settlement):
				out.append(b)
	out.sort_custom(func(x, y): return int(x.bseq) < int(y.bseq))  # the order of sim.buildings
	return out


## Saves from before 2026-11-29: the AI had paused the lines of other buildings too.
func resume_other_buildings() -> void:
	for kind in ["pavilion", "villageschool", "tavern", "stonepit", "stonemason"]:
		for b in own_buildings(kind):
			for i in b.lines.size():
				if bool(b.lines[i].get("paused", false)):
					sm.ai.sim.toggle_line(b, i)


## Cast cannons only while the settlement has fewer than the warships wanted need: else
## they pile up and use the iron and boards the tools are made of.
func _manage_cannon_foundry(b: Dictionary) -> void:
	var run: bool = int(sm.settlement.inventory.get(CANNON, 0)) < sm.ai.navy_planner.cannons_wanted()
	for i in b.lines.size():
		if bool(b.lines[i].get("paused", false)) == run:
			sm.ai.sim.toggle_line(b, i)


## manage_production: a line rests while its goods and its inputs fill the building (a
## mine only its goods), and goes on when there is room again.
func manage_production() -> void:
	var sim = sm.ai.sim
	for b in production_buildings():
		if b.has("unpaid"):
			continue  # stopped for want of gold: the rule starts it again (sim._unpaid_resume)
		if b.kind == "cannonfoundry":
			_manage_cannon_foundry(b)
			continue
		if b.kind == "pastryshop":  # the port's: only the candles (the sugar line took half the honeycombs)
			for i in b.lines.size():
				if bool(b.lines[i].get("paused", false)) == b.lines[i].line.produces.has(CANDLES):
					sim.toggle_line(b, i)
			continue
		var b_data: Dictionary = sim.world.buildings[b.kind]  # sim.free_space, spelled out
		var storage: Dictionary = b_data.storage
		var extra: Dictionary = b.get("extra", {})
		var inv: Dictionary = b.inv
		for i in b.lines.size():
			var p: Dictionary = b.lines[i]
			if p.line.produces.is_empty():
				continue
			var all_full := true
			for r in p.line.produces:
				if int(storage.get(r, 0)) + int(extra.get(r, 0)) - int(inv.get(r, 0)) >= int(p.line.produces[r]):
					all_full = false
					break
			if all_full and b_data.get("mine_for") == null:
				for r in p.line.consumes:
					if int(storage.get(r, 0)) + int(extra.get(r, 0)) - int(inv.get(r, 0)) > 0:
						all_full = false
						break
			if all_full != bool(p.get("paused", false)):
				sim.toggle_line(b, i)


# --- collector coverage: EnlargeCollectorAreaGoal, ImproveCollectorCoverageGoal ----------

const ENLARGE_GOAL := ["EnlargeCollectorAreaGoal", 850, 0, 0]
const IMPROVE_GOAL := ["ImproveCollectorCoverageGoal", 1000, 0, 0]
const ENLARGE_ALIGNMENT_COEFFICIENT := 3.0
const MAX_INTERESTING_COLLECTOR_AREA := 100
const MAX_COLLECTOR_AREA_UNREACHABLE := 10
const OVERLAP_PRECISION := 0.2
const MIN_BAD_COLLECTOR_COVERAGE := 0.5
const MIN_FREE_SPACE := 20
const MAX_GOOD_COLLECTOR_UTILIZATION := 0.7
const USE_HISTORY := 1000  # a collector building younger than this may always be used
const MAX_REASONABLY_SERVED_BUILDINGS := 3
const COLLECTOR_EXTRA_DISTANCE := 6.0
const IMPROVE_ALIGNMENT_COEFFICIENT := 0.001
const COLLECTOR_IMPROVEMENT_ROAD_EXPIRES := 1500
const COLLECTOR_IMPROVEMENT_STORAGE_EXPIRES := 4000
const STATISTICAL_WINDOW := 1000


## get_collector_area: the free tiles a collector of the warehouse or a storage tent can
## walk to within its reach (over roads and free tiles).
func collector_area() -> Dictionary:
	return _cached("collector area", _collector_area)


func _collector_area() -> Dictionary:
	var pb = sm.production_builder
	var plan: Dictionary = pb.plan
	var coast: Dictionary = sm.land_manager.coast_cells()
	var roads: Dictionary = sm.land_manager.roads
	var area := {}
	var open := {}  # tile -> a cart may walk there (the storages' areas overlap)
	for b in pb.collector_buildings():
		var r := Rect2i(b.origin, sm.ai.sim.size_of(b))
		var left := {}  # the tiles in its radius not reached yet
		for o in radius_offsets(r.size, int(data(b.kind).radius), true):
			left[r.position + o] = true
		var queue := Geom.cells(r)
		for c in queue:
			left.erase(c)
		var i := 0
		while i < queue.size():
			var c: Vector2i = queue[i]
			i += 1
			for m in MOVES:
				var t: Vector2i = c + m
				if not left.has(t):
					continue
				var ok = open.get(t)
				if ok == null:
					ok = roads.has(t) or (pb.way_free(t) and not coast.has(t))
					open[t] = ok
				if ok:
					left.erase(t)
					queue.append(t)
					if plan.get(t, "") == "none":
						area[t] = true
	return area


## count_available_squares: free size x size squares (up to max_num) and those of them
## that collectors reach.
func count_available_squares(size: int, max_num: int) -> Array:
	return _cached("squares %d %d" % [size, max_num], func(): return _count_available_squares(size, max_num))


func _count_available_squares(size: int, max_num: int, reach := true) -> Array:
	var pb = sm.production_builder
	var area := collector_area() if reach else {}
	var available := 0
	var total := 0
	for c in pb.plan:
		if pb.plan[c] != "none":
			continue  # (most tiles of a grown island)
		var ok := true
		var accessible := false
		for dx in size:
			for dy in size:
				var t: Vector2i = c + Vector2i(dx, dy)
				if pb.plan.get(t, "") != "none":
					ok = false
					break
				if area.has(t):
					accessible = true
			if not ok:
				break
		if ok:
			total += 1
			if total >= max_num:
				break
			if accessible:
				available += 1
	return [available, total]


## How many squares are left at all, whether the carts reach them or not (at most max_num).
func count_squares(size: int, max_num: int) -> int:
	return int(_cached("all squares %d %d" % [size, max_num], func(): return _count_available_squares(size, max_num, false))[1])


func enlarge_active() -> bool:
	if sm.ai.sim.tick < _reach_enough_until:
		return false
	var counts := count_available_squares(3, MAX_INTERESTING_COLLECTOR_AREA)
	if int(counts[0]) < mini(MAX_INTERESTING_COLLECTOR_AREA, int(counts[1]) - MAX_COLLECTOR_AREA_UNREACHABLE):
		return true
	_reach_enough_until = sm.ai.sim.tick + REACH_ENOUGH_FOR
	return false


## The storages reach far enough: looked at again only this much later (the count of the tiles
## in reach takes 12-19 ms on a grown island, and came every 2 s while something was built).
const REACH_ENOUGH_FOR := 10 * 16
var _reach_enough_until := 0


## _enlarge_collector_area: a storage tent where its reach covers most free land that no
## collector reaches yet, in the same area of free land.
func enlarge_collector_area() -> String:
	if not sm.have_resources("storagetent"):
		return "need_resources"
	var pb = sm.production_builder
	var coast: Dictionary = sm.land_manager.coast_cells()
	var covered := collector_area()
	var label := {}
	for c in sm.land_manager.roads:
		label[c] = null
	for c in pb.plan:
		if not coast.has(c) and pb.way_free(c):
			label[c] = null
	var areas := 0
	for c in covered:
		if label.has(c) and label[c] != null:
			continue
		var queue := [c]
		var i := 0
		while i < queue.size():
			var cur: Vector2i = queue[i]
			i += 1
			for m in MOVES:
				var t: Vector2i = cur + m
				if label.has(t) and label[t] == null:
					label[t] = areas
					queue.append(t)
		areas += 1
	var by_area := {}
	for c in label:
		if pb.plan.get(c, "") == "none" and not covered.has(c):
			if not by_area.has(label[c]):
				by_area[label[c]] = {}
			by_area[label[c]][c] = true
	var size := size_of("storagetent")
	var offsets := radius_cells(Rect2i(Vector2i.ZERO, size), int(data("storagetent").radius))
	var picked := []
	var pool := offsets.duplicate()
	for k in int(offsets.size() * OVERLAP_PRECISION):
		var j: int = sm.ai.rng.randi_range(0, pool.size() - 1)
		picked.append(pool[j])
		pool.remove_at(j)
	var best = null
	var best_value := 0.0
	for c in _spots("storagetent", false):
		if not label.has(c):
			continue
		var useful := 0
		var set: Dictionary = by_area.get(label[c], {})
		for o in picked:
			if set.has(c + o):
				useful += 1
		if useful == 0:
			continue
		var align := 1
		for t in pb._surrounding(c, size):
			if coast.has(t) or not pb.plan.has(t) or pb.plan[t] != "none":
				align += 1
		var value := useful + align * ENLARGE_ALIGNMENT_COEFFICIENT
		if best == null or value > best_value:
			best = c
			best_value = value
	return _build_storage(best)


func _build_storage(c) -> String:
	if c == null:
		return "impossible"
	if not sm.build("storagetent", c):
		return "unknown_error"
	var pb = sm.production_builder
	pb.register(Geom.cells(Rect2i(c, size_of("storagetent"))), "reserved")
	pb.register([c], "storage")
	return "ok"


## The share of the last STATISTICAL_WINDOW ticks a line was full or paused.
func _stopped_share(p: Dictionary) -> float:
	var sim = sm.ai.sim
	var first: int = sim.tick - mini(STATISTICAL_WINDOW, sim.tick - int(p.created))
	var total := 0
	var stopped := 0
	for i in p.history.size():
		var start := maxi(int(p.history[i][0]), first)
		var end: int = sim.tick if i + 1 == p.history.size() else mini(int(p.history[i + 1][0]), sim.tick)
		if end <= start:
			continue
		total += end - start
		if p.history[i][1] in ["full", "paused"]:
			stopped += end - start
	return 0.0 if total == 0 else float(stopped) / total


## _get_problematic_collector_coverage_buildings: stopped half of the time although the
## settlement has room for their goods (the collectors do not come often enough).
func problematic_buildings() -> Array:
	var sim = sm.ai.sim
	var out := []
	for b in production_buildings():
		for p in b.lines:
			if sim.tick - int(p.created) < 1.5 * STATISTICAL_WINDOW:
				continue
			if _stopped_share(p) < MIN_BAD_COLLECTOR_COVERAGE:
				continue
			for r in p.line.produces:
				# the port's: only goods the storages' collectors fetch (tradeable ones); a farm full
				# of cattle for slaughter waits for the butcheries, and storage tents for it were
				# built every four minutes in vain (seed 10: 19 storage tents for 32 houses)
				if not sim._tradeable().has(r):
					continue
				if sim.free_space(sm.settlement_storage(), r) > MIN_FREE_SPACE and not out.has(b):
					out.append(b)
	return out


## ImproveCollectorCoverageGoal.execute: an extra road from a collector building to one,
## else (not more often than every 4000 ticks) an extra storage tent near them.
func improve_collector_coverage(problems: Array) -> String:
	var pb = sm.production_builder
	var sim = sm.ai.sim
	var options := []
	var usable: Array = pb.collector_buildings().filter(func(cb): return sim.collector_use_length(cb) < USE_HISTORY \
		or sim.collector_utilization(cb) < MAX_GOOD_COLLECTOR_UTILIZATION)
	for b in problems:
		var r := Rect2i(b.origin, sim.size_of(b))
		for cb in usable:
			var d := Geom.distance_rect_rect(sm.loading_area(b.kind, r, b.rot), Rect2i(cb.origin, sim.size_of(cb)))
			if d <= float(data(cb.kind).radius):
				options.append([d * sim.collector_utilization(cb), b, cb])
	options.sort_custom(func(a, b): return a[0] < b[0] or (a[0] == b[0] and (int(a[1].id) < int(b[1].id)
		or (int(a[1].id) == int(b[1].id) and int(a[2].id) < int(b[2].id)))))
	for o in options:
		var r := Rect2i(o[1].origin, sim.size_of(o[1]))
		var cr := Rect2i(o[2].origin, sim.size_of(o[2]))
		var targets := {}
		var la: Rect2i = sm.loading_area(o[1].kind, r, o[1].rot)
		for c in pb._possible_road_cells(la, r):
			targets[c] = true
		var path = pb.road_planner(pb._possible_road_cells(cr, cr), targets,
				Rect2i(la.position - Vector2i.ONE, la.size + Vector2i(2, 2)), pb.path_nodes(), {})
		if path == null:
			break  # the best link only (the fork's)
		var new_tiles: int = path.filter(func(c): return not sm.ai.main.roads.has(c)).size()
		if new_tiles == 0:
			# the port's: the road is there already, so it would not bring a collector more
			# often; the fork "built" it every time and never came to the extra storage tent
			# (quattro seed 40: a town of 54 merchant houses kept 11 carts for 100 workshops,
			# meat and salt lay full in the butcheries and salt ponds, and half the houses fell)
			continue
		var costs := {}
		for k in world().trail_costs:
			costs[k] = int(world().trail_costs[k]) * new_tiles
		if not sim.can_afford(costs, 1, sm.settlement):
			return "need_resources"
		if pb.build_road(path):
			pb.last_collector_improvement_road = sim.tick
			return "ok"
		return "unknown_error"
	if pb.last_collector_improvement_storage + COLLECTOR_IMPROVEMENT_STORAGE_EXPIRES > sim.tick:
		return "impossible"
	var result := _extra_storage(problems)
	if result == "ok":
		pb.last_collector_improvement_storage = sim.tick
	return result


## _build_extra_storage: a storage tent whose tiles the problem buildings reach soonest.
func _extra_storage(problems: Array) -> String:
	if not sm.have_resources("storagetent"):
		return "need_resources"
	var pb = sm.production_builder
	var sim = sm.ai.sim
	var reachable := {}
	for c in sm.land_manager.roads:
		reachable[c] = []
	for c in pb.plan:
		if pb.way_free(c):
			reachable[c] = []
	var storage_radius := float(data("storagetent").radius)
	for b in problems:
		var r := Rect2i(b.origin, sim.size_of(b))
		var dist := {}
		var queue := []
		var la: Rect2i = sm.loading_area(b.kind, r, b.rot)
		for c in pb._possible_road_cells(la, r):
			if reachable.has(c):
				dist[c] = 0
				queue.append(c)
		var i := 0
		while i < queue.size():
			var c: Vector2i = queue[i]
			i += 1
			for m in MOVES:
				var t: Vector2i = c + m
				if reachable.has(t) and not dist.has(t):
					dist[t] = int(dist[c]) + 1
					queue.append(t)
		for c in dist:
			if Geom.distance_rect_tuple(la, Vector2(c)) <= storage_radius:
				reachable[c].append([b.id, dist[c]])
	var size := size_of("storagetent")
	var spots := {}
	for c in _spots("storagetent", false):
		spots[c] = true
	var best = null
	var best_value := 0.0
	var keys := reachable.keys()
	keys.sort()
	for c in keys:
		if not spots.has(c):
			continue
		var actual := {}
		for t in Geom.cells(Rect2i(c, size)):
			for e in reachable.get(t, []):
				if not actual.has(e[0]) or int(actual[e[0]]) > int(e[1]):
					actual[e[0]] = e[1]
		if actual.is_empty():
			continue
		var usefulness := float(mini(actual.size(), MAX_REASONABLY_SERVED_BUILDINGS))
		for d in actual.values():
			usefulness += 1.0 / (float(d) + COLLECTOR_EXTRA_DISTANCE)
		var align := 1
		for t in outline_of(Geom.cells(Rect2i(c, size))):
			if not pb.plan.has(t) or pb.plan[t] != "none":
				align += 1
		var value := usefulness + align * IMPROVE_ALIGNMENT_COEFFICIENT
		if best == null or value > best_value:
			best = c
			best_value = value
	return _build_storage(best)


## AbstractVillageBuilding.need_to_build_more_buildings (the chains' coverage buildings).
func coverage_building_missing(kind: String) -> bool:
	for purpose in sm.village_builder.KIND:
		if sm.village_builder.KIND[purpose] == kind:
			return sm.village_builder.village_building_missing(purpose)
	return false
