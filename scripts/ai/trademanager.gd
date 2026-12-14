extends RefCounted
## TradeManager (horizons/ai/aiplayer/trademanager.py): what one settlement imports from
## the player's other settlements. Per good (SingleResourceTradeManager) the chains of
## this settlement hold import quotas out of what the other settlements can spare: at the
## start of the tick it reserves all their spare production (low priority deep quotas),
## the chains take what they need, at the end the rest is given back and a ship is sent
## to fetch what the sources have put aside (DomesticTrade).

const LEGAL_RESOURCES := ["5", "3", "22", "7", "32", "29", "38", "91", "151", "152"]  # food, textile, liquor, bricks, tobaccos, salt, medical herbs, beer, meat, bread
const EPSILON := 1e-7
const SHIP_CAPACITY := 120  # STORAGE.SHIP_TOTAL_STORAGE
const SHIP_SLOTS := 4       # STORAGE.SHIP_TOTAL_SLOTS_NUMBER

var sm
# res -> {"quotas": {holder: amount}, "partners": {settlement id: amount}, "available", "total"}
var data := {}
var ships_sent := {}  # source settlement id -> ships under way to fetch goods from there


func _init(settlement_manager) -> void:
	sm = settlement_manager


func _single(res: String) -> Dictionary:
	if not data.has(res):
		data[res] = {"quotas": {}, "partners": {}, "available": 0.0, "total": 0.0}
	return data[res]


## The quota holder's name at the sources: "/<settlement id>,<res>/trade" (the resource
## manager there finds the destination by it).
func identifier(res: String) -> String:
	return "/%d,%s/trade" % [int(sm.settlement.id), res]


func _others() -> Array:
	return sm.ai.settlement_managers.filter(func(o): return not is_same(o, sm))


## refresh: reserve everything the other settlements can spare; quotas above it shrink.
func refresh() -> void:
	for res in data:
		var d: Dictionary = data[res]
		var used := 0.0
		for h in d.quotas:
			used += float(d.quotas[h])
		var total := 0.0  # _get_current_spare_production
		for o in _others():
			o.resource_manager.request_deep_quota_change(identifier(res), false, res, 100.0)
			total += o.resource_manager.get_deep_quota(identifier(res), res)
		d.total = total
		if total >= used:
			d.available = total - used
			continue
		d.available = 0.0
		var mult: float = 0.0 if absf(total) < EPSILON else total / used
		for h in d.quotas:
			d.quotas[h] = float(d.quotas[h]) * mult if float(d.quotas[h]) > EPSILON else 0.0


## finalize_requests: the sources with the most first; the last one needed keeps only
## the needed part (the others keep their whole reservation, as the fork).
func finalize_requests() -> void:
	for res in data:
		var d: Dictionary = data[res]
		var options := []
		for o in _others():
			options.append([o.resource_manager.get_deep_quota(identifier(res), res), int(o.settlement.id), o])
		# sort(reverse=True) by (amount, id)
		options.sort_custom(func(a, b): return a[0] > b[0] or (a[0] == b[0] and a[1] > b[1]))
		d.partners = {}
		var needed: float = float(d.total) - float(d.available)
		for e in options:
			if needed < 1e-9:
				break
			if e[0] > needed:
				e[2].resource_manager.request_deep_quota_change(identifier(res), false, res, needed)
				d.partners[e[1]] = float(d.partners.get(e[1], 0.0)) + needed
				needed = 0.0
			else:
				d.partners[e[1]] = float(d.partners.get(e[1], 0.0)) + float(e[0])
				needed -= float(e[0])
		d.total = float(d.total) - float(d.available)
		d.available = 0.0


