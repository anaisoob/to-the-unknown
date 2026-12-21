extends RefCounted
## LandManager (horizons/ai/aiplayer/landmanager.py): divides the land of one island
## between the village and the production area; the area managers stay on their land.

# personality/default.py LandManager
const MAX_SECTION_SIDE := 22
const VILLAGE_AREA_SMALL := 0.23
const VILLAGE_AREA_40 := 0.26
const VILLAGE_AREA_50 := 0.28
const VILLAGE_AREA_60 := 0.31
const OTHER_VILLAGE_FACTOR := 2  # personality/other.py: twice the share of the land
const MIN_VILLAGE_SIZE := 81
const MIN_VILLAGE_PROPORTION := 0.95
## The port's: a village of the fork's share of a small island has room for the main square,
## the services and two or three tents only (seed 3, 100 tiles: 446 tiles of land, a 10 x 10
## village, 3 tents), never the ten houses the Settlers need, so no mine, smeltery or
## toolmaker. A village below SMALL_VILLAGE_SIZE gets this much, up to MAX_SMALL_VILLAGE_SHARE
## of the land (bigger villages stay as in the fork: seed 11's 164 tiles hold 12 tents).
const SMALL_VILLAGE_SIZE := 120
const MIN_TENT_VILLAGE_SIZE := 170
const MAX_SMALL_VILLAGE_SHARE := 0.4

var ai                     # the AI player
var island: int
var feeder_island := false
var settlement = null      # once the warehouse stands
var village := {}          # Vector2i -> true
var production := {}       # Vector2i -> true
var roads := {}            # Vector2i -> true: roads allowed whatever the purpose


func _init(owner_ai, island_index: int, feeder := false, divide := true) -> void:
	ai = owner_ai
	island = island_index
	feeder_island = feeder
	if not divide:
		return
	if feeder_island:
		_prepare_feeder_island()
	else:
		_divide_island()


func cells() -> Array:
	return ai.main.islands[island]


## coords_usable: flat land (or coast if asked), no road, nothing that cannot be built upon, not
## another player's settlement.
func coords_usable(c: Vector2i, use_coast := false) -> bool:
	var main = ai.main
	if not main.ground.has(c):
		return false
	if use_coast:
		if not main._land(c) and not main._coast(c):
			return false
	elif not main._land(c):
		return false
	var o = main.occupied.get(c)
	if main.roads.has(c) or o != null and not main._buildable_upon(o):
		return false
	var st = ai.sim.settlement_at(c)
	return st == null or st.owner == ai.player.id


func _divide_island() -> void:
	var land := 0
	var lo := Vector2i(1 << 30, 1 << 30)
	var hi := Vector2i(-(1 << 30), -(1 << 30))
	for c in cells():
		if coords_usable(c):
			land += 1
			lo = Vector2i(mini(lo.x, c.x), mini(lo.y, c.y))
			hi = Vector2i(maxi(hi.x, c.x), maxi(hi.y, c.y))
	if land == 0:
		return
	var width := hi.x - lo.x + 1
	var height := hi.y - lo.y + 1
	var village_area := VILLAGE_AREA_SMALL
	if land > 60 * 60:
		village_area = VILLAGE_AREA_60
	elif land > 50 * 50:
		village_area = VILLAGE_AREA_50
	elif land > 40 * 40:
		village_area = VILLAGE_AREA_40
	if ai.personality == "other":
		village_area *= OTHER_VILLAGE_FACTOR
	var chosen_area := maxi(MIN_VILLAGE_SIZE, roundi(land * village_area))
	if chosen_area < SMALL_VILLAGE_SIZE:
		chosen_area = maxi(chosen_area, mini(MIN_TENT_VILLAGE_SIZE, roundi(land * MAX_SMALL_VILLAGE_SHARE)))
	var min_village_area := roundi(chosen_area * MIN_VILLAGE_PROPORTION)
	var side := int(floor(sqrt(chosen_area)))
	if side <= MAX_SECTION_SIDE:
		side = mini(side, width)
		_divide(side, chosen_area / side)
		return
	var best_sections := 1000
	var best_side1 := 0
	var best_side2 := 0
	for side1 in range(9, maxi(10, chosen_area / 9 + 1)):
		var real_side1 := mini(side1, width)
		var real_side2 := mini(chosen_area / real_side1, height)
		if real_side1 * real_side2 < min_village_area:
			continue
		var sections: int = ceili(float(real_side1) / MAX_SECTION_SIDE) * ceili(float(real_side2) / MAX_SECTION_SIDE)
		if best_sections > sections or (best_sections == sections
				and absi(real_side1 - real_side2) < absi(best_side1 - best_side2)):
			best_sections = sections
			best_side1 = real_side1
			best_side2 = real_side2
	_divide(best_side1, best_side2)


