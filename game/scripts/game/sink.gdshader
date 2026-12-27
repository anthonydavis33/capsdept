shader_type canvas_item;
// Pulled into the ground: the picture goes down, and what is below the feet is gone.
uniform float sunk = 0.0;
uniform float feet = 0.95;
uniform float rows = 1.0;  // of the sheet
void vertex() {
	VERTEX.y += sunk / TEXTURE_PIXEL_SIZE.y / rows;
}
void fragment() {
	if (fract(UV.y * rows) > feet - sunk) {
		discard;
	}
}
