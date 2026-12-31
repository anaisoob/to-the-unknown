extends RefCounted
## VillageBuilder (horizons/ai/aiplayer/villagebuilder.py): the plan of the village area -
## sections with a main square, a road grid and tent spots, some tent spots given to the
## pavilion, school, tavern, fire station, doctor and public bath - and building it: the roads, the
## next tent in a pleasing order, the planned special buildings.
## plan: Vector2i -> [purpose, section, seq_no] (seq_no: the tent's place in the queue).

const Geom := preload("res://scripts/ai/geom.gd")

# personality/default.py VillageBuilder
const MAX_VILLAGE_SECTION_SIZE := 22
const TENT_VALUE := 10
const BAD_ROAD_PENALTY := 1
const DOUBLE_ROAD_PENALTY := 30
# houses a pavilion, school, tavern or bath is planned for (the fork: 22 and 20, a church on
# every corner; a pavilion's faith is enough for about 40 houses of grown families)
const MAX_COVERAGE_BUILDING_CAPACITY := 40
const NORMAL_COVERAGE_BUILDING_CAPACITY := 38
const MAX_FIRE_STATION_CAPACITY := 40
const NORMAL_FIRE_STATION_CAPACITY := 30
const MAX_DOCTOR_CAPACITY := 40
const NORMAL_DOCTOR_CAPACITY := 30
const MIN_COVERAGE_BUILDING_OPTIONS := 10
const COVERAGE_BUILDING_OPTION_RATIO := 0.4
const FRACTION_OF_ASSIGNED_RESIDENCES_BUILT := 0.75  # AbstractVillageBuilding

# BUILDING_PURPOSE and its buildings (the port's kinds)
const KIND := {"main_square": "mainsquare", "residence": "tent", "pavilion": "pavilion",
	"village_school": "villageschool", "tavern": "tavern", "fire_station": "fireservice",
	"doctor": "doctor", "public_bath": "publicbath", "road": "trail"}
const TENT_SQUARES := [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 0), Vector2i(1, 1)]
const ROAD_CONNECTIONS := [Vector2i(-1, 0), Vector2i(-1, 1), Vector2i(0, -1), Vector2i(0, 2),
	Vector2i(1, -1), Vector2i(1, 2), Vector2i(2, 0), Vector2i(2, 1)]
const MOVES := [Vector2i(-1, 0), Vector2i(0, -1), Vector2i(0, 1), Vector2i(1, 0)]

var sm                    # the settlement manager
var plan := {}
var tent_queue: Array = []
var num_sections := 0
var current_section := 0
var roads_built := false
var special_building_assignments := {}  # purpose -> {producer origin: [residence origins]}
## The port's (Standard and Hard): a village whose tents are all built grows a new section on
## free production land of its island. The fork gives the village a fixed share of the island
## when it is founded (seed 10: Hard's 1459-tile island, 32 tents, full at minute 25, and no
## big island left; 33 houses all game). The tick it last looked for room.
var grow_tried := -1
var grown_out := false  # the last look found no room to grow (the village has all its houses)
const GROW_RETRY := 2 * 960       # ticks between looks
const GROW_SIDE := 20             # the new section's square, at most
const GROW_MIN_FREE := 120        # free tiles it needs at least
const GROW_KEEP_FREE := 200       # free production land that stays for fields and workshops
const GROW_MIN_TENTS := 6
const GROW_REACH := 10            # free tiles this near the settlement (across or down): one storage tent reaches them


func _init(settlement_manager, create := true) -> void:
	sm = settlement_manager
	if create and not sm.land_manager.feeder_island:
		_create_plan()


func main():
	return sm.ai.main


func size_of(purpose: String) -> Vector2i:
	var s: Array = main().world.buildings[KIND[purpose]].size
	return Vector2i(int(s[0]), int(s[1]))


func radius_of(kind: String) -> int:
	return int(main().world.buildings[kind].radius)


func _position(c: Vector2i, purpose: String) -> Rect2i:
	return Rect2i(c, size_of(purpose))


# --- the plan ----------------------------------------------------------------------------

func _section_coordinates(start: Vector2i, width: int, height: int) -> Dictionary:
	var lm = sm.land_manager
	var wh = sm.warehouse()
	var wh_cells := {}
	if wh != null:
		for c in sm.ai.sim.cells_of(wh):
			wh_cells[c] = true
	var out := {}
	for dx in width:
		for dy in height:
			var c := start + Vector2i(dx, dy)
			if lm.village.has(c) and lm.coords_usable(c) and not wh_cells.has(c):
				out[c] = true
	return out


func _create_plan() -> void:
	var lm = sm.land_manager
	if lm.village.is_empty():
		return
	var xs := {}
	var ys := {}
	for c in lm.village:
		xs[c.x] = true
		ys[c.y] = true
	var min_x: int = xs.keys().min()
	var max_x: int = xs.keys().max()
	var min_y: int = ys.keys().min()
	var max_y_all: int = ys.keys().max()
	var width := max_x - min_x + 1
	var height := max_y_all - min_y + 1
	var horizontal_sections := ceili(float(width) / MAX_VILLAGE_SECTION_SIZE)
	var vertical_sections := ceili(float(height) / MAX_VILLAGE_SECTION_SIZE)
	var vertical_roads := {}
	var horizontal_roads := {}
	var start_y := min_y
	var section_width := width / horizontal_sections
	var section_height := height / vertical_sections
	var section_sets := []
	for i in vertical_sections:
		var bottom_road := 1 if i + 1 < vertical_sections else 0
		var max_y := mini(max_y_all, start_y + section_height)
		var current_height := max_y - start_y + 1
		var start_x := min_x
		for j in horizontal_sections:
			var right_road := 1 if j + 1 < horizontal_sections else 0
			var mx := mini(max_x, start_x + section_width)
			var current_width := mx - start_x + 1
			section_sets.append(_section_coordinates(Vector2i(start_x, start_y), current_width - right_road,
					current_height - bottom_road))
			start_x += current_width
			if i == 0 and right_road == 1:
				vertical_roads[start_x - 1] = true
		start_y += current_height
		if bottom_road == 1:
			horizontal_roads[start_y - 1] = true
	var section_plans := []
	for s in section_sets:
		section_plans.append(_create_section_plan(s, vertical_roads, horizontal_roads)[1])
	_stitch_sections_together(section_plans, vertical_roads, horizontal_roads)
	_return_unused_space()


