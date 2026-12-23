extends Node2D
## The unexplored map's dark (view only): over the world, under the interface, the cells this
## computer's player has not seen (sim.explore). One pixel a cell in a small texture, drawn by
## the graphics card on one polygon over the map: sampled as a cubic B-spline (round curves,
## no squares of cells) and softened over about three cells at its edge.
## A reveal changes only the texture (at most once a frame), never a scan of the map.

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

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// B-spline (cubic) sampling from four linear fetches: the cells' squares become round curves
vec4 cubic(float v) {
	vec4 n = vec4(1.0, 2.0, 3.0, 4.0) - v;
	vec4 s = n * n * n;
	float x = s.x;
	float y = s.y - 4.0 * s.x;
	float z = s.z - 4.0 * s.y + 6.0 * s.x;
	return vec4(x, y, z, 6.0 - x - y - z) * (1.0 / 6.0);
}
float smooth_known(vec2 uv) {
	vec2 t = uv / texel - 0.5;
	vec2 f = fract(t);
	t -= f;
	vec4 xc = cubic(f.x);
	vec4 yc = cubic(f.y);
	vec4 c = t.xxyy + vec2(-0.5, 1.5).xyxy;
	vec4 s = vec4(xc.xz + xc.yw, yc.xz + yc.yw);
	vec4 o = (c + vec4(xc.yw, yc.yw) / s) * texel.xxyy;
	float s0 = texture(fog, o.xz).r;
	float s1 = texture(fog, o.yz).r;
	float s2 = texture(fog, o.xw).r;
	float s3 = texture(fog, o.yw).r;
	float sx = s.x / (s.x + s.y);
	float sy = s.z / (s.z + s.w);
	return mix(mix(s3, s2, sx), mix(s1, s0, sx), sy);
}

void fragment() {
	vec2 cell = UV / texel;
	// the edge wanders slowly (a coast of mist, not of cells) and fades over about two cells
	vec2 warp = vec2(noise(cell * 0.3) - 0.5, noise(cell * 0.3 + 17.3) - 0.5) * texel * 2.2;
	vec2 uv = UV + warp;
	float k = smooth_known(uv) * 0.4;
	for (int i = 0; i < 8; i++) {
		float r = float(i) * 0.7853982;
		k += smooth_known(uv + vec2(cos(r), sin(r)) * texel * 2.4) * 0.075;
	}
	float a = 1.0 - smoothstep(0.08, 0.92, k);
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


func _process(_delta: float) -> void:
	if _dirty:
		_dirty = false
		texture.update(image)


func _draw() -> void:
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
