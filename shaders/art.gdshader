shader_type spatial;
// Things that hang on walls. INSTANCE_CUSTOM: seed, kind, width / height.
// kind: 0 colour field, 1 geometric, 2 skyline, 3 ink hills, 4 brushwork, 5 whiteboard, 6 certificate, 7 screen, 8 clock, 9 poster, 10 warning
varying flat vec4 d;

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

// Four inks from one of six palettes.
vec3 ink(int set, int i) {
	vec3 a[24] = vec3[24](
		vec3(0.80, 0.72, 0.56), vec3(0.55, 0.10, 0.05), vec3(0.80, 0.30, 0.06), vec3(0.03, 0.05, 0.10),
		vec3(0.76, 0.74, 0.68), vec3(0.03, 0.12, 0.24), vec3(0.62, 0.40, 0.10), vec3(0.20, 0.38, 0.42),
		vec3(0.82, 0.78, 0.70), vec3(0.02, 0.02, 0.02), vec3(0.62, 0.06, 0.05), vec3(0.45, 0.43, 0.40),
		vec3(0.70, 0.74, 0.70), vec3(0.04, 0.16, 0.12), vec3(0.70, 0.52, 0.16), vec3(0.32, 0.44, 0.30),
		vec3(0.80, 0.66, 0.60), vec3(0.28, 0.05, 0.14), vec3(0.75, 0.28, 0.22), vec3(0.10, 0.10, 0.24),
		vec3(0.82, 0.80, 0.74), vec3(0.06, 0.22, 0.46), vec3(0.86, 0.60, 0.08), vec3(0.50, 0.10, 0.06));
	return a[set * 4 + i];
}
float box(vec2 p, vec2 a, vec2 b, float s) {
	vec2 k = smoothstep(a - s, a + s, p) * (1.0 - smoothstep(b - s, b + s, p));
	return k.x * k.y;
}
float stroke(float x, float w) { return 1.0 - smoothstep(w * 0.6, w, abs(x)); }

void vertex() { d = INSTANCE_CUSTOM; }

