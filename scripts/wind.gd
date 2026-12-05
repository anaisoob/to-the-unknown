extends RefCounted
## Wind in the trees (the port's own; a trial while only some trees have "gust" images):
## now and then a gust crosses a patch of the view, and the grown trees in its way that
## have gust images bend once, one after another as the front reaches them, then stand
## still again. Only the view: not saved, own random numbers; it waits while the game is
## paused (and is not faster with the game speed).

const Main := preload("res://scripts/main.gd")

const FIRST_GUST_AFTER := [4.0, 12.0]  # seconds after the game starts
const GUST_INTERVAL := [15.0, 45.0]    # seconds between two gusts
const SPEED := 6.0                     # tiles per second the front moves
const LENGTH := [10.0, 18.0]           # tiles of the patch along the wind
const WIDTH := [6.0, 12.0]             # tiles across it
const SHARE := 0.85                    # of the trees in the patch, so many move
const JITTER := 0.2                    # seconds a tree may start late

var main: Main
var rng := RandomNumberGenerator.new()
var clock := 0.0                       # seconds of unpaused real time
var next_gust := 0.0
var moving := {}                       # tree id -> [tree, start (clock)]


func _init(view: Main) -> void:
	main = view
	rng.randomize()
	next_gust = rng.randf_range(FIRST_GUST_AFTER[0], FIRST_GUST_AFTER[1])


func _gust_of(o: Dictionary):
	if o.kind != "tree" or o.get("removed", false) or o.get("state", "full") == "producing" or not is_instance_valid(o.get("sprite")):
		return null
	return main.world.nature.tree.sets[o.set].get("gust")


## A patch somewhere in the view, the wind from a random side.
func _gust() -> void:
	var view := main.get_viewport().get_canvas_transform().affine_inverse() * main.get_viewport_rect()
	var centre := main.to_tile(view.position + view.size * Vector2(rng.randf_range(0.2, 0.8), rng.randf_range(0.2, 0.8)))
	var dir := Vector2.from_angle(rng.randf_range(0.0, TAU))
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
	clock += delta
	next_gust -= delta
	if next_gust <= 0.0:
		next_gust = rng.randf_range(GUST_INTERVAL[0], GUST_INTERVAL[1])
		_gust()
	for id in moving.keys():
		var o: Dictionary = moving[id][0]
		var ms := int((clock - float(moving[id][1])) * 1000.0)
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
