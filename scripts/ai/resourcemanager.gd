extends RefCounted
## ResourceManager (horizons/ai/aiplayer/resourcemanager.py): the production capacity of
## the settlement's buildings divided into quotas (SingleResourceManager: per good and
## building kind, high priority = this settlement's chains, low = exports to the
## player's other settlements), and manager_buysell: what the settlement should keep in
## stock decides its warehouse's trade slots - buy below two thirds of it, sell above
## four thirds; the most important wishes take the slots.

const MANAGED := ["6", "4", "7", "5", "3", "22", "32", "29", "40", "38", "91", "151", "152"]  # tools, boards, bricks, food, textile, liquor, tobaccos, salt, cannon, medical herbs, beer, meat, bread
# personality/default.py ResourceManager
const DEFAULT_RESOURCE_REQUIREMENT := 30
const DEFAULT_FOOD_REQUIREMENT := 30
const DEFAULT_FEEDER_ISLAND_BRICK_REQUIREMENT := 20
const DEFAULT_CANNON_REQUIREMENT := 7  # a frigate's
const RESERVE_TIME := 1000
const MAX_UPGRADED_HOUSES := 10
const BUY_THRESHOLD := 0.66666
const SELL_THRESHOLD := 1.33333
const LOW_REQUIREMENT_THRESHOLD := 5
const TOOLS := "6"
const TEXTILE := "3"
const STRANDED_TEXTILE := 10  # a huker takes 3, kept (or bought) while the player has no ship
const TOOLS_LOW := 10  # the port's: below this many tools the AI buys them before anything else
const LACKING_BUY := 20  # the port's: at least this much of a good the houses lack is bought

# SingleResourceManager
const EPSILON := 1e-7
const VIRTUAL_RESOURCES := ["28", "20", "24"]  # fish, raw clay, raw iron: nobody's production
const VIRTUAL_PRODUCTION := 9999.0

var sm
# "res|kind" -> {"res", "kind", "quotas": {holder: [amount, priority]}, "low_priority",
# "available", "total"}
var data := {}
var _deep := {}  # res -> the simple chain of every way to make it (cache, not saved)
var _low_requests := {}  # "holder|res" -> [holder, res, amount]: this tick's export requests
# destination settlement id -> {res: amount}: goods put aside for the player's other
# settlements (what their trade managers' quotas earned since the last ship)
var trade_storage := {}
# res -> what the settlement should keep in stock (manager_buysell; read by the special
# domestic trade)
var resource_requirements := {}


func _init(settlement_manager) -> void:
	sm = settlement_manager


func _single(res: String, kind: String) -> Dictionary:
	var key := res + "|" + kind
	if not data.has(key):
		data[key] = {"res": res, "kind": kind, "quotas": {}, "low_priority": 0.0, "available": 0.0, "total": 0.0}
	return data[key]


## SingleResourceManager._get_current_production: the kind's buildings in the settlement
## (fishermen by their use); fake deposits at the rate their pit or mine takes.
func _current_production(res: String, kind: String) -> float:
	if res in VIRTUAL_RESOURCES:
		return VIRTUAL_PRODUCTION
	var production = sm.production
	if production.world().buildings[kind].get("deposit", {}).has(res):
		var rate := 0.0
		for k in production.world().buildings:
			if production.world().buildings[k].get("mine_for") == kind:
				for line in production.data(k).get("productions", []):
					if line.consumes.has(res):
						rate = float(line.consumes[res]) / float(line.time) / production.TPS
		return rate * production.own_buildings(kind).size()
	return production.production_of(kind, res)


