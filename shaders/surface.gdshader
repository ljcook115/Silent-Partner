shader_type spatial;
// Procedural building materials, patterned in world space (or object space for things that move).
// mode: 0 paint, 1 brick, 2 concrete, 3 drywall, 4 wood, 5 leather, 6 brushed metal, 7 cardboard, 8 fabric,
// 9 drywall cut through, 10 reinforced concrete cut through
uniform int mode = 0;
uniform bool local = false;
uniform vec3 tint : source_color = vec3(0.3);
uniform float rough = 0.6;
uniform float metal = 0.0;
varying vec3 wp;
varying vec3 wn;
varying vec3 lp;                    // position within the box, in metres
varying flat vec3 size;

float hash(vec2 p) {
	uvec2 v = uvec2(ivec2(floor(p * 256.0 + 0.5))) * 1664525u + 1013904223u;
	v.x += v.y * 1664525u;
	v.y += v.x * 1664525u;
	v ^= v >> 16u;
	v.x += v.y * 1664525u;
	v.y += v.x * 1664525u;
	return float((v.x ^ (v.x >> 16u)) >> 8u) / 16777215.0;
}
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) { return noise(p) * 0.5 + noise(p * 2.1 + 7.0) * 0.27 + noise(p * 4.3 + 3.0) * 0.15 + noise(p * 8.7) * 0.08; }
// Distance to the nearest cell border, for creases.
float cells(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	float a = 9.0, b = 9.0;
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 g = vec2(float(x), float(y));
		vec2 o = g + vec2(hash(i + g), hash(i + g + 17.0)) - f;
		float d = dot(o, o);
		if (d < a) { b = a; a = d; } else if (d < b) { b = d; }
	}
	return sqrt(b) - sqrt(a);
}

// Nearest pebble: x = distance to its edge, y = a random number for it.
vec2 pebble(vec2 p) {
	vec2 i = floor(p), f = fract(p), id = vec2(0.0);
	float a = 9.0, b = 9.0;
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 g = vec2(float(x), float(y));
		vec2 o = g + vec2(hash(i + g), hash(i + g + 17.0)) - f;
		float d = dot(o, o);
		if (d < a) { b = a; a = d; id = i + g; } else if (d < b) { b = d; }
	}
	return vec2(sqrt(b) - sqrt(a), hash(id + 41.0));
}

