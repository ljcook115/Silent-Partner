shader_type spatial;
// Office wall finishes, patterned in world space. The wall's structure shows only on its top edge.
// mode: 0 paint, 1 two-tone paint, 2 veneer panels, 3 timber slats, 4 stone slabs, 5 fabric panels, 6 wainscot, 7 tile
#include "damage.gdshaderinc"
uniform int mode = 0;
uniform vec3 tint : source_color = vec3(0.6);
uniform vec3 tint2 : source_color = vec3(0.3);
uniform vec3 trim : source_color = vec3(0.1);
varying vec3 wp;
varying vec3 wn;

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

// Distance to the edge of a repeating panel, in metres.
float inset(vec2 p, vec2 size) {
	vec2 f = abs(fract(p / size) - 0.5) * size;
	vec2 e = size * 0.5 - f;
	return min(e.x, e.y);
}
vec3 timber(vec3 c, vec2 p, float seed) {
	vec2 q = vec2(p.x * 7.0 + seed * 13.0, p.y * 0.9 + seed * 5.0);
	float ring = fbm(q + fbm(q * vec2(0.5, 0.7)) * 1.6);
	float grain = noise(vec2(p.x * 160.0 + seed * 31.0, p.y * 5.0));
	return c * (0.72 + 0.26 * (0.5 + 0.5 * sin(ring * 26.0)) + 0.22 * grain) * (0.88 + 0.24 * hash(vec2(seed, 3.0)));
}
float marble(vec2 p) { return pow(1.0 - abs(fbm(p * 1.1 + fbm(p * 1.9) * 1.7) * 2.0 - 1.0), 8.0); }

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec2 hurt = texture(damage, (wp - normalize(wn) * 0.06).xz / extent).rg;
	bool hollow = hurt.g < 0.25;
	float gone = missing(hurt.r, wp);
	if (hollow && gone > 0.0) discard;
	vec3 an = abs(normalize(wn));
	vec2 p = an.y > 0.6 ? wp.xz : vec2(an.x > an.z ? wp.z : wp.x, wp.y);
	vec3 c = tint;
	float r = 0.62, h = 0.0, spec = 0.3, metal = 0.0;
	float roller = noise(p * 260.0) * 0.00012;
	if (mode == 0) {
		c *= 0.965 + 0.05 * fbm(p * 1.7);
		h = roller;
	} else if (mode == 1) {
		float low = step(p.y, 1.05);
		c = mix(tint, tint2, low) * (0.965 + 0.05 * fbm(p * 1.7));
		float rail = 1.0 - smoothstep(0.020, 0.026, abs(p.y - 1.05));
		c = mix(c, trim, rail);
		h = roller + rail * 0.006;
	} else if (mode == 2) {
		// Book-matched veneer with dark shadow gaps.
		vec2 size = vec2(1.0, 1.16);
		vec2 q = p - vec2(0.0, 0.10);
		vec2 id = floor(q / size);
		float e = inset(q, size);
		float side = fract(id.x * 0.5) < 0.25 ? 1.0 : -1.0;
		vec2 g = vec2((fract(q.x / size.x) - 0.5) * side, p.y);
		c = timber(tint, g, hash(vec2(floor(id.x * 0.5), id.y)));
		float gap = 1.0 - smoothstep(0.005, 0.009, e);
		c = mix(c, vec3(0.012), gap);
		h = -gap * 0.006;
		r = mix(0.36, 0.9, gap);
		spec = 0.45;
	} else if (mode == 3) {
		float w = 0.085;
		float f = fract(p.x / w);
		float gap = step(0.62, f);
		float bow = clamp(1.0 - pow(abs(f / 0.62 - 0.5) * 2.0, 6.0), 0.0, 1.0);
		c = mix(timber(tint, p, hash(vec2(floor(p.x / w), 1.0))), vec3(0.010, 0.010, 0.012), gap);
		h = (1.0 - gap) * (0.012 + 0.004 * bow);
		r = mix(0.42, 0.95, gap);
		spec = 0.4 * (1.0 - gap);
	} else if (mode == 4) {
		vec2 size = vec2(1.5, 0.80);
		vec2 q = p + vec2(0.75 * mod(floor(p.y / size.y), 2.0), 0.0);
		vec2 id = floor(q / size);
		float e = inset(q, size);
		float joint = 1.0 - smoothstep(0.0025, 0.005, e);
		vec2 o = p + vec2(hash(id), hash(id + 9.0)) * 11.0;
		c = tint * (0.90 + 0.16 * fbm(o * 2.0));
		c = mix(c, tint2, marble(o) * 0.55);
		c *= 1.0 - 0.45 * joint;
		h = -joint * 0.003;
		r = 0.20 + 0.10 * fbm(o * 3.0) + 0.4 * joint;
		spec = 0.55;
	} else if (mode == 5) {
		vec2 size = vec2(0.60, 1.15);
		vec2 q = p - vec2(0.0, 0.10);
		vec2 id = floor(q / size);
		float e = inset(q, size);
		float k = hash(id + 2.0);
		c = mix(tint, tint2, step(0.80, k)) * (0.90 + 0.20 * hash(id + 5.0));
		c *= 0.88 + 0.12 * sin(p.x * 1500.0) * sin(p.y * 1500.0) + 0.08 * fbm(p * 40.0);
		h = smoothstep(0.0, 0.05, e) * 0.012;
		c *= mix(0.35, 1.0, smoothstep(0.0, 0.010, e));
		r = 0.95;
		spec = 0.12;
	} else if (mode == 6) {
		// Raised panels up to a chair rail, paint above.
		float low = step(p.y, 1.02);
		vec2 q = vec2(p.x, p.y - 0.12);
		float e = inset(q, vec2(0.82, 0.90));
		float bevel = smoothstep(0.075, 0.085, e) - smoothstep(0.115, 0.150, e);
		float rail = 1.0 - smoothstep(0.034, 0.040, abs(p.y - 1.02));
		c = mix(tint2 * (0.965 + 0.05 * fbm(p * 1.7)), timber(tint, p, hash(vec2(floor(p.x / 0.82), 2.0))), max(low, rail));
		c *= 1.0 - 0.35 * bevel * low * (1.0 - rail);
		h = (low * (-0.010 * bevel) + rail * 0.012);
		r = mix(0.62, 0.32, max(low, rail));
		spec = 0.42;
	} else {
		vec2 size = vec2(0.20, 0.10);
		vec2 id = floor(p / size);
		float e = inset(p, size);
		float grout = 1.0 - smoothstep(0.0025, 0.0050, e);
		c = tint * (0.80 + 0.36 * hash(id + 3.0));
		c = mix(c, vec3(0.42, 0.41, 0.39), grout);
		h = -grout * 0.002 + smoothstep(0.0, 0.018, e) * 0.0008;
		r = mix(0.12, 0.8, grout);
		spec = 0.55;
	}
	// Skirting board.
	float base = 1.0 - smoothstep(0.094, 0.098, wp.y);
	if (an.y < 0.6 && mode != 4) {
		c = mix(c, trim, base);
		h = mix(h, 0.012 - 0.004 * smoothstep(0.078, 0.094, wp.y), base);
		r = mix(r, 0.38, base);
	}
	if (hurt.r > 0.02 && an.y < 0.6) {
		vec2 q = on_wall(wp);
		// Cracks run out from the damage, then the finish comes away from whatever is under it.
		vec2 crack = chunk(q * 6.5);
		float line = (1.0 - smoothstep(0.010, 0.035, crack.x)) * smoothstep(0.10, 0.45, hurt.r);
		c = mix(c * mix(1.0, 0.86 + 0.2 * crack.y, smoothstep(0.1, 0.4, hurt.r)), vec3(0.05, 0.045, 0.04), line * 0.8);
		h -= line * 0.003;
		float bare = hollow ? smoothstep(-0.13, -0.07, gone) : smoothstep(0.0, 0.05, hurt.r + (chunk(q * 9.0).y - 0.5) * 0.35 + (dnoise(q * 40.0) - 0.5) * 0.10 - 0.42 - 0.35 * smoothstep(0.1, 0.8, abs(wp.y - 1.3)));
		vec3 under = vec3(0.66, 0.64, 0.59) * (0.86 + 0.2 * dnoise(q * 70.0));
		if (hurt.g > 0.75) {
			vec2 b = vec2(0.25, 0.0833);
			float row = floor(q.y / b.y), x = q.x / b.x + 0.5 * mod(row, 2.0);
			vec2 e = min(vec2(fract(x), fract(q.y / b.y)), 1.0 - vec2(fract(x), fract(q.y / b.y))) * b;
			float grout = 1.0 - smoothstep(0.004, 0.011, min(e.x, e.y));
			under = mix(vec3(0.25, 0.055, 0.03) * (0.6 + 0.7 * dhash(vec2(floor(x), row))), vec3(0.20, 0.19, 0.175), grout) * (0.8 + 0.4 * dnoise(q * 50.0));
		} else if (!hollow) {
			under = vec3(0.24, 0.225, 0.205) * (0.6 + 0.6 * dnoise(q * 26.0));
		}
		c = mix(c, under, bare);
		h = mix(h, -0.012, bare);
		r = mix(r, 0.94, max(bare, line));
		spec = mix(spec, 0.15, bare);
	}
	ALBEDO = c;
	ROUGHNESS = clamp(r, 0.05, 1.0);
	SPECULAR = spec;
	METALLIC = metal;
	vec3 dx = dFdx(VERTEX), dy = dFdy(VERTEX);
	vec3 r1 = cross(dy, NORMAL), r2 = cross(NORMAL, dx);
	float det = dot(dx, r1);
	NORMAL = normalize(abs(det) * NORMAL - sign(det) * (dFdx(h) * r1 + dFdy(h) * r2));
}
