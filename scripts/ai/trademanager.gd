extends RefCounted
## TradeManager (horizons/ai/aiplayer/trademanager.py): what one settlement imports from
## the player's other settlements. Per good (SingleResourceTradeManager) the chains of
## this settlement hold import quotas out of what the other settlements can spare.

const LEGAL_RESOURCES := ["5", "3", "22", "7", "32", "29", "38"]  # food, textile, liquor, bricks, tobaccos, salt, medical herbs
const EPSILON := 1e-7

var sm
# res -> {"quotas": {holder: amount}, "partners": {settlement id: amount}, "available", "total"}
var data := {}


func _init(settlement_manager) -> void:
	sm = settlement_manager


func _single(res: String) -> Dictionary:
	if not data.has(res):
		data[res] = {"quotas": {}, "partners": {}, "available": 0.0, "total": 0.0}
	return data[res]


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
	return {"data": data.duplicate(true)}


func load_state(saved: Dictionary) -> void:
	data = {}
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
