extends RefCounted
## The boat builder's ships (horizons/world/production/producer.py ShipProducer and
## unitproduction.py UnitProduction): orders wait in a queue; the current ship takes what
## there is of its goods (gold from the player), works for the share of the building time
## those goods are worth, and waits when nothing is there. The finished ship is put on the
## nearest free water tile. Cancelling loses the goods already used.

const SPACE := 3  # tiles a launched ship keeps from the others first (_finished)
const NEAR := 9   # ... within so many tiles of the yard (not on the far side of the island)
const WAIT_TICKS := 32  # waiting for goods: look again (UH listens to the inventories)

var sim:
	get:
		return _sim.get_ref()
var _sim: WeakRef


func _init(simulation) -> void:
	_sim = weakref(simulation)


func is_shipyard(b: Dictionary) -> bool:
	return not sim.data(b).get("ship_lines", []).is_empty()


func _line(b: Dictionary, unit: String) -> Dictionary:
	for line in sim.data(b).ship_lines:
		if line.unit == unit:
			return line
	return {}


## add_production_by_id: a new order; starts at once when nothing is being built.
func order(b: Dictionary, unit: String) -> void:
	if not b.has("queue"):
		b.queue = []
	b.queue.append(unit)
	if b.get("ship_job") == null:
		_start_next(b)
	sim.building_changed.emit(b)


func _start_next(b: Dictionary) -> void:
	if b.get("removed", false) or b.queue.is_empty():
		b.ship_job = null
		return
	var unit: String = b.queue.pop_front()
	var line := _line(b, unit)
	var remaining := {}
	for r in line.consumes:
		remaining[r] = int(line.consumes[r])
	b.ship_job = {"unit": unit, "remaining": remaining, "state": "waiting", "step_start": sim.tick,
		"step_end": sim.tick, "id": int(b.get("next_job", 0))}
	b.next_job = int(b.ship_job.id) + 1
	_produce(b, int(b.ship_job.id))


## UnitProduction._produce: take what is there, work for its share of the time.
func _produce(b: Dictionary, job_id: int) -> void:
	var job = b.get("ship_job")
	if b.get("removed", false) or job == null or int(job.id) != job_id:
		return
	if _still(job) == 0:
		_finished(b)
		return
	if job.get("paused", false):
		return
	var taken := 0              # removed_res
	var taken_goods := 0        # removed_res_without_gold
	var owner: Dictionary = sim.owner_of(sim.settlement_of(b))  # its owner pays the gold
	for r in job.remaining:
		var want: int = int(job.remaining[r])
		var have: int = int(owner.gold) if r == sim.GOLD else int(b.inv.get(r, 0))
		var n := mini(want, have)
		if n <= 0:
			continue
		if r == sim.GOLD:
			owner.gold = int(owner.gold) - n
			sim.note_gold(owner, "ships", -n)
			sim.inventory_changed.emit()
		else:
			b.inv[r] = have - n
			taken_goods += n
		job.remaining[r] = want - n
		taken += n
	if taken == 0:  # waiting_for_res
		job.state = "waiting"
		sim.add_call(_produce.bind(b, job_id), WAIT_TICKS)
		sim.building_changed.emit(b)
		return
	var line := _line(b, job.unit)
	var total := _non_gold(line.consumes)
	var ticks := maxi(1, roundi(float(taken_goods) / maxi(1, total) * float(line.time) * sim.TICKS_PER_SECOND))
	job.state = "producing"
	job.step_start = sim.tick
	job.step_end = sim.tick + ticks
	job.step_goods = taken_goods
	sim.add_call(_produce.bind(b, job_id), ticks)
	sim.building_changed.emit(b)


## Only the last step's work is left.
func has_all_goods(job: Dictionary) -> bool:
	return _still(job) == 0


func _still(job: Dictionary) -> int:
	var n := 0
	for r in job.remaining:
		n += int(job.remaining[r])
	return n


func _non_gold(amounts: Dictionary) -> int:
	var n := 0
	for r in amounts:
		if r != sim.GOLD:
			n += int(amounts[r])
	return n


## ShipProducer._place_unit: circles around the building until a free water tile. Ours keeps
## SPACE tiles from every other ship first (a ship is drawn over some tiles: launched on the
## next tile it lay on top of the one before), then less.
func _finished(b: Dictionary) -> void:
	var job: Dictionary = b.ship_job
	var size: Vector2i = sim.size_of(b)
	var center := Vector2(b.origin) + Vector2(size) / 2.0
	for space in range(SPACE, -2, -1):  # by the yard, less spaced as needed; at last any free water
		var c = _launch_cell(center, maxi(space, 0), NEAR if space >= 0 else 30)
		if c != null:
			_launch(b, job, c)
			return
	job.state = "waiting"  # no free water near: the ship waits for it
	sim.add_call(_finished_again.bind(b, int(job.id)), WAIT_TICKS)


