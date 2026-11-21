extends RefCounted
## Seagulls (our fork's horizons/world/seagulls.py): now and then a small flock flies over
## the sea in view, in a loose group on a gentle arc, flapping and gliding, and calls
## once on its way. Only the view: not saved, own random numbers; it waits while the
## game is paused (and is not faster with the game speed).

const Main := preload("res://scripts/main.gd")

const FIRST_FLOCK_AFTER := [15.0, 40.0]  # seconds after the game starts
const FLOCK_INTERVAL := [40.0, 100.0]    # seconds between two flocks
const FLOCK_SIZES := [1, 2, 3, 4, 5, 6, 7]
const FLOCK_WEIGHTS := [25, 25, 20, 13, 9, 5, 3]
const SPEED := 2.5                       # tiles per second
const MIN_WATER := 0.6                   # share of the flight path over water
const OVER_LAND := 0.3                   # share of the flocks that may also fly over land
const VIEW_MARGIN := 6                   # tiles around the view where a flock is still seen
const FLAP_MS := 640                     # one flap of the fly action
const MIN_SPACING := 1.0                 # tiles between two gulls of a flock
const DRIFT := 0.7                       # tiles a gull falls behind and catches up again
const CALL_SOUND := "warehouse.ogg"      # the seagull calls

var main: Main
var layer: Node2D
var flocks: Array = []
var rng := RandomNumberGenerator.new()
var next_flock := 0.0                    # seconds of (unpaused) time until the next flock
var clock := 0.0                         # seconds of unpaused real time (the gulls' "now")


func _init(view: Main) -> void:
	main = view
	rng.randomize()
	layer = Node2D.new()
	layer.z_index = 3  # LAYERS.SKY: above everything on the map
	main.add_child(layer)
	next_flock = rng.randf_range(FIRST_FLOCK_AFTER[0], FIRST_FLOCK_AFTER[1])


## loose_group: (back, side) places in a random cluster, longer than wide.
func _loose_group(number: int) -> Array:
	var places := [Vector2.ZERO]
	var depth := 0.8 + 0.9 * number
	var width := 1.0 + 0.5 * number
	while places.size() < number:
		var place := Vector2.ZERO
		for attempt in 50:
			place = Vector2(rng.randf_range(0, depth), rng.randf_range(-width / 2, width / 2))
			var free := true
			for p in places:
				if place.distance_to(p) < MIN_SPACING:
					free = false
			if free:
				break
		places.append(place)
	return places


func _weighted_size() -> int:
	var total := 0
	for w in FLOCK_WEIGHTS:
		total += w
	var x := rng.randi_range(1, total)
	for i in FLOCK_SIZES.size():
		x -= FLOCK_WEIGHTS[i]
		if x <= 0:
			return FLOCK_SIZES[i]
	return 1


## The four map points at the corners of the screen.
func _corners() -> Array:
	var r := main.get_viewport_rect().size / main.camera.zoom / 2
	var c: Vector2 = main.camera.position
	return [main.to_tile(c + Vector2(-r.x, -r.y)), main.to_tile(c + Vector2(r.x, -r.y)),
		main.to_tile(c + Vector2(r.x, r.y)), main.to_tile(c + Vector2(-r.x, r.y))]


## _flight_path: (start, end) across the view, mostly over water; [] if none.
func _flight_path() -> Array:
	var corners := _corners()
	var centre := Vector2.ZERO
	for p in corners:
		centre += p / 4.0
	var radius := 0.0
	for p in corners:
		radius = maxf(radius, p.distance_to(centre))
	radius += 4
	var b: Array = main.world.bounds
	var min_water := 0.0 if rng.randf() < OVER_LAND else MIN_WATER
	for attempt in 12:
		var angle := rng.randf_range(0, TAU)
		var shift := rng.randf_range(-0.4, 0.4) * radius
		var mid := centre + Vector2(-sin(angle), cos(angle)) * shift
		var dir := Vector2(cos(angle), sin(angle))
		var start := mid - dir * radius
		var end := mid + dir * radius
		var on_map := 0
		var water := 0
		for i in 25:
			var t := i / 24.0
			var c := Vector2i(int(start.x + (end.x - start.x) * t), int(start.y + (end.y - start.y) * t))
			if c.x >= int(b[0]) and c.x <= int(b[2]) and c.y >= int(b[1]) and c.y <= int(b[3]):
				on_map += 1
				if not main.ground.has(c):
					water += 1
		if on_map >= 8 and water >= min_water * on_map:
			return [start, end]
	return []


