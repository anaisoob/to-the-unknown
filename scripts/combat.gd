extends RefCounted
## Combat at sea, as in our fork: horizons/world/units/weapon.py (cannons, where a ball
## falls, what it hits), weaponholder.py (MovingWeaponHolder: sail up to the target, fire,
## follow it), fightingship.py (broadsides), component/healthcomponent.py,
## component/stancecomponent.py (HoldGroundStance, NoneStance) and the health parts of
## units/ship.py (slower when damaged, repairs at a warehouse of the owner, sinking).
## The pirate's ships are kept here (pirates), the player's in sim.ships.

signal flight_over(ship: Dictionary)  # it takes up the way it was on before it fled
signal fired(ship: Dictionary, dest: Vector2, side: String)   # a broadside: smoke, animation
signal impact(position: Vector2, hit)                           # a ball fell (hit: the unit it hit or null)
signal damaged(ship: Dictionary)                                # health changed (bar)
signal sunk(ship: Dictionary)                                   # destroyed: it goes under
signal pirate_added(ship: Dictionary)
signal building_hit(b: Dictionary)                              # health bar for a while
signal shot_down(b: Dictionary)                                 # the view puts rubble there
signal battery_fired(b: Dictionary, dest: Vector2)              # smoke on the warehouse
signal shot(origin: Vector2)                                    # a cannon fired (its sound)
signal tower_fired(b: Dictionary, dest: Vector2)                # smoke on the tower (port addition)

const TPS := 16                    # GAME_SPEED.TICKS_PER_SECOND
const CANNON := "40"               # WEAPONS.CANNON = RES.CANNON
const DEFAULT_WEAPONS := 7         # WEAPONS.DEFAULT_FIGHTING_SHIP_WEAPONS_NUM
const MAX_WEAPONS := 30            # WeaponHolder.total_number_of_weapons
const SPLASH_SHARE := 0.3          # weapon.py: what the units near the one hit take
const NEAR_MISS := 4               # a ship this near a falling ball knows it is shot at
const FAN := PI / 12               # a broadside's balls within 15 degrees (our change, see fire_all_weapons)
const SPREAD := 0.25               # tiles a ball may fall off per tile of distance
const ENGAGE_RANGE := 9            # MovingWeaponHolder: sail this near before the first shot
const ENGAGE_MARGIN := 10           # a ship target this far past the guns' reach: engage anew
const PURSUIT_CHECK := 2           # seconds between looks at a target that sails away
const PURSUIT_DRIFT := 3           # tiles it may move before a new course is set
const SLOWEST_SPEED := 0.5         # ship.py: speed with no health left
const REPAIR_INTERVAL := 2
const REPAIR_SHARE := 0.02
const REPAIR_AFTER := 10
const PIRATE_REPAIR_SHARE := 0.01
const ATTACK_MESSAGE_INTERVAL := 60  # Ship._tell_owner_attacked
# ship.py: a ship that does not fight flees from the nearest hostile warship within
# FLEE_SIGHT when a ball hits it or falls near it (see Ship.under_fire)
const FLEE_SIGHT := 25
const FLEE_DISTANCE := 25
const FLEE_CHECK := 2
const FLEE_CALM := 30
const FLEE_SAFE := 25
const FLEE_WAREHOUSE_RANGE := 40
const FLEE_LOOKOUT := 20           # FleeStance.lookout_distance
const STANCE_NAMES := ["aggressive", "hold_ground", "none", "flee"]  # stancewidget.xml order
# buildings (building.py, battery.py)
const BUILDING_REPAIR_INTERVAL := 2
const BUILDING_REPAIR_SHARE := 0.01
const BUILDING_REPAIR_AFTER := 15
const SHELLING_MESSAGE_INTERVAL := 60
const BATTERY_CANNONS := 2
const BATTERY_RANGE := 12
const SILENT_BELOW := 0.3
# Our addition: ships that are no warships (trade routes, the AI's traders, the free
# trader) steer clear of a fight that is not at their start or goal, and wait before it
# when there is no way round.
const FIGHT_SECONDS := 15          # a place where a ball fell is a fight so long
const FIGHT_RADIUS := 7            # tiles around it they keep out of
const FIGHT_DETOUR := 2            # a way round at most so many times the way left (+ FIGHT_RADIUS * 4)
const FIGHT_WAIT_NEAR := 2         # tiles before a fight with no way round where they wait
# stances (stancecomponent.py): [stance_radius, move_range]
const STANCES := {"hold_ground": [5, 15], "aggressive": [15, 25]}

var sim:  # held weakly: the simulation owns this (no reference cycle)
	get:
		return _sim.get_ref()
var _sim: WeakRef
var rng := RandomNumberGenerator.new()  # where the balls fall (own stream)
var pirates: Array = []                 # the pirate's ships
var balls: Array = []                   # balls in the air: {"at", "dest", "damage", "weapon", "owner", "id", "from", "fired"}
var next_ball := 0
var last_shelling_message := {}        # Settlement._last_shelling_message: settlement id -> tick
var fights: Array = []                  # [centre, until tick]: where balls fell lately (not saved)


func _init(simulation, seed: int) -> void:
	_sim = weakref(simulation)
	rng.seed = seed + 61


# --- ships with health and weapons ---------------------------------------------------

## Called for every new ship: health (HealthComponent), the default cannons of a warship,
## its stance.
func init_ship(ship: Dictionary, owner: String) -> void:
	var data: Dictionary = sim.ship_data(ship)
	ship.owner = owner
	if data.get("maxhealth") != null:
		ship.health = float(data.maxhealth)
	if data.get("fighting", false):
		ship.weapons = []  # one cannon each: the tick it is ready again
		for i in DEFAULT_WEAPONS:
			ship.weapons.append(0)
		ship.stance = "none" if owner == "pirate" else "hold_ground"
		ship.stance_state = "idle"
		ship.return_position = ship.cell
		_schedule_stance(ship, 2)


func is_warship(ship: Dictionary) -> bool:
	return ship.has("weapons")


## Every ship that can be shot at: the player's and the pirate's (the trader's have no health).
var _warships := []
var _warships_tick := -1


## The warships of this tick, in the order of all_ships (the guns look every second).
func warships_now() -> Array:
	if _warships_tick != sim.tick:
		_warships_tick = sim.tick
		_warships = all_ships().filter(is_warship)
	return _warships


func all_ships() -> Array:
	var out: Array = []
	for s in sim.ships:
		if s.has("health"):
			out.append(s)
	out.append_array(pirates)
	return out


func pos(ship: Dictionary) -> Vector2:
	return Vector2(sim.ship_cell(ship))


## Diplomacy.are_enemies (sim: the pirate is at war with everybody).
func enemies(a: String, b: String) -> bool:
	return sim.are_enemies(a, b)


## World.get_health_instances
func health_instances(at: Vector2, radius: float) -> Array:
	return all_ships().filter(func(s): return pos(s).distance_to(at) <= radius)


func min_range(ship: Dictionary) -> int:
	return int(sim.world.weapons[CANNON].min_range) if not ship.get("weapons", []).is_empty() else 0


func max_range(ship: Dictionary) -> int:
	return int(sim.world.weapons[CANNON].max_range) if not ship.get("weapons", []).is_empty() else 0


func fireable(ship: Dictionary) -> int:
	var n := 0
	for ready in ship.get("weapons", []):
		if int(ready) <= sim.tick:
			n += 1
	return n


## Ship.get_unit_velocity: a damaged ship sails slower.
func update_speed(ship: Dictionary) -> void:
	var v: float = float(sim.ship_data(ship).velocity)
	var straight := int(v)
	var diagonal := py_round(v * 17 / 12)
	var share := health_share(ship)
	if share < 1.0:
		var speed := SLOWEST_SPEED + (1 - SLOWEST_SPEED) * share
		straight = py_round(straight / speed)
		diagonal = py_round(diagonal / speed)
	ship.ticks = [straight, diagonal]