## refresh: the capacity of every pair now; quotas above it shrink, low priority first.
func refresh() -> void:
	for key in data:
		var d: Dictionary = data[key]
		var used := 0.0
		for h in d.quotas:
			used += float(d.quotas[h][0])
		d.total = _current_production(d.res, d.kind)
		if d.total + EPSILON >= used:
			d.available = d.total - used
			continue
		d.available = 0.0
		if used - d.total <= d.low_priority and d.low_priority > EPSILON:
			var new_low := maxf(0.0, d.low_priority - (used - d.total))
			var mult: float = 0.0 if new_low < EPSILON else new_low / d.low_priority
			for h in d.quotas:
				var q: Array = d.quotas[h]
				if not q[1]:
					q[0] = q[0] * mult if q[0] > EPSILON else 0.0
			d.low_priority = new_low
		elif used > d.total + EPSILON:
			var mult: float = 0.0 if d.total < EPSILON else d.total / (used - d.low_priority)
			for h in d.quotas:
				var q: Array = d.quotas[h]
				q[0] = q[0] * mult if q[0] > EPSILON and q[1] else 0.0
			d.low_priority = 0.0


func get_quota(holder: String, res: String, kind: String) -> float:
	var d := _single(res, kind)
	if not d.quotas.has(holder):
		d.quotas[holder] = [0.0, false]
	return float(d.quotas[holder][0])


## SingleResourceManager.request_quota_change: less is given back at once; more takes the
## spare capacity, and a high priority request first shrinks the low priority quotas.
func request_quota_change(holder: String, priority: bool, res: String, kind: String, amount: float) -> void:
	var d := _single(res, kind)
	if not d.quotas.has(holder):
		d.quotas[holder] = [0.0, priority]
	var q: Array = d.quotas[holder]
	amount = maxf(amount, 0.0)
	if absf(amount - q[0]) < EPSILON:
		return
	if amount < q[0]:
		var less: float = q[0] - amount
		d.available += less
		d.quotas[holder] = [q[0] - less, priority]
		if not priority:
			d.low_priority -= less
		return
	if priority and d.available < amount - q[0] and d.low_priority > EPSILON:
		var new_low := maxf(0.0, d.low_priority - (amount - q[0] - d.available))
		var mult: float = 0.0 if new_low < EPSILON else new_low / d.low_priority
		for h in d.quotas:
			var o: Array = d.quotas[h]
			if not o[1]:
				o[0] = o[0] * mult if o[0] > EPSILON else 0.0
		d.available += d.low_priority - new_low
		d.low_priority = new_low
	q = d.quotas[holder]
	var change := minf(amount - q[0], d.available)
	d.available -= change
	d.quotas[holder] = [q[0] + change, priority]
	if not priority:
		d.low_priority += change


## get_total_export: what the settlement produces for the others (low priority quotas).
func get_total_export(res: String) -> float:
	var total := 0.0
	for key in data:
		if data[key].res == res:
			total += float(data[key].low_priority)
	return total


# --- deep quotas (SimpleProductionChainSubtreeChoice / SimpleProductionChainSubtree) -------

## _make_chain: every way to make the good from all the buildings the AI knows (not only
## the available ones), quota holders named below the requester's name.
func _deep_chain(res: String):
	if not _deep.has(res):
		var ch = sm.production.chains._get_chain(res, 1.0, 0)
		if ch != null:
			sm.production.chains._assign_choice(ch, "")
		_deep[res] = ch
	return _deep[res]


func _deep_choice_request(ch: Dictionary, holder: String, amount: float, priority: bool) -> float:
	var total := 0.0
	for o in ch.options:
		total += _deep_subtree_request(o, holder, maxf(0.0, amount - total), priority)
	return total


func _deep_subtree_request(sub: Dictionary, holder: String, amount: float, priority: bool) -> float:
	var total := amount
	for child in sub.children:
		total = minf(total, _deep_choice_request(child, holder, amount, priority))
	request_quota_change(holder + sub.identifier, priority, sub.res, sub.kind, amount * float(sub.ratio))
	return minf(total, get_quota(holder + sub.identifier, sub.res, sub.kind) / float(sub.ratio))


func _deep_choice_quota(ch: Dictionary, holder: String) -> float:
	var total := 0.0
	for o in ch.options:
		total += _deep_subtree_quota(o, holder)
	return total


func _deep_subtree_quota(sub: Dictionary, holder: String) -> float:
	var q := get_quota(holder + sub.identifier, sub.res, sub.kind) / float(sub.ratio)
	for child in sub.children:
		q = minf(q, _deep_choice_quota(child, holder))
	return q


