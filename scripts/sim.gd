extends RefCounted
## The simulation, ported from UH: the scheduler (16 ticks per second), the settlement
## (area, shared storage, gold, running costs), production lines and collectors.
## No drawing here; the view listens to the signals.

signal inventory_changed
signal building_changed(b: Dictionary)
signal unit_added(u: Dictionary)

const TICKS_PER_SECOND := 16             # GAME_SPEED.TICKS_PER_SECOND
const TICK_RATES := [8, 16, 32, 48, 64, 96, 128, 176, 320]  # GAME_SPEED.TICK_RATES
const WORK_DURATION := 16                # COLLECTORS.DEFAULT_WORK_DURATION
const WAIT_TICKS := 32                   # COLLECTORS.DEFAULT_WAIT_TICKS
const COST_INTERVAL := 30 * TICKS_PER_SECOND  # GAME.INGAME_TICK_INTERVAL
const STRAIGHT_TICKS := 12               # MovingObject.get_unit_velocity defaults
const DIAGONAL_TICKS := 17
const GOLD := "1"
const TREES := "8"

var world: Dictionary
var tick := 0
var calls := {}            # tick -> Array of Callables
var rng := RandomNumberGenerator.new()
var gold := 0
var inventory := {}        # settlement storage: res id (String) -> amount
var storage_limit := 0     # per resource, sum of the storage buildings' capacity
var area := {}             # Vector2i -> true, the settlement
var buildings: Array = []  # dictionaries shared with the view (kind, origin, ...)
var units: Array = []
var roads: Dictionary      # the view's Vector2i -> road action
var walkable: Callable     # Vector2i -> bool, set by the view
var land: Callable         # Vector2i -> bool
var next_unit := 0


func _init(world_data: Dictionary, road_map: Dictionary) -> void:
	world = world_data
	roads = road_map
	rng.seed = 1
	gold = int(world.start.gold)
	add_call(_pay_running_costs, COST_INTERVAL)


## Dictionaries compare by content in Godot; objects here are told apart by identity.
static func erase_same(list: Array, item) -> void:
	for i in list.size():
		if is_same(list[i], item):
			list.remove_at(i)
			return


# --- scheduler -------------------------------------------------------------------

func add_call(c: Callable, run_in: int) -> void:
	var at := tick + maxi(run_in, 1)
	if not calls.has(at):
		calls[at] = []
	calls[at].append(c)


func step() -> void:
	tick += 1
	var due: Array = calls.get(tick, [])
	calls.erase(tick)
	for c in due:
		c.call()


# --- settlement ------------------------------------------------------------------

func data(b: Dictionary) -> Dictionary:
	return world.buildings[b.kind]


func rect_distance2(origin: Vector2i, size: Vector2i, p: Vector2i) -> int:
	var dx := maxi(maxi(origin.x - p.x, 0), p.x - (origin.x + size.x - 1))
	var dy := maxi(maxi(origin.y - p.y, 0), p.y - (origin.y + size.y - 1))
	return dx * dx + dy * dy


func rects_distance2(a: Dictionary, b: Dictionary) -> int:
	var sa := size_of(a)
	var sb := size_of(b)
	var dx := maxi(maxi(a.origin.x - (b.origin.x + sb.x - 1), 0), b.origin.x - (a.origin.x + sa.x - 1))
	var dy := maxi(maxi(a.origin.y - (b.origin.y + sb.y - 1), 0), b.origin.y - (a.origin.y + sa.y - 1))
	return dx * dx + dy * dy


func size_of(b: Dictionary) -> Vector2i:
	var s: Array = data(b).size
	return Vector2i(int(s[0]), int(s[1]))


func cells_of(b: Dictionary) -> Array:
	var out := []
	var s := size_of(b)
	for dx in s.x:
		for dy in s.y:
			out.append(b.origin + Vector2i(dx, dy))
	return out


## Island tiles within the radius of a storage building join the settlement.
func _grow_area(b: Dictionary) -> void:
	var r: int = int(data(b).radius)
	var s := size_of(b)
	for x in range(b.origin.x - r, b.origin.x + s.x + r):
		for y in range(b.origin.y - r, b.origin.y + s.y + r):
			var p := Vector2i(x, y)
			if rect_distance2(b.origin, s, p) <= r * r and land.call(p):
				area[p] = true


func can_afford(costs: Dictionary, times := 1) -> bool:
	for r in costs:
		var need: int = int(costs[r]) * times
		if (gold if r == GOLD else int(inventory.get(r, 0))) < need:
			return false
	return true


