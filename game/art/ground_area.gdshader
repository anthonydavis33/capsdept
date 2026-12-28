shader_type canvas_item;
// Areas on the floor, in whole pixels. Used by swing_marker.gd and patch.gd.
// style 3: whatever is drawn, in its own color, as glowing ground.
// style 0: the ground glows where an attack will land. A front runs from the middle to the edge and
//          gets there when the attack does. 1: drifting fog. 2: settled powder.

uniform int style = 0;
uniform float radius = 40.0;
uniform float lane = 0.0;  // length to the right, or 0 for a circle
uniform float share = 1.0;  // how much of the warning is over
uniform float strength = 1.0;
uniform vec4 tint : source_color = vec4(1.0, 0.6, 0.1, 0.4);
uniform float seed = 0.0;
varying vec2 at;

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

void vertex() {
	at = VERTEX;
}

void fragment() {
	vec2 p = floor(at / 2.0) * 2.0 + 1.0;  // twice as big as the art's pixels
	float dither = bayer(floor(at / 2.0));
	float far;  // from the edge, inwards
	float along;  // 0 in the middle or at the start, 1 at the edge or the end
	if (lane > 0.0) {
		far = min(radius - abs(p.y), min(p.x, lane - p.x));
		along = p.x / lane;
	} else {
		far = radius - length(p);
		along = length(p) / radius;
	}
	vec3 color = tint.rgb;
	float alpha = 0.0;
	if (style == 0) {
		float rough = noise(p / 7.0 + seed);
		float cracks = 1.0 - abs(noise(p / 15.0 + seed * 3.0) * 2.0 - 1.0) * 8.0;
		float heat = 0.12 + 0.2 * step(along, share);  // the front has been here
		heat += 0.35 * max(0.0, 1.0 - abs(along - share) * max(radius, lane) / 7.0) * step(0.02, share) * step(share, 0.99);
		heat += 0.3 * max(cracks, 0.0) * step(along, share);
		heat += 0.3 * max(0.0, 1.0 - far / 12.0);
		alpha = floor(heat * 4.0 + dither) / 4.0;
		if (far < 3.0) {  // the edge is exact and always there, like embers
			float glow = noise(vec2(lane > 0.0 ? (p.x + p.y) / 6.0 : atan(p.y, p.x) * radius / 7.0, TIME * 3.0 + seed));
			alpha = 1.0;
			color = mix(tint.rgb * 0.75, tint.rgb + vec3(0.35, 0.3, 0.15), step(0.5, glow));
		} else {
			color = mix(tint.rgb, tint.rgb + vec3(0.3, 0.3, 0.1), step(0.62, alpha));
			alpha = min(alpha, 0.85) * mix(0.75, 1.0, rough);
			float burnt = far < 6.0 ? 0.8 : 0.3;  // so it shows on bright ground of its own color too
			color = mix(vec3(0.16, 0.05, 0.04), color, alpha / max(alpha, burnt));
			alpha = max(alpha, burnt);
		}
		alpha *= clamp(tint.a * 2.4, 0.0, 1.0);
	} else if (style == 3) {
		far = 1.0;
		float cracks = max(1.0 - abs(noise(p / 17.0 + 4.0) * 2.0 - 1.0) * 9.0, 0.0);
		float heat = COLOR.a * (0.75 + 0.5 * noise(p / 8.0 + vec2(TIME * 0.8, 0.0))) + cracks * COLOR.a * 0.45;
		alpha = floor(clamp(heat, 0.0, 1.0) * 5.0 + dither) / 5.0;
		color = COLOR.rgb + vec3(0.28, 0.25, 0.1) * step(0.62, alpha);
	} else if (style == 1) {
		vec2 q = p / 26.0;
		float fog = noise(q + vec2(TIME * 0.25, seed)) * 0.6 + noise(q * 2.2 - vec2(TIME * 0.35, 3.0)) * 0.4;
		float rim = clamp(far / 26.0, 0.0, 1.0);
		float thick = fog * 1.3 - 0.35 + 0.55 * (1.0 - rim) * step(0.0, far);
		alpha = floor(clamp(thick, 0.0, 1.0) * 4.0 + dither * 0.9) / 4.0;
		float edge = 5.0 * noise(vec2(atan(p.y, p.x) * 5.0, seed + TIME * 0.4));  // wisps, never further than the edge
		alpha *= step(edge, far);
		color = mix(tint.rgb * 0.88, tint.rgb * 1.08 + 0.04, step(0.55, fog));
		alpha *= tint.a;
	} else {
		float heap = noise(p / 13.0 + seed) * 0.7 + noise(p / 4.0 + seed) * 0.3;
		float rim = clamp(far / (radius * 0.35), 0.0, 1.0);
		alpha = step(dither * 0.75 + 0.1, heap * 0.75 + rim * 0.45 - 0.1) * step(0.0, far);
		color = mix(tint.rgb * 0.8, tint.rgb, step(0.5, heap));
		alpha *= tint.a;
	}
	COLOR = vec4(color, far < 0.0 ? 0.0 : alpha * strength);
}
