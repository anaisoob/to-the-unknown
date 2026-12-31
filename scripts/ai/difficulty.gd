extends RefCounted
## The AI's difficulty level (the port's own):
##
## - very_easy: Easy that follows the local player and stays a little behind: never more
##   houses than the player (VERY_EASY_MIN_HOUSES at least), its houses never above the
##   player's tier, and once it has more people or a higher score it builds only every
##   SLOW_EVERY-th tick and its houses do not move up. For a first game. (The score weights the tiers:
##   by the score alone it built three times the player's houses below the player's tier.)
## - easy: plays at its own pace, weaker only by the deliberate rules below (no wars, no
##   island shared with others, the fork's taxes, candles late, no materials bought for
##   a new settlement).
## - standard: mirrors the local player. Every AI tick it compares its score (people
##   weighted by their tier, settlements) with the player's: while it is well ahead it
##   builds only every SLOW_EVERY-th tick and does not raise taxes or allow upgrades.
## - hard: never slowed down. It additionally grows towns in stages,
##   prioritizes material chains, uses actual house consumption, saves for expansion,
##   chooses the best available island and allows recovery goals when construction is blocked.
##
## The fixes (weaknesses of the fork's AI, every level; they are bug fixes, not strength): bricks before more food once the village has
## BRICKS_FIRST_TENTS tents and no brickyard (the fork's food at 800 kept it from its
## bricks at 350, so no school and no upgrades), and the school first once it makes
## bricks; the same for the next tier's goods
## (textile, get-together, salt, tobacco products, beer, tools) once there is a school
## (on Standard, also NEXT_TIER_TENTS tents); and a budget: with less than
## BUDGET_RESERVE gold and a negative balance it builds only what brings money or is
## needed to rise (tents, main square, bricks, clay, boards), not more food, services or
## other chains, which only add running costs, and warships, cannons and towers only when
## it is alarmed (seed-6: a cannon foundry it could not pay blocked the settlement, and so
## its upgrades, for half an hour); and a stock cap: no more buildings for a
## good while the settlement's storage is STOCK_FULL full of it (the fork counts what the
## tents consume against what its buildings could make, and on a big island it kept
## building potato fields with the storage full of food: as gold ran out every tick the
## food goal blocked the settlement, so no school, get-together, salt or tools). No
## cheating: no free goods or gold. It buys from the trader what a new settlement takes
## (expansion_materials). Also: a goal it cannot pay while short of gold does
## not stop the upgrades (lacks_materials).

const LEVELS := ["very_easy", "easy", "standard", "hard"]
const VERY_EASY_MARGIN := 20   # very easy: slows down once its score passes the player's + this
const VERY_EASY_MIN_HOUSES := 12
const SLOW_EVERY := 3          # standard, well ahead: goals only every 3rd AI tick
const SLOW_HOUSES := 1.5       # standard, well ahead: houses per house of the player
const SLOW_MIN_HOUSES := 20
const AHEAD_RATIO := 1.25      # ahead: its score above the player's x this + AHEAD_MARGIN
const AHEAD_MARGIN := 40
const BRICKS_FIRST_TENTS := 20
const BRICKS_PRIORITY := 810   # above FoodGoal (800)
const NEXT_TIER_TENTS := 40     # a village this big: the next tier's goods before more food
const NEXT_TIER_GOALS := ["TextileGoal", "GetTogetherGoal", "SaltGoal", "MeatGoal", "TobaccoProductsGoal", "BeerGoal",
	"BreadGoal", "CandlesGoal", "ToolsGoal"]
const BUDGET_RESERVE := 1500
const BUDGET_GOALS := ["TentGoal", "CommunityGoal", "BricksGoal", "ClayDepositCoverageGoal",
	"BoardsGoal", "TradingShipGoal", "FoundFeederIslandGoal"]
const STRANDED_GOALS := ["TradingShipGoal", "BoatBuilderGoal", "CommunityGoal", "FoodGoal", "SignalFireGoal"]
const WAR_GOALS := ["CombatShipGoal", "CannonGoal", "CoastalTowerGoal"]  # broke: only when alarmed
const HARD_RECOVERY_GOALS := ["BoardsGoal", "BricksGoal", "ClayDepositCoverageGoal", "MountainCoverageGoal",
	"ToolsGoal", "CommunityGoal", "EducationGoal", "TentGoal", "FaithGoal", "FoodGoal", "FoundFeederIslandGoal",
	"TradingShipGoal", "BoatBuilderGoal", "EnlargeCollectorAreaGoal", "ImproveCollectorCoverageGoal"] + NEXT_TIER_GOALS
const EXPANSION_GOALS := ["BoardsGoal", "BricksGoal", "ClayDepositCoverageGoal", "MountainCoverageGoal", "ToolsGoal",
	"FoundFeederIslandGoal", "TradingShipGoal", "BoatBuilderGoal"]