func _stitch_sections_together(section_plans: Array, vertical_roads: Dictionary, horizontal_roads: Dictionary) -> void:
	var lm = sm.land_manager
	plan = {}
	var ys := {}
	var xs := {}
	for c in lm.village:
		xs[c.x] = true
		ys[c.y] = true
	for road_x in vertical_roads:
		for road_y in ys:
			var c := Vector2i(road_x, road_y)
			if lm.coords_usable(c):
				plan[c] = ["road", 0, null]
	for road_y in horizontal_roads:
		for road_x in xs:
			var c := Vector2i(road_x, road_y)
			if lm.coords_usable(c):
				plan[c] = ["road", 0, null]
	tent_queue = []
	for i in section_plans.size():
		var sp: Dictionary = section_plans[i]
		_optimize_section_plan(sp)
		var lookup := _create_tent_queue(sp)
		for c in sp:
			plan[c] = [sp[c], i, lookup.get(c)]
	num_sections = section_plans.size()
	current_section = 0
	_reserve_special_village_building_spots()
	_recreate_tent_queue()
	for c in plan:
		if plan[c][0] == "road":
			lm.roads[c] = true


## roads: the road tiles of sp (only those are looked at at the end; else all of sp)
static func _remove_unreachable_roads(sp: Dictionary, main_square: Rect2i, roads = null) -> void:
	var reachable := {}
	var queue := []
	for c in Geom.cells(main_square):
		for m in MOVES:
			var c2: Vector2i = c + m
			if sp.get(c2) == "road" and not reachable.has(c2):
				queue.append(c2)
				reachable[c2] = true
	var at := 0
	while at < queue.size():
		var c: Vector2i = queue[at]
		at += 1
		for m in MOVES:
			var c2: Vector2i = c + m
			if sp.get(c2) == "road" and not reachable.has(c2):
				reachable[c2] = true
				queue.append(c2)
	for c in (sp if roads == null else roads):
		if sp[c] == "road" and not reachable.has(c):
			sp[c] = "none"


## Every size x size spot where only the given coordinates are used: origin -> Rect2i.
func _possible_positions(coords_set: Dictionary, size: Vector2i) -> Dictionary:
	var lm = sm.land_manager
	var out := {}
	var keys := coords_set.keys()
	keys.sort()
	for c in keys:
		var ok := true
		for dx in size.x:
			for dy in size.y:
				var c2: Vector2i = c + Vector2i(dx, dy)
				if not coords_set.has(c2) or not lm.coords_usable(c2):
					ok = false
					break
			if not ok:
				break
		if ok:
			out[c] = Rect2i(c, size)
	return out


