extends RefCounted
## Wakes (our fork's horizons/world/wakes.py): ships in view push foam aside at the bow
## and leave a trail behind them. A pair of small looping crests stays at the moving bow
## and goes when the ship stops; the stern leaves short, stationary patches that fade in
## place. Drawn above the open sea and below the islands and the ships. Only the view:
## nothing is saved, own random numbers; it follows the game speed and stands while paused.

const Main := preload("res://scripts/main.gd")

const LIFETIME := 1.2      # seconds of game time a patch lives
const MAX_PATCHES := 600   # no new foam above this
const VIEW_MARGIN := 4     # tiles around the view in which ships still leave foam
const MAX_STEP := 2.0      # tiles: a ship that jumped further was put there, it did not sail
# HULLS: set -> [length, beam, spacing of the stern patches, bow action]
const HULLS := {
	"as_fisher0": [0.45, 0.12, 0.12, "foam_small"],
	"as_huker0": [1.2, 0.3, 0.16, "foam"],
	"as_frigate0": [1.45, 0.35, 0.16, "foam"],
	"as_trader0": [1.65, 0.4, 0.16, "foam"],
	"as_pirate0": [1.3, 0.3, 0.16, "foam"],
	"as_pirate1": [1.3, 0.3, 0.16, "foam"],
}
const DEFAULT_HULL := [1.2, 0.3, 0.16, "foam"]

var main: Main
var layer: Node2D
var patches: Array = []    # stern patches: {sprite, x, y, hx, hy, age, anim action}
var bows := {}             # key -> [crest, crest] (each {sprite, x, y, hx, hy, action})
var tracks := {}           # key -> [x, y, sailed]
var rng := RandomNumberGenerator.new()
var crest_age := 0.0       # game time, for the looping bow crests
var enabled := true


func _init(view: Main) -> void:
	main = view
	rng.randomize()
	enabled = OS.get_environment("UH_SHIP_FOAM") != "0"
	layer = Node2D.new()
	layer.z_index = -3  # with the sea, after it and the depth shading: under the islands
	main.add_child(layer)


## The map points within the view (and margin tiles around it).
func visible(p: Vector2, margin: float) -> bool:
	var r := main.get_viewport_rect().size / main.camera.zoom
	var rect := Rect2(main.camera.position - r / 2, r).grow(margin * Main.TILE_W)
	return rect.has_point(main.to_screen(p))


## The image of a foam action for a heading (hx, hy) on the map (FIFE facing location).
func _frame(action: String, hx: float, hy: float, ms: int) -> Array:
	var angle := rad_to_deg(atan2(-hy, hx))
	var key := str(posmod(roundi((angle + main.view_rot) / 45.0) * 45, 360))
	return main.frame_at(main.world.foam[action][key], ms)


func _sprite(alpha: float) -> Sprite2D:
	var s := Sprite2D.new()
	s.modulate.a = alpha
	layer.add_child(s)
	return s


var _placed_for := -1
var _fishers := []      # the fishermen's boats, looked up now and then
var _fishers_age := 60  # frames since


func update(delta: float, speed: float) -> void:
	if not enabled:
		return
	var elapsed := minf(0.25, delta) * speed
	if _placed_for != main.view_rot:  # the view has turned: place them again
		_placed_for = main.view_rot
		for p in patches:
			p.sprite.position = main.to_screen(Vector2(p.x, p.y))
	if elapsed <= 0:
		return
	crest_age += elapsed
	_age(elapsed)
	_follow(elapsed)


func _age(elapsed: float) -> void:
	var alive := []
	for p in patches:
		p.age += elapsed
		if p.age >= LIFETIME:
			p.sprite.queue_free()
			continue
		var anim: Dictionary = main.world.foam[p.action]["0"]
		var ms := int(p.age * 1000)
		if not anim.ends.is_empty() and ms >= int(anim.ends[-1]):
			p.sprite.visible = false  # the trail has faded: a transparent last image
		else:
			main._set_sprite_image(p.sprite, _frame(p.action, p.hx, p.hy, ms))
		alive.append(p)
	patches = alive