const TOOLS_LOW := 8
const HARD_HOUSE_LIMITS := [24, 24, 36, 44]
const TOOL_RECOVERY_GOALS := ["BoardsGoal", "BricksGoal", "ClayDepositCoverageGoal", "MountainCoverageGoal",
	"CommunityGoal", "EducationGoal", "TentGoal", "FoundFeederIslandGoal", "TradingShipGoal"]
# Without the Free Trader the first settlement must make its own tools from the
# 30 tools on its founding ship. Grow a small village until that chain is built.
const TOOL_BOOTSTRAP_HOUSES := 16
const TOOL_BOOTSTRAP_BUILDINGS := ["lumberjack", "fisherman", "pavilion", "claypit", "brickyard",
	"farm", "weaver", "mine", "charcoalburner", "smeltery", "toolmaker"]
const TOOL_CHAIN_BUILDINGS := ["lumberjack", "claypit", "brickyard", "mine", "charcoalburner", "smeltery", "toolmaker"]
const TOOL_BOOTSTRAP_GOALS := ["BoardsGoal", "FoodGoal", "CommunityGoal", "TentGoal", "FaithGoal",
	"ClayDepositCoverageGoal", "BricksGoal", "EducationGoal", "TextileGoal", "MountainCoverageGoal",
	"ToolsGoal", "EnlargeCollectorAreaGoal", "ImproveCollectorCoverageGoal"]
const MATERIALS_GOLD := 2000   # Hard buys boards and tools with this much gold
const MATERIALS_STOCK := 20
const STOCK_FULL := 0.6        # a share of the settlement's storage limit
const STOCK_GOALS := {"BoardsGoal": "4", "FoodGoal": "5", "TextileGoal": "3", "BricksGoal": "7",
	"SaltGoal": "29", "TobaccoProductsGoal": "32", "BeerGoal": "91",
	"MeatGoal": "151", "BreadGoal": "152", "CandlesGoal": "56"}

var ai
var level := "easy"
var mode := "fixes"  # "fixes" (the bug fixes, every level) or "slow" (Standard and Very easy, ahead)
var _ticks := 0
var _leader := "player"  # leader() of this tick (standard)
static var follow := ""  # tests (--follow=ai2): an AI player stands in for the human Standard and Very easy follow


func _init(owner, difficulty := "easy") -> void:
	ai = owner
	level = difficulty if difficulty in LEVELS else "easy"


## A player's inhabitants.
static func people(sim, owner: String) -> int:
	var n := 0
	for b in sim.of_kind("tent"):
		if sim.building_owner(b) == owner:
			n += int(b.get("inhabitants", 0))
	return n


## A player's score: every tent's people weighted by the tier (1 + level), and 50 a settlement.
static func score(sim, owner: String) -> int:
	var s := 0
	for b in sim.of_kind("tent"):
		if sim.building_owner(b) == owner:
			s += int(b.get("inhabitants", 0)) * (1 + int(b.get("level", 0)))
	for st in sim.settlements:
		if str(st.owner) == owner:
			s += 50
	return s


## The human player Standard measures itself by: the one with the highest score (in a game of
## several people the strongest, not only the one who made the game; the same on every
## computer: it depends on the simulation only). Ties: the first in the player list.
func leader() -> String:
	if follow != "":
		return follow
	var best: String = ai.sim.LOCAL
	var best_score := -1
	for p in ai.sim.players:
		if p.get("ai", false):
			continue
		var sc := score(ai.sim, str(p.id))
		if sc > best_score:
			best = str(p.id)
			best_score = sc
	return best


## Easy and Very easy: the levels the deliberate rules below hold back.
func easy() -> bool:
	return level == "easy" or level == "very_easy"


# --- What each level does differently. The rest of the AI asks only these (and mode). ---

## Hard: the island with the best value, not a weighted draw.
func picks_best_island() -> bool:
	return level == "hard"


## Hard: with gold to spare it takes a free island while its villages still grow.
func grabs_land() -> bool:
	return level == "hard"


## Seconds a level waits before founding its first settlement (Hard sails at once).
func first_island_delay() -> int:
	match level:
		"hard":
			return 0
		"standard":
			return 30
	return 60


## Hard: a feeder island before another village (and its village does not wait for one).
func feeder_first() -> bool:
	return level == "hard"


## Below Hard, no feeder island while the AI has fewer houses than the last tier needs, as
## long as an island for another village is left: a feeder costs its farms and their upkeep
## before any new taxes come in (fight-for-res seed 40, Easy on island 0: a feeder at 16
## houses took 18000 gold down to 11000, the next village to 1100, and the upkeep of three
## settlements ate the taxes of 100 people for the rest of the game).
func defers_feeder() -> bool:
	if feeder_first() or ai.sim.houses_from(str(ai.player.id), 0) >= int(ai.sim.tier_houses.max()):
		return false
	for i in ai.main.islands.size():
		if not ai.islands.has(i) and int(ai.evaluate_island(i)[0]) >= int(ai.ISLAND_SIZE_SEQUENCE.back()):
			return true
	return false