void fragment() {
	float seed = floor(d.x * 997.0), aspect = d.z;
	int kind = int(d.y + 0.5);
	int set = int(hash(vec2(seed, 1.0)) * 5.999);
	vec2 u = vec2(UV.x, 1.0 - UV.y);
	vec2 p = vec2(u.x * aspect, u.y);       // square units
	vec3 c = ink(set, 0);
	float r = 0.75, glow = 0.0, h = 0.0;
	if (kind == 0) {
		c = ink(set, 1) * 0.8;
		float cut = mix(0.34, 0.64, hash(vec2(seed, 2.0)));
		float soft = 0.018 + 0.02 * fbm(p * 14.0);
		c = mix(c, ink(set, 2), box(u, vec2(0.08, cut + 0.03), vec2(0.92, 0.93), soft));
		c = mix(c, ink(set, 3), box(u, vec2(0.08, 0.07), vec2(0.92, cut - 0.03), soft));
		c *= 0.82 + 0.34 * fbm(p * vec2(5.0, 17.0) + seed);
		h = fbm(p * vec2(20.0, 90.0)) * 0.0010;
	} else if (kind == 1) {
		vec2 q = p * 3.0, id = floor(q), f = fract(q);
		float k = hash(id + seed);
		vec2 o = vec2(step(0.5, hash(id + seed + 3.0)), step(0.5, hash(id + seed + 5.0)));
		float arc = length(f - o);
		c = ink(set, int(hash(id + seed + 7.0) * 3.999));
		vec3 c2 = ink(set, int(hash(id + seed + 11.0) * 3.999));
		if (k < 0.45) c = mix(c, c2, 1.0 - smoothstep(0.98, 1.0, arc));
		else if (k < 0.70) c = mix(c, c2, 1.0 - smoothstep(0.44, 0.46, length(f - 0.5)));
		else if (k < 0.85) c = mix(c, c2, step(f.x, f.y));
	} else if (kind == 2) {
		c = mix(ink(set, 2), ink(set, 3) * 0.6, u.y);
		c = mix(c, vec3(0.95, 0.85, 0.62), 1.0 - smoothstep(0.085, 0.092, length(p - vec2(aspect * 0.68, 0.70))));
		for (int i = 0; i < 3; i++) {
			float fi = float(i);
			float x = p.x * (9.0 - fi * 2.0) + seed + fi * 7.0;
			float tall = (0.62 - fi * 0.15) * (0.45 + 0.55 * hash(vec2(floor(x), fi + 1.0)));
			float on = step(u.y, tall);
			vec2 w = fract(vec2(x * 5.0, u.y * 46.0));
			float lit = step(0.72, hash(floor(vec2(x * 5.0, u.y * 46.0)) + fi)) * step(0.3, w.x) * step(0.4, w.y);
			vec3 b = mix(ink(set, 1), vec3(0.015), 0.30 + fi * 0.3);
			c = mix(c, mix(b, vec3(0.90, 0.68, 0.32), lit * 0.8), on);
		}
	} else if (kind == 3) {
		c = vec3(0.74, 0.71, 0.64);
		for (int i = 0; i < 5; i++) {
			float fi = float(i);
			float line = 0.74 - fi * 0.14 + 0.16 * (fbm(vec2(p.x * (1.6 + fi * 0.5) + seed + fi * 5.0, fi)) - 0.5) * 2.0;
			c = mix(c, mix(vec3(0.42, 0.47, 0.50), vec3(0.03, 0.045, 0.06), fi / 4.0), smoothstep(line + 0.006, line - 0.006, u.y) * 0.92);
			c = mix(c, vec3(0.74, 0.71, 0.64), smoothstep(line - 0.02, line - 0.15, u.y) * 0.30);
		}
		c = mix(c, vec3(0.55, 0.07, 0.04), 1.0 - smoothstep(0.055, 0.060, length(p - vec2(aspect * 0.30, 0.83))));
	} else if (kind == 4) {
		c = ink(set, 0);
		for (int i = 0; i < 7; i++) {
			float fi = float(i) + seed;
			float a = hash(vec2(fi, 1.0)) * 3.1416;
			vec2 q = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * (p - vec2(hash(vec2(fi, 2.0)) * aspect, hash(vec2(fi, 3.0))));
			float wide = mix(0.03, 0.16, hash(vec2(fi, 4.0)));
			float dry = fbm(vec2(q.x * 3.0, q.y * 60.0 + fi));
			float on = smoothstep(wide, wide * 0.8, abs(q.y + 0.05 * sin(q.x * 4.0 + fi))) * smoothstep(0.5, 0.42, abs(q.x)) * smoothstep(0.24, 0.42, dry);
			c = mix(c, ink(set, 1 + int(hash(vec2(fi, 5.0)) * 2.999)), on);
			h += on * dry * 0.0012;
		}
	} else if (kind == 5) {
		c = vec3(0.80, 0.82, 0.83);
		r = 0.12;
		vec3 pen = vec3(0.03, 0.08, 0.32);
		for (int i = 0; i < 6; i++) {
			float y = 0.86 - float(i) * 0.085;
			float len = mix(0.16, 0.42, hash(vec2(seed, float(i))));
			float on = step(0.07, u.x) * step(u.x, 0.07 + len) * step(0.16, noise(vec2(u.x * 90.0 + float(i) * 9.0, seed)));
			c = mix(c, i == 0 ? vec3(0.45, 0.03, 0.03) : pen, stroke(u.y - y - 0.010 * sin(u.x * 170.0 + float(i) * 3.0), 0.0075) * on);
		}
		vec2 g = (u - vec2(0.60, 0.20)) / vec2(0.33, 0.62);
		c = mix(c, vec3(0.02), max(stroke(g.x, 0.012) * step(0.0, g.y) * step(g.y, 1.0), stroke(g.y, 0.010) * step(0.0, g.x) * step(g.x, 1.0)));
		float rise = 0.10 + 0.72 * g.x * g.x + 0.07 * sin(g.x * 14.0 + seed);
		c = mix(c, vec3(0.03, 0.30, 0.10), stroke(g.y - rise, 0.018) * step(0.0, g.x) * step(g.x, 0.98));
		c = mix(c, vec3(0.50, 0.03, 0.03), stroke(length((g - vec2(0.88, 0.70)) * vec2(1.0, 1.4)) - 0.16, 0.014));
	} else if (kind == 6) {
		c = vec3(0.78, 0.73, 0.60);
		float edge = min(min(p.x, aspect - p.x), min(p.y, 1.0 - p.y));
		c = mix(c, vec3(0.30, 0.20, 0.07), stroke(edge - 0.07, 0.010));
		c = mix(c, vec3(0.05), box(u, vec2(0.28, 0.70), vec2(0.72, 0.78), 0.004) * step(0.25, noise(vec2(u.x * 60.0, seed))));
		for (int i = 0; i < 4; i++) c = mix(c, vec3(0.16), stroke(u.y - 0.58 + float(i) * 0.075, 0.008) * step(0.22, u.x) * step(u.x, 0.78) * step(0.3, noise(vec2(u.x * 80.0, seed + float(i)))));
		c = mix(c, vec3(0.45, 0.05, 0.04), 1.0 - smoothstep(0.060, 0.066, length(p - vec2(aspect * 0.74, 0.20))));
	} else if (kind == 7) {
		vec3 s = vec3(0.012, 0.022, 0.035);
		vec2 g = fract(u * vec2(3.0, 2.0)), id = floor(u * vec2(3.0, 2.0));
		float k = hash(id + seed);
		vec3 hue = k < 0.5 ? vec3(0.12, 0.60, 0.72) : k < 0.8 ? vec3(0.95, 0.58, 0.14) : vec3(0.85, 0.16, 0.18);
		float frame_ = box(g, vec2(0.06, 0.08), vec2(0.94, 0.92), 0.004);
		s = mix(s, vec3(0.03, 0.05, 0.075), frame_);
		float bars = step(g.y, 0.16 + 0.6 * hash(vec2(floor(g.x * 9.0), k * 40.0))) * step(0.25, fract(g.x * 9.0)) * step(0.16, g.y);
		float curve = stroke(g.y - 0.25 - 0.5 * noise(vec2(g.x * 5.0 + k * 30.0, 1.0)), 0.022);
		s = mix(s, hue, frame_ * (hash(id + seed + 4.0) < 0.5 ? bars * 0.8 : curve));
		c = vec3(0.01);
		EMISSION = s * 1.1;
		r = 0.08;
	} else if (kind == 8) {
		vec2 q = (u - 0.5) * 2.0;
		float l = length(q), a = atan(q.x, q.y);
		if (l > 1.0) discard;
		c = mix(vec3(0.80, 0.79, 0.75), vec3(0.03), smoothstep(0.88, 0.90, l));
		float tick = step(0.74, l) * step(l, 0.84) * step(abs(fract(a / 6.2832 * 12.0 + 0.5) - 0.5), 0.06);
		vec2 hr = vec2(sin(seed), cos(seed)), mn = vec2(sin(seed * 12.0), cos(seed * 12.0));
		float hands = max(stroke(dot(q, vec2(hr.y, -hr.x)), 0.055) * step(0.0, dot(q, hr)) * step(l, 0.45), stroke(dot(q, vec2(mn.y, -mn.x)), 0.035) * step(0.0, dot(q, mn)) * step(l, 0.70));
		c = mix(c, vec3(0.02), max(tick, hands));
	} else if (kind == 9) {
		c = ink(set, 1);
		vec2 q = p - vec2(aspect * 0.5, 0.60);
		float shape = hash(vec2(seed, 8.0)) < 0.5 ? length(q) - 0.26 : max(abs(q.x) * 1.5 + q.y * 0.9 - 0.20, -q.y - 0.24);
		c = mix(c, ink(set, 2), 1.0 - smoothstep(-0.004, 0.004, shape));
		c = mix(c, ink(set, 0), stroke(shape - 0.05, 0.010));
		c = mix(c, ink(set, 0), box(u, vec2(0.12, 0.17), vec2(0.88, 0.235), 0.003) * step(0.18, noise(vec2(u.x * 26.0, seed))));
		c = mix(c, ink(set, 0), box(u, vec2(0.12, 0.10), vec2(0.62, 0.125), 0.003) * step(0.25, noise(vec2(u.x * 60.0, seed + 2.0))) * 0.8);
	} else {
		c = vec3(0.86, 0.58, 0.03);
		vec2 q = p - vec2(aspect * 0.5, 0.56);
		float tri = max(abs(q.x) * 1.73 + q.y - 0.30, -q.y - 0.26);
		c = mix(c, vec3(0.02), 1.0 - smoothstep(-0.004, 0.004, abs(tri + 0.03) - 0.028));
		c = mix(c, vec3(0.02), box(q, vec2(-0.028, -0.06), vec2(0.028, 0.12), 0.004));
		c = mix(c, vec3(0.02), 1.0 - smoothstep(0.030, 0.034, length(q + vec2(0.0, 0.13))));
		c = mix(c, vec3(0.02), box(u, vec2(0.12, 0.08), vec2(0.88, 0.17), 0.003) * step(0.2, noise(vec2(u.x * 40.0, seed))));
		r = 0.4;
	}
	if (kind < 5) {
		// White mount round framed prints.
		float mount = min(min(p.x, aspect - p.x), min(p.y, 1.0 - p.y));
		float m = 1.0 - smoothstep(0.070, 0.074, mount);
		c = mix(c, vec3(0.76, 0.74, 0.70), m * step(0.35, hash(vec2(seed, 20.0))));
	}
	ALBEDO = c;
	ROUGHNESS = r;
	SPECULAR = 0.35;
	vec3 dx = dFdx(VERTEX), dy = dFdy(VERTEX);
	vec3 r1 = cross(dy, NORMAL), r2 = cross(NORMAL, dx);
	float det = dot(dx, r1);
	NORMAL = normalize(abs(det) * NORMAL - sign(det) * (dFdx(h) * r1 + dFdy(h) * r2));
}