func pay(costs: Dictionary) -> void:
	for r in costs:
		if r == GOLD:
			gold -= int(costs[r])
		else:
			inventory[r] = int(inventory.get(r, 0)) - int(costs[r])
	inventory_changed.emit()


func _pay_running_costs() -> void:
	for b in buildings:
		gold -= int(data(b).running_cost)
	inventory_changed.emit()
	add_call(_pay_running_costs, COST_INTERVAL)


# --- inventories -----------------------------------------------------------------

func _settlement_storage(b: Dictionary) -> bool:
	return b != null and str(data(b).storage) == "settlement"


func amount(b: Dictionary, r: String) -> int:
	return int(inventory.get(r, 0)) if _settlement_storage(b) else int(b.inv.get(r, 0))


func limit(b: Dictionary, r: String) -> int:
	if _settlement_storage(b):
		return storage_limit if world.resources[r].tradeable else 0
	return int(data(b).storage.get(r, 0))


func alter(b: Dictionary, r: String, n: int) -> void:
	if _settlement_storage(b):
		inventory[r] = int(inventory.get(r, 0)) + n
		inventory_changed.emit()
	else:
		b.inv[r] = int(b.inv.get(r, 0)) + n
		_check_production(b)
		building_changed.emit(b)


func free_space(b: Dictionary, r: String) -> int:
	return limit(b, r) - amount(b, r)


## Resources a building gives to collectors (what it produces; storages give everything).
func provided(b: Dictionary) -> Array:
	if _settlement_storage(b):
		return world.resources.keys().filter(func(r): return world.resources[r].tradeable)
	var out := []
	for p in data(b).productions.slice(0, 1):
		out.append_array(p.produces.keys())
	return out


## UH get_needed_resources: what it consumes (storages: everything) and has room for.
func needed(b: Dictionary) -> Array:
	var consumed := provided(b) if _settlement_storage(b) else []
	if not _settlement_storage(b):
		for p in data(b).productions:
			consumed.append_array(p.consumes.keys())
	return consumed.filter(func(r): return free_space(b, r) > 0)


# --- buildings and production -----------------------------------------------------

## grown: trees of a new map start with their wood (ProducerComponent start_finished).
func add_building(b: Dictionary, grown := false) -> void:
	b.inv = {}
	b.incoming = []
	b.state = "idle"
	b.started = tick
	buildings.append(b)
	if _settlement_storage(b):
		storage_limit += int(data(b).capacity)
		_grow_area(b)
		inventory_changed.emit()
	if grown:
		for r in data(b).productions[0].produces:
			b.inv[r] = int(data(b).productions[0].produces[r])
	_check_production(b)
	for unit_type in data(b).collectors:
		for i in int(data(b).collectors[unit_type]):
			_add_collector(unit_type, b)


func remove_building(b: Dictionary) -> void:
	erase_same(buildings, b)
	b.removed = true
	for u in units:
		if u.job != null and is_same(u.job.target, b):
			_cancel(u)


## UH Production, one line: take the inputs, wait, store the outputs; stop when full.
func _check_production(b: Dictionary) -> void:
	if b.get("removed", false) or b.state == "producing" or data(b).productions.is_empty():
		return
	var line: Dictionary = data(b).productions[0]
	for r in line.produces:
		if free_space(b, r) < int(line.produces[r]):
			_set_state(b, "full")
			return
	for r in line.consumes:
		if amount(b, r) < int(line.consumes[r]):
			_set_state(b, "idle")
			return
	for r in line.consumes:
		b.inv[r] = int(b.inv.get(r, 0)) - int(line.consumes[r])
	b.started = tick
	_set_state(b, "producing")
	add_call(_finish_production.bind(b), int(line.time) * TICKS_PER_SECOND)


func _finish_production(b: Dictionary) -> void:
	if b.get("removed", false):
		return
	var line: Dictionary = data(b).productions[0]
	for r in line.produces:
		b.inv[r] = int(b.inv.get(r, 0)) + int(line.produces[r])
	b.state = "idle"
	_check_production(b)
	building_changed.emit(b)


func _set_state(b: Dictionary, s: String) -> void:
	if b.state != s:
		b.state = s
		building_changed.emit(b)


# --- collectors (UH Collector, BuildingCollector, StorageCollector, FieldCollector) ---

func _add_collector(unit_type: String, home: Dictionary) -> void:
	next_unit += 1
	var u := {"id": next_unit, "type": unit_type, "home": home, "cell": home.origin, "job": null,
		"inv": {}, "visible": false, "path": [], "seg": null, "action": "idle", "facing": 0}
	units.append(u)
	unit_added.emit(u)
	add_call(_search_job.bind(u), 1)