## Hard without the Free Trader: an island chosen for house spots when housing holds the
## next tier back.
func settles_for_houses() -> bool:
	return level == "hard"







## Standard and Hard: may settle on an island where somebody lives when no free one is as big.
func settles_shared_islands() -> bool:
	return not easy()


## The port's: only Hard settles on an island where a human player lives (user, 2026-12-30:
## the other levels leave the player's island to him).
func settles_beside_humans() -> bool:
	return level == "hard"


## The port's: Easy and Very easy settle beside another computer player only when no free
## island is left (rouver seed 40: Easy's 23-house village was full at minute 18, every free
## island was taken, and it stayed at 115 people all game), never on a human player's island.
func shares_islands_last() -> bool:
	return easy()



## Standard and Hard: lower taxes for a tier whose houses lack only happiness (Easy: as the
## fork; easing cost it a fifth of its people, seeds 2, 6, 11).
func eases_taxes() -> bool:
	return not easy()



## Easy and Very easy: candles only as merchants, at a low priority.
func candles_late() -> bool:
	return easy()




## Below Hard a computer player looks only now and then whether its trade ships are in danger.
func guards_now_and_then() -> bool:
	return level != "hard"


## Standard and Hard: warships guard the home port and sail along with trade ships.
func guards_home() -> bool:
	return not easy()


## Standard and Hard: idle warships nearby join a fight.
func calls_helpers() -> bool:
	return not easy()


## Standard and Hard: cannons kept for warships at war.
func reserves_cannons() -> bool:
	return not easy()


## Standard and Hard buy from the trader the boards, tools and food a new settlement takes.
func buys_expansion_materials() -> bool:
	return not easy()


## Standard and Hard may start a war; Easy and Very easy only fight back.
func starts_wars() -> bool:
	return not easy()


## Called at the start of every AI tick: what this tick is.
func update() -> void:
	_ticks += 1
	if level == "very_easy":
		_leader = leader()
		var ahead: bool = score(ai.sim, str(ai.player.id)) > score(ai.sim, _leader) + VERY_EASY_MARGIN \
				or people(ai.sim, str(ai.player.id)) > people(ai.sim, _leader)
		mode = "slow" if ahead else "fixes"
		return
	if level != "standard":
		mode = "fixes"  # every level: the fixes are bug fixes, not strength
		return
	var mine := score(ai.sim, str(ai.player.id))
	_leader = leader()
	var theirs := score(ai.sim, _leader)
	if mine > theirs * AHEAD_RATIO + AHEAD_MARGIN:
		mode = "slow"
	else:
		mode = "fixes"


## Whether the goals run this tick (standard, well ahead: only every SLOW_EVERY-th).
func builds_now() -> bool:
	return mode != "slow" or _ticks % SLOW_EVERY == 0


## May houses of this tier upgrade: slowed down it stays at most one tier above the player.
func may_upgrade(tier: int) -> bool:
	if level == "very_easy":  # never above the player's tier, and no upgrades while ahead
		return mode != "slow" and tier < int(ai.sim.player_by_id(_leader).settler_level)
	return mode != "slow" or tier <= int(ai.sim.player_by_id(_leader).settler_level)


## Slowed down it builds houses only up to SLOW_HOUSES x the player's, at least SLOW_MIN_HOUSES.
func may_build_houses() -> bool:
	if mode != "slow" and level != "very_easy":
		return true
	var mine := 0
	var theirs := 0
	for b in ai.sim.of_kind("tent"):
		var owner: String = ai.sim.building_owner(b)
		if owner == str(ai.player.id):
			mine += 1
		elif owner == _leader:
			theirs += 1
	if level == "very_easy":
		return mine < maxi(VERY_EASY_MIN_HOUSES, theirs)
	return mine < maxi(SLOW_MIN_HOUSES, ceili(theirs * SLOW_HOUSES)) or broke()  # taxes pay for the higher tiers


func _has_local_iron(sm) -> bool:
	if sm.count_buildings("mine") > 0:
		return true
	for d in ai.sim.of_kind("mountain"):
		if int(ai.sim.island_of.get(d.origin, -1)) == sm.land_manager.island and int(d.get("inv", {}).get(ai.RAW_IRON, 0)) > 0:
			var st = ai.sim.settlement_at(d.origin)
			if st == null or is_same(st, sm.settlement):
				return true
	return false


func _without_iron() -> bool:
	return level == "hard" and ai.sim.trader.ships.is_empty() and not ai.settlement_managers.is_empty() \
		and not ai.settlement_managers.any(func(sm): return _has_local_iron(sm))


func _iron_island_available() -> bool:
	for i in ai.main.islands.size():
		if not ai.islands.has(i):
			var e: Array = ai.evaluate_island(i)
			if int(e[0]) >= int(ai.ISLAND_SIZE_SEQUENCE.back()) and bool(e[3]):
				return true
	return false


