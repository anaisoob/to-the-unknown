extends RefCounted
## Wind in the trees (the port's own; a trial while only some trees have "gust" images):
## a light breeze from one side (it turns a little now and then) sends a wave across the
## view now and then; the grown trees that have gust images bend once, slowly, one after another as a
## wave reaches them, then stand still until the next. Only the view: not saved, own
## random numbers; it waits while the game is paused (and is not faster with the game speed).

const Main := preload("res://scripts/main.gd")

const FIRST_GUST_AFTER := [5.0, 15.0]   # seconds after the game starts
const GUST_INTERVAL := [25.0, 60.0]    # seconds between two waves: only now and then
const SPEED := 3.0                     # tiles per second a wave moves
const LENGTH := [50.0, 50.0]           # tiles along the wind (the whole view)
const WIDTH := [60.0, 60.0]            # tiles across it
const SHARE := 0.6                     # of the trees a wave passes, so many move
const JITTER := 1.0                    # seconds a tree may start late
const PLAYBACK := 0.4                  # the gust images slower: a breeze, not a storm
const TURN := 0.35                     # radians the wind's side may turn from wave to wave

var main: Main
var rng := RandomNumberGenerator.new()
var clock := 0.0                       # seconds of unpaused real time
var _waited := 0.0                     # since the last look at the trees
var next_gust := 0.0
var moving := {}                       # tree id -> [tree, start (clock)]
var side := 0.0                        # where the wind blows to (radians, in tiles)


func _init(view: Main) -> void:
	main = view
	rng.randomize()
	next_gust = rng.randf_range(FIRST_GUST_AFTER[0], FIRST_GUST_AFTER[1])
	side = rng.randf_range(0.0, TAU)


func _gust_of(o: Dictionary):
	if o.kind != "tree" or o.get("removed", false) or o.get("state", "full") == "producing" or not is_instance_valid(o.get("sprite")):
		return null
	return main.world.nature.tree.sets[o.set].get("gust")


## A wave across the view, from about the wind's side.
func _gust() -> void:
	var view := main.get_viewport().get_canvas_transform().affine_inverse() * main.get_viewport_rect()
	var centre := main.to_tile(view.position + view.size * 0.5)
	side += rng.randf_range(-TURN, TURN) * 0.3
	var dir := Vector2.from_angle(side + rng.randf_range(-TURN, TURN))
	var across := dir.orthogonal()
	var length := rng.randf_range(LENGTH[0], LENGTH[1])
	var width := rng.randf_range(WIDTH[0], WIDTH[1])
	for o in main.objects:
		if moving.has(o.get("id")) or _gust_of(o) == null:
			continue
		var d := Vector2(o.origin) + Vector2(0.5, 0.5) - centre
		var along := d.dot(dir)
		if absf(along) > length / 2 or absf(d.dot(across)) > width / 2 or rng.randf() > SHARE:
			continue
		moving[o.id] = [o, clock + (along + length / 2) / SPEED + rng.randf() * JITTER]


func update(delta: float, paused: bool) -> void:
	if paused:
		return
	_waited += delta
	if _waited < 1.0 / 30:  # (the trees' pictures change far more seldom)
		return
	clock += _waited
	next_gust -= _waited
	_waited = 0.0
	if next_gust <= 0.0:
		next_gust = rng.randf_range(GUST_INTERVAL[0], GUST_INTERVAL[1])
		_gust()
	for id in moving.keys():
		var o: Dictionary = moving[id][0]
		var ms := int((clock - float(moving[id][1])) * 1000.0 * PLAYBACK)
		if ms < 0:
			continue
		var gust = _gust_of(o)
		if gust == null:  # cut down or gone
			moving.erase(id)
			continue
		var anim: Dictionary = gust[str(main.image_rotation(o.rot))]
		if ms >= int(anim.ends[-1]):
			moving.erase(id)
			main._set_sprite_image(o.sprite, main._image(o))
		else:
			main._set_sprite_image(o.sprite, Main.frame_at(anim, ms))