## request_deep_quota_change: reserve the amount through the whole chain; what the
## bottleneck allows is kept (the rest given back). Low priority requests (exports) are
## remembered for this tick.
func request_deep_quota_change(holder: String, priority: bool, res: String, amount: float) -> float:
	var ch = _deep_chain(res)
	if ch == null:
		return 0.0
	var actual := _deep_choice_request(ch, holder, amount, priority)
	if not priority:
		_low_requests[holder + "|" + res] = [holder, res, actual]
	if actual + 1e-9 < amount:
		_deep_choice_request(ch, holder, actual, priority)
	return actual


func get_deep_quota(holder: String, res: String) -> float:
	var ch = _deep_chain(res)
	return 0.0 if ch == null else _deep_choice_quota(ch, holder)


## replay_deep_low_priority_requests (feeder islands)
func replay_deep_low_priority_requests() -> void:
	for key in _low_requests.keys():
		var e: Array = _low_requests[key]
		request_deep_quota_change(e[0], false, e[1], e[2])


## record_expected_exportable_production: what the exports produced in these ticks is put
## aside for the settlement that holds them ("/<settlement id>,<res>/trade").
func record_expected_exportable_production(ticks: int) -> void:
	for key in _low_requests:
		var e: Array = _low_requests[key]
		var dest := int(str(e[0]).substr(1).split(",")[0])
		if not trade_storage.has(dest):
			trade_storage[dest] = {}
		trade_storage[dest][e[1]] = float(trade_storage[dest].get(e[1], 0.0)) + ticks * float(e[2])


func get_total_trade_storage(res: String) -> int:
	var total := 0.0
	for dest in trade_storage:
		total += float(trade_storage[dest].get(res, 0.0))
	return ceili(total)


func finish_tick() -> void:
	_low_requests.clear()


func save_state() -> Dictionary:
	var out := {}
	for key in data:
		var d: Dictionary = data[key]
		var quotas := {}
		for h in d.quotas:
			quotas[h] = [float(d.quotas[h][0]), bool(d.quotas[h][1])]
		out[key] = {"res": d.res, "kind": d.kind, "quotas": quotas, "low_priority": d.low_priority,
			"available": d.available, "total": d.total}
	var storage := {}
	for dest in trade_storage:
		for res in trade_storage[dest]:
			if float(trade_storage[dest][res]) > 1e-9:
				if not storage.has(str(dest)):
					storage[str(dest)] = {}
				storage[str(dest)][res] = float(trade_storage[dest][res])
	# the other settlements' requests made after this one's tick ended are recorded at its
	# next tick (the fork does not save them)
	return {"data": out, "trade_storage": storage, "requirements": resource_requirements.duplicate(), "low_requests": _low_requests.values().map(
		func(e): return [str(e[0]), str(e[1]), float(e[2])])}


func load_state(saved: Dictionary) -> void:
	data = {}
	var src: Dictionary = saved.get("data", {})
	for key in src:
		var e: Dictionary = src[key]
		var quotas := {}
		for h in e.quotas:
			quotas[h] = [float(e.quotas[h][0]), bool(e.quotas[h][1])]
		data[key] = {"res": str(e.res), "kind": str(e.kind), "quotas": quotas,
			"low_priority": float(e.low_priority), "available": float(e.available), "total": float(e.total)}
	resource_requirements = {}
	var req: Dictionary = saved.get("requirements", {})
	for res in req:
		resource_requirements[str(res)] = int(req[res])
	_low_requests = {}
	for e in saved.get("low_requests", []):
		_low_requests[str(e[0]) + "|" + str(e[1])] = [str(e[0]), str(e[1]), float(e[2])]
	trade_storage = {}
	var ts: Dictionary = saved.get("trade_storage", {})
	for dest in ts:
		trade_storage[int(dest)] = {}
		for res in ts[dest]:
			trade_storage[int(dest)][str(res)] = float(ts[dest][res])