## Without local iron, found another settlement before the tool supply runs out.
func needs_iron_settlement() -> bool:
	return _without_iron() and (int(ai.player.settler_level) >= 2 or ai.want_another_village()) \
		and _iron_island_available()


func tools_need_imports() -> bool:
	return int(ai.player.settler_level) >= 2 and _without_iron()


func _tool_chain_complete(sm) -> bool:
	return sm.count_buildings("toolmaker") > 0 and sm.count_buildings("charcoalburner") > 0 \
		and sm.count_buildings("smeltery") > 0 and sm.count_buildings("mine") > 0


## The first ore settlement must complete the chain even if another village was
## founded before the Settlers unlocked the mine.
func industrial_bootstrap(sm) -> bool:
	return level == "hard" and ai.sim.trader.ships.is_empty() and ai.settlement_managers.size() > 1 \
		and not sm.land_manager.feeder_island and int(ai.player.settler_level) >= 2 and _has_local_iron(sm) \
		and not ai.settlement_managers.any(func(other): return _tool_chain_complete(other))


## While the first settlement cannot buy tools, give the essential chain precedence. On
## every level: the fork's AI counts on buying tools from the Free Trader, without him Easy
## spent its 30 tools on the village and stayed at 35 people for good (seed 6).
func bootstrapping_tools(sm) -> bool:
	if tool_chain_given_up(sm):
		return false
	if industrial_bootstrap(sm):
		return true
	# (and not without clay: the chain's mine waits for the Settlers, they for bricks; r37 seed
	# 37: Hard ran only its bricks goal, impossible, from minute 14 to the end)
	return ai.sim.trader.ships.is_empty() and not sm.land_manager.feeder_island \
		and not tools_need_imports() and not _tool_chain_complete(sm) and ai.has_clay() \
		and (ai.settlement_managers.size() == 1 or (int(ai.player.settler_level) < 2 and _has_local_iron(sm))) \
		and (level == "hard" or _has_local_iron(sm))  # below Hard nothing ends it on an island without iron


## A building of the tool chain has found no spot for TOOL_CHAIN_PATIENCE (a mine with no way
## for its road once fields and pastures filled the island; a shortage of goods does not
## count): the settlement plays on as without the chain, its village grows and it buys its
## tools (seed 63 without the trader: Hard with 14000 gold kept 16 houses and ran only the
## impossible tools goal from minute 30 to the end; Easy on rouver the same). Only for a
## while: after TOOL_CHAIN_PAUSE the chain gets another try, and when that finds no spot
## either it pauses again after TOOL_CHAIN_RETRY.
const TOOL_CHAIN_PATIENCE := 10 * 60 * 16
const TOOL_CHAIN_PAUSE := 20 * 60 * 16
const TOOL_CHAIN_RETRY := 2 * 60 * 16
func tool_chain_given_up(sm) -> bool:
	if sm.tool_chain_stuck_since < 0:
		return false
	var waited: int = ai.sim.tick - sm.tool_chain_stuck_since
	if waited >= TOOL_CHAIN_PATIENCE + TOOL_CHAIN_PAUSE:
		sm.tool_chain_stuck_since = ai.sim.tick - TOOL_CHAIN_PATIENCE + TOOL_CHAIN_RETRY  # the next try
		return false
	return waited >= TOOL_CHAIN_PATIENCE


## The tools the chain's missing buildings cost: kept while the chain has paused.
func _missing_chain_tools(sm, building := "") -> int:
	var keep := 0
	for kind in TOOL_CHAIN_BUILDINGS:
		if kind != building and sm.count_buildings(kind) == 0:
			keep += int(ai.sim.world.buildings[kind].costs.get(ai.TOOLS, 0))
	return keep


## Reserve the tools for the essential producers, including a future ore settlement
## when the first island cannot supply them locally.
func can_spend_tools(sm, kind: String, cost: int) -> bool:
	if cost == 0 or _may_spend_tools(sm, kind, cost) and _leaves_ship_tools(sm, kind, cost):
		return true
	sm.tools_held = true
	return false


## Without the Free Trader the town with the boat builder keeps the tools of SHIPS_KEPT trade ships: a
## player that loses its last ship gets tools from nowhere, and without tools it never has a ship again
## (random map 105: Very easy with the best island, 21000 gold and 73 people for two hours, its new
## ship short of one tool; at war the first new ship was often sunk too). Only the first of each
## building of the Settlers and the tool chain may take them: without those there is no town to save.
const SHIPS_KEPT := 3

func _leaves_ship_tools(sm, kind: String, cost: int) -> bool:
	var keep := SHIPS_KEPT * _unit_tools("HUKER_SHIP") if kind == "boatbuilder" and ai.sim.trader.ships.is_empty() else _ship_tools(sm)
	if keep == 0 or (kind in SETTLER_BUILDINGS or kind in TOOL_CHAIN_BUILDINGS) and sm.count_buildings(kind) == 0:
		return true
	return int(sm.settlement.inventory.get(ai.TOOLS, 0)) >= cost + keep


