shader_type spatial;
// The cut-through top of a wall. What it is made of follows the wall round corners: each piece is told how wide the
// opening to the next piece is on every side (INSTANCE_CUSTOM: +x, +z, -x, -z, or 0 where the wall ends), and
// measures its distance to the true outline from that.
// mode: 1 brick, 9 drywall, 10 reinforced concrete
#include "damage.gdshaderinc"
uniform int mode = 1;
uniform vec3 tint : source_color = vec3(0.3);
varying vec3 wp;
varying vec3 wn;
varying vec2 lp;
varying flat vec2 half_size;
varying flat vec4 open;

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
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
	vec2 size = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[2].xyz));
	half_size = size * 0.5;
	lp = VERTEX.xz * size;
	open = INSTANCE_CUSTOM;
}

// Distance to one side. `gap` is half the width of the opening in it, `t` how far along the side we are.
float side(float to, float t, float gap) { return max(to, max(0.0, gap - abs(t))); }

void fragment() {
	float hurt = 0.0, gone = -1.0;
	if (mode == 9) {
		hurt = texture(damage, wp.xz / extent).r;
		gone = missing(hurt, wp);
		if (gone > 0.0) discard;
	}
	vec2 p = abs(wn.y) > 0.6 ? wp.xz : (abs(wn.x) > abs(wn.z) ? wp.zy : wp.xy);
	float edge = min(min(side(half_size.x - lp.x, lp.y, open.x), side(half_size.y - lp.y, lp.x, open.y)),
		min(side(half_size.x + lp.x, lp.y, open.z), side(half_size.y + lp.y, lp.x, open.w)));
	bool joint = (open.x > 0.0 || open.z > 0.0) && (open.y > 0.0 || open.w > 0.0);
	bool runs_z = !joint && (open.y > 0.0 || open.w > 0.0 || half_size.y > half_size.x);
	float along = runs_z ? wp.z : wp.x, across = runs_z ? lp.x : lp.y;
	vec3 c = tint;
	float h = 0.0, r = 0.9;
	if (mode == 1) {
		vec2 b = vec2(0.25, 0.125);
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
	} else if (mode == 9) {
		// Plasterboard each side, steel studs and mineral wool between. A box of studs stands in every corner.
		float wool = fbm(joint ? p * 13.0 + fbm(p * 26.0) * 2.0 : vec2(along * 9.0, across * 30.0) + fbm(p * 26.0) * 2.0);
		vec3 inside = vec3(0.34, 0.23, 0.075) * (0.45 + 0.95 * wool);
		float s = joint ? max(abs(lp.x), abs(lp.y)) - 0.030 : abs(fract(along / 0.60) - 0.5) * 0.60;
		float stud = 1.0 - smoothstep(0.028, 0.032, s);
		float web = smoothstep(0.020, 0.024, s);
		inside = mix(inside, mix(vec3(0.035), vec3(0.36, 0.39, 0.42), web), stud);
		float board = 1.0 - smoothstep(0.050, 0.054, edge);
		c = mix(inside, tint * (0.92 + 0.10 * noise(p * 60.0)), board);
		c = mix(c, vec3(0.20, 0.15, 0.10), smoothstep(0.047, 0.050, edge) * board);
		h = board * 0.010 + wool * 0.006 * (1.0 - board);
	} else {
		// Aggregate in cement, with two rows of steel bars that turn the corner with the wall.
		vec2 k = pebble(p * 15.0);
		float chip = smoothstep(0.10, 0.22, k.x) * step(0.45, k.y);
		c = tint * (0.66 + 0.30 * fbm(p * 5.0) + 0.08 * noise(p * 90.0));
		c = mix(c, tint * (0.55 + 0.75 * fract(k.y * 7.3)) * vec3(1.06, 1.0, 0.92), chip * 0.75);
		vec2 q = joint ? abs(lp) - (half_size - 0.10) : vec2((fract(along / 0.32) - 0.5) * 0.32, edge - 0.10);
		float bar = length(q);
		c = mix(c, vec3(0.030, 0.020, 0.015), 1.0 - smoothstep(0.024, 0.027, bar));
		c = mix(c, vec3(0.42, 0.20, 0.09), 1.0 - smoothstep(0.018, 0.021, bar));
		h = chip * 0.002;
		r = 0.88;
	}
	if (hurt > 0.02) {
		vec2 crack = chunk(on_wall(wp) * 6.5 + vec2(0.0, (runs_z ? lp.x : lp.y) * 6.5));
		float line = (1.0 - smoothstep(0.02, 0.07, crack.x)) * smoothstep(0.12, 0.5, hurt);
		c = mix(c, vec3(0.03), line * 0.85);
		c = mix(c, vec3(0.62, 0.60, 0.55), smoothstep(-0.10, -0.03, gone) * 0.8);
	}
	ALBEDO = c;
	ROUGHNESS = r;
	SPECULAR = 0.2;
	vec3 dx = dFdx(VERTEX), dy = dFdy(VERTEX);
	vec3 r1 = cross(dy, NORMAL), r2 = cross(NORMAL, dx);
	float det = dot(dx, r1);
	NORMAL = normalize(abs(det) * NORMAL - sign(det) * (dFdx(h) * r1 + dFdy(h) * r2));
}
