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


## Count only ships that really are still on their way to the source. A sunk ship
## or a failed voyage must no longer reserve a shipment.
func _ships_fetching(source) -> int:
	return sm.ai.missions.filter(func(m): return m.type == "domestic_trade" and m.state == "to_source" \
		and int(m.source) == int(source.land_manager.island) and int(m.dest) == int(sm.land_manager.island)).size()


## Goods already headed to this settlement take up part of its available storage.
func _incoming() -> Dictionary:
	var incoming := {}
	for m in sm.ai.missions:
		if not m.type in ["domestic_trade", "special_domestic_trade"] or m.state != "to_dest" \
				or int(m.dest) != int(sm.land_manager.island):
			continue
		var ship = sm.ai.sim_ship(m.ship)
		if ship == null:
			continue
		for res in ship.inv:
			incoming[res] = int(incoming.get(res, 0)) + int(ship.inv[res])
	return incoming


func _deliverable(source, incoming: Dictionary) -> Dictionary:
	var storage: Dictionary = source.resource_manager.trade_storage.get(int(sm.settlement.id), {})
	var amounts := {}
	for res in storage:
		var room := int(sm.settlement.limit) - int(sm.settlement.inventory.get(res, 0)) - int(incoming.get(res, 0))
		var n := mini(room, mini(floori(float(storage[res])), int(source.settlement.inventory.get(res, 0))))
		if n > 0:
			amounts[res] = n
	return amounts


## Load what was put aside for the destination. Supply the houses first, starting
## with the goods whose stock will run out soonest, before construction material.
func load_resources(dest_sm, ship: Dictionary) -> bool:
	var storage: Dictionary = sm.resource_manager.trade_storage.get(int(dest_sm.settlement.id), {})
	var incoming: Dictionary = dest_sm.trade_manager._incoming()
	var amounts: Dictionary = dest_sm.trade_manager._deliverable(sm, incoming)
	var options := []
	var lacking: Dictionary = dest_sm.production.lacking_goods()
	for res in amounts:
		var demand: float = dest_sm.production.requirement(res)
		var stock := int(dest_sm.settlement.inventory.get(res, 0)) + int(incoming.get(res, 0))
		var coverage := float(stock) / demand if demand > EPSILON and res != "7" else INF
		options.append([not lacking.has(res), coverage, res])
	options.sort_custom(func(a, b): return (not a[0] and b[0]) if a[0] != b[0] else \
		(a[1] < b[1] if a[1] != b[1] else int(a[2]) < int(b[2])))
	var any := false
	for option in options:
		var res: String = option[2]
		var n := int(amounts[res]) - int(ship.inv.get(res, 0))
		if n <= 0:
			continue
		var moved: int = sm.ai.sim.transfer_with(ship, sm.settlement, res, -n)
		storage[res] = float(storage[res]) - moved
		any = any or moved > 0
	if any:
		return true
	for res in ship.inv:
		if int(dest_sm.settlement.limit) > int(dest_sm.settlement.inventory.get(res, 0)) + int(incoming.get(res, 0)):
			return true
	return false


## The source that needs another ship most, based on deliverable goods and the
## actual voyages already under way to pick them up.
func _get_source():
	var best = null
	var incoming := _incoming()
	for o in _others():
		var amounts := _deliverable(o, incoming)
		var num := amounts.size()
		var total := 0
		for res in amounts:
			total += int(amounts[res])
		var needed := int(maxf(ceilf(num / float(SHIP_SLOTS)), ceilf(total / float(SHIP_CAPACITY))))
		var sent := _ships_fetching(o)
		if needed > sent:
			var option := [total - SHIP_CAPACITY * sent, num - SHIP_SLOTS * sent, int(o.settlement.id), o]
			if best == null or option[0] > best[0] or (option[0] == best[0] and (option[1] > best[1] \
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
	for source in _others():
		var count := _ships_fetching(source)
		if count > 0:
			sent[str(source.settlement.id)] = count
	return {"data": data.duplicate(true), "ships_sent": sent}


func load_state(saved: Dictionary) -> void:
	data = {}
	# Older saves may contain stale ships_sent counters. Derive them from missions.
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