## The tools this settlement keeps for trade ships (0: with the Free Trader, or no boat builder here).
func _ship_tools(sm) -> int:
	return SHIPS_KEPT * _unit_tools("HUKER_SHIP") if ai.sim.trader.ships.is_empty() and sm.count_buildings("boatbuilder") > 0 else 0


func _unit_tools(unit: String) -> int:
	for line in ai.sim.world.buildings["boatbuilder"].ship_lines:
		if line.unit == unit:
			return int(line.consumes.get(ai.TOOLS, 0))
	return 0


## A warship, or a trade ship beside those it has, leaves the kept tools; its only trade ship takes them.
func may_order_ship(unit: String) -> bool:
	if unit == "HUKER_SHIP" and ai.trade_ship_count() == 0 or not ai.sim.trader.ships.is_empty():
		return true
	var town: Dictionary = ai.sim.settlement_of(ai.boat_builders()[0])
	return int(town.inventory.get(ai.TOOLS, 0)) >= SHIPS_KEPT * _unit_tools("HUKER_SHIP") + _unit_tools(unit)


func _may_spend_tools(sm, kind: String, cost: int) -> bool:
	if tools_need_imports():
		# the tools for a new settlement's ship: kept in one settlement only, not in each
		var cargo: int = ai.MIN_IRON_ISLAND_TOOLS if _iron_island_available() else ai.MIN_NEW_ISLAND_TOOLS
		if not is_same(sm, ai.settlement_managers[0]):
			cargo = 0
		return int(sm.settlement.inventory.get(ai.TOOLS, 0)) >= cost + cargo
	if not bootstrapping_tools(sm):
		if tool_chain_given_up(sm) and _has_local_iron(sm):
			return int(sm.settlement.inventory.get(ai.TOOLS, 0)) >= cost + _missing_chain_tools(sm, kind)
		return _leaves_settler_tools(sm, kind, cost)
	var required_buildings := ["lumberjack", "mine", "charcoalburner", "smeltery", "toolmaker"] if industrial_bootstrap(sm) else TOOL_BOOTSTRAP_BUILDINGS
	var reserve := 0
	for required in required_buildings:
		var missing := maxi(0, 1 - sm.count_buildings(required) - int(required == kind))
		reserve += missing * int(ai.sim.world.buildings[required].costs.get(ai.TOOLS, 0))
	if _without_iron() and _iron_island_available():
		reserve += ai.MIN_IRON_ISLAND_TOOLS - 9  # the nine tools already reserved for the iron chain
	if int(sm.settlement.inventory.get(ai.TOOLS, 0)) >= cost + reserve:
		return true
	# The tools no longer reach for the whole chain: a building of it that is still missing is of
	# more use than tools kept for good (random map 80: Very easy had given 12 of its tools to a
	# second village and kept the other 12 all game, without a pavilion or bricks).
	return not _without_iron() and kind in required_buildings and sm.count_buildings(kind) == 0


## Without the Free Trader an island without iron gets no tools but those of its ship: until the
## Settlers they go first to what the Settlers need (random map 80: Standard spent all 30 on food and
## boards, had no weaver nor bricks and stayed at 57 pioneers with 57000 gold). The boat builder waits
## for them (its ships take tools too), but no longer than SETTLER_TOOLS_TIME.
const SETTLER_BUILDINGS := ["pavilion", "claypit", "brickyard", "farm", "weaver"]
const SETTLER_TOOLS_TIME := 40 * 60 * 16
func _leaves_settler_tools(sm, kind: String, cost: int) -> bool:
	var reserve := _settler_tools(sm)
	if reserve == 0 or kind in SETTLER_BUILDINGS and sm.count_buildings(kind) == 0:
		return true
	return kind != "boatbuilder" and int(sm.settlement.inventory.get(ai.TOOLS, 0)) >= cost + reserve


## The tools the missing SETTLER_BUILDINGS cost (0: nothing is kept for them).
func _settler_tools(sm) -> int:
	if not ai.sim.trader.ships.is_empty() or int(ai.player.settler_level) >= 2 or sm.land_manager.feeder_island \
			or ai.sim.tick - sm.founded_tick > SETTLER_TOOLS_TIME or not ai.has_clay():
		return 0
	var tools := 0
	for kind in SETTLER_BUILDINGS:
		if sm.count_buildings(kind) == 0:
			tools += int(ai.sim.world.buildings[kind].costs.get(ai.TOOLS, 0))
	return tools


## The tools a settlement can give a ship founding another settlement: without the Free
## Trader, a settlement with iron that still lacks its tool chain keeps what the chain costs
## (seed 3: Hard at Settlers with 10 tools built its mine, then sent the rest to a village
## on an island without iron and never made a tool).
func spare_tools(sm) -> int:
	var tools := int(sm.settlement.inventory.get(ai.TOOLS, 0))
	# (the tools kept for trade ships stay too, unless a new settlement could not be founded without them)
	tools = maxi(mini(tools, ai.MIN_NEW_ISLAND_TOOLS), tools - _ship_tools(sm))
	if not _has_local_iron(sm):
		return maxi(0, tools - _settler_tools(sm))
	if not bootstrapping_tools(sm):
		return maxi(0, tools - _missing_chain_tools(sm)) if tool_chain_given_up(sm) else tools
	return maxi(0, tools - _missing_chain_tools(sm))


