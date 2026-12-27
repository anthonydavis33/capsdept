shader_type canvas_item;
// The ground of a grown room, in whole pixels: soil and moss in four shades each, darker towards the
// rocks, lighter on high ground, with pools of light around whatever glows.

uniform sampler2D cells : filter_nearest, repeat_disable;  // red: ground, green: high, blue: ledge
uniform sampler2D soft : filter_linear, repeat_disable;
uniform vec2 room = vec2(1248.0, 672.0);
uniform float drift = 0.0;  // so no two rooms are the same
uniform int light_count = 0;
uniform vec3 lights[40];
uniform int door_count = 0;
uniform vec3 doors[4];  // x, y, and 1 if it is a dangerous one
uniform float doors_open = 0.0;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float clouds(vec2 p) {
	return noise(p) * 0.55 + noise(p * 2.3 + 7.0) * 0.3 + noise(p * 5.1 + 3.0) * 0.15;
}

float bayer(vec2 p) {
	ivec2 i = ivec2(mod(p, 4.0));
	int order[16] = int[16](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(order[i.y * 4 + i.x]) + 0.5) / 16.0;
}

// How much ground there is around, from 0 to 1, over about a tile and a half.
float openness(vec2 uv) {
	float sum = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec3 c = texture(soft, uv + vec2(float(x), float(y)) * 26.0 / room).rgb;
			sum += c.r * (1.0 - c.b);
		}
	}
	return sum / 9.0;
}

void fragment() {
	vec2 p = floor(UV * room);
	vec2 uv = (p + 0.5) / room;
	vec3 cell = texture(cells, uv).rgb;
	float dither = bayer(p);
	float open = openness(uv);
	float shade = clouds(p / 70.0 + drift) * 1.7 + open * 1.5 - 0.75 + cell.g * 0.75;
	float moss = clouds(p / 95.0 + 20.0 + drift);
	float level = floor(clamp(shade, 0.0, 2.99) + (dither - 0.5) * 0.55);
	level = clamp(level, 0.0, 3.0);
	vec3 soil[4] = vec3[4](vec3(0.075, 0.11, 0.145), vec3(0.105, 0.16, 0.185), vec3(0.14, 0.205, 0.215), vec3(0.18, 0.25, 0.24));
	vec3 green[4] = vec3[4](vec3(0.085, 0.145, 0.13), vec3(0.12, 0.215, 0.155), vec3(0.165, 0.29, 0.18), vec3(0.22, 0.36, 0.2));
	bool mossy = moss + (dither - 0.5) * 0.09 + cell.g * 0.05 > 0.55;
	vec3 color = mossy ? green[int(level)] : soil[int(level)];
	float speck = hash(p + 0.5);
	if (speck > 0.988) {
		color *= 1.35;
	} else if (speck < 0.014) {
		color *= 0.68;
	}
	float above = texture(soft, uv - vec2(0.0, 22.0 / room.y)).b * (1.0 - cell.b);
	if (above + (dither - 0.5) * 0.3 > 0.42) {
		color *= 0.6;  // in the shadow of the ledge
	}
	float light = 0.0;
	for (int i = 0; i < light_count; i++) {
		vec2 off = (p - room / 2.0 - lights[i].xy) * vec2(1.0, 1.35);
		light = max(light, 1.0 - length(off) / lights[i].z);
	}
	float lit = floor(clamp(light, 0.0, 1.0) * 4.0 + (dither - 0.5) * 0.95 + 0.5) / 4.0;
	color += vec3(0.05, 0.3, 0.3) * lit * 0.62 + color * lit * 0.35;
	for (int i = 0; i < door_count; i++) {
		float far = 1.0 - length(p - room / 2.0 - doors[i].xy) / 118.0;
		float day = floor(clamp(far, 0.0, 1.0) * 5.0 + (dither - 0.5) * 0.95 + 0.5) / 5.0 * doors_open;
		color += mix(vec3(0.42, 0.34, 0.16), vec3(0.5, 0.05, 0.07), doors[i].z) * day;
	}
	COLOR = vec4(color, cell.r);
}
