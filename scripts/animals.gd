extends RefCounted
## Wild animals (horizons/world/units/animal.py WildAnimal) and the hunter
## (collectors/animalcollector.py HunterCollector).
##
## An animal walks to a tree with food within its radius, eats for 96 ticks, gains health
## and digests the food into meat (deer, rabbit; the fox gives none). Without food it
## loses health and wanders; at 0 it dies. Healthy animals reproduce while the island has
## room for their species (one animal per 15 trees, shared by species). They die of old
## age. A hunter asks an animal with meat in his tent's range to stop after its meal,
## walks there, kills it and carries the meat home.

const HEALTH_INIT := 50              # WILD_ANIMAL.HEALTH_INIT_VALUE
const HEALTH_FED := 8                # HEALTH_INCREASE_ON_FEEDING
const HEALTH_HUNGRY := 20            # HEALTH_DECREASE_ON_NO_JOB
const HEALTH_TO_REPRODUCE := 75      # HEALTH_LEVEL_TO_REPRODUCE
const TREES_PER_ANIMAL := 15         # POPULATION_LIMIT
const FOOD_ON_START := 0.5           # FOOD_AVAILABLE_ON_START
const INIT_RATIO := 15               # POPULATION_INIT_RATIO: randint(0, 15) == 0 per tree
const SPECIES_SHARE := [["Deer", 45], ["Rabbit", 40], ["Fox", 15]]
const WALKING_RANGE := 6             # WildAnimal.walking_range
## The port's: its trees and walks are 5-6 tiles away; where the way round is longer than this it
## stays (the search for a way all over a big island took up to 57 ms).
const LONGEST_WAY := 24 * 12  # tiles * sim.STRAIGHT_TICKS
const WORK_DURATION := 96            # WildAnimal.work_duration
const NO_LOCATION_WAIT := 48
const FOOD := "12"                   # RES.WILDANIMALFOOD
const MEAT := "13"                   # RES.DEER_MEAT
const WALKER := {"type": "HunterCollector"}  # find_path: someone who walks across the land

var sim:
	get:
		return _sim.get_ref()
var _sim: WeakRef
var rng := RandomNumberGenerator.new()  # own stream (UH: session.random)
var list: Array = []                    # the living animals


func _init(simulation, seed: int) -> void:
	_sim = weakref(simulation)
	rng.seed = seed + 21
	simulation.unit_removed.connect(_unit_removed)


## A hunter that goes with his tent lets his animal go: it eats again (it would wait for him
## for good).
func _unit_removed(u: Dictionary) -> void:
	if u.get("animal", false) or u.get("job") == null:
		return
	var a = u.job.get("target")
	if a is Dictionary and a.get("animal", false) and is_same(a.get("hunter"), u):
		a.hunter = null
		if a.state == "waiting_for_herder":
			a.state = "idle"
			sim.add_call(search_job.bind(a), 1)


const CHECK_POPULATION := 120 * 16   # Island.check_wild_animal_population: every 2 minutes


## check_wild_animal_population: every species that died out on an island comes back, at
## a tree of it.
func check_population() -> void:
	next_check = sim.tick + CHECK_POPULATION
	sim.add_call(check_population, CHECK_POPULATION)
	var first_tree := {}  # island -> its first tree
	for t in sim.of_kind("tree"):
		var island := int(sim.island_of.get(t.origin, -1))
		if island >= 0 and not first_tree.has(island):
			first_tree[island] = t
	var living := {}
	for a in list:
		living["%d %s" % [int(sim.island_of.get(a.cell, -1)), a.type]] = true
	for island in first_tree:
		for s in SPECIES_SHARE:
			if not living.has("%d %s" % [island, s[0]]):
				add(s[0], first_tree[island].origin, false)


var next_check := 0


func start(run_in := CHECK_POPULATION) -> void:
	next_check = sim.tick + run_in
	sim.add_call(check_population, run_in)


func species(a: Dictionary) -> Dictionary:
	return sim.world.units[a.type].animal


## worldutils.add_nature_objects for one tree: maybe an animal, maybe no food yet.
func on_new_tree(tree: Dictionary) -> void:
	if rng.randi_range(0, INIT_RATIO) == 0:
		add(_choose_species(), tree.origin, false)
	if rng.randf() > FOOD_ON_START:
		tree.inv[FOOD] = 0
		sim._check_production(tree)


func _choose_species() -> String:
	var roll := rng.randi_range(0, 99)
	for s in SPECIES_SHARE:
		if roll < int(s[1]):
			return s[0]
		roll -= int(s[1])
	return "Deer"