func health_share(ship: Dictionary) -> float:
	if not ship.has("health"):
		return 1.0
	return float(ship.health) / float(sim.ship_data(ship).maxhealth)


## Python's round: halves go to the even number.
static func py_round(x: float) -> int:
	var f := floorf(x)
	if is_equal_approx(x - f, 0.5):
		return int(f) if int(f) % 2 == 0 else int(f) + 1
	return roundi(x)


## WeaponHolder.equip_from_inventory: a cannon from the hold onto the deck.
func equip(ship: Dictionary) -> bool:
	if int(ship.inv.get(CANNON, 0)) <= 0 or ship.weapons.size() >= MAX_WEAPONS:
		return false
	ship.inv[CANNON] = int(ship.inv[CANNON]) - 1
	if int(ship.inv[CANNON]) == 0:
		ship.inv.erase(CANNON)
	ship.weapons.append(0)
	sim.inventory_changed.emit()
	return true


## unequip_to_inventory: one back into the hold, if there is room for it.
func unequip(ship: Dictionary) -> bool:
	if ship.weapons.is_empty():
		return false
	if sim.ship_free_for(ship, CANNON) <= 0:
		return false
	ship.weapons.pop_back()
	ship.inv[CANNON] = int(ship.inv.get(CANNON, 0)) + 1
	sim.inventory_changed.emit()
	return true


# --- the pirate's ships ----------------------------------------------------------------

func add_pirate(cell: Vector2i, id := -1, name := "") -> Dictionary:
	if name == "":  # PirateShipNameComponent
		var names: Array = sim.world.pirate_ship_names.filter(func(n): return not n in sim.names_used)
		if names.is_empty():
			names = sim.world.pirate_ship_names
		name = names[rng.randi_range(0, names.size() - 1)] if not names.is_empty() else "Pirate"
	var ship: Dictionary = sim.add_ship(cell, {}, id, sim.world.ship_units.PIRATE_SHIP, "PIRATE_SHIP", name)
	ship.look = rng.randi_range(0, sim.world.ship_units.PIRATE_SHIP.looks.size())
	init_ship(ship, "pirate")
	pirates.append(ship)
	pirate_added.emit(ship)
	return ship


# --- attacking (WeaponHolder, MovingWeaponHolder) -------------------------------------

## The player orders an attack (user_attack): the stance knows it.
func user_attack(ship: Dictionary, target: Dictionary) -> void:
	attack(ship, target)
	ship.stance_state = "user_attack"


## The player orders a move (FightingShip.go): the attack ends.
func user_move(ship: Dictionary, cell: Vector2i) -> bool:
	_end_flight(ship, false)  # Ship.go: the player knows better
	if sim.routes.enabled(ship):
		sim.routes.disable(ship)  # direct commands overwrite automated ones
	if is_warship(ship):
		stop_attack(ship)
		ship.stance_state = "user_move"
	if sim.move_ship(ship, cell):
		return true
	# CommandableComponent.go: else the nearest reachable tile within 1, 2, 3, 4 tiles; the
	# port's: first one clear of the other ships (every tile within 1 of a lying ship is
	# beside it: the ship ended there, one drawn over the other), then any
	for clear in [true, false]:
		for r in range(1, 5):
			var radius := float(r)
			var near := func(p: Vector2i) -> bool:
				return Vector2(p - cell).length() <= radius and not (clear and sim.traffic.is_crowded(p, ship))
			# (with no such sea tile there it is not searched for)
			if sim.move_ship_to(ship, near, Callable(), sim.circle_bound(Vector2(cell), radius)):
				return true
	return false


## MovingWeaponHolder.set_stance: the new stance goes on from the state of the old one.
func set_stance(ship: Dictionary, stance: String) -> void:
	if is_warship(ship) and stance in STANCE_NAMES:
		ship.stance = stance


func attack(ship: Dictionary, target: Dictionary) -> void:
	var building := not target.has("ticks")  # AttackingTool: a building with health too
	if int(ship.get("attack_target", -1)) == int(target.id) and bool(ship.get("attack_building", false)) == building:
		return  # already its target
	ship.engaged = false
	ship.attack_target = int(target.id)  # an id: two ships fighting must not hold each other
	if building:
		ship.attack_building = true
	else:
		ship.erase("attack_building")
	try_attack_target(ship)


func stop_attack(ship: Dictionary) -> void:
	ship.engaged = false
	ship.erase("attack_target")
	ship.erase("attack_building")
	ship.erase("chased_from")
	ship.try_id = int(ship.get("try_id", 0)) + 1  # its pending attack calls end


func is_attacking(ship: Dictionary) -> bool:
	return ship.has("attack_target")


## The ship it attacks (null: none, or it is gone).
func target_of(ship: Dictionary):
	var id := int(ship.get("attack_target", -1))
	if id < 0:
		return null
	if ship.get("attack_building", false):
		for b in sim.buildings:
			if int(b.id) == id:
				return b
		return null
	for s in all_ships():
		if int(s.id) == id:
			return s
	return null


func _alive(ship) -> bool:
	return ship is Dictionary and not ship.get("removed", false) and not ship.get("shot_down", false)


## Where a target is: a ship's tile, a building's middle (Rect.center).
func _tpos(t: Dictionary) -> Vector2:
	if t.has("ticks"):
		return pos(t)
	var s: Vector2i = sim.size_of(t)
	return Vector2((2 * t.origin.x + s.x - 1) / 2.0, (2 * t.origin.y + s.y - 1) / 2.0)


func _schedule_try(ship: Dictionary, ticks: int) -> void:
	ship.try_id = int(ship.get("try_id", 0)) + 1
	var id: int = ship.try_id
	sim.add_call(func():
		if ship.try_id == id and not ship.get("removed", false):
			try_attack_target(ship), ticks)


func _engage_range(ship: Dictionary) -> int:
	if ship.get("engaged", false):
		return max_range(ship)
	return mini(max_range(ship), maxi(min_range(ship), ENGAGE_RANGE))


func _distance(ship: Dictionary, target: Dictionary) -> float:
	if not target.has("ticks"):
		return _distance_to(target, pos(ship))  # to the building's nearest tile
	return pos(ship).distance_to(pos(target))


func attack_in_range(ship: Dictionary) -> bool:
	var t = target_of(ship)
	if not _alive(t):
		return false
	var d := _distance(ship, t)
	return min_range(ship) <= d and d <= max_range(ship)


func attack_in_engage_range(ship: Dictionary) -> bool:
	var t = target_of(ship)
	if not _alive(t):
		return false
	var d := _distance(ship, t)
	var in_range := min_range(ship) <= d and d <= _engage_range(ship)
	if not in_range and d > max_range(ship) + (ENGAGE_MARGIN if t.has("ticks") else 0):
		ship.engaged = false  # it got away: approach it again
	# (a ship fired at stays engaged while it is just out of reach: a fleeing one is fired at
	# from as far as the guns reach, as it fires back from there; else a chaser sails into its
	# balls without firing. Far off, the next approach is a close one again.)
	return in_range


