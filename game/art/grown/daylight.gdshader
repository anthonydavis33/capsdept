shader_type canvas_item;
render_mode blend_add;
// A shaft of daylight from a hatch, in whole pixels: it falls from the upper right onto the floor in
// the lower left, with dust in it. It stays faint, so it never hides a fight.

uniform vec3 tint : source_color = vec3(0.35, 0.75, 0.75);
uniform vec2 size = vec2(300.0, 260.0);
uniform float seed = 0.0;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float bayer(vec2 p) {
	ivec2 i = ivec2(mod(p, 4.0));
	int all[16] = {0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5};
	return float(all[i.y * 4 + i.x]) / 16.0;
}

void fragment() {
	vec2 p = floor(UV * size);
	float down = p.y / size.y;  // 0 at the hatch, 1 on the floor
	float wide = mix(30.0, 66.0, down);
	float across = (p.x - mix(size.x - 40.0, 78.0, down)) / wide;
	float beam = 1.0 - smoothstep(0.62, 1.0, abs(across));
	beam *= smoothstep(0.0, 0.3, down) * (1.0 - smoothstep(0.86, 1.0, down));
	float streak = 0.55 + 0.45 * sin(across * 9.0 + seed + sin(TIME * 0.3 + seed) * 0.8);
	float light = floor(beam * streak * 5.0 + bayer(p) * 0.9) / 5.0;
	// Dust turns slowly in the light.
	vec2 at = p + vec2(sin(TIME * 0.5 + p.y * 0.05) * 5.0, -TIME * 5.0);
	vec2 cell = floor(at / 13.0);
	vec2 speck = floor(at - cell * 13.0);
	float dust = hash(cell + seed) > 0.72 && speck == floor(vec2(hash(cell + 3.0), hash(cell + 7.0)) * 12.0) ? beam : 0.0;
	COLOR = vec4(tint * (light * 0.17 + dust * 0.5), 1.0);
}
