shader_type canvas_item;
// A frigate's flags in its owner's colour: they are painted bright green on the ship's pictures,
// the only green there, so how green a pixel is tells how much of a flag it shows (its edges and
// the powder smoke before it are mixed).
render_mode unshaded;

uniform vec3 owner : source_color = vec3(1.0);

const vec3 FLAG = vec3(0.141, 0.651, 0.0);  // the flags' green in full light (36, 166, 0)

void fragment() {
	float green = COLOR.g - max(COLOR.r, COLOR.b);
	float flag = green > 0.04 ? green / (FLAG.g - FLAG.r) : 0.0;
	COLOR.rgb = clamp(COLOR.rgb + flag * (owner - FLAG), 0.0, 1.0);
}