## MovingWeaponHolder.try_attack_target: sail into range, or stop and fire.
func try_attack_target(ship: Dictionary) -> void:
	var t = target_of(ship)
	if t == null or not _alive(t):
		if ship.has("attack_target"):
			stop_attack(ship)  # the target is gone
		return
	if not attack_in_engage_range(ship):
		var c := _tpos(t)
		var lo := float(min_range(ship))
		var hi := float(_engage_range(ship))
		ship.chased_from = c
		# (a building: within hi of its rect, so within hi + half its diagonal of its middle)
		var reach := hi if t.has("ticks") else hi + Vector2(sim.size_of(t)).length() / 2.0
		var moved: bool = sim.move_ship_to(ship, func(p: Vector2i):
				var d := Vector2(p).distance_to(c) if t.has("ticks") else _distance_to(t, Vector2(p))
				return lo <= d and d <= hi, func(): try_attack_target(ship), sim.circle_bound(c, reach))
		if not moved:
			_engage_from_here(ship)
			return
		ship.step_check = "attack"  # if the target passes near, attack (see on_step)
		ship.pursuit_id = int(ship.get("pursuit_id", 0)) + 1
		var pid: int = ship.pursuit_id
		sim.add_call(func(): _check_pursuit(ship, pid), TPS * PURSUIT_CHECK)
		return
	if ship.seg != null or ship.action == "move":
		if fireable(ship) > 0:
			sim.stop_ship(ship)  # stop to shoot
	var dest: Vector2 = aim_at(ship, t)
	var before := fireable(ship)
	var fired := fire_all_weapons(ship, dest)
	if fired > 0:
		ship.engaged = true
	var move_closer := false
	if fired == 0 and before != 0:
		# nothing fired though it could: it lies in the dead range, move closer
		move_closer = _distance(ship, t) < min_range(ship) or _distance(ship, t) > max_range(ship)
	if move_closer:
		var c2 := _tpos(t)
		var r := float(min_range(ship))
		sim.move_ship_to(ship, func(p: Vector2i): return absf(Vector2(p).distance_to(c2) - r) <= 0.5,
				func(): try_attack_target(ship), sim.circle_bound(c2, r + 0.5))
	else:
		_schedule_try(ship, TPS)


## add_conditional_callback(attack_in_engage_range, try_attack_target): on every tile of
## the approach (sim._walk_step). True if it took over.
func on_step(ship: Dictionary) -> bool:
	if attack_in_engage_range(ship):
		try_attack_target(ship)
		return true
	return false


func _engage_from_here(ship: Dictionary) -> void:
	if attack_in_range(ship):
		ship.engaged = true
		_schedule_try(ship, TPS)
	else:
		stop_attack(ship)


func _check_pursuit(ship: Dictionary, pid: int) -> void:
	if ship.get("pursuit_id", 0) != pid or ship.get("removed", false):
		return
	var t = target_of(ship)
	if not _alive(t) or ship.get("chased_from") == null or (ship.seg == null and ship.action != "move"):
		return
	if attack_in_engage_range(ship):
		return
	if _tpos(t).distance_to(ship.chased_from) > PURSUIT_DRIFT:
		try_attack_target(ship)
	else:
		sim.add_call(func(): _check_pursuit(ship, pid), TPS * PURSUIT_CHECK)


## Where to aim at a target: a sailing ship where it will be when the balls land (our
## addition, for every shooter alike: a ball aimed at where a ship was falls behind it, so a
## ship sailing away was hardly ever hit, while one sailing towards the shooter was).
func aim_at(ship: Dictionary, t: Dictionary) -> Vector2:
	var at := _tpos(t)
	var seg = t.get("seg")
	if not t.has("ticks") or seg == null or int(t.get("hold_until", 0)) > sim.tick:
		return at
	var w: Dictionary = sim.world.weapons[CANNON]
	var flight := TPS * pos(ship).distance_to(at) / float(w.speed)  # ticks
	var step := Vector2(seg[1] - seg[0]) / maxf(1.0, float(seg[3]))  # tiles a tick
	var led := at + step * flight
	var here := pos(ship)
	var d := here.distance_to(led)
	if d > max_range(ship) or d < min_range(ship):  # out of reach led: as far as the guns
		var r := clampf(d, float(min_range(ship)), float(max_range(ship)))  # reach that way
		led = here + (led - here).normalized() * r if d > 0.0 else at
	return led


## WeaponHolder.fire_all_weapons with rotated=True (FightingShip): the balls of a
## broadside are aimed at points turned pi/60 apart around the ship, but (our change) the
## whole broadside within FAN: in UH 14 cannons fanned over 42 degrees and the outer balls
## fell far off the target, so more cannons hardly hit more. Returns how many fired.
func fire_all_weapons(ship: Dictionary, dest: Vector2) -> int:
	var n := fireable(ship)
	if n == 0:
		return 0
	var here := pos(ship)
	var d := here.distance_to(dest)
	if d < min_range(ship) or d > max_range(ship):
		return 0
	var x := here.x
	var y := here.y
	var turn := minf(PI / 60, FAN / maxf(1.0, float(n)))
	var angle := turn * (-n / 2.0)
	var c := cos(angle)
	var s := sin(angle)
	var dx := dest.x
	var dy := dest.y
	dx = (dx - x) * c - (dy - y) * s + x
	dy = (dx - x) * s + (dy - y) * c + y  # (UH uses the new x here too)
	c = cos(turn)
	s = sin(turn)
	var fired := 0
	for i in ship.weapons.size():
		if int(ship.weapons[i]) > sim.tick:
			continue
		if _fire(ship, i, Vector2(dx, dy)):
			fired += 1
		dx = (dx - x) * c - (dy - y) * s + x
		dy = (dx - x) * s + (dy - y) * c + y
	if fired > 0:
		_act_attack(ship, dest)
	return fired


## Weapon.fire: the ball falls somewhere around the point aimed at.
func _fire(ship: Dictionary, i: int, dest: Vector2) -> bool:
	var w: Dictionary = sim.world.weapons[CANNON]
	if not _launch(pos(ship), dest, int(w.min_range), int(w.max_range), ship.owner):
		return false
	ship.weapons[i] = sim.tick + int(TPS * float(w.cooldown))
	return true


## Weapon.fire from origin: in range, the ball flies and falls somewhere around dest.
func _launch(origin: Vector2, dest: Vector2, lo: int, hi: int, owner: String) -> bool:
	var w: Dictionary = sim.world.weapons[CANNON]
	var distance := py_round(origin.distance_to(dest))
	if distance < lo or distance > hi:
		return false
	if w.type == "ranged":
		var radius := SPREAD * distance * sqrt(rng.randf())
		var a := TAU * rng.randf()
		dest = Vector2(py_round(dest.x + radius * cos(a)), py_round(dest.y + radius * sin(a)))
	var ticks := int(TPS * distance / float(w.speed))
	next_ball += 1
	var ball := {"id": next_ball, "at": sim.tick + maxi(ticks, 1), "dest": dest,
		"damage": float(w.damage), "owner": owner,
		"from": origin, "fired": sim.tick}  # from, fired: only for the view (its flight)
	balls.append(ball)
	_schedule_ball(ball)
	shot.emit(origin)  # Weapon._play_shot
	return true


func _schedule_ball(ball: Dictionary) -> void:
	sim.add_call(func():
		sim.erase_same(balls, ball)
		on_impact(ball.dest, float(ball.damage), str(ball.owner)), int(ball.at) - sim.tick)


## FightingShip.act_attack: it waits 2 s and turns its side to the target.
func _act_attack(ship: Dictionary, dest: Vector2) -> void:
	ship.hold_until = sim.tick + TPS * 2
	var here := pos(ship)
	var facing := Vector2(cos(deg_to_rad(float(ship.facing))), -sin(deg_to_rad(float(ship.facing))))
	var x3 := here.x + facing.x
	var y3 := here.y + facing.y
	var side_v := (dest.x - here.x) * (y3 - here.y) - (dest.y - here.y) * (x3 - here.x)
	var to := Vector2.ZERO
	var side := "right"
	if side_v > 0:
		to = Vector2(here.y - dest.y, dest.x - here.x)
		side = "left"
	else:
		to = Vector2(dest.y - here.y, here.x - dest.x)
	if to != Vector2.ZERO:
		ship.facing = posmod(roundi(rad_to_deg(atan2(-to.y, to.x))), 360)
	fired.emit(ship, dest, side)


