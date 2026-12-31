extends RefCounted
## ProductionChain (horizons/ai/aiplayer/productionchain.py): every way to produce a good
## from the buildings the AI knows (AbstractBuilding._available_buildings), as a tree of
## choices; it builds the cheapest missing building. One settlement per AI player so far:
## a subtree's capacity is that of all its buildings (no quotas between settlements).
## A choice: {"res", "ratio", "options": [subtree]}; a subtree: {"res", "kind", "line",
## "ratio", "children": [choice]}.

# the buildings the fork's AI knows (horizons/ai/aiplayer/building/*.py), port kinds; in the order
# aiplayer/__init__.py imports them: that is the order of the ways to make a good (farm before fisher)
const KNOWN := ["brickyard", "cannonfoundry", "charcoalburner", "claydeposit", "claypit", "distillery", "farm",
	"potatofield", "pasture", "sugarfield", "tobaccofield", "fishdeposit", "fisherman", "mountain", "mine",
	"lumberjack", "saltponds", "smeltery", "stonedeposit", "stonemason", "stonepit", "tobacconist", "toolmaker",
	"tree", "tavern", "weaver", "brewery", "hopfield",  # the port's: beer,
	"butchery", "pigsty", "cattlerun", "windmill", "bakery", "cornfield"]  # meat and bread
# not built directly: by their children (farm), by the lumberjacks (trees), or never
const NOT_DIRECTLY_BUILDABLE := ["farm", "tree", "fishdeposit", "claydeposit", "mountain", "stonedeposit"]
# their capacity does not limit the chain (ignore_production)
const IGNORE_PRODUCTION := ["tree", "fishdeposit", "claydeposit", "mountain", "stonedeposit"]
const FIELDS := {"potatofield": "15", "pasture": "2", "sugarfield": "17", "tobaccofield": "30", "hopfield": "89",
	"pigsty": "34", "cattlerun": "33", "chickenrun": "150", "cornfield": "42", "alvearies": "59"}  # field kind -> its good
# the port's: when no farm with more fields fits, these are still built for the hops, animals
# corn, tobacco or sugar there are (else the chain waits for the fields for ever: seed 12
# had 5 sugar cane fields, 64 sugar in store and no distillery, so no tavern, for 80 minutes)
const MAKERS_FOR_WHAT_THERE_IS := ["brewery", "butchery", "windmill", "bakery", "tobacconist", "distillery", "pastryshop"]
# the port's own too (Standard and Hard): chickens, a field of the farm; of the two sorts of
# farm food the one with fewer fields looks cheaper, so that it builds both
const CHICKEN_KINDS := ["chickenrun"]
# the port's (Standard and Hard): the pavilions' candles from the merchants on (sim.CANDLES_FROM;
# without them a pavilion gives half its faith and houses moved down: seed 3 Hard, 91 times,
# all four pavilions without candles): alvearies, the farm's honeycombs, the pastry shop. The
# pastry shop is a way to the candles only (its sugar would join the liquor's chain)
const CANDLE_KINDS := ["alvearies", "pastryshop"]
const CANDLES := "56"
# Easy and Very easy: the candles only once they are merchants themselves (seed 10: Easy there
# at minute 78; without them its pavilions give half their faith and its houses move down)
const EASY_CANDLES_FROM := 4
const EGGS := "150"
const FEWER_FIELDS := 0.7
const FOOD := "5"
# coverage goods (ProductionChainSubtreeChoice.coverage_resources) and the village buildings
# that make them: built where the village plan has a spot for them, even if the goods suffice
const COVERAGE_RESOURCES := ["27"]
const COVERAGE_BUILDINGS := ["tavern"]
const DEPOSITS := {"20": "claydeposit", "24": "mountain", "51": "stonedeposit"}  # raw goods that lie in deposits
# AbstractBuilding.get_expected_building_cost
const MONTHLY_GOLD_COST := 50
const RESOURCE_COST := {"1": 1, "4": 20, "7": 45, "6": 50, "40": 100}
const TPS := 16

var production  # production.gd of the settlement
var _chains := {}
var _known = null  # KNOWN, with CHICKEN_KINDS above Easy
var _known_candles := false


func _init(p) -> void:
	production = p


func world() -> Dictionary:
	return production.world()


func tier_of(kind: String) -> int:
	return int(world().buildings[kind].get("tier", 0))


