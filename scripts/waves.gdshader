shader_type canvas_item;
// The surf (fork: ts_beach-shallow-waves0, 32 frames in 8 s, in step with the sea): every
// tile is drawn once with its first frame; the graphics card shows the frame of the
// moment. A tile's kind (action and view of the set) comes in its vertex colour's red.

uniform vec4 rects[384];        // per kind 32 frames: their atlas regions (UV: x, y, w, h)
uniform float frame_ms = 250.0;
uniform int frames = 32;

varying flat int kind;

void vertex() {
	kind = int(round(COLOR.r * 255.0));
	COLOR = vec4(1.0);
}

void fragment() {
	int f = int(mod(TIME * 1000.0, frame_ms * float(frames)) / frame_ms);
	vec4 first = rects[kind * frames];
	vec4 r = rects[kind * frames + f];
	vec2 local = (UV - first.xy) / first.zw;
	COLOR = texture(TEXTURE, r.xy + local * r.zw);
}
