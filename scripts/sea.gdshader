shader_type canvas_item;
// The open sea (fork: ts_deep0, 32 frames in 8 s): drawn once with its first frame; the
// graphics card shows the frame of the moment. Its frames lie on up to three atlas pages.

uniform sampler2D page_a : filter_linear_mipmap, repeat_disable;
uniform sampler2D page_b : filter_linear_mipmap, repeat_disable;
uniform sampler2D page_c : filter_linear_mipmap, repeat_disable;
uniform vec4 rects[32];          // the frames' atlas regions (UV: x, y, w, h)
uniform float page_of[32];       // 0, 1 or 2: page_a, page_b or page_c
uniform float frame_ms = 250.0;
uniform int frames = 32;

void fragment() {
	int f = int(mod(TIME * 1000.0, frame_ms * float(frames)) / frame_ms);
	vec2 local = (UV - rects[0].xy) / rects[0].zw;
	vec2 uv = rects[f].xy + local * rects[f].zw;
	// the same derivatives for every page: the frames have the same size
	vec2 dx = dFdx(uv);
	vec2 dy = dFdy(uv);
	int p = int(page_of[f]);
	if (p == 0) {
		COLOR = textureGrad(page_a, uv, dx, dy);
	} else if (p == 1) {
		COLOR = textureGrad(page_b, uv, dx, dy);
	} else {
		COLOR = textureGrad(page_c, uv, dx, dy);
	}
}