func _default_requirement(res: String) -> int:
	if res in ["6", "4"]:
		return DEFAULT_RESOURCE_REQUIREMENT
	if res == CANNON_RESERVE_RES and sm.ai.need_more_combat_ships and not sm.production.own_buildings("boatbuilder").is_empty():
		return DEFAULT_CANNON_REQUIREMENT
	if res == "7" and sm.ai.difficulty.industrial_bootstrap(sm):
		return 12  # bricks for smeltery, toolmaker and charcoal burner imported from the first village
	if res == "7" and sm.land_manager.feeder_island:  # default_feeder_island_brick_requirement
		return DEFAULT_FEEDER_ISLAND_BRICK_REQUIREMENT if int(sm.ai.player.settler_level) > 0 else 0
	if res == "5" and not sm.land_manager.feeder_island:
		return DEFAULT_FOOD_REQUIREMENT
	if res == TEXTILE and sm.ai.ship_states.is_empty():
		return STRANDED_TEXTILE
	return 0


## get_required_upgrade_resources: what at most ten upgrading houses still lack, for every
## good at once (res -> amount; it went through all houses once for each good).
func _upgrade_needs_all() -> Dictionary:
	var left := {}
	var needed := {}
	for b in sm.production.own_buildings("tent"):
		if not b.has("extra") or not sm.ai.sim._upgrade_should_run(b):
			continue
		for res in b.extra:
			var lacking := int(b.extra[res]) - int(b.inv.get(res, 0))
			if lacking > 0 and int(left.get(res, MAX_UPGRADED_HOUSES)) > 0:
				needed[res] = int(needed.get(res, 0)) + lacking
				left[res] = int(left.get(res, MAX_UPGRADED_HOUSES)) - 1
	return needed


## get_current_resource_requirement: put aside for other settlements, what the exports
## and the own needs take in the reserve time, and the upgrades' material.
func current_requirement(res: String, upgrade_needs: Dictionary) -> int:
	# (without a ship nothing put aside for the other islands gets there: sold for a new one)
	var stranded: bool = sm.ai.stranded()
	var reserved := 0 if stranded else get_total_trade_storage(res)
	var future := 0 if stranded else ceili(get_total_export(res) * RESERVE_TIME)
	var usage := ceili(sm.production.requirement(res) * RESERVE_TIME)
	return maxi(reserved + future + usage + int(upgrade_needs.get(res, 0)), _default_requirement(res))


## Not the fork's (user, 2026-11-28): the fork sells every cannon in peace (no
## requirement), so at war it had none for its coastal towers. It keeps those of its
## towers at war (TOWERS_AT_WAR, two cannons each) and does not buy them in peace.
const CANNON_RESERVE_RES := "40"
const FRIGATE_CANNONS_URGENT := -0.7  # before tools (-0.6 ..) and the goods its houses lack (-0.5 ..)
const FRIGATE_CANNONS_GOLD := 2000
func cannon_reserve() -> int:
	var production = sm.production
	return production.TOWERS_AT_WAR * int(production.data("woodentower").costs.get(CANNON_RESERVE_RES, 0))


## The port's: Standard and Hard at war with a player (not only alarmed by the pirate),
## short of a frigate's cannons in the town of their boat builder, buy them right after
## the goods its houses lack, once the gold for its next island is there (a town without
## iron makes none, and its few cannons never made a frigate: seed 3).
func _frigate_cannons_first(need: int) -> bool:
	var ai = sm.ai
	if (ai.need_feeder_island or ai.want_another_village()) and int(ai.player.gold) < ai.MIN_NEW_ISLAND_GOLD + 1000:
		return false
	var at_war: bool = ai.sim.players.any(func(p): return str(p.id) != str(ai.player.id) and ai.sim.are_enemies(ai.player.id, p.id))
	return ai.difficulty.reserves_cannons() and ai.need_more_combat_ships and at_war \
		and not sm.production.own_buildings("boatbuilder").is_empty() \
		and int(sm.settlement.inventory.get(CANNON_RESERVE_RES, 0)) < need


