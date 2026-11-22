extends RefCounted
## ResourceManager.manager_buysell (horizons/ai/aiplayer/resourcemanager.py): what the
## settlement should keep in stock decides its warehouse's trade slots - buy below two
## thirds of it, sell above four thirds; the most important wishes take the slots.
## (The quotas between settlements come with several settlements per AI player.)

const MANAGED := ["6", "4", "7", "5", "3", "22", "32", "29", "40", "38"]  # tools, boards, bricks, food, textile, liquor, tobaccos, salt, cannon, medical herbs
# personality/default.py ResourceManager
const DEFAULT_RESOURCE_REQUIREMENT := 30
const DEFAULT_FOOD_REQUIREMENT := 30
const RESERVE_TIME := 1000
const MAX_UPGRADED_HOUSES := 10
const BUY_THRESHOLD := 0.66666
const SELL_THRESHOLD := 1.33333
const LOW_REQUIREMENT_THRESHOLD := 5

var sm


func _init(settlement_manager) -> void:
	sm = settlement_manager


func _default_requirement(res: String) -> int:
	if res in ["6", "4"]:
		return DEFAULT_RESOURCE_REQUIREMENT
	if res == "5" and not sm.land_manager.feeder_island:
		return DEFAULT_FOOD_REQUIREMENT
	return 0


## get_required_upgrade_resources: what at most ten upgrading houses still lack.
func _upgrade_needs(res: String) -> int:
	var left := MAX_UPGRADED_HOUSES
	var needed := 0
	for b in sm.production.own_buildings("tent"):
		if left <= 0:
			break
		if not b.has("extra") or not sm.ai.sim._upgrade_should_run(b):
			continue
		if b.extra.has(res) and int(b.inv.get(res, 0)) < int(b.extra[res]):
			needed += int(b.extra[res]) - int(b.inv.get(res, 0))
			left -= 1
	return needed


func current_requirement(res: String) -> int:
	var usage := ceili(sm.production.requirement(res) * RESERVE_TIME)
	return maxi(usage + _upgrade_needs(res), _default_requirement(res))


func manager_buysell() -> void:
	var st: Dictionary = sm.settlement
	var inv: Dictionary = st.inventory
	var gold := float(sm.ai.player.gold)
	var wishes := []  # [importance (lower first), res, limit, sell]
	for res in MANAGED:
		if not sm.ai.main.world.resources.has(res):
			continue
		var need := current_requirement(res)
		var max_buy := roundi(need * BUY_THRESHOLD)
		if 0 < need and need <= LOW_REQUIREMENT_THRESHOLD:
			max_buy = need
		var min_sell := roundi(need * SELL_THRESHOLD)
		var have := int(inv.get(res, 0))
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
