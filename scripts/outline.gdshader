shader_type canvas_item;
// The silhouette of an image in one colour (the outline of a selected building).

uniform vec4 colour : source_color = vec4(1.0, 1.0, 0.125, 1.0);
const float THRESHOLD = 96.0 / 255.0;  // GFX.BUILDING_OUTLINE_THRESHOLD

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	// the shadow drawn into the HD pictures (dark and see-through) is not the building
	bool shadow = c.a < 0.9 && max(c.r, max(c.g, c.b)) < 0.15;
	if (c.a < THRESHOLD || shadow) {
		discard;
	}
	COLOR = colour;
}