func manager_buysell() -> void:
	var st: Dictionary = sm.settlement
	var inv: Dictionary = st.inventory
	var gold := float(sm.ai.player.gold)
	var wishes := []  # [importance (lower first), res, limit, sell]
	# the materials of a coastal tower it wants at war come first (CoastalTowerGoal)
	var tower_materials: Dictionary = sm.production.tower_materials_missing()
	var expansion: Dictionary = sm.ai.difficulty.expansion_materials(sm)  # Hard (port)
	for res in expansion:
		tower_materials[res] = maxi(int(tower_materials.get(res, 0)), int(expansion[res]))
	var lacking: Dictionary = sm.production.player_lacking()
	var upgrade_needs := _upgrade_needs_all()
	for res in MANAGED:
		if not sm.ai.main.world.resources.has(res):
			continue
		var need := current_requirement(res, upgrade_needs)
		resource_requirements[res] = need
		if res == CANNON_RESERVE_RES and _frigate_cannons_first(need):
			# the port's: with the gold for them, before everything else (at 0.5, after the goods
			# its houses lack, the sales took all five slots: seed 3, Standard at war from minute
			# 60 with up to 46000 gold never had more than one cannon, never a frigate, and lost
			# 48 ships); without the gold after the goods its houses lack and tools
			wishes.append([FRIGATE_CANNONS_URGENT if gold >= FRIGATE_CANNONS_GOLD else 0.5, res, need, false])
			continue
		if tower_materials.has(res):
			wishes.append([-1.0, res, maxi(int(tower_materials[res]), roundi(need * BUY_THRESHOLD)), false])
			continue
		var max_buy := roundi(need * BUY_THRESHOLD)
		if 0 < need and need <= LOW_REQUIREMENT_THRESHOLD:
			max_buy = need
		var min_sell := roundi(need * SELL_THRESHOLD)
		if res == CANNON_RESERVE_RES:  # never sells the cannons of its war towers (port)
			min_sell = maxi(min_sell, cannon_reserve())
		var have := int(inv.get(res, 0))
		if res == TOOLS and have < TOOLS_LOW:  # the port's: nothing is built without tools (seed 12:
			# tools 0-1 for 20 minutes, the lacking goods took the trade slots): bought before all
			wishes.append([-0.6 + have / float(TOOLS_LOW + 1), res, maxi(max_buy, TOOLS_LOW * 2), false])
			continue
		if lacking.has(res):  # the port's: houses move down without it: bought first, never sold
			max_buy = maxi(max_buy, LACKING_BUY)
			if have < max_buy:
				wishes.append([-0.5 + have / float(max_buy + 1), res, max_buy, false])
			continue
		if have < max_buy:
			wishes.append([have / float(need + 1) - log(max_buy + 10.0) / 100.0, res, max_buy, false])
		elif have > min_sell:
			var price := int(float(sm.ai.main.world.resources[res].value))
			wishes.append([100.0 / (have - min_sell + 10) / (need + 1) * log(gold + 200) / (price + 1), res, min_sell, true])
	if wishes.is_empty():
		return
	wishes.sort_custom(func(a, b): return a[0] < b[0])
	var post: Dictionary = st.trade
	var trader = sm.ai.sim.trader
	wishes = wishes.slice(0, post.slots.size())
	var chosen := {}
	for w in wishes:
		chosen[w[1]] = w
	# clear the slots no longer needed (or now the other way round)
	for i in post.slots.size():
		var s = post.slots[i]
		if s == null or not s.res in MANAGED:
			continue
		if not chosen.has(s.res) or bool(chosen[s.res][3]) != bool(s.selling):
			trader.clear_slot(post, i)
	for w in wishes:
		var i := _slot_of(post, w[1])
		if i >= 0 and int(post.slots[i].limit) == int(w[2]):
			continue
		if i < 0:
			i = post.slots.find(null)
		if i >= 0:
			trader.set_slot(post, i, w[1], w[3], int(w[2]))


func _slot_of(post: Dictionary, res: String) -> int:
	for i in post.slots.size():
		if post.slots[i] != null and post.slots[i].res == res:
			return i
	return -1
