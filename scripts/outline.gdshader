shader_type canvas_item;
// The silhouette of an image in one colour (the outline of a selected building).

uniform vec4 colour : source_color = vec4(1.0, 1.0, 0.125, 1.0);
const float THRESHOLD = 96.0 / 255.0;  // GFX.BUILDING_OUTLINE_THRESHOLD

void fragment() {
	if (texture(TEXTURE, UV).a < THRESHOLD) {
		discard;
	}
	COLOR = colour;
}
