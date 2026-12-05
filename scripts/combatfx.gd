extends RefCounted
## Smoke, hits and splashes of the cannon fire near the view, ships going under
## (horizons/world/combateffects.py). Only the view: nothing of it is saved or used by
## the simulation, and it uses its own random numbers.

const Main := preload("res://scripts/main.gd")

# seconds of game time an effect is shown (its animation)
const DURATIONS := {"smoke": 1.6, "splash": 1.2, "hit": 0.9, "ground_hit": 0.8,
	"building_hit": 1.0, "collapse": 1.8}
const SINK_DURATION := 4.0   # real time, whatever the game speed
const MAX_EFFECTS := 150
const HIT_DISTANCE := 1.0    # a ball arriving further from the ship it damaged is a splash
const SPLASH_SPREAD := 1.6   # tiles around the point of impact where its splash may rise
const NEAR_VIEW := 25        # tiles from the middle of the screen: nothing further away

var main: Main
var under: Node2D            # splashes: below the ships
var over: Node2D             # smoke and hits: above the ships
var effects: Array = []      # [sprite, animation, age, lifetime, real time]
var rng := RandomNumberGenerator.new()
var flights: Node2D          # the balls in the air (draws combat.balls)
var ball_texture: Texture2D
var _flying := false         # balls were drawn the last frame


func _init(view: Main) -> void:
	main = view
	rng.randomize()
	under = Node2D.new()
	under.z_index = -1
	main.add_child(under)
	over = Node2D.new()
	over.z_index = 2
	main.add_child(over)
	flights = Node2D.new()
	flights.z_index = 2
	flights.draw.connect(_draw_balls)
	main.add_child(flights)
	ball_texture = _make_ball()


func near_view(p: Vector2) -> bool:
	return main.to_tile(main.camera.position).distance_to(p) < NEAR_VIEW


## Play the effect `action` once at map position p (a random one of its 8 variants).
func show(action: String, p: Vector2, real_time := false) -> void:
	if effects.size() >= MAX_EFFECTS:
		return
	var variants: Dictionary = main.world.combatfx[action]
	var anim: Dictionary = variants.values()[rng.randi_range(0, variants.size() - 1)]
	var sprite := Sprite2D.new()
	sprite.position = main.to_screen(p)
	(under if action == "splash" else over).add_child(sprite)
	effects.append([sprite, anim, 0.0, float(DURATIONS[action]), real_time])
	_frame(effects[-1])


## A broadside: powder smoke along the side of the ship that faces dest.
func broadside(ship: Dictionary, dest: Vector2) -> void:
	var at: Vector2 = main.ships.ship_position(ship)
	if not near_view(at):
		return
	var d := (dest - at).normalized()
	for along in [-0.7, 0.0, 0.7]:
		var j := rng.randf_range(-0.15, 0.15)
		show("smoke", at + d + Vector2(-d.y, d.x) * (along + j))


## The warehouse's cannons fired: smoke on its side that faces dest (CombatEffects.battery).
func battery(b: Dictionary, dest: Vector2) -> void:
	var s: Vector2i = main.sim.size_of(b)
	var centre := Vector2(b.origin) + Vector2(s - Vector2i.ONE) / 2.0
	if not near_view(centre):
		return
	var d := (dest - centre).normalized()
	var edge := maxf(s.x, s.y) / 2.0
	for along in [-0.6, 0.6]:
		var j := rng.randf_range(-0.15, 0.15)
		show("smoke", centre + d * edge + Vector2(-d.y, d.x) * (along + j))


## A building was shot down: dust where it stood (more clouds for a big one), in real time.
func collapse(b: Dictionary) -> void:
	var s: Vector2i = main.sim.size_of(b)
	var centre := Vector2(b.origin) + Vector2(s - Vector2i.ONE) / 2.0
	if not near_view(centre):
		return
	if b.has("sprite") and is_instance_valid(b.sprite) and effects.size() < MAX_EFFECTS:
		# a copy of it fades beneath the dust, the rubble shows through
		var copy: Sprite2D = b.sprite.duplicate()
		for n in copy.get_children():
			if n.get_script() == preload("res://scripts/outline.gd"):
				n.queue_free()  # it was selected
		copy.modulate = Color.WHITE
		b.sprite.get_parent().add_child(copy)
		var t := copy.create_tween()
		t.tween_interval(0.15)
		t.tween_property(copy, "modulate:a", 0.0, 0.5)
		t.tween_callback(copy.queue_free)
	show("collapse", centre, true)
	Audio.play_at("building_collapse.ogg", centre)
	if maxi(s.x, s.y) > 2:
		for o in [Vector2(-0.8, 0), Vector2(0.8, 0), Vector2(0, -0.8), Vector2(0, 0.8)]:
			show("collapse", centre + o, true)