## Weapon.on_impact: the unit nearest to where the ball fell takes the whole damage, the
## others within the attack radius SPLASH_SHARE of it; ships near it are shot at.
func on_impact(at: Vector2, damage: float, owner: String) -> void:
	var radius := float(sim.world.weapons[CANNON].radius)
	var units := health_instances(at, radius)
	units.append_array(_buildings_hit(at, radius, owner))
	units.sort_custom(func(a, b):
		var da := _distance_to(a, at)
		var db := _distance_to(b, at)
		return da < db or (da == db and int(a.id) < int(b.id)))
	impact.emit(at, units[0] if not units.is_empty() else null)
	_note_fight(at)
	for i in units.size():
		if units[i].has("ticks"):
			deal_damage(units[i], damage * (1.0 if i == 0 else SPLASH_SHARE))
		else:
			damage_building(units[i], damage * (1.0 if i == 0 else SPLASH_SHARE))
	# ships hit, or near where it fell, may flee; our change: only from an enemy's ball
	# (the fork also scared them with their own battery's balls); "" = a ball of an old save
	for ship in all_ships():
		if not ship.get("removed", false) and pos(ship).distance_to(at) <= NEAR_MISS \
				and (owner == "" or enemies(owner, ship.get("owner", ""))):
			under_fire(ship)


## A ship's or a building's distance to a point (Rect.distance: 0 inside it).
func _distance_to(u: Dictionary, at: Vector2) -> float:
	if u.has("ticks"):
		return pos(u).distance_to(at)
	var s: Vector2i = sim.size_of(u)
	var dx := maxf(maxf(u.origin.x - at.x, 0.0), at.x - (u.origin.x + s.x - 1))
	var dy := maxf(maxf(u.origin.y - at.y, 0.0), at.y - (u.origin.y + s.y - 1))
	return sqrt(dx * dx + dy * dy)


## BasicBuilding.takes_cannon_fire: not nature, roads, ruins and squares, only with health.
func takes_cannon_fire(b: Dictionary) -> bool:
	var d: Dictionary = sim.data(b)
	return d.get("shootable", false) and not d.get("walkable", false) and d.get("maxhealth") != null \
			and not b.get("removed", false)


## Weapon._buildings_hit: within radius of where the ball fell, of players at war with the
## shooter.
func _buildings_hit(at: Vector2, radius: float, owner: String) -> Array:
	var out := []
	for b in sim._buildings_near(Rect2i(Vector2i(at.floor()), Vector2i.ONE), ceili(radius) + 1):
		if not takes_cannon_fire(b) or not enemies(owner, sim.building_owner(b)):
			continue
		for c in sim.cells_of(b):
			if Vector2(c).distance_to(at) <= radius:
				out.append(b)
				break
	out.sort_custom(func(a, b): return int(a.id) < int(b.id))
	return out


func building_health_share(b: Dictionary) -> float:
	var m: float = sim.max_health(b)
	return 1.0 if m <= 0.0 else float(b.get("health", m)) / m


## HealthComponent.deal_damage on a building: never below the floor (the warehouse).
func damage_building(b: Dictionary, damage: float) -> void:
	if b.get("removed", false) or b.get("shot_down", false):
		return
	var max_health: float = sim.max_health(b)
	var floor_health := float(sim.data(b).get("health_floor", 0))
	b.health = maxf(float(b.get("health", max_health)) - damage, floor_health)
	b.last_hit = sim.tick
	if b.health <= 0:
		_shot_down(b)
		return
	_tell_owner(b, "BUILDING_SHELLED")
	building_hit.emit(b)
	if not b.get("repairing", false):
		b.repairing = true
		sim.add_call(func(): _building_repair_tick(b), TPS * BUILDING_REPAIR_INTERVAL)


## A damaged building in a loaded game: it counts as just hit and mends afterwards.
func resume_repairs(b: Dictionary) -> void:
	b.last_hit = sim.tick
	b.repairing = true
	sim.add_call(func(): _building_repair_tick(b), TPS * BUILDING_REPAIR_INTERVAL)


func _building_repair_tick(b: Dictionary) -> void:
	if b.get("removed", false):
		return
	var max_health: float = sim.max_health(b)
	if float(b.health) >= max_health:
		b.repairing = false
		return
	sim.add_call(func(): _building_repair_tick(b), TPS * BUILDING_REPAIR_INTERVAL)
	if sim.tick - int(b.get("last_hit", -100000)) < TPS * BUILDING_REPAIR_AFTER:
		return  # still under fire
	b.health = minf(max_health, float(b.health) + max_health * BUILDING_REPAIR_SHARE)
	building_hit.emit(b)


## BasicBuilding.shot_down: the building goes, rubble lies where it stood (the view).
func _shot_down(b: Dictionary) -> void:
	b.shot_down = true
	_tell_owner(b, "BUILDING_SHOT_DOWN", true)
	sim.add_call(func():
		if not b.get("removed", false):
			shot_down.emit(b), 1)


## BasicBuilding._tell_owner: the local player; hits once per SHELLING_MESSAGE_INTERVAL
## seconds and settlement.
func _tell_owner(b: Dictionary, id: String, force := false) -> void:
	var st = sim.settlement_of(b)
	if st == null or st.owner != sim.me:
		return
	var last = last_shelling_message.get(int(st.id))
	if not force and last != null and sim.tick - int(last) < TPS * SHELLING_MESSAGE_INTERVAL:
		return
	last_shelling_message[int(st.id)] = sim.tick
	sim.notify(id, b.origin, {"settlement": st.name})


# --- the warehouse's cannons (battery.py) -------------------------------------------------

## Battery.init_battery: two cannons (0..RANGE tiles), a look every second.
func init_battery(b: Dictionary) -> void:
	b.battery = [0, 0]
	b.battery_was_silent = building_health_share(b) < SILENT_BELOW
	_battery_loop(b)


func _battery_loop(b: Dictionary) -> void:
	sim.add_call(func():
		if not b.get("removed", false):
			_battery_tick(b)
			_battery_loop(b), TPS)


func _battery_center(b: Dictionary) -> Vector2:
	var s: Vector2i = sim.size_of(b)
	return Vector2(b.origin.x + (s.x - 1) / 2, b.origin.y + (s.y - 1) / 2)


func _is_battery_target(ship: Dictionary, owner: String) -> bool:
	return is_warship(ship) and ship.has("health") and enemies(owner, ship.owner) and not ship.get("removed", false)


func _battery_tick(b: Dictionary) -> void:
	var silent := building_health_share(b) < SILENT_BELOW
	if silent and not b.battery_was_silent:
		_tell_owner(b, "WAREHOUSE_SILENCED", true)
	b.battery_was_silent = silent
	if silent:
		b.erase("battery_target")
		return
	var ready := []
	for i in b.battery.size():
		if int(b.battery[i]) <= sim.tick:
			ready.append(i)
	if ready.is_empty():
		return
	var centre := _battery_center(b)
	var owner: String = sim.building_owner(b)
	var target = null
	var tid := int(b.get("battery_target", -1))
	for s in (warships_now() if tid >= 0 else []):
		if int(s.id) == tid:
			target = s
	if target == null or pos(target).distance_to(centre) > BATTERY_RANGE or not _is_battery_target(target, owner):
		target = null
		for s in warships_now():
			if _is_battery_target(s, owner) and pos(s).distance_to(centre) <= BATTERY_RANGE and (target == null
					or pos(s).distance_to(centre) < pos(target).distance_to(centre)
					or (pos(s).distance_to(centre) == pos(target).distance_to(centre) and int(s.id) < int(target.id))):
				target = s
		b.battery_target = int(target.id) if target != null else -1
	if target == null:
		return
	var dest := pos(target)
	var cooldown := int(TPS * float(sim.world.weapons[CANNON].cooldown))
	for i in ready:
		if _launch(centre, dest, 0, BATTERY_RANGE, owner):
			b.battery[i] = sim.tick + cooldown
	shelled_from(target, centre, BATTERY_RANGE)
	battery_fired.emit(b, dest)


