shader_type canvas_item;
// The floor of the Critic's hall, in whole pixels: dark marble in two shades with a worn runner that
// leads to his table, moonlight through the windows, and warm light around fires and candles.

uniform vec2 screen = vec2(1312.0, 736.0);
uniform vec3 lights[5];  // x, y and radius
uniform float windows[4];
uniform float fires[2];

const float FOOT = -240.0;  // of the wall
const vec2 SLAB = vec2(64.0, 48.0);
const float RUNNER = 164.0;  // half as wide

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

float bayer(vec2 p) {
	ivec2 i = ivec2(mod(p, 4.0));
	int order[16] = int[16](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(order[i.y * 4 + i.x]) + 0.5) / 16.0;
}

vec3 marble(vec2 p) {
	vec2 slab = floor(p / SLAB);
	vec2 on = p - slab * SLAB;
	bool pale = mod(slab.x + slab.y, 2.0) > 0.5;
	vec3 color = pale ? vec3(0.205, 0.180, 0.225) : vec3(0.125, 0.105, 0.150);
	color *= 0.9 + 0.2 * hash(slab + 4.0);
	float vein = abs(noise(p / 21.0 + slab * 7.0) - 0.5 + (noise(p / 7.0) - 0.5) * 0.25);
	if (vein < 0.022) {
		color *= 1.28;
	}
	if (on.x < 1.0 || on.y < 1.0) {
		color *= 0.55;
	} else if (on.y < 2.0 || on.x < 2.0) {
		color *= 1.22;
	}
	if (hash(slab + 40.0) > 0.86 && abs(on.x - on.y * 1.2 + (noise(p / 5.0) - 0.5) * 16.0) < 0.9) {
		color *= 0.5;  // cracked
	}
	return color;
}

vec3 cloth(vec2 p, float dither) {
	float edge = RUNNER - abs(p.x);
	vec3 color = vec3(0.285, 0.075, 0.115);
	if (edge < 3.0) {
		color = vec3(0.13, 0.035, 0.07);
	} else if (edge < 7.0) {
		color = vec3(0.50, 0.345, 0.17);
	} else if (edge < 20.0) {
		vec2 knot = vec2(edge - 13.5, mod(p.y, 26.0) - 13.0);
		color = abs(knot.x) + abs(knot.y) * 0.7 < 5.0 ? vec3(0.44, 0.30, 0.16) : vec3(0.19, 0.05, 0.095);
	} else if (edge < 22.0) {
		color = vec3(0.42, 0.28, 0.15);
	} else {
		vec2 q = vec2(p.x, p.y + mod(floor((p.x + 34.0) / 68.0), 2.0) * 34.0);
		vec2 far = abs(mod(q + vec2(34.0), vec2(68.0)) - 34.0);
		float ring = far.x + far.y * 0.8;
		if (ring < 5.0 || (ring > 14.0 && ring < 16.5) || (min(far.x, far.y) < 1.0 && ring < 24.0)) {
			color = vec3(0.225, 0.055, 0.095);
		}
	}
	if (mod(p.y, 3.0) < 1.0) {
		color *= 0.94;
	}
	float worn = noise(p / 44.0 + 9.0) * 0.6 + noise(p / 13.0) * 0.4 + (dither - 0.5) * 0.12;
	return worn > 0.68 ? color * 0.74 : color;
}

void fragment() {
	vec2 p = floor(UV * screen) - screen / 2.0;
	float dither = bayer(p);
	vec3 color = abs(p.x) < RUNNER ? cloth(p, dither) : marble(p);
	if (abs(p.x) >= RUNNER && abs(p.x) < RUNNER + 5.0) {
		color *= 0.6;
	}
	// Moonlight: the panes of a window, drawn out over the floor.
	float down = p.y - FOOT;
	for (int i = 0; i < 4; i++) {
		float lean = windows[i] < 0.0 ? 0.3 : -0.3;
		float across = p.x - windows[i] - down * lean;
		float wide = 25.0 + down * 0.10;
		float length_ = 215.0;
		if (down > 14.0 && down < length_ + 30.0 && abs(across) < wide) {
			float point = 1.0 - smoothstep(length_ - 30.0, length_ + 24.0 - abs(across) * 0.9, down);
			bool bar = abs(across) < 2.0 || mod(down - 14.0, 40.0) < 4.0 || wide - abs(across) < 2.0;
			float strength = floor(point * (1.0 - down / 330.0) * 5.0 + dither) / 5.0;
			color += vec3(0.075, 0.115, 0.17) * strength * (bar ? 0.2 : 1.0);
		}
	}
	float warm = 0.0;
	for (int i = 0; i < 2; i++) {
		vec2 off = (p - vec2(fires[i], FOOT)) * vec2(1.0, 1.35);
		float flicker = 0.92 + 0.08 * sin(TIME * 5.0 + float(i) * 2.0) * sin(TIME * 3.1);
		warm += max(0.0, 1.0 - length(off) / (190.0 * flicker)) * 1.3;
	}
	for (int i = 0; i < 5; i++) {
		float flicker = 0.95 + 0.05 * sin(TIME * 4.0 + float(i) * 1.7);
		warm += max(0.0, 1.0 - length((p - lights[i].xy) * vec2(1.0, 1.3)) / (lights[i].z * flicker)) * 0.8;
	}
	warm = floor(min(warm, 1.3) * 6.0 + dither) / 6.0;
	color = color * (1.0 + warm * 0.7) + vec3(0.13, 0.055, 0.01) * warm;
	// Dark towards the edges.
	float out_there = max(abs(p.x) - 470.0, max(p.y - 230.0, 0.0) * 1.1);
	float dark = clamp(out_there / 210.0, 0.0, 0.62);
	color *= 1.0 - floor(dark * 8.0 + dither) / 8.0;
	COLOR = vec4(color, 1.0);
}