func known() -> Array:
	var candles := candles_known()
	if _known == null or candles != _known_candles:
		_known_candles = candles
		_known = KNOWN + CHICKEN_KINDS + (CANDLE_KINDS if candles else [])
		_chains.erase(CANDLES)  # found anew with the candle buildings
	return _known


func candles_known() -> bool:
	return not production.sm.ai.difficulty.candles_late() or int(production.sm.ai.player.settler_level) >= EASY_CANDLES_FROM


## The tree for a good (made once).
func chain(res: String):
	if res == CANDLES:
		known()  # Easy: drops the chain found before it knew the candle buildings
	if not _chains.has(res):
		var ch = _get_chain(res, 1.0, 0)
		if ch != null:  # ProductionChain: the quota holders' names
			_assign_choice(ch, "/%d,%s" % [int(production.sm.settlement.id), res])
		_chains[res] = ch
	return _chains[res]


## assign_identifier: every choice and subtree holds its quotas under its path.
func _assign_choice(ch: Dictionary, prefix: String) -> void:
	ch.identifier = prefix + ("/choice" if ch.options.size() > 1 else "")
	for o in ch.options:
		# two ways through the same farm (potatoes, eggs) hold their quotas apart (the butchery's
		# two lines still share one: kept apart, the AI built fewer pens and grew less, 2026-12-17)
		o.identifier = "%s/%s,%s%s" % [ch.identifier, o.res, o.kind, ",eggs" if o.line.consumes.has(EGGS) else ""]
		for c in o.children:
			_assign_choice(c, o.identifier)


func _get_chain(res: String, ratio: float, depth: int):
	if depth > 8:
		return null
	var options := []
	for kind in known():
		for line in world().buildings[kind].get("productions", []):
			if not line.produces.has(res) or (kind == "pastryshop" and res != CANDLES):
				continue
			var possible := true
			var children := []
			for c in line.consumes:
				var next_ratio := absf(ratio * float(line.consumes[c]) / float(line.produces[res]))
				var sub = _get_chain(c, next_ratio, depth + 1)
				if sub == null:
					possible = false
					break
				children.append(sub)
			if possible:
				options.append({"res": res, "kind": kind, "line": line, "ratio": ratio, "children": children})
	if options.is_empty() and DEPOSITS.has(res):  # AbstractFakeResourceDeposit
		options.append({"res": res, "kind": DEPOSITS[res], "line": {"produces": {res: 1}, "consumes": {}, "time": 1},
			"ratio": ratio, "children": []})
	if options.is_empty():
		return null
	return {"res": res, "ratio": ratio, "options": options}


# --- levels ------------------------------------------------------------------------------

## get_root_production_level: the production reserved for this subtree, at the root's
## ratio.
func root_level(sub: Dictionary) -> float:
	return production.sm.resource_manager.get_quota(sub.identifier, sub.res, sub.kind) / float(sub.ratio)


## get_root_import_level: what this choice imports from the player's other settlements.
func import_level(ch: Dictionary) -> float:
	return production.sm.trade_manager.get_quota(ch.identifier, ch.res) / float(ch.ratio)


func subtree_final(sub: Dictionary) -> float:
	var low = null
	for child in sub.children:
		if _ignore(child):
			continue
		var l := choice_final(child)
		low = l if low == null else minf(low, l)
	var root := root_level(sub)
	return root if low == null else minf(low, root)


func choice_final(ch: Dictionary) -> float:
	var total := 0.0
	for o in ch.options:
		total += subtree_final(o)
	return total + import_level(ch)


# --- reserving (ProductionChainSubtreeChoice/Subtree.reserve) -----------------------------

## Reserve the production a goal needs: the available ways in order, then (may_import) the
## rest from the player's other settlements. The amount it got.
func reserve(res: String, amount: float, may_import: bool) -> float:
	var ch = chain(res)
	return 0.0 if ch == null else choice_reserve(ch, amount, may_import)


func choice_reserve(ch: Dictionary, amount: float, may_import: bool) -> float:
	var total := 0.0
	var opts: Array = ch.options.filter(available)
	for o in opts:
		total += subtree_reserve(o, maxf(0.0, amount - total), may_import)
	if may_import:
		var required := maxf(0.0, amount - total)
		production.sm.trade_manager.request_quota_change(ch.identifier, ch.res, required * float(ch.ratio))
		total += import_level(ch)
	return total