func _unit_data(u: Dictionary) -> Dictionary:
	return world.units[u.type]


func _home_inventory_users(u: Dictionary) -> Array:
	# colleagues: collectors filling the same inventory
	return units.filter(func(o): return not is_same(o, u) and o.job != null and (is_same(o.home, u.home) or
			(_settlement_storage(o.home) and _settlement_storage(u.home))))


func _available(target: Dictionary, r: String, u: Dictionary) -> int:
	if not r in provided(target):
		return 0
	var taken := 0
	for c in target.incoming:
		if not is_same(c, u):
			taken += int(c.job.res.get(r, 0))
	return amount(target, r) - taken


func _job_amount(u: Dictionary, target: Dictionary, r: String) -> int:
	var available := _available(target, r, u)
	if available <= 0:
		return 0
	var registered := 0
	for c in _home_inventory_users(u):
		registered += int(c.job.res.get(r, 0))
	var home_free := free_space(u.home, r) - registered
	var own_free: int = int(_unit_data(u).limit) - int(u.inv.get(r, 0))
	return maxi(0, mini(available, mini(home_free, own_free)))


func _in_range(u: Dictionary, target: Dictionary) -> bool:
	if is_same(target, u.home) or target.get("removed", false):
		return false
	if _settlement_storage(target) and _settlement_storage(u.home):
		return false  # same inventory
	if target.kind == "tree" and not area.has(target.origin):
		return false  # only the settlement's trees belong to the player
	var r: int = int(data(u.home).radius)
	return rects_distance2(u.home, target) <= r * r


func _search_job(u: Dictionary) -> void:
	if u.home.get("removed", false):
		return
	var wanted := needed(u.home)
	var jobs := []
	if not wanted.is_empty():
		for target in buildings:
			if not _in_range(u, target):
				continue
			var res := {}
			for r in wanted:
				var n := _job_amount(u, target, r)
				if n > 0:
					res[r] = n
			if not res.is_empty():
				jobs.append({"target": target, "res": res})
	_sort_jobs(u, jobs)
	for job in jobs:
		var path := find_path(u, u.home, job.target)
		if not path.is_empty():
			u.job = job
			job.target.incoming.append(u)
			u.visible = true
			_walk(u, path, "move", _begin_working.bind(u))
			return
	add_call(_search_job.bind(u), WAIT_TICKS)


