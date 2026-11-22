extends RefCounted
## ProductionBuilder (horizons/ai/aiplayer/productionbuilder.py): the plan of the
## production area (purpose per tile). So far only what the village needs: a storage tent
## that extends the settlement towards a spot (extend_settlement_with_storage). The
## production buildings come next.

const Geom := preload("res://scripts/ai/geom.gd")

var sm
var plan := {}  # Vector2i -> purpose ("none", "reserved", "warehouse", "storage", ...)


func _init(settlement_manager, create := true) -> void:
	sm = settlement_manager
	for c in sm.land_manager.production:
		plan[c] = "none"
	if create:
		var wh = sm.warehouse()
		if wh != null:
			for c in sm.ai.sim.cells_of(wh):
				plan[c] = "reserved"
			plan[wh.origin] = "warehouse"


## The tiles where a building of that size may stand: free in the plan (or the coast),
## in the settlement, and the port's build rules.
func _spots(kind: String) -> Array:
	var main = sm.ai.main
	var out := []
	var keys := plan.keys()
	keys.sort()
	for c in keys:
		if plan[c] != "none":
			continue
		var s: Array = main.world.buildings[kind].size
		var ok := true
		for dx in int(s[0]):
			for dy in int(s[1]):
				var c2: Vector2i = c + Vector2i(dx, dy)
				if plan.get(c2) != "none" and not sm.land_manager.ai.main._coast(c2):
					ok = false
		if ok and main.can_build(kind, c, 45, false, sm.ai.player.id):
			out.append(c)
	return out


## extend_settlement_with_storage: the storage tent nearest to the spot, preferring ones
## aligned with the coast and other buildings.
func extend_settlement_with_storage(target: Rect2i) -> String:
	if not sm.have_resources("storagetent"):
		return "need_resources"
	var s: Array = sm.ai.main.world.buildings.storagetent.size
	var size := Vector2i(int(s[0]), int(s[1]))
	var best = null
	var best_value := 0.0
	for c in _spots("storagetent"):
		var alignment := 1
		for o in _surrounding(c, size):
			if sm.land_manager.ai.main._coast(o) or plan.get(o, "") != "none":
				alignment += 1
		var value := -(Geom.distance_rect_rect(target, Rect2i(c, size)) - alignment * 0.7)
		if best == null or value > best_value:  # build_best_option: the first highest
			best = c
			best_value = value
	if best == null:
		return "impossible"
	if not sm.build("storagetent", best):
		return "unknown_error"
	for c in Geom.cells(Rect2i(best, size)):
		plan[c] = "reserved"
	plan[best] = "storage"
	return "ok"


## Rect.get_surrounding_offsets: the tiles around a rectangle (corners too).
static func _surrounding(c: Vector2i, size: Vector2i) -> Array:
	var out := []
	for x in range(c.x - 1, c.x + size.x + 1):
		for y in range(c.y - 1, c.y + size.y + 1):
			var p := Vector2i(x, y)
			if not Rect2i(c, size).has_point(p):
				out.append(p)
	return out


func save_state() -> Dictionary:
	var used := []
	for c in plan:
		if plan[c] != "none":
			used.append([c.x, c.y, plan[c]])
	return {"plan": used}


func load_state(d: Dictionary) -> void:
	for c in sm.land_manager.production:
		plan[c] = "none"
	for e in d.get("plan", []):
		plan[Vector2i(int(e[0]), int(e[1]))] = str(e[2])