func bootstrap_goal(sm, name: String) -> bool:
	if not name in TOOL_BOOTSTRAP_GOALS:
		return false
	if industrial_bootstrap(sm):
		# a new village gets its main square and first houses (starting_village waits for
		# them, and held the other settlements back for half an hour while this forbade them)
		if name in NEW_VILLAGE_GOALS and is_same(starting_village(), sm):
			return true
		if name == "TentGoal":
			return false
		if sm.count_buildings("tent") == 0 and name in ["FoodGoal", "FaithGoal", "EducationGoal", "TextileGoal", "CommunityGoal"]:
			return false
	match name:
		"TentGoal":
			var tents: int = sm.count_buildings("tent")
			if tents < TOOL_BOOTSTRAP_HOUSES or (sm.count_buildings("pavilion") == 0 \
					and not sm.village_builder.village_building_missing("pavilion")):
				return true
			# too few houses reach the pavilion for the Settlers: more that do (no tools needed)
			return int(ai.player.settler_level) < 2 and tents < TOOL_BOOTSTRAP_HOUSES * 2 \
				and ai.sim.houses_from(str(ai.player.id), 1) < int(ai.sim.tier_houses[2]) \
				and sm.village_builder.covered_spot() != null
		"FaithGoal":
			# a second pavilion only with tools to spare: waiting for them would hold up all the rest
			return sm.count_buildings("pavilion") == 0 or (sm.count_buildings("pavilion") < 2 \
				and int(ai.player.settler_level) < 2 \
				and can_spend_tools(sm, "pavilion", int(ai.sim.world.buildings["pavilion"].costs.get(ai.TOOLS, 0))))
		"BoardsGoal":
			return sm.count_buildings("lumberjack") < 2 and int(sm.settlement.inventory.get(ai.BOARDS, 0)) < 15
		"FoodGoal":
			return int(sm.settlement.inventory.get(ai.FOOD, 0)) < 15
	return true


## The port's (every level): a new village is started before anything else takes the gold.
## Until it has its main square and NEW_VILLAGE_TENTS houses no other settlement is founded,
## and the other settlements leave the gold those need (fight-for-res seed 40: Easy founded
## a village and a feeder island at once, spent 10000 gold on the feeder's workshops in five
## minutes, and the village stayed a bare warehouse with gold 0 for the rest of the game).
const NEW_VILLAGE_TENTS := 5
const NEW_VILLAGE_WAIT := 30 * 960  # a village not started after this no longer holds the others back
const NEW_VILLAGE_GOALS := ["TentGoal", "CommunityGoal", "FoodGoal"]


## The AI's newest village that is still being started (null: none).
func starting_village():
	for i in range(1, ai.settlement_managers.size()):
		var sm = ai.settlement_managers[i]
		if sm.land_manager.feeder_island or ai.sim.tick - sm.founded_tick >= NEW_VILLAGE_WAIT:
			continue
		if sm.village_builder.village_building_missing("main_square") or sm.count_buildings("tent") < NEW_VILLAGE_TENTS:
			return sm
	return null


## The gold a starting village still needs for its main square and first houses.
func starting_village_gold(sm) -> int:
	var world = ai.main.world
	var need := maxi(0, NEW_VILLAGE_TENTS - sm.count_buildings("tent")) * int(world.buildings["tent"].costs.get(ai.sim.GOLD, 0))
	if sm.village_builder.village_building_missing("main_square"):
		need += int(world.buildings["mainsquare"].costs.get(ai.sim.GOLD, 0))
	return need