func subtree_reserve(sub: Dictionary, amount: float, may_import: bool) -> float:
	var total := amount
	for child in sub.children:
		total = minf(total, choice_reserve(child, amount, may_import))
	var rm = production.sm.resource_manager
	rm.request_quota_change(sub.identifier, true, sub.res, sub.kind, amount * float(sub.ratio))
	return minf(total, rm.get_quota(sub.identifier, sub.res, sub.kind) / float(sub.ratio))


## get_ratio: how much of a good one unit of the chain's root needs.
func get_ratio(res: String, ch = null) -> float:
	if ch == null:
		return 0.0
	var total := 0.0
	for o in ch.options:
		total += _subtree_ratio(o, res)
	return total


func _subtree_ratio(sub: Dictionary, res: String) -> float:
	var total := float(sub.ratio) if sub.res == res else 0.0
	for c in sub.children:
		total += get_ratio(res, c)
	return total


func _ignore(ch: Dictionary) -> bool:
	return ch.options.all(func(o): return o.kind in IGNORE_PRODUCTION)


func available(sub: Dictionary) -> bool:
	return int(production.sm.ai.player.settler_level) >= tier_of(sub.kind)


func need_to_build_more(res: String, amount: float) -> bool:
	var ch = chain(res)
	return ch != null and choice_need_more(ch, amount)


## ProductionChainSubtreeChoice.need_to_build_more_buildings
func choice_need_more(ch: Dictionary, amount: float) -> bool:
	if not ch.res in COVERAGE_RESOURCES:
		return choice_final(ch) + 1e-7 <= amount
	for o in ch.options.filter(available):
		if subtree_need_more(o, amount):
			return true
	return false


## ProductionChainSubtree.need_to_build_more_buildings: only coverage buildings answer
## true for themselves (AbstractBuilding.need_to_build_more_buildings is false otherwise).
func subtree_need_more(sub: Dictionary, amount: float) -> bool:
	for child in sub.children:
		if choice_need_more(child, amount):
			return true
	if not _need_more_buildings(sub, amount):
		return false
	return sub.kind in COVERAGE_BUILDINGS and production.coverage_building_missing(sub.kind)


# --- costs -------------------------------------------------------------------------------

func building_cost(kind: String) -> float:
	var total := 0.0
	var d: Dictionary = world().buildings[kind]
	for r in d.costs:
		total += float(RESOURCE_COST.get(r, 0)) * int(d.costs[r])
	return total + MONTHLY_GOLD_COST * int(d.get("running_cost", 0))


func expected_level(kind: String, res: String) -> float:
	for line in world().buildings[kind].get("productions", []):
		if line.produces.has(res):
			return float(line.produces[res]) / float(line.time) / TPS
	return 0.0


## AbstractBuilding.get_expected_cost and its subclasses (fields, farm, fisher, deposits).
func building_expected_cost(kind: String, res: String, needed: float):
	if kind in ["farm", "fishdeposit", "claydeposit", "mountain", "stonedeposit"]:
		return 0.0
	if FIELDS.has(kind):  # AbstractField: free field spots first, then farms with fields
		var level := expected_level(kind, res)
		var fields_needed := ceili(maxf(0.0, needed / level))
		var spots: int = production.unused_fields(kind).size()
		if spots >= fields_needed:
			return fields_needed * building_cost(kind)
		var total := spots * building_cost(kind)
		fields_needed -= spots
		var per_farm: int = production.max_fields_per_farm()
		if per_farm == 0:
			return 1e100
		total += building_cost(kind) * fields_needed
		total += building_cost("farm") * float(fields_needed) / per_farm
		return total
	var level := expected_level(kind, res)
	if kind == "fisherman":  # AbstractFisher: what one more would catch (FisherSimulator)
		level = production.best_fisher_extra_level()
		if level <= 0.0:
			return null
	if level <= 0.0:
		return null
	return ceili(maxf(0.0, needed / level)) * building_cost(kind)


func subtree_cost(sub: Dictionary, amount: float):
	var total := 0.0
	for child in sub.children:
		var c = choice_cost(child, amount)
		if c == null:
			return null
		total += float(c)
	var needed := (amount - root_level(sub)) * float(sub.ratio)
	var root = building_expected_cost(sub.kind, sub.res, needed)
	if root == null:
		return null
	return total + float(root)


