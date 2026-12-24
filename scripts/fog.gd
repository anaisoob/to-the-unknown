extends Node2D
## The unexplored map's dark (view only): over the world, under the interface, the cells this
## computer's player has not seen (sim.explore). One pixel a cell in a small texture, drawn by
## the graphics card on one polygon over the map, softened over about two cells at its edge.
## A reveal changes only the texture (at most once a frame), never a scan of the map.
const PerfLog := preload("res://scripts/perflog.gd")

const OUTER := 200.0  # tiles beyond the map's edge: the dark covers even the void a far view shows
## The looks to choose from (--fog=blue|black|paper): colour, alpha, paper edge
const STYLES := {
	"blue": [Color8(10, 26, 46), 1.0, 0],
	"black": [Color8(6, 7, 9), 1.0, 0],
	"paper": [Color8(205, 188, 150), 1.0, 1],
}

const SHADER := """
shader_type canvas_item;
uniform sampler2D fog : filter_linear, repeat_disable;
uniform vec2 texel;
uniform vec4 colour;
uniform int paper;

// an integer hash: the same number on every graphics card (sin(x) * 43758 is not, and its
// differences between neighbouring points of the grid showed as hard-edged diamonds)
float hash(vec2 p) {
	uvec2 q = uvec2(ivec2(floor(p)) + ivec2(4096));
	uint h = q.x * 1597334677u ^ q.y * 3812015801u;
	h = (h ^ (h >> 16u)) * 2246822519u;
	h = (h ^ (h >> 13u)) * 3266489917u;
	h ^= h >> 16u;
	return float(h) * (1.0 / 4294967295.0);
}
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 cell = UV / texel;
	// the edge wanders a little (no staircase of cells) and fades over about two cells
	vec2 warp = vec2(noise(cell * 0.7) - 0.5, noise(cell * 0.7 + 17.3) - 0.5) * texel * 1.6;
	float k = 0.0;
	for (int dx = -2; dx <= 2; dx++) {
		for (int dy = -2; dy <= 2; dy++) {
			k += texture(fog, UV + warp + vec2(float(dx), float(dy)) * texel * 1.1).r;
		}
	}
	k /= 25.0;
	float a = 1.0 - smoothstep(0.15, 0.85, k);
	float n = noise(cell * 0.18) * 0.65 + noise(cell * 0.9) * 0.35;
	vec3 c = colour.rgb * (0.82 + 0.36 * n);
	if (paper == 1) {
		float rim = smoothstep(0.02, 0.25, k) * (1.0 - smoothstep(0.35, 0.7, k));
		c = mix(c, vec3(0.36, 0.25, 0.14), rim * 0.75);
		a = 1.0 - smoothstep(0.45, 0.75, k);
	}
	COLOR = vec4(c, a * colour.a);
}
"""

var main
var explore
var image: Image
var texture: ImageTexture
var _dirty := false


func _init(view, style := "blue") -> void:
	main = view
	explore = main.sim.explore
	z_index = 3  # over the buildings, ships, status icons and health bars
	image = Image.create(explore.size.x, explore.size.y, false, Image.FORMAT_L8)
	var m = explore.known.get(main.sim.me)
	if m != null:
		image.set_data(explore.size.x, explore.size.y, false, Image.FORMAT_L8, _bytes(m))
	texture = ImageTexture.create_from_image(image)
	var shader := Shader.new()
	shader.code = SHADER
	var mat := ShaderMaterial.new()
	mat.shader = shader
	var s: Array = STYLES.get(style, STYLES.blue)
	mat.set_shader_parameter("fog", texture)
	mat.set_shader_parameter("texel", Vector2(1.0 / explore.size.x, 1.0 / explore.size.y))
	mat.set_shader_parameter("colour", Color(s[0], s[1]))
	mat.set_shader_parameter("paper", s[2])
	material = mat
	explore.revealed.connect(_on_revealed)


## The known bytes (0/1) as pixels (0/255).
static func _bytes(m: PackedByteArray) -> PackedByteArray:
	var out := m.duplicate()
	for i in out.size():
		if out[i] != 0:
			out[i] = 255
	return out


func known(cell: Vector2i) -> bool:
	return explore.is_known(main.sim.me, cell)


func _on_revealed(owner: String, rect: Rect2i) -> void:
	if owner != main.sim.me:
		return
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			var c := Vector2i(x, y)
			if known(c):
				image.set_pixel(x - explore.origin.x, y - explore.origin.y, Color.WHITE)
	_dirty = true
	main.fog_revealed(rect)


func _process(_delta: float) -> void:  # (timed for the slow frame log)
	var t := Time.get_ticks_usec()
	_process_timed(_delta)
	PerfLog.timed("fog", t)


func _process_timed(_delta: float) -> void:
	if _dirty:
		_dirty = false
		texture.update(image)


func _draw() -> void:  # (timed for the slow frame log)
	var t := Time.get_ticks_usec()
	_draw_timed()
	PerfLog.timed("fog drawn", t)


func _draw_timed() -> void:
	var lo := Vector2(explore.origin) - Vector2(0.5, 0.5)
	var size := Vector2(explore.size)
	var outer := Rect2(lo - Vector2(OUTER, OUTER), size + Vector2(2 * OUTER, 2 * OUTER))
	var corners := [outer.position, Vector2(outer.end.x, outer.position.y), outer.end, Vector2(outer.position.x, outer.end.y)]
	var points := PackedVector2Array()
	var uvs := PackedVector2Array()
	for p in corners:
		points.append(main.to_screen(p))
		uvs.append((p - lo) / size)
	draw_polygon(points, PackedColorArray([Color.WHITE]), uvs, texture)