## _create_section_plan: try every main square spot, a road every fifth row and column
## around it, tents next to the roads within the main square's reach; the best by tents,
## impossible roads and roads side by side.
func _create_section_plan(coords_set: Dictionary, vertical_roads: Dictionary, horizontal_roads: Dictionary) -> Array:
	var best_plan := {}
	var best_tents := 0
	var best_value := -1
	var tent_radius_sq: int = radius_of("tent") * radius_of("tent")
	var xs := {}
	var ys := {}
	for c in coords_set:
		xs[c.x] = true
		ys[c.y] = true
	for x in vertical_roads:
		if xs.has(x - 1) or xs.has(x + 1):
			xs[x] = true
	for y in horizontal_roads:
		if ys.has(y - 1) or ys.has(y + 1):
			ys[y] = true
	var xl := xs.keys()
	xl.sort()
	var yl := ys.keys()
	yl.sort()
	var road_positions := _possible_positions(coords_set, Vector2i(1, 1))
	var residence_positions := _possible_positions(coords_set, size_of("residence"))
	var square_positions := _possible_positions(coords_set, size_of("main_square"))
	var residence_keys := residence_positions.keys()
	residence_keys.sort()
	var square_keys := square_positions.keys()
	square_keys.sort()
	var empty := {}  # every square's plan starts from it (copied, not filled anew: faster)
	for c in coords_set:
		empty[c] = "none"
	# what a road row or column gives does not depend on the square: [its road tiles, how many
	# of its tiles cannot be road], worked out once
	var row_of := {}
	for road_y in yl:
		var cells := []
		var bad := 0
		for road_x in xl:
			if not vertical_roads.has(road_x):
				var c := Vector2i(road_x, road_y)
				if road_positions.has(c):
					cells.append(c)
				else:
					bad += 1
		row_of[road_y] = [cells, bad]
	var column_of := {}
	for road_x in xl:
		var cells := []
		var bad := 0
		for road_y in yl:
			if not horizontal_roads.has(road_y):
				var c := Vector2i(road_x, road_y)
				if road_positions.has(c):
					cells.append(c)
				else:
					bad += 1
		column_of[road_x] = [cells, bad]
	var sq_size := size_of("main_square")
	var res_size := size_of("residence")
	var by_x := {}  # x -> the tent spots of that column, in the order of residence_keys
	for c in residence_keys:
		if not by_x.has(c.x):
			by_x[c.x] = []
		by_x[c.x].append(c)
	var tent_radius: int = radius_of("tent")
	for sq in square_keys:
		var x: int = sq.x
		var y: int = sq.y
		var main_square: Rect2i = square_positions[sq]
		var sp := empty.duplicate()
		var bad_roads := 0
		var good_tents := 0
		var double_roads := 0
		for c in Geom.cells(main_square):
			sp[c] = "reserved"
		sp[sq] = "main_square"
		var road_cells := []
		var last_road_y = null
		for road_y in yl:
			if not horizontal_roads.has(road_y):
				if road_y < y:
					if posmod(y - road_y, 5) != 1:
						continue
				elif road_y < y + 6 or posmod(road_y - y, 5) != 1:
					continue
			if last_road_y == road_y - 1:
				double_roads += 1
			last_road_y = road_y
			var row: Array = row_of[road_y]
			for c in row[0]:
				sp[c] = "road"
			road_cells.append_array(row[0])
			bad_roads += int(row[1])
		var last_road_x = null
		for road_x in xl:
			if not vertical_roads.has(road_x):
				if road_x < x:
					if posmod(x - road_x, 5) != 1:
						continue
				elif road_x < x + 6 or posmod(road_x - x, 5) != 1:
					continue
			if last_road_x == road_x - 1:
				double_roads += 1
			last_road_x = road_x
			var column: Array = column_of[road_x]
			for c in column[0]:
				sp[c] = "road"
			road_cells.append_array(column[0])
			bad_roads += int(column[1])
		if bad_roads > 0:
			_remove_unreachable_roads(sp, main_square, road_cells)
		# Geom.distance_rect_rect_sq(main_square, the tent's spot), written out
		var sl := x
		var st := y
		var sr := x + sq_size.x - 1
		var sb := y + sq_size.y - 1
		var near := []  # the spots of the columns within reach, still in the order of residence_keys
		for cx in range(sl - tent_radius - res_size.x + 1, sr + tent_radius + 1):
			if by_x.has(cx):
				near.append_array(by_x[cx])
		for c in near:
			# the distance first: it rules out most spots and changes nothing
			var gx := maxi(0, maxi(sl - (c.x + res_size.x - 1), c.x - sr))
			var gy := maxi(0, maxi(st - (c.y + res_size.y - 1), c.y - sb))
			if gx * gx + gy * gy > tent_radius_sq:
				continue
			var ok := true
			for d in TENT_SQUARES:
				if sp.get(c + d) != "none":
					ok = false
					break
			if not ok:
				continue
			ok = false
			for d in ROAD_CONNECTIONS:
				if sp.get(c + d) == "road":
					ok = true
					break
			if ok:
				for d in TENT_SQUARES:
					sp[c + d] = "reserved"
				sp[c] = "residence"
				good_tents += 1
		var value := TENT_VALUE * good_tents - BAD_ROAD_PENALTY * bad_roads - DOUBLE_ROAD_PENALTY * double_roads
		if best_value < value:
			best_plan = sp
			best_tents = good_tents
			best_value = value
	return [best_tents, best_plan]