func choice_cost(ch: Dictionary, amount: float):
	var best = null
	for o in ch.options:
		var c = subtree_cost(o, amount)
		if c != null and (best == null or float(c) < best):
			best = float(c)
	return best


# --- building ----------------------------------------------------------------------------

## ProductionChainSubtreeChoice.build: the cheapest available way, or "all_built".
func build(res: String, amount: float) -> String:
	var ch = chain(res)
	if ch == null:
		return "impossible"
	return choice_build(ch, amount)


func choice_build(ch: Dictionary, amount: float) -> String:
	var current := choice_final(ch)
	if amount < current + 1e-7 and not ch.res in COVERAGE_RESOURCES:
		return "all_built"
	var opts: Array = ch.options.filter(available)
	if opts.is_empty():
		return "impossible"
	if opts.size() == 1:
		return subtree_build(opts[0], amount)
	var costs := []
	for i in opts.size():
		var c = subtree_cost(opts[i], amount - current + subtree_final(opts[i]))
		if c != null:
			costs.append([float(c) * _variety(opts[i]), i, opts[i]])
	if costs.is_empty():
		return "impossible"
	costs.sort_custom(func(a, b): return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	for e in costs:
		var r := subtree_build(e[2], amount)
		if r != "impossible":
			return r
	return "impossible"


## Standard and Hard: of potatoes and chickens the one with fewer fields first.
func _variety(sub: Dictionary) -> float:
	if sub.res != FOOD or sub.kind != "farm":
		return 1.0
	var chickens: int = production.own_buildings("chickenrun").size()
	var potatoes: int = production.own_buildings("potatofield").size()
	var fewer: bool = chickens < potatoes if sub.line.consumes.has(EGGS) else potatoes <= chickens
	return FEWER_FIELDS if fewer else 1.0


func subtree_build(sub: Dictionary, amount: float) -> String:
	if sub.kind in MAKERS_FOR_WHAT_THERE_IS and production.own_buildings(sub.kind).is_empty() \
			and production._spots(sub.kind).is_empty():
		return "impossible"  # the port's: no room for the maker, so no fields or pens for it
		# (seed 31: Standard's full island held 4 pig sties and 4 cattle runs, no butchery)
	var result := ""
	for child in sub.children:
		result = choice_build(child, amount)
		if result == "all_built":
			continue
		if result == "need_parent_first":
			break
		if result == "impossible" and sub.kind in MAKERS_FOR_WHAT_THERE_IS \
				and choice_final(child) > root_level(sub) + 1e-7:
			result = ""  # no room for more fields: makers for what the fields there give
			break
		if result == "need_resources" and sub.kind == "weaver" and production.own_buildings("weaver").is_empty() \
				and choice_final(child) > 1e-7:
			result = ""  # the port's: the first weaver before a second farm for more sheep (random
			break  # map 88: 11 tools kept for the tool chain, no cloth and 100 people for two hours)
		if result in ["impossible", "need_resources"] and sub.kind in COVERAGE_BUILDINGS \
				and choice_final(child) > 1e-7 and production.sm.village_builder.village_building_missing(sub.kind):
			result = ""  # the port's: some liquor is made, the tavern first (seed 12: 2 distilleries,
			break  # the third waited for tools, the tavern behind it, 32 houses without get-together)
		return result
	if result == "need_parent_first" or _need_more_buildings(sub, amount):
		if sub.kind == "farm" and sub.line.consumes.has(EGGS):
			return production.build_farm("chickenrun")
		if sub.kind == "butchery" and production.starved_maker(sub.kind) and production.unserved_meat_farms().is_empty():
			return "all_built"  # the pens are short, not the butcheries (a starved brewery or
			# bakery may only stand too far from its farm: another one near it helps)
		var r: String = production.build_kind(sub.kind, sub.res)
		if production.sm.ai.goal_trace.has("chain"):  # --goaltrace=chain: every building a chain tries
			print("chaintrace %s %s for %s -> %s" % [production.sm.ai.player.id, sub.kind, sub.res, r])
		return r
	return "all_built"


func _need_more_buildings(sub: Dictionary, amount: float) -> bool:
	if sub.kind in NOT_DIRECTLY_BUILDABLE:
		return false
	if sub.kind in COVERAGE_BUILDINGS:
		return true
	return amount > root_level(sub) + 1e-7