## The side1 x side2 rectangle with the most usable land is the village; the rest of the
## usable land and the coast is for production.
func _divide(side1: int, side2: int) -> void:
	var usable := {}
	var lo := Vector2i(1 << 30, 1 << 30)
	var hi := Vector2i(-(1 << 30), -(1 << 30))
	for c in cells():
		if coords_usable(c):
			usable[c] = true
			lo = Vector2i(mini(lo.x, c.x), mini(lo.y, c.y))
			hi = Vector2i(maxi(hi.x, c.x), maxi(hi.y, c.y))
	var extra := maxi(side1, side2)
	lo -= Vector2i(extra, extra)
	var best := Vector2i.ZERO
	var best_buildable := 0
	var best_sides := Vector2i(0, 0)
	var sizes := [Vector2i(side1, side2)]
	if side1 != side2:
		sizes.append(Vector2i(side2, side1))
	for size in sizes:
		var w: int = size.x
		var h: int = size.y
		var strip := {}  # (x, y): usable tiles from (x - w + 1, y) to (x, y)
		var area := {}   # (x, y): usable tiles in the w x h rectangle ending at (x, y)
		var u := func(x: int, y: int) -> int: return 1 if usable.has(Vector2i(x, y)) else 0
		for y in range(lo.y, hi.y + 1):
			var run := 0
			for x in range(lo.x, hi.x + 1):
				run += u.call(x, y) - (u.call(x - w, y) if x - w >= lo.x else 0)
				strip[Vector2i(x, y)] = run if x >= lo.x + w else 0
		for x in range(lo.x + w, hi.x + 1):
			var total := 0
			for y in range(lo.y, hi.y + 1):
				total += int(strip.get(Vector2i(x, y), 0)) - (int(strip.get(Vector2i(x, y - h), 0)) if y - h >= lo.y else 0)
				if y < lo.y + h:
					continue
				if total > best_buildable:
					best = Vector2i(x - w + 1, y - h + 1)
					best_buildable = total
					best_sides = size
	village = {}
	production = {}
	for dx in best_sides.x:
		for dy in best_sides.y:
			var c := best + Vector2i(dx, dy)
			if usable.has(c):
				village[c] = true
	for c in cells():
		if not village.has(c) and coords_usable(c, true):
			production[c] = true


func _prepare_feeder_island() -> void:
	village = {}
	production = {}
	for c in cells():
		if coords_usable(c, true):
			production[c] = true


var _coast_cache = null


## _get_coastline: the island's coast tiles that coastal buildings could use (nothing that
## cannot be built upon, not another player's settlement). Cached until buildings change.
func coast_cells() -> Dictionary:
	if _coast_cache != null and _coast_cache[0] == ai.sim.island_change(island):
		return _coast_cache[1]
	var out := {}
	var main = ai.main
	for c in cells():
		if not main._coast(c):
			continue
		var o = main.occupied.get(c)
		if o != null and not main._buildable_upon(o):
			continue
		var st = ai.sim.settlement_at(c)
		if st != null and st.owner != ai.player.id:
			continue
		out[c] = true
	_coast_cache = [ai.sim.island_change(island), out]
	return out


func legal_for_production(rect_cells: Array) -> bool:
	for c in rect_cells:
		if village.has(c):
			return false
	return true


## handle_lost_area: the village, production and road areas without the lost tiles.
func handle_lost_area(coords_list: Array) -> void:
	for c in coords_list:
		if village.has(c):
			village.erase(c)
		elif production.has(c):
			production.erase(c)
		roads.erase(c)
	_coast_cache = null


func add_to_production(c: Vector2i) -> void:
	production[c] = true
	village.erase(c)


func save_state() -> Dictionary:
	return {"island": island, "feeder": feeder_island,
		"settlement": int(settlement.id) if settlement != null else -1,
		"village": village.keys().map(func(c): return [c.x, c.y]),
		"production": production.keys().map(func(c): return [c.x, c.y]),
		"roads": roads.keys().map(func(c): return [c.x, c.y])}


static func from_state(owner_ai, d: Dictionary):
	var lm = new(owner_ai, int(d.island), bool(d.feeder), false)
	for key in ["village", "production", "roads"]:
		var target: Dictionary = lm.get(key)
		for c in d.get(key, []):
			target[Vector2i(int(c[0]), int(c[1]))] = true
	if int(d.get("settlement", -1)) >= 0:
		lm.settlement = owner_ai.sim.settlement_by_id(int(d.settlement))
	return lm