## Every moving ship (and fishing boat) in view: crests at the bow, patches behind it.
func _follow(elapsed: float) -> void:
	var movers := []
	for entry in main.ships.ship_sprites.values():
		var ship: Dictionary = entry[0]
		if ship.seg != null:
			var actions_set := _ship_set(ship)
			movers.append(["s%d" % int(ship.id), main.ships.ship_position(ship), actions_set])
	_fishers_age += 1
	if _fishers_age > 60:  # (hundreds of carriers and animals are not asked every frame)
		_fishers_age = 0
		_fishers = main.unit_sprites.values().filter(func(p): return p[0].type == "Fisher").map(func(p): return p[0])
	for u in _fishers:
		if u.seg != null and u.visible and main.unit_sprites.has(u.id):
			var t := clampf((main.sim.tick + main.tick_acc - float(u.seg[2])) / float(u.seg[3]), 0.0, 1.0)
			movers.append(["u%d" % int(u.id), Vector2(u.seg[0]).lerp(Vector2(u.seg[1]), t), "as_fisher0"])
	var new_tracks := {}
	var active := {}
	for m in movers:
		var key: String = m[0]
		var at: Vector2 = m[1]
		if not visible(at, VIEW_MARGIN):
			continue
		var track = tracks.get(key)
		new_tracks[key] = [at.x, at.y, 0.0]
		if track == null:
			continue
		var d := at - Vector2(track[0], track[1])
		var step := d.length()
		if step > MAX_STEP:
			continue
		new_tracks[key][2] = float(track[2]) + step
		if step < 1e-4:
			new_tracks[key][2] = float(track[2])
			if bows.has(key):
				active[key] = true  # between two updates of a slow ship: keep its crests
			continue
		var hull: Array = HULLS.get(m[2], DEFAULT_HULL)
		var hx := d.x / step
		var hy := d.y / step
		_place_bow(key, at, hx, hy, hull, step / elapsed)
		active[key] = true
		var spacing: float = hull[2]
		while new_tracks[key][2] >= spacing:
			new_tracks[key][2] -= spacing
			var back: float = new_tracks[key][2] / step
			_drop(at - d * back, hx, hy, hull, step / elapsed)
	tracks = new_tracks
	for key in bows.keys():
		if not active.has(key):
			for c in bows[key]:
				c.sprite.queue_free()
			bows.erase(key)


func _ship_set(ship: Dictionary) -> String:
	match str(ship.get("unit", "")):
		"HUKER_SHIP":
			return "as_huker0"
		"FRIGATE":
			return "as_frigate0"
		"PIRATE_SHIP":
			return "as_pirate%d" % maxi(0, int(ship.get("look", 0)))
		"TRADER_SHIP":
			return "as_trader0"
	return ""


## Two crests at the hull, moved along with it (no waves left behind).
func _place_bow(key: String, at: Vector2, hx: float, hy: float, hull: Array, speed: float) -> void:
	var crests = bows.get(key)
	if crests == null and patches.size() + 2 * bows.size() + 2 > MAX_PATCHES:
		return
	var length: float = hull[0]
	var beam: float = hull[1]
	var action: String = hull[3]
	var strength := clampf(speed / 1.2, 0.0, 1.0)
	var b := at + Vector2(hx, hy) * length * 0.85
	if crests == null:
		crests = [{"sprite": _sprite(strength)}, {"sprite": _sprite(strength)}]
		bows[key] = crests
	for i in 2:
		var side := -1 if i == 0 else 1
		var perp := Vector2(-hy * side, hx * side)
		var c: Dictionary = crests[i]
		var p := b + perp * beam
		c.sprite.position = main.to_screen(p)
		c.sprite.modulate.a = strength
		main._set_sprite_image(c.sprite, _frame(action, -hx + perp.x * 0.45, -hy + perp.y * 0.45, int(crest_age * 1000)))


## Soft, stationary foam behind the stern.
func _drop(at: Vector2, hx: float, hy: float, hull: Array, speed: float) -> void:
	if patches.size() + 2 * bows.size() >= MAX_PATCHES:
		return
	var length: float = hull[0]
	var beam: float = hull[1]
	var strength := clampf(speed / 1.2, 0.0, 1.0)
	var s := at - Vector2(hx, hy) * length
	var jitter := rng.randf_range(-0.5, 0.5) * beam
	var action := "trail_small" if hull[3] == "foam_small" else "trail"
	var x := s.x - hy * jitter
	var y := s.y + hx * jitter
	var sprite := _sprite(strength * 0.65)
	sprite.position = main.to_screen(Vector2(x, y))
	main._set_sprite_image(sprite, _frame(action, hx, hy, 0))
	patches.append({"sprite": sprite, "x": x, "y": y, "hx": hx, "hy": hy, "age": 0.0, "action": action})
