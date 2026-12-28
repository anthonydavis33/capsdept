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
uniform vec3 soil[4];  // from dark to light
uniform vec3 moss[4];
uniform vec3 glow = vec3(0.05, 0.3, 0.3);
uniform int surface = 0;  // 1: old flagstones, 2: wet sand and tide pools, 3: cobbles, 4: rippled sand
uniform float cover_from = 0.55;  // how rare the second ground is, `moss`
uniform int shaft_count = 0;
uniform vec3 shafts[4];  // where daylight from a hatch lands, and how large that is
uniform vec3 daylight = vec3(0.3, 0.6, 0.6);
uniform vec2 sun = vec2(0.0);  // how far walls and ledges throw a shadow, in pixels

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
	vec2 bent = surface == 2 ? p + (vec2(noise(p / 41.0 + 3.0), noise(p / 41.0 + 90.0)) - 0.5) * 95.0 : p;  // round pools
	float cover = clouds(bent / 95.0 + 20.0 + drift);
	float level = floor(clamp(shade, 0.0, 2.99) + (dither - 0.5) * 0.55);
	level = clamp(level, 0.0, 3.0);
	float over = cover + (dither - 0.5) * (surface == 2 ? 0.02 : 0.09) + cell.g * (surface == 2 ? -0.3 : 0.05) - cover_from;
	if (surface == 2) {
		over -= (1.0 - open) * 0.12;  // water stays away from the rocks
	}
	bool mossy = over > 0.0;
	vec3 color = mossy ? moss[int(level)] : soil[int(level)];
	if (surface == 2) {
		if (mossy) {
			float deep = clamp(over * 16.0, 0.0, 2.99);
			color = moss[2 - int(floor(clamp(deep + (dither - 0.5) * 0.7, 0.0, 2.0)))];
			vec2 q = p / vec2(17.0, 11.0);
			float wave = abs(noise(q + vec2(TIME * 0.35, drift)) - noise(q * 1.3 - vec2(TIME * 0.3, 4.0)));
			if (wave < 0.035) {
				color = moss[3];
			}
			if (over < 0.007 + 0.004 * sin(TIME * 1.4 + p.x * 0.03)) {
				color = moss[3] + 0.16;  // foam
			}
		} else if (over > -0.035 + dither * 0.02) {
			color *= vec3(0.8, 0.84, 0.84);  // wet
		} else if (abs(fract((p.y + noise(p / 34.0 + drift) * 40.0) / 26.0) - 0.5) < 0.02) {
			color *= 0.93;
		}
	} else if (surface == 3) {
		vec2 at = p / vec2(17.0, 14.0);
		at.x += mod(floor(at.y), 2.0) * 0.5;
		vec2 here = floor(at);
		float nearest = 9.0;
		float second = 9.0;
		vec2 which = here;
		for (int y = -1; y <= 1; y++) {
			for (int x = -1; x <= 1; x++) {
				vec2 one = here + vec2(float(x), float(y));
				vec2 middle = one + 0.5 + (vec2(hash(one + drift), hash(one + drift + 31.0)) - 0.5) * 0.42;
				float far = length(at - middle);
				if (far < nearest) {
					second = nearest;
					nearest = far;
					which = one;
				} else if (far < second) {
					second = far;
				}
			}
		}
		color *= 0.86 + 0.3 * hash(which * 1.7 + drift);
		vec2 on = at - which - 0.5;
		if (second - nearest < 0.13) {
			color *= 0.56;
		} else if (on.y < -0.12 && second - nearest < 0.36) {
			color *= 1.17;
		} else if (on.y > 0.2) {
			color *= 0.88;
		}
	} else if (surface == 4) {
		float bend = noise(p / 60.0 + drift) * 46.0 + noise(p / 19.0) * 5.0;
		float ripple = fract((p.y + bend + p.x * 0.18) / 13.0);
		float strength = step(0.4, clouds(p / 120.0 + 40.0 + drift) + dither * 0.14);
		if (ripple < 0.16) {
			color *= 1.0 - 0.13 * strength;
		} else if (ripple < 0.32) {
			color *= 1.0 + 0.07 * strength;
		}
	}
	if (surface == 1) {
		vec2 stone = vec2(62.0, 42.0);
		float row = floor(p.y / stone.y);
		float along = p.x + hash(vec2(row, drift)) * stone.x + row * 23.0;
		float column = floor(along / stone.x);
		if (hash(vec2(column * 3.1, row + drift)) > 0.78) {  // some are two smaller ones
			stone.x *= 0.5;
			column = floor(along / stone.x) + 0.5;
		}
		vec2 in_it = vec2(mod(along, stone.x), mod(p.y, stone.y));
		vec2 near = min(in_it, stone - 1.0 - in_it);
		float worn = noise(p / 5.0) * 2.4;
		float edge = min(near.x, near.y) + min(max(near.x, near.y), 3.0) * 0.5 - 1.5;
		color *= 0.86 + 0.28 * hash(vec2(column, row * 7.0 + drift));
		if (edge < worn - 0.4) {
			color = soil[0] * 0.62;
		} else if (in_it.y < 4.0 + worn || in_it.x < 3.0 + worn) {
			color *= 1.2;
		}
		float crack = abs(noise(p / 19.0 + column * 5.0) - 0.5);
		if (crack < 0.012 && hash(vec2(column, row)) > 0.6) {
			color *= 0.62;
		}
	}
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
	if (sun != vec2(0.0)) {
		vec3 from = texture(soft, uv - sun / room).rgb;
		vec3 half_way = texture(soft, uv - sun * 0.5 / room).rgb;
		float dark = max(max(1.0 - from.r, 1.0 - half_way.r), max(from.b, half_way.b)) * (1.0 - cell.g * 0.6);
		if (dark + (dither - 0.5) * 0.25 > 0.5) {
			color *= vec3(0.66, 0.62, 0.72);
		}
	}
	float light = 0.0;
	for (int i = 0; i < light_count; i++) {
		vec2 off = (p - room / 2.0 - lights[i].xy) * vec2(1.0, 1.35);
		light = max(light, 1.0 - length(off) / lights[i].z);
	}
	float lit = floor(clamp(light, 0.0, 1.0) * 4.0 + (dither - 0.5) * 0.95 + 0.5) / 4.0;
	color += glow * lit * 0.62 + color * lit * 0.35;
	for (int i = 0; i < shaft_count; i++) {
		vec2 off = p - room / 2.0 - shafts[i].xy;
		off.x += off.y * 0.45;
		vec2 part = abs(off) / (shafts[i].z * vec2(1.0, 0.62));
		float inside = 1.0 - smoothstep(0.78, 1.12, max(part.x, part.y));
		float bars = min(abs(off.x), abs(off.y)) < 3.0 ? 0.45 : 1.0;  // of the hatch
		float around_it = 0.4 * (1.0 - smoothstep(0.0, 2.1, length(off / shafts[i].z * vec2(1.0, 1.3))));
		float bright = floor(max(inside * bars, around_it) * 5.0 + (dither - 0.5) * 0.95 + 0.5) / 5.0;
		color += (color * 0.55 + daylight * 0.11) * bright;
	}
	for (int i = 0; i < door_count; i++) {
		float far = 1.0 - length(p - room / 2.0 - doors[i].xy) / 118.0;
		float day = floor(clamp(far, 0.0, 1.0) * 5.0 + (dither - 0.5) * 0.95 + 0.5) / 5.0 * doors_open;
		color += mix(vec3(0.42, 0.34, 0.16), vec3(0.5, 0.05, 0.07), doors[i].z) * day;
	}
	// It goes on a little under the walls, so nothing black shows between them.
	float under = texture(soft, uv).r + (noise(p / 6.0) - 0.5) * 0.12;
	bool covered = cell.r < 0.5;
	COLOR = vec4(covered ? color * mix(0.6, 1.0, smoothstep(0.15, 0.45, open)) : color, !covered || under > 0.13 || open > 0.36 ? 1.0 : 0.0);
}