func add(kind: String, cell: Vector2i, newborn: bool, can_reproduce := true, id := -1) -> Dictionary:
	if id < 0:
		sim.next_unit += 1
		id = sim.next_unit
	var unit: Dictionary = sim.world.units[kind]
	var v := float(unit.velocity)
	var a := {"id": id, "type": kind, "set": sim.weighted(rng, unit.weights), "cell": cell,
		"seg": null, "facing": 0, "action": "idle", "visible": true, "inv": {}, "job": null,
		"health": HEALTH_INIT, "can_reproduce": can_reproduce, "hunter": null, "state": "idle",
		"ticks": [roundi(v), roundi(v * sqrt(2))], "digesting": false, "animal": true, "incoming": []}
	list.append(a)
	sim.unit_added.emit(a)
	var life = _lifetime(kind, newborn)
	if life != null:
		a.dies_at = sim.tick + int(life)
		sim.add_call(_die.bind(a), int(life))
	sim.add_call(search_job.bind(a), 1)
	return a


## _random_lifetime: [min, max] game minutes; animals of a new map are of any age.
func _lifetime(kind: String, newborn: bool):
	var lifespan = sim.world.units[kind].animal.lifespan
	if lifespan == null:
		return null
	var minutes := rng.randf_range(float(lifespan[0]), float(lifespan[1]))
	if not newborn:
		minutes *= rng.randf_range(0.1, 1.0)
	return maxi(1, roundi(minutes * 60 * sim.TICKS_PER_SECOND))


func _die(a: Dictionary) -> void:
	if a.get("removed", false):
		return
	a.removed = true
	sim.erase_same(list, a)
	if a.job != null:
		sim.erase_same(a.job.target.incoming, a)
	if a.hunter != null and a.hunter.job != null and is_same(a.hunter.job.target, a):
		_hunter_lost_target(a.hunter)
	sim.unit_removed.emit(a)


# --- the animal's life -----------------------------------------------------------------

func _needs_food(a: Dictionary) -> bool:
	return int(a.inv.get(FOOD, 0)) < int(sim.world.units[a.type].limit)


## CollectorAnimal.search_job: stop for a waiting hunter, else look for food.
func search_job(a: Dictionary) -> void:
	if a.get("removed", false):
		return
	if a.hunter != null and a.hunter.get("removed", false):
		a.hunter = null  # (a save from before: its hunter went with his tent)
	if a.hunter != null:
		a.state = "waiting_for_herder"
		a.action = "idle"
		_hunter_pickup(a.hunter)
		return
	var job = _get_job(a)
	if job == null:
		_no_job(a)
		return
	a.job = job
	job.target.incoming.append(a)
	a.state = "moving_to_target"
	sim._walk(a, job.path, "move", _begin_working.bind(a))


## WildAnimal.get_job: up to 5 random trees in range with food and a way there.
func _get_job(a: Dictionary):
	if not _needs_food(a):
		return null
	var r: int = int(species(a).radius)
	var trees: Array = sim.trees_near(a.cell, r).filter(func(b): return b.origin != a.cell)
	for i in mini(5, trees.size()):
		var t: Dictionary = trees[rng.randi_range(0, trees.size() - 1)]
		if sim._available(t, FOOD, a) <= 0:
			continue
		var path: Array = sim.find_path(WALKER, {"kind": "tree", "origin": a.cell}, t, LONGEST_WAY)
		if not path.is_empty():
			return {"target": t, "res": {FOOD: 1}, "path": path}
	return null


func _begin_working(a: Dictionary) -> void:
	a.action = "idle"  # no "work" images: FIFE falls back to idle
	a.eating = int(a.get("eating", 0)) + 1
	sim.add_call(_finish_working.bind(a, a.eating), WORK_DURATION)


## Collector.cancel: its tree is gone: it ends the step it is in and looks for another.
func cancel(a: Dictionary) -> void:
	sim.erase_same(a.job.target.incoming, a)
	a.job = null
	a.eating = int(a.get("eating", 0)) + 1  # drops a meal's call
	a.state = "idle"
	if a.seg == null:
		a.walk_id = int(a.get("walk_id", 0)) + 1
		sim.add_call(search_job.bind(a), 1)
		return
	sim.finish_step(a, search_job.bind(a))


func _finish_working(a: Dictionary, meal: int) -> void:
	if a.get("removed", false) or a.job == null or meal != int(a.get("eating", 0)):
		return
	var t: Dictionary = a.job.target
	sim.erase_same(t.incoming, a)
	if not t.get("removed", false):
		var got := mini(1, int(t.inv.get(FOOD, 0)))
		if got > 0:
			sim.alter(t, FOOD, -got)
			a.inv[FOOD] = int(a.inv.get(FOOD, 0)) + got
	a.job = null
	_end_job(a)