void vertex() {
	wp = local ? VERTEX : (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = local ? NORMAL : normalize(mat3(MODEL_MATRIX) * NORMAL);
	size = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	lp = VERTEX * size;
}

void fragment() {
	vec3 an = abs(normalize(wn));
	bool top = an.y > 0.6;
	vec2 p = top ? wp.xz : (an.x > an.z ? wp.zy : wp.xy);
	vec3 c = tint;
	float r = rough;
	float h = 0.0;
	if (mode == 0) {
		c *= 0.93 + 0.14 * fbm(p * 5.0);
		r += 0.12 * (fbm(p * 9.0) - 0.5);
	} else if (mode == 1) {
		vec2 b = top ? vec2(0.25, 0.125) : vec2(0.25, 0.0833);
		float row = floor(p.y / b.y);
		float x = p.x / b.x + 0.5 * mod(row, 2.0);
		vec2 id = vec2(floor(x), row);
		vec2 f = vec2(fract(x), fract(p.y / b.y));
		vec2 e = min(f, 1.0 - f) * b;
		float grout = 1.0 - smoothstep(0.004, 0.011, min(e.x, e.y));
		c *= (0.62 + 0.62 * hash(id + 3.0)) * (0.8 + 0.4 * fbm(p * 18.0));
		c = mix(c, vec3(0.20, 0.19, 0.175), grout);
		h = (1.0 - grout) * 0.008 + noise(p * 40.0) * 0.0016;
		r = 0.93;
	} else if (mode == 2) {
		float blot = fbm(p * 1.3);
		c *= 0.70 + 0.55 * blot + 0.12 * noise(p * 30.0);
		float pit = smoothstep(0.80, 0.9, noise(p * 17.0));
		c *= 1.0 - 0.35 * pit;
		h = -pit * 0.004 + noise(p * 30.0) * 0.001;
		if (!top) {
			vec2 g = abs(fract(p / vec2(1.2, 1.2)) - 0.5) * 1.2;
			float seam = smoothstep(0.590, 0.597, max(g.x, g.y));
			c *= 1.0 - 0.45 * seam;
			h -= seam * 0.004;
		}
		r = 0.86 + 0.1 * blot;
	} else if (mode == 3) {
		c *= 0.93 + 0.08 * fbm(p * 2.2);
		h = noise(p * 34.0) * 0.0009;
		if (!top) c = mix(c, c * 0.45, smoothstep(0.105, 0.095, wp.y)); // skirting board
		r = 0.92;
	} else if (mode == 4) {
		vec2 q = vec2(p.x * 1.4, p.y * 9.0);
		float ring = fbm(q + fbm(q * 0.6) * 1.8);
		float grain = noise(vec2(p.x * 5.0, p.y * 70.0));
		float line = 0.5 + 0.5 * sin(ring * 34.0);
		c *= 0.66 + 0.34 * line + 0.30 * grain;
		h = grain * 0.0006;
		r = rough + 0.16 * grain - 0.05;
	} else if (mode == 5) {
		float k = cells(p * 26.0);
		float crease = smoothstep(0.16, 0.0, k);
		c *= (0.86 + 0.3 * fbm(p * 5.0)) * (1.0 - 0.28 * crease);
		h = -crease * 0.0022;
		r = rough + 0.22 * crease;
	} else if (mode == 6) {
		float s = noise(vec2(p.x * 3.0, p.y * 90.0));
		c *= 0.86 + 0.24 * s;
		r = rough + 0.22 * s;
	} else if (mode == 7) {
		c *= 0.80 + 0.3 * fbm(p * 4.0) + 0.05 * sin(p.x * 260.0);
		float tape = top ? 1.0 - smoothstep(0.03, 0.034, abs(fract(p.y / 0.5) - 0.5) * 0.5) : 0.0;
		c = mix(c, c * vec3(1.25, 1.1, 0.8), tape * 0.6);
		r = mix(0.9, 0.35, tape);
	} else if (mode == 8) {
		float w = 0.5 + 0.25 * sin(p.x * 190.0) + 0.25 * sin(p.y * 190.0);
		c *= 0.78 + 0.2 * w + 0.16 * fbm(p * 7.0);
		h = w * 0.0006;
		r = 0.95;
	}
	if (mode == 9 || mode == 10) {
		bool runs_z = size.z > size.x;
		float across = runs_z ? lp.x : lp.z, along = runs_z ? wp.z : wp.x;
		float edge = (runs_z ? size.x : size.z) * 0.5 - abs(across);
		if (mode == 9) {
			// Plasterboard each side, steel studs and mineral wool between.
			float wool = fbm(vec2(along * 9.0, across * 30.0) + fbm(p * 26.0) * 2.0);
			vec3 inside = vec3(0.34, 0.23, 0.075) * (0.45 + 0.95 * wool);
			float s = abs(fract(along / 0.60) - 0.5) * 0.60;
			float stud = 1.0 - smoothstep(0.028, 0.032, s);
			float web = smoothstep(0.020, 0.024, s);
			inside = mix(inside, mix(vec3(0.035), vec3(0.36, 0.39, 0.42), web), stud);
			float board = 1.0 - smoothstep(0.050, 0.054, edge);
			c = mix(inside, tint * (0.92 + 0.10 * noise(p * 60.0)), board);
			c = mix(c, vec3(0.20, 0.15, 0.10), smoothstep(0.047, 0.050, edge) * board);
			h = board * 0.010 + wool * 0.006 * (1.0 - board);
			r = 0.9;
		} else {
			// Aggregate in cement, with two rows of steel bars.
			vec2 k = pebble(p * 15.0);
			float chip = smoothstep(0.10, 0.22, k.x) * step(0.45, k.y);
			c = tint * (0.66 + 0.30 * fbm(p * 5.0) + 0.08 * noise(p * 90.0));
			c = mix(c, tint * (0.55 + 0.75 * fract(k.y * 7.3)) * vec3(1.06, 1.0, 0.92), chip * 0.75);
			float bar = length(vec2((fract(along / 0.32) - 0.5) * 0.32, edge - 0.10));
			c = mix(c, vec3(0.030, 0.020, 0.015), 1.0 - smoothstep(0.024, 0.027, bar));
			c = mix(c, vec3(0.42, 0.20, 0.09), 1.0 - smoothstep(0.018, 0.021, bar));
			h = chip * 0.002;
			r = 0.88;
		}
	}
	ALBEDO = c;
	ROUGHNESS = clamp(r, 0.05, 1.0);
	METALLIC = metal;
	SPECULAR = mode == 3 || mode == 1 || mode >= 9 ? 0.2 : 0.45;
	// Bump from the height field, using screen-space derivatives.
	vec3 dx = dFdx(VERTEX), dy = dFdy(VERTEX);
	vec3 r1 = cross(dy, NORMAL), r2 = cross(NORMAL, dx);
	float det = dot(dx, r1);
	vec3 g = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
	NORMAL = normalize(abs(det) * NORMAL - g);
}
