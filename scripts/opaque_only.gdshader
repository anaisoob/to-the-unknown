shader_type canvas_item;
// Only the opaque pixels of an image (fork FIFE patch 0016: the dry sand of translucent
// water tiles that reaches over their cell's edge). COLOR is already the texture's colour.

void fragment() {
	if (COLOR.a < 0.99) {
		discard;
	}
}