## The goals of this tick with the fixes: [priority, seq, sm, name, ...] lists.
func adjust_goals(goals: Array) -> Array:
	var starting = starting_village()
	if starting != null and int(ai.player.gold) < starting_village_gold(starting):
		var kept := []
		for g in goals:
			if is_same(g[2], starting) or g[3] in NEW_VILLAGE_GOALS or (g[3] in WAR_GOALS and ai.navy_planner.alarmed()):
				kept.append(g)
		goals = kept
	if not may_build_houses():
		goals = goals.filter(func(g): return g[3] != "TentGoal")
	if ai.stranded() and int(ai.player.gold) < ai.rescue_gold():  # no ship: its gold is for a new one
		return goals.filter(func(g): return g[3] in STRANDED_GOALS or (g[3] in WAR_GOALS and ai.navy_planner.alarmed()))
	if level != "hard":  # the tool chain first without the Free Trader (Hard: below)
		goals = _bootstrap_order(goals)
	if mode != "fixes":
		return goals
	var is_broke := broke()
	var saving := level == "hard" and saving_for_expansion()
	var out := []
	for g in goals:
		var sm = g[2]
		if g[3] == "BricksGoal" and sm.count_buildings("brickyard") == 0 \
				and sm.count_buildings("tent") >= BRICKS_FIRST_TENTS:
			g = g.duplicate()
			g[0] = maxi(int(g[0]), BRICKS_PRIORITY)
		elif g[3] == "EducationGoal" and sm.count_buildings("villageschool") == 0 \
				and sm.count_buildings("brickyard") > 0:
			g = g.duplicate()
			g[0] = maxi(int(g[0]), BRICKS_PRIORITY + 10)
		elif g[3] in NEXT_TIER_GOALS and (level == "hard" or sm.count_buildings("tent") >= NEXT_TIER_TENTS) \
				and sm.count_buildings("villageschool") > 0:
			g = g.duplicate()
			g[0] = maxi(int(g[0]), BRICKS_PRIORITY + NEXT_TIER_GOALS.size() - NEXT_TIER_GOALS.find(g[3]))
		if level == "hard":
			g = g.duplicate()
			var name: String = g[3]
			var tools: int = int(sm.settlement.inventory.get(ai.TOOLS, 0))
			if bootstrapping_tools(sm):
				if not bootstrap_goal(sm, name):
					continue
				_bootstrap_priority(g, sm)
			if name == "TentGoal" and not hard_may_build_houses(sm):
				continue
			if name in ["ToolsGoal", "MountainCoverageGoal"] and tools < TOOLS_LOW:
				g[0] = maxi(int(g[0]), 940)
			elif name == "BricksGoal" and int(sm.settlement.inventory.get("7", 0)) < 10:
				g[0] = maxi(int(g[0]), 860)
			elif name == "FoundFeederIslandGoal":
				g[0] = maxi(int(g[0]), 840)
			elif name in WAR_GOALS and not ai.navy_planner.at_war():
				g[0] = mini(int(g[0]), 140)
			if saving and not name in EXPANSION_GOALS and not (name in WAR_GOALS and ai.navy_planner.alarmed()):
				# Keep the settlement functioning while saving for the next island.
				var good: String = STOCK_GOALS.get(name, "")
				var urgent: bool = name in ["CommunityGoal", "EducationGoal", "FaithGoal", "TentGoal"] \
					or sm.production.lacking_goods().has(good) or name == "GetTogetherGoal" and sm.production.lacking_goods().has("27") \
					or name == "FoodGoal" and int(sm.settlement.inventory.get(ai.FOOD, 0)) < 10
				if not urgent:
					continue
		if is_broke and not g[3] in BUDGET_GOALS and not (g[3] in WAR_GOALS and ai.navy_planner.alarmed()):
			if level != "hard" or not g[3] in ["ToolsGoal", "MountainCoverageGoal", "EducationGoal", "FoodGoal"]:
				continue
		if stock_full(sm.settlement, STOCK_GOALS.get(g[3], "")):
			continue
		out.append(g)
	return out


## While the tools are bootstrapped: only the goals that lead to the chain, it first.
func _bootstrap_order(goals: Array) -> Array:
	var out := []
	for g in goals:
		var sm = g[2]
		if bootstrapping_tools(sm):
			if not bootstrap_goal(sm, str(g[3])):
				continue
			g = g.duplicate()
			_bootstrap_priority(g, sm)
		out.append(g)
	return out


func _bootstrap_priority(g: Array, sm) -> void:
	var name: String = g[3]
	if name in ["MountainCoverageGoal", "ToolsGoal"]:
		g[0] = maxi(int(g[0]), 1000)
	elif name in ["BricksGoal", "ClayDepositCoverageGoal"]:
		g[0] = maxi(int(g[0]), 920)
	elif name in ["EducationGoal", "TextileGoal"]:
		g[0] = maxi(int(g[0]), 880)
	elif name == "FaithGoal" and sm.count_buildings("pavilion") == 0:
		g[0] = maxi(int(g[0]), 930)
	elif name == "EnlargeCollectorAreaGoal":
		g[0] = 650  # use storage extensions for actual plans first


## Grow the town in stages so each new wave of houses has goods and building materials.
func hard_may_build_houses(sm) -> bool:
	var houses: Array = sm.production.own_buildings("tent")
	if houses.size() < HARD_HOUSE_LIMITS[0] or sm.count_buildings("pavilion") == 0:
		return true  # a village plan may hold its first pavilion only in the next section (seed 15)
	var tier := 0
	for b in houses:
		tier = maxi(tier, int(b.level))
	if tier < HARD_HOUSE_LIMITS.size() and houses.size() >= HARD_HOUSE_LIMITS[tier]:
		return false
	return int(sm.settlement.inventory.get(ai.BOARDS, 0)) >= 8