## load_resources (on the SOURCE's trade manager): the ship takes what was put aside for
## its destination, as far as the destination has room. True if anything was to load.
func load_resources(dest_sm, ship: Dictionary) -> bool:
	var st: Dictionary = sm.settlement
	var dest_id := int(dest_sm.settlement.id)
	var storage: Dictionary = sm.resource_manager.trade_storage.get(dest_id, {})
	var totals := {}
	for res in storage:
		var n := int(minf(floorf(float(storage[res])), float(st.inventory.get(res, 0))))
		if n > 0:
			totals[res] = int(totals.get(res, 0)) + n
	var dest_st: Dictionary = dest_sm.settlement
	var any := false
	for res in totals:
		var n: int = int(totals[res]) - int(ship.inv.get(res, 0))
		n = mini(n, int(dest_st.limit) - int(dest_st.inventory.get(res, 0)))
		if n <= 0:
			continue
		any = true
		var before := int(st.inventory.get(res, 0))
		sm.ai.sim.transfer_with(ship, st, res, -n)
		storage[res] = float(storage[res]) - (before - int(st.inventory.get(res, 0)))
	var tm = dest_sm.trade_manager
	tm.ships_sent[int(st.id)] = int(tm.ships_sent.get(int(st.id), 0)) - 1
	return any


## _get_source_settlement_manager: the source that needs another ship most (most goods
## left beyond the ships already under way).
func _get_source():
	var best = null
	for o in _others():
		var storage: Dictionary = o.resource_manager.trade_storage.get(int(sm.settlement.id), {})
		var num := 0
		var total := 0
		for res in storage:
			var n := int(minf(floorf(float(storage[res])), float(o.settlement.inventory.get(res, 0))))
			if n > 0:
				num += 1
				total += n
		var needed := int(maxf(ceilf(num / float(SHIP_SLOTS)), ceilf(total / float(SHIP_CAPACITY))))
		var sent := int(ships_sent.get(int(o.settlement.id), 0))
		if needed > sent:
			var option := [total - SHIP_CAPACITY * sent, num - SHIP_SLOTS * sent, int(o.settlement.id), o]
			if best == null or option[0] > best[0] or (option[0] == best[0] and (option[1] > best[1]
					or (option[1] == best[1] and option[2] > best[2]))):
				best = option
	return null if best == null else best[3]


## organize_shipping: the last idle ship (by id) fetches the goods; none -> ask for one.
func organize_shipping() -> void:
	var source = _get_source()
	if source == null:
		return
	var ai = sm.ai
	var chosen = null
	var ids: Array = ai.ship_states.keys()
	ids.sort()
	for id in ids:
		if ai.ship_states[id] == "idle":
			chosen = id
	if chosen == null:
		ai.request_ship()
		return
	ai.start_domestic_trade(source, sm, ai.sim_ship(chosen))
	ships_sent[int(source.settlement.id)] = int(ships_sent.get(int(source.settlement.id), 0)) + 1


func get_quota(holder: String, res: String) -> float:
	if not res in LEGAL_RESOURCES:
		return 0.0
	var d := _single(res)
	if not d.quotas.has(holder):
		d.quotas[holder] = 0.0
	return float(d.quotas[holder])


## SingleResourceTradeManager.request_quota_change: less is given back, more takes what
## the other settlements still spare.
func request_quota_change(holder: String, res: String, amount: float) -> void:
	if not res in LEGAL_RESOURCES:
		return
	var d := _single(res)
	if not d.quotas.has(holder):
		d.quotas[holder] = 0.0
	amount = maxf(amount, 0.0)
	var q := float(d.quotas[holder])
	if absf(amount - q) < EPSILON:
		return
	if amount < q:
		d.available += q - amount
		d.quotas[holder] = amount
	else:
		var change := minf(amount - q, float(d.available))
		d.available -= change
		d.quotas[holder] = q + change


func get_total_import(res: String) -> float:
	if not res in LEGAL_RESOURCES:
		return 0.0
	var d := _single(res)
	return float(d.total) - float(d.available)


func save_state() -> Dictionary:
	var sent := {}
	for k in ships_sent:
		sent[str(k)] = int(ships_sent[k])
	return {"data": data.duplicate(true), "ships_sent": sent}


func load_state(saved: Dictionary) -> void:
	data = {}
	ships_sent = {}
	var sent: Dictionary = saved.get("ships_sent", {})
	for k in sent:
		ships_sent[int(k)] = int(sent[k])
	var src: Dictionary = saved.get("data", {})
	for res in src:
		var e: Dictionary = src[res]
		var quotas := {}
		for h in e.quotas:
			quotas[h] = float(e.quotas[h])
		var partners := {}
		for p in e.partners:
			partners[int(p)] = float(e.partners[p])
		data[str(res)] = {"quotas": quotas, "partners": partners, "available": float(e.available),
			"total": float(e.total)}