## WildAnimal.end_job: fed, maybe offspring; digest; look for the next meal.
func _end_job(a: Dictionary) -> void:
	a.health += HEALTH_FED
	if a.can_reproduce and a.health >= HEALTH_TO_REPRODUCE and _room_for_offspring(a):
		add(a.type, a.cell, true, rng.randi_range(0, 2) > 0)  # next_clone_can_reproduce: 2/3
		a.inv.erase(FOOD)  # reproduce: the consumed resources are used up
		a.health = HEALTH_INIT
	_digest(a)
	a.state = "idle"
	sim.add_call(search_job.bind(a), sim.WAIT_TICKS)


## The animal's production line: food -> meat (digest_when_full: also with meat full).
func _digest(a: Dictionary) -> void:
	if a.digesting or a.get("removed", false):
		return
	var sp := species(a)
	for r in sp.consumes:
		if int(a.inv.get(r, 0)) < int(sp.consumes[r]):
			return
	var limit: int = int(sim.world.units[a.type].limit)
	for r in sp.produces:
		if int(a.inv.get(r, 0)) >= limit and not sp.digest_when_full:
			return
	for r in sp.consumes:
		a.inv[r] = int(a.inv[r]) - int(sp.consumes[r])
	a.digesting = true
	var ticks := roundi(float(sp.time) * sim.TICKS_PER_SECOND)
	a.digest_ends = sim.tick + ticks
	sim.add_call(_digested.bind(a), ticks)


func _digested(a: Dictionary) -> void:
	a.digesting = false
	if a.get("removed", false):
		return
	var sp := species(a)
	var limit: int = int(sim.world.units[a.type].limit)
	for r in sp.produces:
		a.inv[r] = mini(int(a.inv.get(r, 0)) + int(sp.produces[r]), limit)
	_digest(a)


## _has_room_for_offspring: the island's trees / 15, this species' share of it.
var _island_trees := [-1, {}]  # [sim.change_id, island -> trees]


## The trees of every island, counted again only when buildings or trees change (an
## animal asked this of all 5000 trees each time it had eaten).
func _trees_per_island() -> Dictionary:
	if int(_island_trees[0]) != sim.change_id:
		var count := {}
		for b in sim.of_kind("tree"):
			var island := int(sim.island_of.get(b.origin, -1))
			count[island] = int(count.get(island, 0)) + 1
		_island_trees = [sim.change_id, count]
	return _island_trees[1]


func _room_for_offspring(a: Dictionary) -> bool:
	var island := int(sim.island_of.get(a.cell, -1))
	var trees := int(_trees_per_island().get(island, 0))
	var limit := trees / TREES_PER_ANIMAL
	for s in SPECIES_SHARE:
		if s[0] == a.type:
			limit = maxi(1, limit * int(s[1]) / 100)
	var same := 0
	for o in list:
		if o.type == a.type and int(sim.island_of.get(o.cell, -1)) == island:
			same += 1
	return same < limit


## handle_no_possible_job: hungry animals lose health; walk somewhere near and look there.
func _no_job(a: Dictionary) -> void:
	if _needs_food(a):
		a.health -= HEALTH_HUNGRY
		if a.health <= 0:
			_die(a)
			return
	var target = _random_location(a)
	if target != null:
		a.state = "no_job_walking_randomly"
		sim._walk(a, target, "move", search_job.bind(a))
	else:
		a.state = "no_job_waiting"
		sim.add_call(_no_job.bind(a), NO_LOCATION_WAIT)


## Unit.get_random_location: a few random spots within range that can be reached.
func _random_location(a: Dictionary):
	var range2 := WALKING_RANGE * WALKING_RANGE
	for i in range2 / 2:
		var dx := rng.randi_range(1, WALKING_RANGE)
		var dy := rng.randi_range(0, int(sqrt(range2 - dx * dx)))
		if (dx + dy) % 2 == 0:
			var t := dx
			dx = dy
			dy = t
		if dx % 2 == 0:
			dy = -dy
		if dy % 2 == 0:
			dx = -dx
		var target: Vector2i = a.cell + Vector2i(dx, dy)
		if not sim.walkable.call(target):
			continue
		var path: Array = sim.find_path(WALKER, {"kind": "tree", "origin": a.cell},
				{"kind": "tree", "origin": target}, LONGEST_WAY)
		if not path.is_empty():
			return path
	return null


# --- the hunter (HunterCollector) ---------------------------------------------------------