# --- pulling back from shore guns (FightingShip.shelled_from, battery.py) -----------------

## shore_guns: [[middle, reach]] of the guns that fire at warships of this player now: the
## warehouses (not silent) and towers (with cannons) of the players at war with it.
func shore_guns(player: String) -> Array:
	var guns := []
	for b in sim.of_kind("warehouse"):
		if enemies(sim.building_owner(b), player) and building_health_share(b) >= SILENT_BELOW:
			guns.append([_battery_center(b), BATTERY_RANGE])
	for b in sim.of_kind("woodentower"):
		if enemies(sim.building_owner(b), player) and not b.get("weapons", []).is_empty():
			guns.append([_battery_center(b), int(sim.world.weapons[CANNON].max_range)])
	return guns


func gun_covering(guns: Array, p: Vector2) -> Array:
	for g in guns:
		if p.distance_to(g[0]) <= float(g[1]):
			return g
	return []


## out_of_reach: a sea tile near p beyond the reach of all guns, a few tiles past the edge
## and away from the gun that reaches p; p if none does; null if no such tile is found.
func out_of_reach(guns: Array, p: Vector2, margin := 2):
	for i in guns.size() + 1:
		var gun := gun_covering(guns, p)
		if gun.is_empty():
			return p
		var d: Vector2 = p - gun[0]
		var base := atan2(d.y, d.x) if d != Vector2.ZERO else 0.0
		var found = null
		for extra in range(margin, margin + 6):
			for turn in [0.0, 0.25, -0.25, 0.5, -0.5, 0.8, -0.8]:
				var a: float = base + turn
				var c := Vector2i(py_round(gun[0].x + (gun[1] + extra) * cos(a)), py_round(gun[0].y + (gun[1] + extra) * sin(a)))
				if sim.sea.call(c):
					found = Vector2(c)
					break
			if found != null:
				break
		if found == null:
			return null
		p = found
	return p if gun_covering(guns, p).is_empty() else null


## FightingShip.shelled_from: a ship without an order (it lies still, or attacks or sails
## back by its stance) pulls back just out of reach of all its enemies' shore guns and
## holds that place. Not with the passive stance (the pirate's and the AI's: see
## AIPlayer.leave_enemy_shores).
func shelled_from(ship: Dictionary, centre: Vector2, reach: int) -> void:
	if ship.get("removed", false) or ship.get("stance", "none") == "none":
		return
	var state: String = ship.get("stance_state", "idle")
	if not (state in ["auto_attack", "move_back"] or (state == "idle" and ship.seg == null \
			and ship.action != "move" and not is_attacking(ship))):
		return
	stop_attack(ship)
	ship.stance_state = "idle"
	var guns := shore_guns(ship.owner)
	if guns.is_empty():
		guns = [[centre, reach]]
	var held := func(): ship.return_position = sim.ship_cell(ship)  # _held_here
	var safe = out_of_reach(guns, pos(ship))
	if safe != null:
		var at: Vector2 = safe
		if sim.move_ship_to(ship, func(p: Vector2i) -> bool: return Vector2(p).distance_to(at) <= 1.0, held, sim.circle_bound(at, 1.0)):
			return
	for far in [4, 8]:
		var ring := func(p: Vector2i) -> bool:
			var d := Vector2(p).distance_to(centre)
			return reach + 2 <= d and d <= reach + far
		if sim.move_ship_to(ship, ring, held, sim.circle_bound(centre, reach + far)):
			return


# --- the wooden tower (war.Tower, a StationaryWeaponHolder) ------------------------------

## Its cannons are those paid for (Tower.__init__: costs of RES.CANNON), ranges 0..15.
func init_tower(b: Dictionary) -> void:
	if not b.has("weapons"):
		b.weapons = []
		for i in int(sim.data(b).costs.get(CANNON, 0)):
			b.weapons.append(0)
	_tower_loop(b)


func _tower_loop(b: Dictionary) -> void:
	sim.add_call(func():
		if not b.get("removed", false):
			_tower_tick(b)
			_tower_loop(b), TPS)


## Tower._stance_tick + StationaryWeaponHolder.try_attack_target, once a second: the
## nearest enemy warship in range (not trading ships), let go once out of range.
func _tower_tick(b: Dictionary) -> void:
	if b.weapons.is_empty() or b.get("tower_off", false):
		return
	var centre := _battery_center(b)
	var reach := int(sim.world.weapons[CANNON].max_range)
	var owner: String = sim.building_owner(b)
	var target = null
	for s in warships_now():
		if s.get("removed", false) or not enemies(owner, s.owner):
			continue
		var d := pos(s).distance_to(centre)
		if d <= reach and (target == null or d < pos(target).distance_to(centre)
				or (d == pos(target).distance_to(centre) and int(s.id) < int(target.id))):
			target = s
	if target == null:
		b.erase("tower_target")
		return
	b.tower_target = int(target.id)
	# fire_all_weapons(dest, rotate=True): the balls aimed pi/60 apart around the tower
	var n := 0
	for t in b.weapons:
		if int(t) <= sim.tick:
			n += 1
	if n == 0:
		return
	var dest := pos(target)
	var x := centre.x
	var y := centre.y
	var a := (PI / 60) * (-n / 2.0)
	var c := cos(a)
	var sn := sin(a)
	var dx := (dest.x - x) * c - (dest.y - y) * sn + x
	var dy := (dx - x) * sn + (dest.y - y) * c + y
	c = cos(PI / 60)
	sn = sin(PI / 60)
	var cooldown := int(TPS * float(sim.world.weapons[CANNON].cooldown))
	var fired := 0
	for i in b.weapons.size():
		if int(b.weapons[i]) > sim.tick:
			continue
		if _launch(centre, Vector2(dx, dy), 0, reach, owner):
			b.weapons[i] = sim.tick + cooldown
			fired += 1
		dx = (dx - x) * c - (dy - y) * sn + x
		dy = (dx - x) * sn + (dy - y) * c + y
	if fired > 0:
		shelled_from(target, centre, reach)
		# the fork shows nothing here; the port puts smoke on it (user's wish)
		tower_fired.emit(b, dest)


## HealthComponent.deal_damage
func deal_damage(ship: Dictionary, damage: float) -> void:
	if ship.get("removed", false) or not ship.has("health"):
		return
	ship.health = maxf(0.0, float(ship.health) - damage)
	ship.last_hit = sim.tick
	update_speed(ship)
	damaged.emit(ship)
	if ship.health <= 0:
		sink(ship)
		return
	_tell_owner_attacked(ship)
	start_repairs(ship)


func _tell_owner_attacked(ship: Dictionary) -> void:
	if ship.owner != sim.me:
		return
	var last = ship.get("attack_message")
	if last != null and sim.tick - int(last) < TPS * ATTACK_MESSAGE_INTERVAL:
		return
	ship.attack_message = sim.tick
	sim.message.emit("SHIP_ATTACKED", sim.ship_cell(ship), {"name": ship.name})


