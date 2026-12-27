shader_type canvas_item;
// Pulled into the ground: the picture goes down, and what is below the feet is gone.
uniform float sunk = 0.0;
uniform float feet = 0.95;
void vertex() {
	VERTEX.y += sunk / TEXTURE_PIXEL_SIZE.y;
}
void fragment() {
	if (UV.y > feet - sunk) {
		discard;
	}
}