## A job: an animal with meat within the tent's radius, not already being hunted.
func hunter_search(u: Dictionary) -> void:
	if u.get("removed", false):
		return
	var home: Dictionary = u.home
	if MEAT in sim.needed(home):
		var r: int = int(sim.data(home).radius)
		var best = null
		var near := []
		var island: int = sim.island_of.get(home.origin, -1)  # home_building.island.wild_animals
		for a in list:
			if sim.island_of.get(a.cell, -1) != island:
				continue
			if a.hunter != null or a.state == "waiting_for_herder" or int(a.inv.get(MEAT, 0)) <= 0:
				continue
			var d2: int = sim.rect_distance2(home.origin, sim.size_of(home), a.cell)
			if d2 <= r * r:
				near.append([d2, int(a.id), a])
		near.sort_custom(func(p, q): return p[0] < q[0] or (p[0] == q[0] and p[1] < q[1]))
		for e in near:  # get_best_possible_job: the nearest it can walk to
			if not sim.find_path(u, home, {"kind": "tree", "origin": e[2].cell}).is_empty():
				best = e[2]
				break
		if best != null:
			var n := mini(int(best.inv[MEAT]), mini(sim.free_space(home, MEAT), int(sim._unit_data(u).limit)))
			u.job = {"target": best, "res": {MEAT: n}}
			best.hunter = u  # AnimalCollector.stop_animal: it stops after its meal
			u.state = "waiting_for_animal_to_stop"
			return
	sim.schedule_search(u, sim.WAIT_TICKS)


## pickup_animal: the animal stopped; walk to it.
func _hunter_pickup(u: Dictionary) -> void:
	var a: Dictionary = u.job.target
	var path: Array = sim.find_path(u, u.home, {"kind": "tree", "origin": a.cell})
	if path.is_empty():  # unreachable now: let it go
		a.hunter = null
		a.state = "idle"
		sim.add_call(search_job.bind(a), 1)
		u.job = null
		sim.schedule_search(u, sim.WAIT_TICKS)
		return
	u.job.path = path
	u.visible = true
	sim._walk(u, path, "move", _hunter_work.bind(u))


func _hunter_work(u: Dictionary) -> void:
	u.action = "work"
	sim.add_call(_hunter_kill.bind(u), sim.WORK_DURATION)


## finish_working + get_animal: take the meat, the animal dies, carry it home.
func _hunter_kill(u: Dictionary) -> void:
	if u.job == null or u.get("removed", false):
		return
	var a: Dictionary = u.job.target
	var got := 0
	if not a.get("removed", false):
		got = mini(int(u.job.res[MEAT]), int(a.inv.get(MEAT, 0)))
		a.inv[MEAT] = int(a.inv.get(MEAT, 0)) - got
		a.hunter = null
		_die(a)
	u.inv[MEAT] = got
	var back: Array = u.job.path.duplicate()
	back.reverse()
	var carry := "move_full_rabbit" if a.type == "Rabbit" else "move_full"
	sim._walk(u, back, carry if got > 0 else "move", sim._reached_home.bind(u))


## The animal died before the hunter got there (old age, hunger): look again.
func _hunter_lost_target(u: Dictionary) -> void:
	sim._cancel(u)


# --- saving --------------------------------------------------------------------------------

func save_state() -> Array:
	return list.map(func(a): return {"id": a.id, "type": a.type, "set": a.set,
		"cell": [a.cell.x, a.cell.y], "inv": a.inv, "health": a.health,
		"can_reproduce": a.can_reproduce, "dies_in": int(a.get("dies_at", -1)) - sim.tick
			if a.has("dies_at") else -1})


## Animals come back where they were (as UH reloads them), looking for food.
func load_state(saved: Array) -> void:
	for d in saved:
		sim.next_unit = maxi(sim.next_unit, int(d.id))
		var unit: Dictionary = sim.world.units[d.type]
		var v := float(unit.velocity)
		var a := {"id": int(d.id), "type": d.type, "set": d.set, "cell": Vector2i(int(d.cell[0]), int(d.cell[1])),
			"seg": null, "facing": 0, "action": "idle", "visible": true, "inv": {}, "job": null,
			"health": int(d.health), "can_reproduce": bool(d.can_reproduce), "hunter": null,
			"state": "idle", "ticks": [roundi(v), roundi(v * sqrt(2))], "digesting": false, "animal": true, "incoming": []}
		for r in d.inv:
			a.inv[r] = int(d.inv[r])
		list.append(a)
		sim.unit_added.emit(a)
		if int(d.dies_in) != -1:  # (0 or less: it was to die on the tick of the save)
			var dies_in := maxi(1, int(d.dies_in))
			a.dies_at = sim.tick + dies_in
			sim.add_call(_die.bind(a), dies_in)
		_digest(a)
		sim.add_call(search_job.bind(a), 1 + rng.randi_range(0, sim.WAIT_TICKS))