## A blocked goal may wait while a lower-priority goal restores supply or income. While a
## tool chain is incomplete, protect the last tools from non-essential construction.
func may_run_after_block(name: String, blocked_name: String, sm) -> bool:
	if bootstrapping_tools(sm):
		return bootstrap_goal(sm, name)
	if level != "hard":
		return false
	if blocked_name == "ToolsGoal" and int(sm.settlement.inventory.get(ai.TOOLS, 0)) < TOOLS_LOW \
			and sm.count_buildings("toolmaker") == 0:
		return name in TOOL_RECOVERY_GOALS or name == "FoodGoal" and int(sm.settlement.inventory.get(ai.FOOD, 0)) < 10
	return name in HARD_RECOVERY_GOALS or name.begins_with("Feeder")


## Save part of a positive income once another island can solve a space shortage or house more people.
func saving_for_expansion() -> bool:
	if ai.settlement_managers.is_empty() or not (ai.need_feeder_island or ai.want_another_village() or needs_iron_settlement()):
		return false
	var target: int = ai.MIN_NEW_FEEDER_ISLAND_GOLD if ai.need_feeder_island and not needs_iron_settlement() else ai.MIN_NEW_ISLAND_GOLD
	return int(ai.player.gold) < target + 1000 and ai.can_found_feeder_island() and ai_balance() > 100


## Hard: the goods a new settlement takes, to buy from the trader (resourcemanager, as a
## coastal tower's materials at war): while it wants another village or a feeder island
## and has the gold for one, up to what the ship loads. The fork waited for them from its
## own production; seed-6 sat on 37000 gold and 0-8 boards (its charcoal burner eats
## them) for an hour, the development map on 40000 gold and 3 tools.
## Besides, with MATERIALS_GOLD or more it keeps MATERIALS_STOCK boards and tools: its
## buildings need them (development map: the tool chain needs tools, it had 3 and 40000
## gold, and the blocked tools goal kept 51 tents from being built for an hour).
func expansion_materials(sm) -> Dictionary:
	if mode != "fixes" or not buys_expansion_materials():
		return {}
	var out := {}
	if int(ai.player.gold) >= MATERIALS_GOLD:
		out = {ai.BOARDS: MATERIALS_STOCK, ai.TOOLS: MATERIALS_STOCK}
	var feeder: bool = ai.need_feeder_island and not needs_iron_settlement()
	if (feeder or needs_iron_settlement() or (ai.want_another_village() and sm.can_provide_resources())) \
			and int(ai.player.gold) >= (ai.MIN_NEW_FEEDER_ISLAND_GOLD if feeder else ai.MIN_NEW_ISLAND_GOLD):
		out = {ai.BOARDS: ai.MAX_NEW_ISLAND_BOARDS, ai.TOOLS: ai.MAX_NEW_ISLAND_TOOLS}
		if not feeder:
			out[ai.FOOD] = ai.MAX_NEW_ISLAND_FOOD
	for r in out.keys():
		if int(sm.settlement.inventory.get(r, 0)) >= int(out[r]):
			out.erase(r)
	return out


## Whether a goal that cannot be paid stops the upgrades (the fork's need_materials: no
## upgrades while it lacks materials). With the fixes not when the gold is under
## BUDGET_RESERVE: then gold is what it lacks, and upgrades cost no gold but bring taxes
## (development map: food it could not pay kept the settlers from upgrading for 40 min).
func lacks_materials(sm) -> bool:
	if level == "hard":
		# Tools and unavailable land are not used in house upgrades. Keep boards and bricks
		# for construction when these are actually scarce.
		return int(ai.player.gold) >= BUDGET_RESERVE and (int(sm.settlement.inventory.get(ai.BOARDS, 0)) < 5 \
			or int(sm.settlement.inventory.get("7", 0)) < 4)
	return mode != "fixes" or int(ai.player.gold) >= BUDGET_RESERVE


## Whether a settlement has enough of a good in store: STOCK_FULL of its limit.
static func stock_full(st: Dictionary, res: String) -> bool:
	return res != "" and int(st.limit) > 0 and int(st.inventory.get(res, 0)) >= STOCK_FULL * int(st.limit)


func broke() -> bool:
	return int(ai.player.gold) < BUDGET_RESERVE and ai_balance() < 0


## Settlement.balance for the AI: the last taxes minus the running costs of its buildings.
func ai_balance() -> int:
	var b := 0
	var id := str(ai.player.id)
	for kind in ai.sim.by_kind:
		var d: Dictionary = ai.sim.world.buildings[kind]
		if int(d.running_cost) == 0 and not d.settler:
			continue  # trees and the like: no taxes, no costs
		for building in ai.sim.by_kind[kind]:
			if ai.sim.building_owner(building) == id:
				b += int(building.get("last_tax", 0)) - ai.sim.running_cost(building)
	return b


func save_state() -> Dictionary:
	return {"level": level, "ticks": _ticks}


func load_state(d: Dictionary) -> void:
	level = str(d.get("level", "easy"))
	_ticks = int(d.get("ticks", 0))