## The ship is destroyed: it goes under, whoever shot at it lets it go.
func sink(ship: Dictionary) -> void:
	ship.removed = true
	ship.walk_id = int(ship.get("walk_id", 0)) + 1
	stop_attack(ship)
	sim.erase_same(sim.ships, ship)
	sim.erase_same(pirates, ship)
	for other in all_ships():
		if int(other.get("attack_target", -1)) == int(ship.id) and not other.get("attack_building", false):
			stop_attack(other)
	sunk.emit(ship)


# --- repairs (ship.py) ---------------------------------------------------------------

func start_repairs(ship: Dictionary) -> void:
	if not ship.get("repairing", false):
		ship.repairing = true
		sim.add_call(func(): _repair_tick(ship), TPS * REPAIR_INTERVAL)


func _repair_tick(ship: Dictionary) -> void:
	if ship.get("removed", false):
		return
	var max_health := float(sim.ship_data(ship).maxhealth)
	if float(ship.health) >= max_health:
		ship.repairing = false
		return
	sim.add_call(func(): _repair_tick(ship), TPS * REPAIR_INTERVAL)
	var hit = ship.get("last_hit")
	if hit != null and sim.tick - int(hit) < TPS * REPAIR_AFTER:
		return  # still under fire
	if ship.owner == "pirate":
		if is_attacking(ship) or _chased(ship):
			return  # no mending in a fight or on the run (only once he has shaken off his hunter)
		_repair(ship, PIRATE_REPAIR_SHARE * max_health)
		return
	var w = sim.nearest_warehouse(sim.ship_cell(ship), str(ship.owner))  # its owner's
	if w == null or sim.ship_distance(ship, w.origin, sim.size_of(w)) > float(sim.ship_data(ship).radius):
		return
	_repair(ship, REPAIR_SHARE * max_health)


## A warship attacking this ship is within FLEE_SIGHT of it.
func _chased(ship: Dictionary) -> bool:
	for s in health_instances(pos(ship), FLEE_SIGHT):
		if int(s.get("attack_target", -1)) == int(ship.id) and not s.get("attack_building", false) and _alive(s):
			return true
	return false


func _repair(ship: Dictionary, amount: float) -> void:
	ship.health = minf(float(sim.ship_data(ship).maxhealth), float(ship.health) + amount)
	update_speed(ship)
	damaged.emit(ship)


# --- stances (StanceComponent: HoldGroundStance, NoneStance) ---------------------------

func _schedule_stance(ship: Dictionary, ticks: int) -> void:
	sim.add_call(func():
		if not ship.get("removed", false):
			_stance_tick(ship)
			_schedule_stance(ship, TPS), ticks)


func _stance_tick(ship: Dictionary) -> void:
	var state: String = ship.get("stance_state", "idle")
	if ship.stance == "none":
		match state:
			"user_attack":
				if not is_attacking(ship):
					ship.stance_state = "idle"
			"user_move":
				if ship.seg == null and ship.action != "move":
					ship.stance_state = "idle"
			"move_back", "flee":
				sim.stop_ship(ship)
				ship.stance_state = "idle"
			"auto_attack":
				stop_attack(ship)
				ship.stance_state = "idle"
		return
	if ship.stance == "flee":
		_flee_stance_tick(ship, state)
		return
	var sr: int = STANCES[ship.stance][0]
	var move_range: int = STANCES[ship.stance][1]
	match state:
		"idle":
			var t = get_target(ship, sr + max_range(ship))
			if t != null:
				attack(ship, t)
				ship.stance_state = "auto_attack"
		"user_move":
			if ship.seg == null and ship.action != "move":
				ship.stance_state = "idle"
				ship.return_position = sim.ship_cell(ship)
			if ship.stance == "aggressive":
				var t2 = get_target(ship, max_range(ship))
				if t2 != null:
					fire_all_weapons(ship, aim_at(ship, t2))
		"user_attack":
			if not is_attacking(ship):
				ship.stance_state = "idle"
				ship.return_position = sim.ship_cell(ship)
			if ship.stance == "aggressive":
				var t3 = get_target(ship, max_range(ship))
				if t3 != null:
					fire_all_weapons(ship, aim_at(ship, t3))
		"move_back":
			var t4 = get_target(ship, sr + max_range(ship), Vector2(ship.return_position))
			if t4 != null:
				attack(ship, t4)
				ship.stance_state = "auto_attack"
			elif sim.ship_cell(ship) == ship.return_position:
				ship.stance_state = "idle"
		"flee":  # StanceComponent.act_flee (from the flee stance)
			sim.stop_ship(ship)
			ship.stance_state = "idle"
		"auto_attack":
			var home := Vector2(ship.return_position)
			if pos(ship).distance_to(home) > move_range or not is_attacking(ship):
				stop_attack(ship)
				home = _keep_out_of_shore_guns(ship)
				if not sim.move_ship(ship, ship.return_position):
					var r := float(sr)
					sim.move_ship_to(ship, func(p: Vector2i): return Vector2(p).distance_to(home) <= r, Callable(),
							sim.circle_bound(home, r))
				ship.stance_state = "move_back"


## FleeStance: move away from enemies that could fire at it, as they come near.
func _flee_stance_tick(ship: Dictionary, state: String) -> void:
	match state:
		"idle":
			var u = _approaching(ship)
			if u != null:
				var c := pos(u)
				var lo := float(max_range(u) + FLEE_LOOKOUT)
				var ring := func(p: Vector2i) -> bool:
					var d := Vector2(p).distance_to(c)
					return lo <= d and d <= lo + 2
				if sim.move_ship_to(ship, ring, Callable(), sim.circle_bound(c, lo + 2)):
					ship.stance_state = "flee"
		"flee":
			if ship.seg == null and ship.action != "move":
				ship.stance_state = "idle"
				_flee_stance_tick(ship, "idle")
		"user_attack":
			if not is_attacking(ship):
				ship.stance_state = "idle"
		"user_move":
			if ship.seg == null and ship.action != "move":
				ship.stance_state = "idle"
		"move_back":
			sim.stop_ship(ship)
			ship.stance_state = "idle"
		"auto_attack":
			stop_attack(ship)
			ship.stance_state = "idle"


## FleeStance.get_approaching_unit: the enemy within the lookout that can fire soonest.
func _approaching(ship: Dictionary):
	var best = null
	var best_v := INF
	for u in health_instances(pos(ship), FLEE_LOOKOUT):
		if enemies(u.owner, ship.owner) and is_warship(u):
			var v := pos(ship).distance_to(pos(u)) + max_range(u)
			if v < best_v:
				best = u
				best_v = v
	return best


# --- fleeing (Ship.under_fire, ship.py) ------------------------------------------------

func _hostile_warships(ship: Dictionary, radius: float) -> Array:
	var out := []
	for s in all_ships():
		if is_warship(s) and max_range(s) > 0 and enemies(s.owner, ship.owner) \
				and pos(s).distance_to(pos(ship)) <= radius:
			out.append(s)
	return out


func _attacker(ship: Dictionary):
	var best = null
	for s in _hostile_warships(ship, FLEE_SIGHT):
		var d := pos(s).distance_to(pos(ship))
		if best == null or d < pos(best).distance_to(pos(ship)) or (d == pos(best).distance_to(pos(ship)) and int(s.id) < int(best.id)):
			best = s
	return best