## _optimize_section_plan: the tent spots again, nearest to the main square first.
func _optimize_section_plan(sp: Dictionary) -> void:
	var distance := {}
	var queue := []
	var keys := sp.keys()
	keys.sort()
	for c in keys:
		if sp[c] == "main_square":
			for c2 in Geom.cells(_position(c, "main_square")):
				distance[c2] = 0
				queue.append(c2)
	while not queue.is_empty():
		var c: Vector2i = queue.pop_front()
		for m in MOVES:
			var c2: Vector2i = c + m
			if sp.has(c2) and not distance.has(c2):
				distance[c2] = int(distance[c]) + 1
				queue.append(c2)
	for c in sp.keys():
		if sp[c] == "residence":
			for d in TENT_SQUARES:
				sp[c + d] = "none"
	var possible := []
	keys = sp.keys()
	keys.sort()
	for c in keys:
		if distance.has(c) and sp[c] == "none":
			possible.append([int(distance[c]), c])
	possible.sort_custom(func(a, b): return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	for e in possible:
		var c: Vector2i = e[1]
		var ok := true
		for d in TENT_SQUARES:
			if sp.get(c + d) != "none":
				ok = false
				break
		if not ok:
			continue
		ok = false
		for d in ROAD_CONNECTIONS:
			if sp.get(c + d) == "road":
				ok = true
				break
		if ok:
			for d in TENT_SQUARES:
				sp[c + d] = "reserved"
			sp[c] = "residence"


func _return_unused_space() -> void:
	var lm = sm.land_manager
	for c in lm.village.keys():
		if not plan.has(c) or plan[c][0] == "none":
			plan.erase(c)
			lm.add_to_production(c)


func _sorted_positions(purpose: String) -> Array:
	var out := []
	for c in plan:
		if plan[c][0] == purpose:
			out.append(_position(c, purpose))
	Geom.sort_rects(out)
	return out


## _replace_planned_residence: up to max_buildings tent spots become the new building,
## each where it covers the most tents near the middle of the rest.
func _replace_planned_residence(new_purpose: String, max_buildings: int, capacity: int, only_free := false, section := -1) -> void:
	var tent_range_sq: int = radius_of("tent") * radius_of("tent")
	var planned_tents := _sorted_positions("residence")
	if section >= 0:  # (a grown section: its own tents only)
		planned_tents = planned_tents.filter(func(r): return int(plan[r.position][1]) == section)
	var possible := planned_tents.duplicate()
	if only_free:
		possible = possible.filter(func(r): return Geom.cells(r).all(func(c): return main().occupied.get(c) == null))
	if new_purpose == "tavern":
		var tavern_radius_sq: int = radius_of("tavern") * radius_of("tavern")
		var storages := _sorted_positions("main_square")
		var wh = sm.warehouse()
		if wh != null:
			storages.append(Rect2i(wh.origin, sm.ai.sim.size_of(wh)))
		possible = possible.filter(func(r): return storages.any(
				func(s): return Geom.distance_rect_rect_sq(r, s) <= tavern_radius_sq))
	var num_kept := int(mini(possible.size(), maxi(MIN_COVERAGE_BUILDING_OPTIONS,
			int(possible.size() * COVERAGE_BUILDING_OPTION_RATIO))))
	possible = _sample(possible, num_kept)
	for _i in max_buildings:
		if planned_tents.size() <= 1:
			break
		var best_score = null
		var best_pos = null
		var sum_x := 0
		var sum_y := 0
		var in_plan := {}
		for r in planned_tents:
			sum_x += r.position.x
			sum_y += r.position.y
			in_plan[r] = true
		for replaced in possible:
			var score := _replacement_score(planned_tents, replaced, capacity, tent_range_sq, sum_x, sum_y, in_plan.has(replaced))
			if best_score == null or best_score > score:
				best_score = score
				best_pos = replaced
		if best_pos == null:
			break
		var in_range := 0
		for p in _centroid_distance_pairs(planned_tents, best_pos):
			if in_range < capacity and Geom.distance_rect_rect_sq(best_pos, p[1]) <= tent_range_sq:
				planned_tents.erase(p[1])
				in_range += 1
		if in_range == 0:
			continue
		possible.erase(best_pos)
		var c: Vector2i = best_pos.position
		plan[c] = [new_purpose, plan[c][1], null]


## The score of the loop over _centroid_distance_pairs above, the same to the last bit but
## without its sort by a script function (the village plan took up to a second): the
## distances of the tents not covered, added from the farthest. Covered are the `capacity`
## farthest tents in range; which of equally far ones does not change the sum.
func _replacement_score(planned: Array, blocked: Rect2i, capacity: int, range_sq: int, sum_x: int, sum_y: int,
		blocked_planned: bool) -> float:
	var n: int = planned.size() - (1 if blocked_planned else 0)
	var x := float(sum_x - (blocked.position.x if blocked_planned else 0)) / maxi(1, n)
	var y := float(sum_y - (blocked.position.y if blocked_planned else 0)) / maxi(1, n)
	var all := PackedFloat64Array()
	var covered := PackedFloat64Array()
	var bl := blocked.position.x
	var bt := blocked.position.y
	var br := bl + blocked.size.x - 1
	var bb := bt + blocked.size.y - 1
	for r in planned:
		if r == blocked:
			continue
		var l: int = r.position.x
		var t: int = r.position.y
		var rr: int = l + r.size.x - 1
		var rb: int = t + r.size.y - 1
		var dx := maxf(0.0, maxf(l - x, x - rr))
		var dy := maxf(0.0, maxf(t - y, y - rb))
		var d := sqrt(dx * dx + dy * dy)
		all.append(d)
		var gx := maxi(0, maxi(bl - rr, l - br))
		var gy := maxi(0, maxi(bt - rb, t - bb))
		if gx * gx + gy * gy <= range_sq:
			covered.append(d)
	all.sort()
	covered.sort()
	var skip := mini(capacity, covered.size())  # the largest `skip` of covered
	var j := covered.size() - 1
	var score := 0.0
	for i in range(all.size() - 1, -1, -1):
		if skip > 0 and all[i] == covered[j]:
			skip -= 1
			j -= 1
			continue
		score += all[i]
	return score


func _centroid_distance_pairs(planned: Array, blocked: Rect2i) -> Array:
	var x := 0.0  # not a Vector2: its floats have 32 bits
	var y := 0.0
	var n := 0
	for r in planned:
		if r != blocked:
			x += r.position.x
			y += r.position.y
			n += 1
	x /= maxi(1, n)
	y /= maxi(1, n)
	var out := []
	for r in planned:
		if r != blocked:
			out.append([Geom.distance_rect_xy(r, x, y), r])
	# sort(reverse=True): farthest first (ties: the larger rect first)
	out.sort_custom(func(a, b): return a[0] > b[0] or (a[0] == b[0] and b[1].position < a[1].position))
	return out


## random.sample: k elements in random order.
func _sample(list: Array, k: int) -> Array:
	var pool := list.duplicate()
	var out := []
	for i in mini(k, pool.size()):
		var j: int = sm.ai.rng.randi_range(0, pool.size() - 1)
		out.append(pool[j])
		pool.remove_at(j)
	return out


func _reserve_special_village_building_spots() -> void:
	var num_other := 0
	var residences := tent_queue.size()
	while residences > 0:
		num_other += 3
		residences -= 3 + NORMAL_COVERAGE_BUILDING_CAPACITY
	_replace_planned_residence("pavilion", num_other, MAX_COVERAGE_BUILDING_CAPACITY)
	_replace_planned_residence("village_school", num_other, MAX_COVERAGE_BUILDING_CAPACITY)
	_replace_planned_residence("tavern", num_other, MAX_COVERAGE_BUILDING_CAPACITY)
	var num_fire := maxi(0, _py_round_half(floori(float(tent_queue.size() - 3 * num_other) / NORMAL_FIRE_STATION_CAPACITY)))
	_replace_planned_residence("fire_station", num_fire, MAX_FIRE_STATION_CAPACITY)
	var num_doctors := maxi(0, _py_round_half(floori(float(tent_queue.size() - 3 * num_other) / NORMAL_DOCTOR_CAPACITY)))
	_replace_planned_residence("doctor", num_doctors, MAX_DOCTOR_CAPACITY)
	_reserve_public_baths(num_other)
	_create_special_village_building_assignments()


## The port's own (the fork's AI stops at the citizens): the merchants' public baths, as many
## as pavilions, placed as they are (the bath serves the houses within a house's reach). Last,
## so that the other buildings keep the spots they had before. only_free: only tent spots
## with nothing built on them yet (a village planned before the merchants, from a save).
func _reserve_public_baths(num: int, only_free := false) -> void:
	_replace_planned_residence("public_bath", num, MAX_COVERAGE_BUILDING_CAPACITY, only_free)


## Python's round(q + 0.5) (half to even): q or q + 1, whichever is even.
static func _py_round_half(q: int) -> int:
	return q if posmod(q, 2) == 0 else q + 1


func _create_special_village_building_assignments() -> void:
	special_building_assignments = {}
	var residences := _sorted_positions("residence")
	var types := []
	for p in ["pavilion", "village_school", "tavern", "public_bath"]:
		types.append([p, radius_of("tent"), MAX_COVERAGE_BUILDING_CAPACITY])
	types.append(["fire_station", radius_of("fireservice"), MAX_FIRE_STATION_CAPACITY])
	types.append(["doctor", radius_of("doctor"), MAX_DOCTOR_CAPACITY])
	for t in types:
		var purpose: String = t[0]
		var producers := _sorted_positions(purpose)
		var assigned := {}
		for p in producers:
			assigned[p.position] = []
		special_building_assignments[purpose] = assigned
		var options := []
		for p in producers:
			for r in residences:
				var d := Geom.distance_rect_rect(p, r)
				if d <= float(t[1]):
					options.append([d, p.position, r.position])
		options.sort_custom(func(a, b): return a[0] > b[0] or (a[0] == b[0] and (b[1] < a[1] or (b[1] == a[1] and b[2] < a[2]))))
		var taken := {}
		for o in options:
			if taken.has(o[2]) or assigned[o[1]].size() >= int(t[2]):
				continue
			taken[o[2]] = true
			assigned[o[1]].append(o[2])


## Standard and Hard: a village whose tent spots are all built takes the best GROW_SIDE square
## of free production land as a new section (main square, roads, tents, services), while
## GROW_KEEP_FREE free tiles stay for production. Looked for every GROW_RETRY ticks.
func try_grow() -> bool:
	var tick: int = sm.ai.sim.tick
	if not tent_queue.is_empty() or (grow_tried >= 0 and tick - grow_tried < GROW_RETRY):
		return false
	grow_tried = tick
	if _queue_reached_spots():
		return true
	grown_out = true
	var lm = sm.land_manager
	var pb = sm.production_builder
	var coast: Dictionary = lm.coast_cells()
	var free := {}
	for c in lm.production:
		if pb.plan.get(c, "") == "none" and not coast.has(c) and lm.coords_usable(c):  # (wild trees too)
			free[c] = true
	if free.size() < GROW_MIN_FREE + GROW_KEEP_FREE:
		return false
	# the port's: only what the settlement reaches with its next storage tent (the emptiest
	# square of a big island lay far beyond it: no house was ever built there, and the land was
	# lost to the fields); the next look reaches further
	var all_free: int = free.size()
	free = _near_settlement(free)
	if free.size() < GROW_MIN_FREE:
		return false
	var lo := Vector2i(1 << 30, 1 << 30)
	var hi := Vector2i(-(1 << 30), -(1 << 30))
	for c in free:
		lo = Vector2i(mini(lo.x, c.x), mini(lo.y, c.y))
		hi = Vector2i(maxi(hi.x, c.x), maxi(hi.y, c.y))
	var w := mini(GROW_SIDE, hi.x - lo.x + 1)
	var h := mini(GROW_SIDE, hi.y - lo.y + 1)
	# free tiles in every w x h square (a summed table), the most first, then nearest the
	# settlement's warehouse
	var sw := hi.x - lo.x + 2
	var sum := PackedInt32Array()
	sum.resize(sw * (hi.y - lo.y + 2))
	for y in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			var i := (y - lo.y + 1) * sw + (x - lo.x + 1)
			sum[i] = (1 if free.has(Vector2i(x, y)) else 0) + sum[i - 1] + sum[i - sw] - sum[i - sw - 1]
	var wh = sm.warehouse()
	var home: Vector2i = wh.origin if wh != null else lo
	var best := Vector2i(-1, -1)
	var best_n := 0
	var best_d := 0
	for y in range(lo.y, hi.y - h + 2):
		for x in range(lo.x, hi.x - w + 2):
			var x0 := x - lo.x
			var y0 := y - lo.y
			var n := sum[(y0 + h) * sw + x0 + w] - sum[y0 * sw + x0 + w] - sum[(y0 + h) * sw + x0] + sum[y0 * sw + x0]
			var d := absi(x + w / 2 - home.x) + absi(y + h / 2 - home.y)
			if n > best_n or (n == best_n and d < best_d):
				best = Vector2i(x, y)
				best_n = n
				best_d = d
	# the port's: a square holding more than may go to the village gives its part nearest the
	# warehouse (ffr seed 40: Very easy's village on a middle-sized island held 11 houses, the
	# best square 150 of its 330 free tiles, so it never grew, and two such villages stayed
	# under the 25 houses the citizens need all game)
	var allowed: int = mini(best_n, all_free - GROW_KEEP_FREE)
	if allowed < GROW_MIN_FREE:
		return false
	var in_square := []
	for dx in w:
		for dy in h:
			var c := best + Vector2i(dx, dy)
			if free.has(c):
				in_square.append(c)
	in_square.sort_custom(func(a, b): return absi(a.x - home.x) + absi(a.y - home.y) < absi(b.x - home.x) + absi(b.y - home.y) \
			or (absi(a.x - home.x) + absi(a.y - home.y) == absi(b.x - home.x) + absi(b.y - home.y) and (a.y < b.y or (a.y == b.y and a.x < b.x))))
	var cells := {}
	for c in in_square.slice(0, allowed):
		cells[c] = true
	var found: Array = _create_section_plan(cells, {}, {})
	if int(found[0]) < GROW_MIN_TENTS:
		return false
	var sp: Dictionary = found[1]
	_optimize_section_plan(sp)
	var lookup := _create_tent_queue(sp)
	var section := num_sections
	num_sections += 1
	for c in sp:
		if sp[c] == "none":
			continue  # stays production land
		plan[c] = [sp[c], section, lookup.get(c)]
		lm.village[c] = true
		lm.production.erase(c)
		pb.plan.erase(c)
		if sp[c] == "road":
			lm.roads[c] = true
	pb.version += 1
	var tents: int = plan.values().filter(func(e): return e[0] == "residence" and int(e[1]) == section).size()
	var num_other := 0
	var left := tents
	while left > 0:
		num_other += 1
		left -= 1 + NORMAL_COVERAGE_BUILDING_CAPACITY
	for p in ["pavilion", "village_school", "tavern", "public_bath"]:
		_replace_planned_residence(p, num_other, MAX_COVERAGE_BUILDING_CAPACITY, true, section)
	_replace_planned_residence("fire_station", maxi(1, tents / NORMAL_FIRE_STATION_CAPACITY), MAX_FIRE_STATION_CAPACITY, true, section)
	_replace_planned_residence("doctor", maxi(1, tents / NORMAL_DOCTOR_CAPACITY), MAX_DOCTOR_CAPACITY, true, section)
	_create_special_village_building_assignments()
	_recreate_tent_queue()
	roads_built = false
	grown_out = false
	return true


## Those of the tiles at most GROW_REACH from the settlement's land, across and down (a
## summed table of its land).
func _near_settlement(tiles: Dictionary) -> Dictionary:
	var land: Dictionary = sm.settlement.area
	if land.is_empty():
		return {}
	var lo := Vector2i(1 << 30, 1 << 30)
	var hi := Vector2i(-(1 << 30), -(1 << 30))
	for c in land:
		lo = Vector2i(mini(lo.x, c.x), mini(lo.y, c.y))
		hi = Vector2i(maxi(hi.x, c.x), maxi(hi.y, c.y))
	var side := hi - lo + Vector2i.ONE
	var sw := side.x + 1
	var sum := PackedInt32Array()
	sum.resize(sw * (side.y + 1))
	for y in side.y:
		for x in side.x:
			var i := (y + 1) * sw + x + 1
			sum[i] = (1 if land.has(lo + Vector2i(x, y)) else 0) + sum[i - 1] + sum[i - sw] - sum[i - sw - 1]
	var out := {}
	for c in tiles:
		var x0 := clampi(c.x - GROW_REACH - lo.x, 0, side.x)
		var x1 := clampi(c.x + GROW_REACH + 1 - lo.x, 0, side.x)
		var y0 := clampi(c.y - GROW_REACH - lo.y, 0, side.y)
		var y1 := clampi(c.y + GROW_REACH + 1 - lo.y, 0, side.y)
		if sum[y1 * sw + x1] - sum[y0 * sw + x1] - sum[y1 * sw + x0] + sum[y0 * sw + x0] > 0:
			out[c] = true
	return out


## Planned house spots given up because no storage tent reached them (build_tent) that lie in
## the settlement by now and can be built on: back into the queue.
func _queue_reached_spots() -> bool:
	var spots := []
	for c in plan:
		if plan[c][0] != "residence" or int(plan[c][1]) > current_section:
			continue
		var o = main().occupied.get(c)
		if (o == null or o.kind != "tent") and TENT_SQUARES.all(func(d): return sm.in_settlement(c + d)) \
				and main().can_build("tent", c, 45, false, sm.ai.player.id):
			spots.append(c)
	spots.sort()
	tent_queue = spots
	return not spots.is_empty()


## handle_lost_area: sections whose main square is no longer wholly village land go (their
## roads too, unless built), other planned buildings no longer wholly village land go;
## then the tent queue, the unused space and the service assignments are made again.
func handle_lost_area(coords_list: Array) -> void:
	var lm = sm.land_manager
	var removed_sections := {}
	for c in plan:
		if plan[c][0] != "main_square":
			continue
		for t in Geom.cells(_position(c, "main_square")):
			if not lm.village.has(t):
				removed_sections[int(plan[c][1])] = true  # owned by another player now
				break
	var removed := []
	for c in plan:
		var purpose: String = plan[c][0]
		if purpose in ["reserved", "none"]:
			continue
		var position := Rect2i(c, Vector2i.ONE) if purpose == "road" else _position(c, purpose)
		if removed_sections.has(int(plan[c][1])):
			if purpose == "road":
				if not main().roads.has(c):
					removed.append(c)
				continue  # existing roads stay
			removed.append_array(Geom.cells(position))
		else:
			if purpose == "road":
				if not lm.village.has(c):
					removed.append(c)
				continue
			var possible := true
			for t in Geom.cells(position):
				if not lm.village.has(t):
					possible = false
			if not possible:
				removed.append_array(Geom.cells(position))
	for c in removed:
		plan.erase(c)
	_recreate_tent_queue()
	_return_unused_space()
	_create_special_village_building_assignments()
	for c in coords_list:  # AreaBuilder.handle_lost_area
		plan.erase(c)


## _create_tent_queue: blocks of touching tent spots, nearest block to the main square
## first, inside a block by coordinates. Returns tent origin -> sequence number.
func _create_tent_queue(sp: Dictionary) -> Dictionary:
	var blocks := []
	var block := {}
	var main_square = null
	var keys := sp.keys()
	keys.sort()
	for c in keys:
		if sp[c] == "main_square":
			main_square = _position(c, "main_square")
		if sp[c] != "residence" or block.has(c):
			continue
		block[c] = blocks.size()
		var block_list := [c]
		var explored := {c: true}
		var queue := [c]
		while not queue.is_empty():
			var cur: Vector2i = queue.pop_front()
			for m in MOVES:
				var c2: Vector2i = cur + m
				if not sp.has(c2) or explored.has(c2):
					continue
				if sp[c2] == "residence" or sp[c2] == "reserved":
					explored[c2] = true
					queue.append(c2)
					if sp[c2] == "residence":
						block[c2] = blocks.size()
						block_list.append(c2)
		blocks.append(block_list)
	var block_distances := []
	for b in blocks:
		var d := 0.0
		for c in b:
			d += Geom.distance_rect_tuple(main_square, Vector2(c)) if main_square != null else 0.0
		block_distances.append([d / b.size(), b])
	block_distances.sort_custom(func(a, b): return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	var result := {}
	for e in block_distances:
		var b: Array = e[1].duplicate()
		b.sort()
		for c in b:
			result[c] = tent_queue.size()
			tent_queue.append(c)
	return result


## The tent spots not built yet, in their order.
func remove_building(b: Dictionary) -> void:
	if b.kind == "tent":
		_recreate_tent_queue(b.origin)


func _recreate_tent_queue(removal = null) -> void:
	var q := []
	for c in plan:
		if plan[c][0] == "residence":
			var o = main().occupied.get(c)
			if o == null or o.kind != "tent" or removal == c:
				q.append([int(plan[c][2]) if plan[c][2] != null else 0, c])
	q.sort_custom(func(a, b): return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	tent_queue = q.map(func(e): return e[1])


# --- building ----------------------------------------------------------------------------

## build_roads: every planned road of the sections reached that lies in the settlement.
func build_roads() -> void:
	var all_built := true
	var keys := plan.keys()
	keys.sort()
	for c in keys:
		var purpose: String = plan[c][0]
		var section: int = plan[c][1]
		if section > current_section or not sm.in_settlement(c):
			all_built = false
			continue
		if purpose != "road":
			continue
		if main().roads.has(c):
			continue
		var o = main().occupied.get(c)
		if o != null and not main()._buildable_upon(o):
			continue
		if not sm.have_resources("trail"):
			all_built = false
			break
		sm.build_road(c)
	roads_built = all_built


## Standard and Hard: a new section starts with its main square, once it and a tent can be
## paid. (The fork starts with a tent; without the 1000 gold for the square its people
## moved out again.) "ok": a tent may be built, else what build_tent returns.
func _start_section(section: int) -> String:
	if not plan.values().any(func(e): return e[0] == "main_square" and int(e[1]) == section):
		return "ok"
	var costs := {}
	for kind in ["mainsquare", "tent"]:
		for r in main().world.buildings[kind].costs:
			costs[r] = int(costs.get(r, 0)) + int(main().world.buildings[kind].costs[r])
	if not sm.ai.sim.can_afford(costs, 1, sm.settlement):
		return "skip"
	current_section = section
	return build_village_building("main_square") if village_building_missing("main_square") else "ok"


## The port's: the first spot of the queue that a standing pavilion reaches and that needs no
## storage tent (null: none). Without the Free Trader a settlement keeps its few tools for the tool
## chain, so there is no second pavilion before the Settlers, and they need ten houses that reach
## the first (random map 80: Hard had 16 houses, 8 of them in reach, and built nothing more all game).
func covered_spot():
	var reach := float(radius_of("tent"))
	var pavilions: Array = sm.production.own_buildings("pavilion").map(func(b): return _position(b.origin, "pavilion"))
	for c in tent_queue:
		var r := _position(c, "residence")
		if int(plan[c][1]) <= current_section and pavilions.any(func(p): return Geom.distance_rect_rect(p, r) <= reach) \
				and Geom.cells(r).all(func(c2): return sm.in_settlement(c2)):
			return c
	return null


## build_tent: the next tent of the queue (or that spot); outside the settlement a storage
## tent extends it first. Returns a BUILD_RESULT name.
func build_tent(coords = null) -> String:
	if tent_queue.is_empty():
		return "impossible"
	var can_trigger_next_section := false
	if coords == null:
		coords = tent_queue[0]
		can_trigger_next_section = true
		if sm.ai.difficulty.bootstrapping_tools(sm):
			var covered = covered_spot()
			if covered != null:
				coords = covered
		if int(plan[coords][1]) > current_section:
			var first := _start_section(int(plan[coords][1]))
			if first != "ok":
				return first
	var ok := true
	var owned_by_other := false
	for d in TENT_SQUARES:
		var c2: Vector2i = coords + d
		if not sm.in_settlement(c2):
			ok = false
			var st = sm.ai.sim.settlement_at(c2)
			if st != null:
				owned_by_other = true
	if ok and not owned_by_other:
		if not sm.have_resources("tent"):
			return "need_resources"
		sm.build("tent", coords)
	if ok or owned_by_other:
		tent_queue.erase(coords)
		if owned_by_other:
			return "impossible"
	if not ok:
		var extended: String = sm.production_builder.extend_settlement_with_storage(Rect2i(coords, size_of("residence")))
		if extended == "impossible":
			tent_queue.erase(coords)  # the port's: no storage tent reaches it, the next one
		return extended
	if not roads_built:
		build_roads()
	if can_trigger_next_section and int(plan[coords][1]) > current_section:
		current_section = int(plan[coords][1])
	return "ok"


## AbstractVillageBuilding.build for a planned village building (here the main square):
## the first not built in the sections reached; outside the settlement: extend it.
func build_village_building(purpose: String) -> String:
	var kind: String = KIND[purpose]
	var blocked := false  # a bath spot whose house cannot give way
	var keys := plan.keys()
	keys.sort()
	for c in keys:
		if int(plan[c][1]) > current_section or plan[c][0] != purpose:
			continue
		var o = main().occupied.get(c)
		if o != null and o.kind == kind:
			continue
		if purpose != "main_square" and not _need_producer(purpose, c):
			continue
		if not sm.have_resources(kind):
			return "need_resources"
		for c2 in Geom.cells(_position(c, purpose)):
			if not sm.in_settlement(c2):
				return sm.production_builder.extend_settlement_with_storage(_position(c, purpose))
		if purpose == "public_bath" and o != null and o.kind == "tent" and o.origin == c:
			# a bath planned on a house of a village from before the merchants: the house goes
			# only if the bath can stand there once it is gone
			var cells := Geom.cells(_position(c, purpose))
			var hidden := {}
			for c2 in cells:
				if is_same(main().occupied.get(c2), o):
					hidden[c2] = o
					main().occupied.erase(c2)
			var fits: bool = main().can_build(kind, c, 45, true, sm.ai.player.id)
			for c2 in hidden:
				main().occupied[c2] = o
			if not fits:
				blocked = true
				continue  # another planned bath spot may still take one
			sm.ai.tear(o)
		if not sm.build(kind, c):
			return "impossible"
		if purpose == "main_square" and not roads_built:
			build_roads()
		return "ok"
	return "impossible" if blocked else "skip"


## need_to_build_more_buildings for the main square: one planned but not built yet.
func village_building_missing(purpose: String) -> bool:
	var kind: String = KIND[purpose]
	for c in plan:
		if int(plan[c][1]) > current_section or plan[c][0] != purpose:
			continue
		var o = main().occupied.get(c)
		if o == null or o.kind != kind:
			if purpose != "main_square" and not _need_producer(purpose, c):
				continue
			return true
	return false


## AbstractVillageBuilding._need_producer: the first of its kind, or one whose assigned
## tent spots are (mostly) still tents.
func _need_producer(purpose: String, c: Vector2i) -> bool:
	if sm.count_buildings(KIND[purpose]) == 0:
		return true
	var assigned: Array = special_building_assignments.get(purpose, {}).get(c, [])
	var not_serviced := 0
	for r in assigned:
		if plan.has(r) and plan[r][0] == "residence":
			not_serviced += 1
	return not_serviced > 0 and not_serviced >= assigned.size() * FRACTION_OF_ASSIGNED_RESIDENCES_BUILT


# --- saving ------------------------------------------------------------------------------

func save_state() -> Dictionary:
	var p := []
	for c in plan:
		p.append([c.x, c.y, plan[c][0], plan[c][1], plan[c][2]])
	return {"plan": p, "num_sections": num_sections, "current_section": current_section,
		"roads_built": roads_built, "grow_tried": grow_tried, "grown_out": grown_out}


func load_state(d: Dictionary) -> void:
	plan = {}
	for e in d.get("plan", []):
		var c := Vector2i(int(e[0]), int(e[1]))
		plan[c] = [str(e[2]), int(e[3]), int(e[4]) if e[4] != null else null]
		if plan[c][0] == "road":
			sm.land_manager.roads[c] = true
	num_sections = int(d.get("num_sections", 0))
	current_section = int(d.get("current_section", 0))
	roads_built = bool(d.get("roads_built", false))
	grow_tried = int(d.get("grow_tried", -1))
	grown_out = bool(d.get("grown_out", false))
	if not d.has("grown_out"):
		grow_tried = -1  # an older save: look again at once
	if main().saves.loaded_version < 2 and not plan.is_empty() \
			and not plan.values().any(func(e): return e[0] == "public_bath"):
		# planned before the merchants (save version 1): as many baths as pavilions, on tent
		# spots still free; a full village gives up houses for them (build_village_building)
		var wanted: int = plan.values().filter(func(e): return e[0] == "pavilion").size()
		if wanted > 0:
			_reserve_public_baths(wanted, true)
		var got: int = plan.values().filter(func(e): return e[0] == "public_bath").size()
		if got < wanted:
			_reserve_public_baths(wanted - got)
	_recreate_tent_queue()
	_create_special_village_building_assignments()
