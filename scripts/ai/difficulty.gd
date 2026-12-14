extends RefCounted
## The AI's difficulty level (the port's own):
##
## - easy: the fork's AI as it is (1:1).
## - standard: mirrors the local player. Every AI tick it compares its score (people
##   weighted by their tier, settlements) with the player's: while it is well ahead it
##   builds only every SLOW_EVERY-th tick and does not raise taxes or allow upgrades; while
##   it is behind it gets the fixes below; in between it plays as the fork's.
## - hard: the fixes always, never slowed down.
##
## The fixes (weaknesses of the fork's AI): bricks before more food once the village has
## BRICKS_FIRST_TENTS tents and no brickyard (the fork's food at 800 kept it from its
## bricks at 350, so no school and no upgrades), and the school first once it makes
## bricks; the same for the next tier's goods
## (textile, get-together, salt, tobacco products, beer, tools) once the village has NEXT_TIER_TENTS
## tents (development map: 100 tents of settlers fed by ever more food, nothing for the
## citizens), once there is a school; and a budget: with less than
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

const LEVELS := ["easy", "standard", "hard"]
const SLOW_EVERY := 3          # standard, well ahead: goals only every 3rd AI tick
const SLOW_HOUSES := 1.5       # standard, well ahead: houses per house of the player
const SLOW_MIN_HOUSES := 20
const AHEAD_RATIO := 1.25      # ahead: its score above the player's x this + AHEAD_MARGIN
const AHEAD_MARGIN := 40
const BEHIND_RATIO := 0.9      # behind: below the player's x this
const BRICKS_FIRST_TENTS := 20
const BRICKS_PRIORITY := 810   # above FoodGoal (800)
const NEXT_TIER_TENTS := 40     # a village this big: the next tier's goods before more food
const NEXT_TIER_GOALS := ["TextileGoal", "GetTogetherGoal", "SaltGoal", "MeatGoal", "TobaccoProductsGoal", "BeerGoal",
	"BreadGoal", "ToolsGoal"]
const BUDGET_RESERVE := 1500
const BUDGET_GOALS := ["TentGoal", "CommunityGoal", "BricksGoal", "ClayDepositCoverageGoal",
	"BoardsGoal", "TradingShipGoal", "FoundFeederIslandGoal"]
const WAR_GOALS := ["CombatShipGoal", "CannonGoal", "CoastalTowerGoal"]  # broke: only when alarmed
const MATERIALS_GOLD := 2000   # Hard buys boards and tools with this much gold
const MATERIALS_STOCK := 20
const STOCK_FULL := 0.6        # a share of the settlement's storage limit
const STOCK_GOALS := {"BoardsGoal": "4", "FoodGoal": "5", "TextileGoal": "3", "BricksGoal": "7",
	"SaltGoal": "29", "TobaccoProductsGoal": "32", "BeerGoal": "91",
	"MeatGoal": "151", "BreadGoal": "152"}

var ai
var level := "easy"
var mode := "normal"  # standard: "slow" (ahead), "normal", "fixes" (behind)
var _ticks := 0


func _init(owner, difficulty := "easy") -> void:
	ai = owner
	level = difficulty if difficulty in LEVELS else "easy"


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


## Called at the start of every AI tick: what this tick is.
func update() -> void:
	_ticks += 1
	if level != "standard":
		mode = "fixes" if level == "hard" else "normal"
		return
	var mine := score(ai.sim, str(ai.player.id))
	var theirs := score(ai.sim, ai.sim.LOCAL)
	if mine > theirs * AHEAD_RATIO + AHEAD_MARGIN:
		mode = "slow"
	elif mine < theirs * BEHIND_RATIO:
		mode = "fixes"
	else:
		mode = "normal"


## Whether the goals run this tick (standard, well ahead: only every SLOW_EVERY-th).
func builds_now() -> bool:
	return mode != "slow" or _ticks % SLOW_EVERY == 0


## May houses of this tier upgrade: slowed down it stays at most one tier above the player.
func may_upgrade(tier: int) -> bool:
	return mode != "slow" or tier <= int(ai.sim.player_by_id(ai.sim.LOCAL).settler_level)  # the first human (not `me`: a rule)


## Slowed down it builds houses only up to SLOW_HOUSES x the player's, at least SLOW_MIN_HOUSES.
func may_build_houses() -> bool:
	if mode != "slow":
		return true
	var mine := 0
	var theirs := 0
	for b in ai.sim.of_kind("tent"):
		var owner: String = ai.sim.building_owner(b)
		if owner == str(ai.player.id):
			mine += 1
		elif owner == ai.sim.LOCAL:
			theirs += 1
	return mine < maxi(SLOW_MIN_HOUSES, ceili(theirs * SLOW_HOUSES)) or broke()  # taxes pay for the higher tiers


## The goals of this tick with the fixes: [priority, seq, sm, name, ...] lists.
func adjust_goals(goals: Array) -> Array:
	if not may_build_houses():
		goals = goals.filter(func(g): return g[3] != "TentGoal")
	if mode != "fixes":
		return goals
	var is_broke := broke()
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
		elif g[3] in NEXT_TIER_GOALS and sm.count_buildings("tent") >= NEXT_TIER_TENTS \
				and sm.count_buildings("villageschool") > 0:
			g = g.duplicate()  # in the list's order: textile first, tools last
			g[0] = maxi(int(g[0]), BRICKS_PRIORITY + NEXT_TIER_GOALS.size() - NEXT_TIER_GOALS.find(g[3]))
		if is_broke and not g[3] in BUDGET_GOALS and not (g[3] in WAR_GOALS and ai.navy_planner.alarmed()):
			continue
		if stock_full(sm.settlement, STOCK_GOALS.get(g[3], "")):
			continue
		out.append(g)
	return out


## Hard: the goods a new settlement takes, to buy from the trader (resourcemanager, as a
## coastal tower's materials at war): while it wants another village or a feeder island
## and has the gold for one, up to what the ship loads. The fork waited for them from its
## own production; seed-6 sat on 37000 gold and 0-8 boards (its charcoal burner eats
## them) for an hour, the development map on 40000 gold and 3 tools.
## Besides, with MATERIALS_GOLD or more it keeps MATERIALS_STOCK boards and tools: its
## buildings need them (development map: the tool chain needs tools, it had 3 and 40000
## gold, and the blocked tools goal kept 51 tents from being built for an hour).
func expansion_materials(sm) -> Dictionary:
	if mode != "fixes":
		return {}
	var out := {}
	if int(ai.player.gold) >= MATERIALS_GOLD:
		out = {ai.BOARDS: MATERIALS_STOCK, ai.TOOLS: MATERIALS_STOCK}
	var feeder: bool = ai.need_feeder_island
	if (feeder or (ai.want_another_village() and sm.can_provide_resources())) \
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
func lacks_materials() -> bool:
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