func _launch_cell(center: Vector2, space: int, max_radius := 30):
	for radius in range(1, max_radius):
		for x in range(int(center.x) - radius, int(center.x) + radius + 1):
			for y in range(int(center.y) - radius, int(center.y) + radius + 1):
				var c := Vector2i(x, y)
				if Vector2(c).distance_squared_to(center) > radius * radius:
					continue
				if sim.sea.call(c) and _clear(c, space):
					return c
	return null


func _clear(c: Vector2i, space: int) -> bool:
	for dx in range(-space, space + 1):
		for dy in range(-space, space + 1):
			if sim.traffic.on(c + Vector2i(dx, dy)) != null:
				return false
	return true


func _launch(b: Dictionary, job: Dictionary, c: Vector2i) -> void:
	var owner: String = sim.building_owner(b)
	var ship: Dictionary = sim.add_ship(c, {}, -1, {}, job.unit, "", owner if owner != "" else sim.LOCAL)
	if ship.get("owner", sim.LOCAL) == sim.me:  # the message is this computer's player's
		sim.message.emit("NEW_SHIP", c, {"name": ship.name})
	# the next order starts now: a call a tick later could be overtaken by a new order
	# (it would start a second ship over the first, whose gold is gone) and is not saved
	_start_next(b)
	sim.building_changed.emit(b)


func _finished_again(b: Dictionary, job_id: int) -> void:
	var job = b.get("ship_job")
	if not b.get("removed", false) and job != null and int(job.id) == job_id:
		_finished(b)


## UnitProduction.progress: the goods taken, less the part of the last step still to come.
func progress(b: Dictionary) -> float:
	var job = b.get("ship_job")
	if job == null:
		return 0.0
	var total := _non_gold(_line(b, job.unit).consumes)
	var done := 1.0 - float(_non_gold(job.remaining)) / maxi(1, total)
	if (job.state == "producing" or job.has("left")) and int(job.step_end) > int(job.step_start):
		var left := float(int(job.get("left", int(job.step_end) - sim.tick))) / float(int(job.step_end) - int(job.step_start))
		var step := float(int(job.get("step_goods", 0))) / maxi(1, total)
		done -= clampf(left, 0.0, 1.0) * step
	return clampf(done, 0.0, 1.0)


## What the boat builder's collector fetches: the goods the current ship still needs.
func needed(b: Dictionary) -> Array:
	var job = b.get("ship_job")
	if job == null or job.get("paused", false):  # an inactive production needs nothing
		return []
	var out := []
	for r in job.remaining:
		if r != sim.GOLD and int(job.remaining[r]) > int(b.inv.get(r, 0)) and sim.free_space(b, r) > 0:
			out.append(r)
	return out


## The toggle of the boat builder tab: the step in progress waits too (Production.pause).
## A new job id drops the call of the step that was stopped.
func toggle_pause(b: Dictionary) -> void:
	var job = b.get("ship_job")
	if job == null:
		return
	job.paused = not job.get("paused", false)
	job.id = int(b.get("next_job", 0))
	b.next_job = int(job.id) + 1
	if job.paused:
		if job.state == "producing":
			job.left = maxi(1, int(job.step_end) - sim.tick)
		job.state = "paused"
	elif job.has("left"):
		job.state = "producing"
		var length := int(job.step_end) - int(job.step_start)
		job.step_end = sim.tick + int(job.left)
		job.step_start = int(job.step_end) - length
		job.erase("left")
		sim.add_call(_produce.bind(b, int(job.id)), int(job.step_end) - sim.tick)
	else:
		job.state = "waiting"
		_produce(b, int(job.id))
	sim.building_changed.emit(b)


func cancel_current(b: Dictionary) -> void:
	b.ship_job = null
	_start_next(b)
	sim.building_changed.emit(b)


func remove_from_queue(b: Dictionary, index: int) -> void:
	b.queue.remove_at(index)
	sim.building_changed.emit(b)


## After loading: the current ship goes on where it was; with none, the next order starts
## (a game saved by an older version between two ships).
func restore(b: Dictionary) -> void:
	var job = b.get("ship_job")
	if job == null:
		if not b.get("queue", []).is_empty():  # once the whole game is loaded (its owner's gold)
			sim.add_call(func(): if b.get("ship_job") == null: _start_next(b), 1)
		return
	var remaining := {}
	for r in job.remaining:
		remaining[r] = int(job.remaining[r])
	job.remaining = remaining
	job.id = int(job.id)
	if job.get("paused", false):
		return  # goes on when the player lets it
	var wait: int = maxi(1, int(job.get("step_end", sim.tick)) - sim.tick) if job.state == "producing" else WAIT_TICKS
	sim.add_call(_produce.bind(b, int(job.id)), wait)