func _sort_jobs(u: Dictionary, jobs: Array) -> void:
	if _unit_data(u).job_order == "random":
		for i in range(jobs.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var t = jobs[i]
			jobs[i] = jobs[j]
			jobs[j] = t
		return
	# for_storage_collector: clogged targets first, then near, then what we lack most
	var key := func(job: Dictionary) -> Array:
		var full := 0
		var lowest := 1 << 30
		for r in job.res:
			if free_space(job.target, r) == 0:
				full += 1
			lowest = mini(lowest, amount(u.home, r))
		return [-full, rects_distance2(u.home, job.target), lowest]
	jobs.sort_custom(func(a, b):
		var ka: Array = key.call(a)
		var kb: Array = key.call(b)
		for i in 3:
			if ka[i] != kb[i]:
				return ka[i] < kb[i]
		return false)


func _begin_working(u: Dictionary) -> void:
	u.action = "work" if _unit_data(u).actions.has("work") else "idle"
	add_call(_finish_working.bind(u), WORK_DURATION)


func _finish_working(u: Dictionary) -> void:
	if u.job == null:
		return
	var target: Dictionary = u.job.target
	erase_same(target.incoming, u)
	# reconsider: there may be more now than when we started
	var res := {}
	for r in needed(u.home):
		var n := _job_amount(u, target, r)
		if n > 0:
			res[r] = n
	if not res.is_empty():
		u.job.res = res
	for r in u.job.res:
		var got := mini(int(u.job.res[r]), maxi(0, amount(target, r)))
		u.job.res[r] = got
		u.inv[r] = int(u.inv.get(r, 0)) + got
		alter(target, r, -got)
	var back: Array = u.job.path.duplicate()
	back.reverse()
	_walk(u, back, "move_full" if _carrying(u) else "move", _reached_home.bind(u))


func _carrying(u: Dictionary) -> bool:
	for r in u.inv:
		if int(u.inv[r]) > 0:
			return true
	return false


func _reached_home(u: Dictionary) -> void:
	for r in u.inv:
		var n: int = int(u.inv[r])
		if n > 0 and not u.home.get("removed", false):
			alter(u.home, r, mini(n, free_space(u.home, r)))
	u.inv = {}
	_end_job(u)


func _end_job(u: Dictionary) -> void:
	u.job = null
	u.visible = false
	u.seg = null
	u.cell = u.home.origin
	u.action = "idle"
	add_call(_search_job.bind(u), WAIT_TICKS)


## The target went away (a building was placed over a tree): back home at once.
func _cancel(u: Dictionary) -> void:
	erase_same(u.job.target.incoming, u)
	u.walk_id = int(u.get("walk_id", 0)) + 1  # stops the walk in progress
	u.inv = {}
	_end_job(u)


# --- walking -------------------------------------------------------------------------

func _walk(u: Dictionary, path: Array, action: String, done: Callable) -> void:
	if u.job != null and action == "move":
		u.job.path = path
	u.action = action
	u.walk_id = int(u.get("walk_id", 0)) + 1
	_walk_step(u, path, 0, done, u.walk_id)


func _walk_step(u: Dictionary, path: Array, i: int, done: Callable, walk_id: int) -> void:
	if u.walk_id != walk_id:
		return
	if i + 1 >= path.size():
		u.cell = path[-1]
		u.seg = null
		done.call()
		return
	var a: Vector2i = path[i]
	var b: Vector2i = path[i + 1]
	var ticks := DIAGONAL_TICKS if a.x != b.x and a.y != b.y else STRAIGHT_TICKS
	u.cell = a
	u.seg = [a, b, tick, ticks]
	# FIFE getAngleBetween: atan2(-dy, dx) on map coordinates
	u.facing = posmod(roundi(rad_to_deg(atan2(-(b.y - a.y), b.x - a.x))), 360)
	add_call(_walk_step.bind(u, path, i + 1, done, walk_id), ticks)


## Storage collectors use trails from building to building; the others walk across
## the land (8 directions), but not through buildings.
func find_path(u: Dictionary, from: Dictionary, to: Dictionary) -> Array:
	var starts := cells_of(from)
	var goals := {}
	for c in cells_of(to):
		goals[c] = true
	var on_roads: bool = _unit_data(u).roads
	var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	if not on_roads:
		dirs += [Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]
	var start_set := {}
	for s in starts:
		start_set[s] = true
	var prev := {}
	var cost := {}
	var heap := []
	for s in starts:
		cost[s] = 0
		prev[s] = null
		_heap_push(heap, [0, s])
	var found = null
	while not heap.is_empty():
		var item: Array = _heap_pop(heap)
		var c: Vector2i = item[1]
		if item[0] > cost[c]:
			continue
		if goals.has(c):
			found = c
			break
		for d in dirs:
			var n: Vector2i = c + d
			var ok: bool
			if goals.has(n):
				ok = true
			elif start_set.has(n):
				ok = false
			elif on_roads:
				ok = roads.has(n)
			else:
				ok = walkable.call(n)
				if ok and d.x != 0 and d.y != 0:  # no squeezing past corners
					ok = walkable.call(c + Vector2i(d.x, 0)) and walkable.call(c + Vector2i(0, d.y))
			if not ok:
				continue
			var nc: int = item[0] + (DIAGONAL_TICKS if d.x != 0 and d.y != 0 else STRAIGHT_TICKS)
			if nc > 40 * STRAIGHT_TICKS * 4:
				continue
			if not cost.has(n) or cost[n] > nc:
				cost[n] = nc
				prev[n] = c
				_heap_push(heap, [nc, n])
	if found == null:
		return []
	var path := []
	var p = found
	while p != null:
		path.append(p)
		p = prev[p]
	path.reverse()
	return path


static func _heap_push(heap: Array, item: Array) -> void:
	heap.append(item)
	var i := heap.size() - 1
	while i > 0:
		var parent := (i - 1) / 2
		if heap[parent][0] <= heap[i][0]:
			break
		var t = heap[parent]
		heap[parent] = heap[i]
		heap[i] = t
		i = parent


static func _heap_pop(heap: Array) -> Array:
	var top: Array = heap[0]
	var end: Array = heap.pop_back()
	if heap.is_empty():
		return top
	heap[0] = end
	var i := 0
	while true:
		var smallest := i
		for c in [2 * i + 1, 2 * i + 2]:
			if c < heap.size() and heap[c][0] < heap[smallest][0]:
				smallest = c
		if smallest == i:
			break
		var t = heap[smallest]
		heap[smallest] = heap[i]
		heap[i] = t
		i = smallest
	return top