## A ball hit this ship or fell near it: a ship that does not fight flees.
func under_fire(ship: Dictionary) -> void:
	if is_warship(ship) or ship.get("owner", "") == "":
		return
	if ship.get("flight") != null:
		ship.flight.shot = sim.tick
		if ship.seg == null and ship.action != "move":
			_flee(ship)
		return
	if _attacker(ship) == null:
		return
	# the way it was on (a move order), taken up after the flight; our change: a ship that
	# stood still comes back to its place afterwards (back), or goes for repairs
	var moving: bool = ship.action == "move" and ship.get("target") != null
	var resume = ship.target if moving else sim.ship_cell(ship)
	ship.flight = {"resume": resume, "back": not moving, "shot": sim.tick,
		"id": int(ship.get("flight_id", 0)) + 1}
	if sim.routes.enabled(ship):
		# the route goes on from where it was after the flight (its waiting and retries stop)
		ship.flight.resume = null
		ship.flight.back = false
		ship.flight.resume_kind = "route"
		sim.routes.pause(ship)
	ship.flight_id = ship.flight.id
	_flee(ship)
	_schedule_flight_check(ship)


func _schedule_flight_check(ship: Dictionary) -> void:
	var id: int = ship.flight.id
	sim.add_call(func():
		if ship.get("flight") != null and int(ship.flight.id) == id and not ship.get("removed", false):
			_flight_check(ship), TPS * FLEE_CHECK)