## A ball fell at p; hit: the ship that took its whole damage, or null.
func impact(p: Vector2, hit) -> void:
	if not near_view(p):
		return
	if hit != null and not hit.has("ticks") and main.sim.combat._distance_to(hit, p) <= HIT_DISTANCE:
		# a building: the side hit, drawn slightly inward onto the visible wall
		var s: Vector2i = main.sim.size_of(hit)
		var c := Vector2(hit.origin) + Vector2(s - Vector2i.ONE) / 2.0
		var q := Vector2(clampf(p.x, hit.origin.x, hit.origin.x + s.x - 1), clampf(p.y, hit.origin.y, hit.origin.y + s.y - 1))
		show("building_hit", (q + c) / 2.0)
		Audio.play_at("cannon_hit.ogg", p)  # buildings are wooden: as a ship
	elif hit != null and hit.has("ticks") and main.ships.ship_position(hit).distance_to(p) <= HIT_DISTANCE:
		show("hit", main.ships.ship_position(hit) + Vector2(rng.randf_range(-0.4, 0.4), rng.randf_range(-0.4, 0.4)))
		Audio.play_at("cannon_hit.ogg", p)
	elif main._land(Vector2i(roundi(p.x), roundi(p.y))) or main._coast(Vector2i(roundi(p.x), roundi(p.y))):
		show("ground_hit", p)  # earth, not a column of water
		Audio.play_at("ground_hit.ogg", p)
	else:
		var a := rng.randf_range(0, TAU)
		show("splash", p + Vector2(cos(a), sin(a)) * rng.randf_range(0.3, SPLASH_SPREAD))
		Audio.play_at("cannon_splash.ogg", p)


## The destroyed ship goes under where it was, with splashes around it.
func sink(ship: Dictionary, look: Dictionary, angle: String) -> void:
	var at: Vector2 = main.ships.ship_position(ship)
	if not near_view(at) or not look.has("sink") or effects.size() >= MAX_EFFECTS:
		return
	var wreck := Sprite2D.new()
	wreck.position = main.to_screen(at)
	main.objects_layer.add_child(wreck)
	effects.append([wreck, look.sink[angle], 0.0, SINK_DURATION, true])
	_frame(effects[-1])
	for i in 4:
		var a := rng.randf_range(0, TAU)
		show("splash", at + Vector2(cos(a), sin(a)) * rng.randf_range(0.4, 1.4), true)
	Audio.play_at("ship_sinking.ogg", at)


func _frame(e: Array) -> void:
	var anim: Dictionary = e[1]
	var ms := int(e[2] * 1000)
	var ends: Array = anim.ends
	if not ends.is_empty() and ms >= int(ends[-1]):
		e[0].visible = false  # the animation has ended
		return
	main._set_sprite_image(e[0], main.frame_at(anim, ms))


## Every frame: game time goes with the game speed (and stands while paused), a
## destruction plays in real time.
func update(delta: float, speed: float) -> void:
	var flying: bool = not main.sim.combat.balls.is_empty()
	if flying or _flying:
		flights.queue_redraw()
	_flying = flying
	if effects.is_empty():
		return
	var alive: Array = []
	for e in effects:
		if speed > 0:
			e[2] += delta if e[4] else delta * speed
		if e[2] >= e[3]:
			e[0].queue_free()
		else:
			_frame(e)
			alive.append(e)
	effects = alive


# --- the balls in flight (a port addition: UH stopped drawing them in 2014) ---------------

const BALL_SIZE := 6.0          # world pixels across (the SD cannonball was 8)
const MUZZLE := 12.0            # world pixels over the water where it leaves the gun
const ARC := 1.0                # world pixels a shot rises over its straight line per tile:
const MAX_ARC := 12.0           # nearly flat, a cannon shot, not a throw
const STREAK := 14.0            # world pixels of the faint trail behind it


## A cast-iron ball, 2x for the HD view: dark, lit from the upper left.
static func _make_ball() -> Texture2D:
	var n := 16
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var c := Vector2(n, n) / 2.0
	var light := c + Vector2(-2.2, -2.4)
	for y in n:
		for x in n:
			var p := Vector2(x + 0.5, y + 0.5)
			var edge := clampf(c.x - p.distance_to(c), 0.0, 1.0)  # soft rim
			if edge <= 0.0:
				continue
			var shine := clampf(1.0 - p.distance_to(light) / 6.5, 0.0, 1.0)
			var v := 0.09 + 0.38 * shine * shine
			img.set_pixel(x, y, Color(v, v * 0.97, v * 0.95, edge))
	return ImageTexture.create_from_image(img)


func _draw_balls() -> void:
	var now := float(main.sim.tick) + main.tick_acc
	for b in main.sim.combat.balls:
		if not b.has("from"):
			continue  # from a saved game: its start is not known
		var from: Vector2 = b.from
		var span := maxf(1.0, float(b.at) - float(b.fired))
		var f := clampf((now - float(b.fired)) / span, 0.0, 1.0)
		var p: Vector2 = from.lerp(b.dest, f)
		if not near_view(p):
			continue
		var ground := main.to_screen(p)
		var lift := MUZZLE * (1.0 - f) + minf(MAX_ARC, ARC * from.distance_to(b.dest)) * 4.0 * f * (1.0 - f)
		var top := MUZZLE + MAX_ARC
		# its shadow on the water, fainter the higher it flies
		flights.draw_set_transform(ground, 0.0, Vector2(1.0, 0.5))
		flights.draw_circle(Vector2.ZERO, BALL_SIZE * 0.45, Color(0, 0, 0, 0.2 - 0.1 * lift / top))
		flights.draw_set_transform(Vector2.ZERO)
		var at := ground - Vector2(0, lift)
		# a short faint trail back along its way: it goes fast
		var back := main.to_screen(from) - Vector2(0, MUZZLE) - at
		if back.length() > 1.0:
			var tail := at + back.normalized() * minf(STREAK, back.length())
			flights.draw_line(at, tail, Color(0.85, 0.85, 0.8, 0.28), BALL_SIZE * 0.5, true)
		var size := Vector2(BALL_SIZE, BALL_SIZE)
		flights.draw_texture_rect(ball_texture, Rect2(at - size / 2, size), false)