func _spawn(path: Array) -> void:
	var start: Vector2 = path[0]
	var end: Vector2 = path[1]
	var flock := {"start": start, "end": end, "length": start.distance_to(end),
		"dir": (end - start).normalized(), "travelled": 0.0, "called": false, "gulls": []}
	flock.bend = rng.randf_range(-0.12, 0.12) * flock.length
	var last_back := 0.0
	for place in _loose_group(_weighted_size()):
		var s := Sprite2D.new()
		layer.add_child(s)
		flock.gulls.append({"sprite": s, "back": place.x, "side": place.y,
			"sway": rng.randf_range(0, TAU), "drift_phase": rng.randf_range(0, TAU),
			"drift_speed": rng.randf_range(0.25, 0.6), "gliding": rng.randf() < 0.5,
			"switch_at": 0.0, "since": 0.0})
		last_back = maxf(last_back, place.x)
	flock.last_back = last_back + DRIFT
	flocks.append(flock)
	if OS.has_environment("UH_VIEW_LOG"):
		print("seagulls: %d from %s to %s" % [flock.gulls.size(), start, end])


## The leader's position and heading after travelled tiles (straight on after the end).
func _point(f: Dictionary, travelled: float) -> Array:
	if travelled > float(f.length):
		var e: Array = _point(f, f.length)
		var beyond := travelled - float(f.length)
		return [e[0] + Vector2(cos(e[1]), sin(e[1])) * beyond, e[1]]
	var t := maxf(0.0, travelled) / float(f.length)
	var dir: Vector2 = f.dir
	var perp := Vector2(-dir.y, dir.x)
	var at: Vector2 = f.start + dir * travelled + perp * float(f.bend) * sin(PI * t)
	var slope := float(f.bend) * PI / float(f.length) * cos(PI * t)
	var heading := atan2(dir.y + perp.y * slope, dir.x + perp.x * slope)
	return [at, heading]


func update(delta: float, paused: bool) -> void:
	if paused:
		return
	var elapsed := minf(0.5, delta)
	clock += elapsed
	next_flock -= elapsed
	if next_flock <= 0:
		next_flock = rng.randf_range(FLOCK_INTERVAL[0], FLOCK_INTERVAL[1])
		var path := _flight_path()
		if not path.is_empty():  # else no sea in view
			_spawn(path)
	for f in flocks.duplicate():
		f.travelled += SPEED * elapsed
		for g in f.gulls:
			var back: float = g.back + DRIFT * sin(clock * g.drift_speed + g.drift_phase)
			var pt := _point(f, maxf(0.0, f.travelled - back))
			var heading: float = pt[1]
			var side: float = g.side + 0.3 * sin(clock * 0.8 + g.sway)
			var at: Vector2 = pt[0] + Vector2(-sin(heading), cos(heading)) * side
			_place(g, at, heading)
		if not f.called and f.travelled > float(f.length) / 2:
			f.called = true
			Audio.play_at(CALL_SOUND, _point(f, float(f.length) / 2)[0])
		if _finished(f):
			for g in f.gulls:
				g.sprite.queue_free()
			flocks.erase(f)


## Gulls flap a few times, then glide for a while.
func _place(g: Dictionary, at: Vector2, heading: float) -> void:
	if clock >= float(g.switch_at):
		g.gliding = not g.gliding
		g.switch_at = clock + (rng.randf_range(1.0, 3.0) if g.gliding else rng.randi_range(2, 5) * FLAP_MS / 1000.0)
		g.since = clock
	g.sprite.position = main.to_screen(at)
	var angle := rad_to_deg(atan2(-sin(heading), cos(heading)))
	var key := str(posmod(roundi((angle + main.view_rot) / 45.0) * 45, 360))
	var action := "glide" if g.gliding else "fly"
	main._set_sprite_image(g.sprite, main.frame_at(main.world.seagull[action][key], int((clock - float(g.since)) * 1000)))


## Past the end of its path and out of sight (or far off the map).
func _finished(f: Dictionary) -> bool:
	if f.travelled - f.last_back - 1 <= f.length:
		return false
	var b: Array = main.world.bounds
	var p: Vector2 = _point(f, f.travelled - f.last_back)[0]
	if p.x < int(b[0]) - 30 or p.x > int(b[2]) + 30 or p.y < int(b[1]) - 30 or p.y > int(b[3]) + 30:
		return true
	for g in f.gulls:
		if main.wakes.visible(_point(f, f.travelled - float(g.back) - DRIFT)[0], VIEW_MARGIN):
			return false
	return true