## To a warehouse of its owner away from the attacker, else straight away from it.
## Our change: away from every hostile warship in sight, not only the nearest (between two
## of them it fled from one to the other and back, and stayed under fire).
func _flee(ship: Dictionary) -> void:
	var attacker = _attacker(ship)
	if attacker == null:
		return
	var here := pos(ship)
	var there := pos(attacker)
	var hostile := _hostile_warships(ship, FLEE_SIGHT)
	var away_dir := Vector2.ZERO  # the nearer one, the more it counts
	for s in hostile:
		var off: Vector2 = here - pos(s)
		away_dir += off.normalized() / maxf(off.length(), 1.0)
	if away_dir.length() < 0.001:
		away_dir = here - there
	var nowhere_nearer := func(p: Vector2) -> bool:  # no hostile ship nearer there than here
		for s in hostile:
			if p.distance_to(pos(s)) < here.distance_to(pos(s)):
				return false
		return true
	# its own warehouses within FLEE_WAREHOUSE_RANGE, the nearest first, not towards the attacker
	var near: Array = []
	for w in sim.warehouses(str(ship.owner)):  # world.get_warehouses(here, range, self.owner)
		var dw := sqrt(float(sim.rect_distance2(w.origin, sim.size_of(w), Vector2i(here))))
		if dw <= FLEE_WAREHOUSE_RANGE:
			near.append([dw, int(w.id), w])
	near.sort_custom(func(a, b): return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	for e in near:
		var w: Dictionary = e[2]
		var wc := Vector2(w.origin) + Vector2(sim.size_of(w) - Vector2i.ONE) / 2.0
		if wc.distance_to(there) > here.distance_to(there) + 3 and nowhere_nearer.call(wc):
			var r := float(sim.ship_data(ship).radius)
			var near_warehouse := func(p: Vector2i) -> bool: return Vector2(p).distance_to(wc) <= r
			if sim.move_ship_to(ship, near_warehouse, Callable(), sim.circle_bound(wc, r)):
				return
	var d := away_dir
	var length := d.length() if d.length() > 0 else 1.0
	var away := Vector2(py_round(here.x + d.x / length * FLEE_DISTANCE), py_round(here.y + d.y / length * FLEE_DISTANCE))
	var near_away := func(p: Vector2i) -> bool: return Vector2(p).distance_to(away) <= 3
	if sim.move_ship_to(ship, near_away, Callable(), sim.circle_bound(away, 3)):
		return
	# (the port's) no sea that way (land, a bay): the nearest water where every hostile
	# ship is as far as the flight goes; the fork's ring round the nearest one only sent
	# it back past the others
	if hostile.size() > 1:
		var clear := func(p: Vector2i) -> bool:
			for s in hostile:
				if Vector2(p).distance_to(pos(s)) < FLEE_DISTANCE - 2:
					return false
			return true
		if sim.move_ship_to(ship, clear, Callable(), Rect2i(Vector2i(here) - Vector2i.ONE * 2 * FLEE_DISTANCE,
				Vector2i.ONE * 4 * FLEE_DISTANCE)):
			return
	var ring := func(p: Vector2i) -> bool:
		var e := Vector2(p).distance_to(there)
		return FLEE_DISTANCE - 2 <= e and e <= FLEE_DISTANCE + 2
	sim.move_ship_to(ship, ring, Callable(), sim.circle_bound(there, FLEE_DISTANCE + 2))


func _flight_check(ship: Dictionary) -> void:
	var calm: bool = sim.tick - int(ship.flight.shot) > TPS * FLEE_CALM
	var chased := false
	for s in _hostile_warships(ship, FLEE_SIGHT):
		if pos(s).distance_to(pos(ship)) <= FLEE_SAFE or int(s.get("attack_target", -1)) == int(ship.id):
			chased = true
	if ((calm and not chased) or _attacker(ship) == null) and _way_back_is_safe(ship):
		_end_flight(ship, true)
		return
	if ship.seg == null and ship.action != "move":
		_flee(ship)  # the attacker followed it
	_schedule_flight_check(ship)


func _way_back_is_safe(ship: Dictionary) -> bool:
	var resume = ship.flight.resume
	if ship.flight.get("resume_kind", "") == "route":
		var wp = sim.routes.next_destination(ship, false)
		var w = sim.routes.warehouse(wp) if wp != null else null
		if w == null:
			return true
		resume = Vector2i(Vector2(w.origin) + Vector2(sim.size_of(w) - Vector2i.ONE) / 2.0)
	if resume == null:
		return true
	var t := Vector2(resume)
	for s in all_ships():
		if is_warship(s) and max_range(s) > 0 and enemies(s.owner, ship.owner) and pos(s).distance_to(t) <= FLEE_SAFE:
			return false
	return true


func _end_flight(ship: Dictionary, resume: bool) -> void:
	var flight = ship.get("flight")
	ship.flight = null
	if resume and flight != null and flight.get("resume_kind", "") == "route":
		if sim.routes.enabled(ship):
			sim.routes.move_to_next(ship, false)
		return
	if not resume or flight == null or flight.resume == null:
		return
	# our change: a damaged ship that had no orders sails to the nearest own warehouse,
	# where it is repaired (the fork left it where it had fled to)
	if flight.get("back", false) and health_share(ship) < 1.0 and sim.is_human(str(ship.get("owner", ""))):
		var w = sim.nearest_warehouse(Vector2i(pos(ship)), str(ship.owner))
		if w != null:
			var wc := Vector2(w.origin) + Vector2(sim.size_of(w) - Vector2i.ONE) / 2.0
			var r := float(sim.ship_data(ship).radius)
			if sim.move_ship_to(ship, func(p: Vector2i) -> bool: return Vector2(p).distance_to(wc) <= r,
					Callable(), sim.circle_bound(wc, r)):
				return
	if not sim.move_ship(ship, flight.resume):  # another ship lies there: near it
		var near_to := Vector2(flight.resume)
		sim.move_ship_to(ship, func(p: Vector2i) -> bool: return Vector2(p).distance_to(near_to) <= 4.0,
				Callable(), sim.circle_bound(near_to, 4.0))
	flight_over.emit(ship)  # a mission of the AI goes on (the fork's flight keeps the move's callbacks)


## LimitedMoveStance._keep_out_of_shore_guns: the place it holds lies under the guns of an
## enemy's warehouse or tower: it holds one just out of their reach instead.
func _keep_out_of_shore_guns(ship: Dictionary) -> Vector2:
	var home := Vector2(ship.return_position)
	var guns := shore_guns(ship.owner)
	if not guns.is_empty() and not gun_covering(guns, home).is_empty():
		var safe = out_of_reach(guns, home)
		if safe != null:
			ship.return_position = Vector2i(safe)
	return Vector2(ship.return_position)


## LimitedMoveStance.get_target: the nearest enemy within radius of centre (the ship), not
## one under its enemies' shore guns: by itself the ship does not sail in there.
func get_target(ship: Dictionary, radius: float, centre = null):
	var c: Vector2 = pos(ship) if centre == null else centre
	var best = null
	var guns = null
	for u in health_instances(c, radius):
		if not enemies(u.owner, ship.owner):
			continue
		if guns == null:
			guns = shore_guns(ship.owner)
		if not gun_covering(guns, pos(u)).is_empty():
			continue
		if (best == null or pos(ship).distance_to(pos(u)) < pos(ship).distance_to(pos(best))):
			best = u
	return best


# --- saving -------------------------------------------------------------------------

## The combat state of a ship (added to its saved entry).
func save_ship(ship: Dictionary) -> Dictionary:
	var d := {}
	if ship.has("health"):
		d.health = ship.health
	if ship.has("weapons"):
		d.weapons = ship.weapons.map(func(t): return maxi(0, int(t) - sim.tick))
		d.stance = ship.stance
		d.stance_state = ship.get("stance_state", "idle")
		d.return_position = [ship.return_position.x, ship.return_position.y]
		var t = target_of(ship)
		d.attack_target = int(t.id) if _alive(t) else -1
		if _alive(t) and not t.has("ticks"):
			d.attack_building = true
	if ship.has("look"):
		d.look = ship.look
	if ship.get("flight") != null:  # table ship_flight
		var r = ship.flight.resume
		d.flight = {"shot_ago": sim.tick - int(ship.flight.shot), "resume": null if r == null else [r.x, r.y],
			"back": ship.flight.get("back", false), "resume_kind": ship.flight.get("resume_kind", "")}
	return d


func load_ship(ship: Dictionary, d: Dictionary) -> void:
	if d.has("health"):
		ship.health = float(d.health)
		update_speed(ship)
		if ship.health < float(sim.ship_data(ship).maxhealth):
			ship.last_hit = sim.tick  # not saved: counts as just hit (HealthComponent.load)
			start_repairs(ship)
	if d.has("weapons"):
		ship.weapons = d.weapons.map(func(t): return sim.tick + int(t))
		ship.stance = str(d.stance)
		ship.stance_state = str(d.stance_state)
		ship.return_position = Vector2i(int(d.return_position[0]), int(d.return_position[1]))
	if d.has("look"):
		ship.look = int(d.look)
	if d.get("flight") != null:
		var r = d.flight.resume
		ship.flight_id = int(ship.get("flight_id", 0)) + 1
		ship.flight = {"shot": sim.tick - int(d.flight.shot_ago), "id": ship.flight_id,
			"resume": null if r == null else Vector2i(int(r[0]), int(r[1])),
			"back": bool(d.flight.get("back", false)), "resume_kind": str(d.flight.get("resume_kind", ""))}
		_schedule_flight_check(ship)


## After all ships are there: the targets (WeaponHolder.load_target).
func finish_load(saved: Array) -> void:
	var by_id := {}
	for s in all_ships():
		by_id[int(s.id)] = s
	for d in saved:
		var t := int(d.get("combat", {}).get("attack_target", -1))
		if t >= 0 and by_id.has(int(d.id)) and d.get("combat", {}).get("attack_building", false):
			for b in sim.buildings:
				if int(b.id) == t:
					attack(by_id[int(d.id)], b)
		elif t >= 0 and by_id.has(int(d.id)) and by_id.has(t):
			attack(by_id[int(d.id)], by_id[t])


func save_state() -> Dictionary:
	return {"rng": str(rng.state), "next_ball": next_ball,
		"balls": balls.map(func(b): return {"in": int(b.at) - sim.tick, "dest": [b.dest.x, b.dest.y],
				"damage": b.damage, "owner": b.owner}),
		"pirates": pirates.map(func(sh): return {"id": sh.id, "cell": [sim.ship_cell(sh).x, sim.ship_cell(sh).y],
				"name": sh.name, "target": [sh.target.x, sh.target.y] if sh.has("target") else null,
				"combat": save_ship(sh), "step": sim.save_step(sh)})}


func load_state(d: Dictionary) -> void:
	if d.is_empty():
		return
	rng.state = int(d.rng)
	next_ball = int(d.next_ball)
	for b in d.balls:
		var ball := {"id": 0, "at": sim.tick + int(b.in), "dest": Vector2(float(b.dest[0]), float(b.dest[1])),
			"damage": float(b.damage), "owner": str(b.owner)}
		balls.append(ball)
		_schedule_ball(ball)
	for p in d.pirates:
		var ship := add_pirate(Vector2i(int(p.cell[0]), int(p.cell[1])), int(p.id), str(p.name))
		load_ship(ship, p.combat)
		sim.load_step(ship, p.get("step"))
		if p.target != null:
			sim.move_ship(ship, Vector2i(int(p.target[0]), int(p.target[1])), Callable(), true)


## A ball fell here: a fight goes on around it (one entry for the balls near each other).
func _note_fight(at: Vector2) -> void:
	var until: int = sim.tick + FIGHT_SECONDS * TPS
	for f in fights:
		if f[0].distance_to(at) <= FIGHT_RADIUS:
			f[1] = until
			return
	fights.append([at, until])


static func _in_fight(p: Vector2i, f: Array) -> bool:
	return Vector2(p).distance_to(f[0]) <= FIGHT_RADIUS


## Before a ship's step from path[i]: the way on past the fights. The same path, another
## one from path[i] (round them), or null: wait here (none round, the fight just ahead).
func steer(u: Dictionary, path: Array, i: int):
	if not u.has("unit") or is_warship(u) or fights.is_empty():
		return path
	fights = fights.filter(func(f): return int(f[1]) > sim.tick)
	var here: Vector2i = path[i]
	var goal: Vector2i = path[-1]
	var ahead := []    # the fights on its way (not those it is in or sails to)
	var first := path.size()
	for f in fights:
		if _in_fight(here, f) or _in_fight(goal, f):
			continue
		for j in range(i + 1, path.size()):
			if _in_fight(path[j], f):
				ahead.append(f)
				first = mini(first, j)
				break
	if ahead.is_empty():
		return path
	if int(u.get("steer_again", 0)) <= sim.tick:
		var around := _way_round(here, goal, ahead)
		if not around.is_empty() and around.size() <= (path.size() - i) * FIGHT_DETOUR + FIGHT_RADIUS * 4:
			return around
		u.steer_again = sim.tick + sim.traffic.RETRY * TPS  # none: looked at again so late
	return null if first - i <= FIGHT_WAIT_NEAR else path


## A way over the sea from a to b that keeps out of these fights; [] if there is none.
func _way_round(a: Vector2i, b: Vector2i, around: Array) -> Array:
	var g: AStarGrid2D = sim._sea_grid
	if g == null or not g.is_in_boundsv(a) or not g.is_in_boundsv(b):
		return []
	var closed := []
	for f in around:
		var c: Vector2 = f[0]
		for x in range(floori(c.x - FIGHT_RADIUS), ceili(c.x + FIGHT_RADIUS) + 1):
			for y in range(floori(c.y - FIGHT_RADIUS), ceili(c.y + FIGHT_RADIUS) + 1):
				var p := Vector2i(x, y)
				if p != a and p != b and _in_fight(p, f) and g.is_in_boundsv(p) and not g.is_point_solid(p):
					g.set_point_solid(p, true)
					closed.append(p)
	var path := Array(g.get_id_path(a, b))
	for p in closed:
		g.set_point_solid(p, false)
	return path
