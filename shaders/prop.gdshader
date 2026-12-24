shader_type spatial;
// Every piece of furniture. The mesh says which finish each vertex has (CUSTOM0.x), and the tables below
// hold its colour and pattern, filled in from scripts/props.gd. UV is in metres with U along the grain.
// UV2 is baked in Blender: x = how open the surface is to light, y = how sharp an outer edge it is.
// pattern: 0 plain, 1 wood, 2 leather, 3 cloth, 4 mesh, 5 brushed metal, 6 marble, 7 mineral, 8 cardboard, 9 print, 10 screen
uniform vec4 tint[64] : source_color;
uniform vec4 look[64];              // roughness, metal, glow, pattern
uniform int any_id = 0;             // the finish each placed piece can replace with its own
uniform float screens = 0.55;       // share of screens left on
varying flat int id;
varying flat float seed;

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

// What is on a monitor: a spreadsheet, a share price, a document, or somebody's card game.
vec3 desktop(vec2 u, float s, out float on) {
	on = step(fract(s * 91.7), screens);
	vec3 c = vec3(0.0);
	float kind = floor(fract(s * 13.3) * 4.0);
	vec2 v = vec2(u.x, 1.0 - u.y);
	if (kind < 1.0) {                                   // spreadsheet, one cell in the red
		vec2 g = v * vec2(7.0, 15.0), f = fract(g), i = floor(g);
		c = vec3(0.42, 0.50, 0.50);
		c *= 1.0 - 0.35 * step(0.94, max(f.x, f.y));
		float word = step(0.12, f.x) * step(f.x, 0.12 + 0.7 * hash(i + s * 9.0)) * step(0.3, f.y) * step(f.y, 0.7);
		c = mix(c, i.y < 1.0 ? vec3(0.8) : vec3(0.05, 0.09, 0.10), word);
		if (i.y < 1.0) c = mix(vec3(0.04, 0.26, 0.17), vec3(0.8), word);
		if (hash(i + 3.0 + s) > 0.95) c = mix(c, vec3(0.75, 0.05, 0.04), 0.8);
	} else if (kind < 2.0) {                            // candles
		c = vec3(0.004, 0.010, 0.020);
		float n = 34.0, k = floor(v.x * n), t = floor(TIME * 0.7);
		float a = 0.25 + 0.5 * fbm(vec2((k + t) * 0.13, s * 40.0)), b = 0.25 + 0.5 * fbm(vec2((k + t + 1.0) * 0.13, s * 40.0));
		float fx = abs(fract(v.x * n) - 0.5);
		float body = step(fx, 0.34) * step(min(a, b) - 0.012, u.y) * step(u.y, max(a, b) + 0.012);
		float wick = step(fx, 0.07) * step(min(a, b) - 0.06, u.y) * step(u.y, max(a, b) + 0.06);
		c += (b > a ? vec3(0.05, 0.75, 0.35) : vec3(0.85, 0.08, 0.06)) * max(body, wick);
		c += vec3(0.03, 0.06, 0.08) * step(0.96, fract(u.y * 6.0));
	} else if (kind < 3.0) {                            // a memo
		c = vec3(0.10, 0.13, 0.17);
		if (abs(v.x - 0.5) < 0.30 && v.y > 0.08) {
			c = vec3(0.62, 0.62, 0.58);
			float row = floor(v.y * 22.0);
			float ink = step(0.24, v.x) * step(v.x, 0.42 + 0.34 * hash(vec2(row, s * 7.0))) * step(0.35, fract(v.y * 22.0)) * step(fract(v.y * 22.0), 0.65) * step(0.16, v.y);
			c = mix(c, vec3(0.06), ink);
		}
	} else {                                            // cards
		c = vec3(0.01, 0.20, 0.09);
		vec2 g = v * vec2(7.0, 3.0), f = fract(g), i = floor(g);
		float card = step(0.10, f.x) * step(f.x, 0.90) * step(0.08, f.y) * step(f.y, 0.92) * step(0.25, hash(i + s * 3.0));
		c = mix(c, vec3(0.70), card);
		c = mix(c, hash(i + 8.0) > 0.5 ? vec3(0.65, 0.03, 0.03) : vec3(0.03), card * step(length((f - vec2(0.5)) * vec2(1.0, 1.6)), 0.20));
	}
	return c * smoothstep(0.0, 0.012, min(min(u.x, 1.0 - u.x), min(u.y, 1.0 - u.y)));
}

void vertex() {
	id = int(CUSTOM0.x * 255.0 + 0.5);
	if (id == any_id && INSTANCE_CUSTOM.x > 0.5) id = int(INSTANCE_CUSTOM.x + 0.5);
	seed = hash(MODEL_MATRIX[3].xz * 0.37 + 5.0);
}

void fragment() {
	vec4 l = look[id];
	vec3 c = tint[id].rgb;
	int mode = int(l.w + 0.5);
	vec2 p = UV;
	float r = l.x, h = 0.0, spec = 0.45;
	float open = UV2.x, edge = UV2.y;
	float px = length(fwidth(p));                       // fine patterns fade out before they shimmer
	float fine = 1.0 - smoothstep(0.0015, 0.005, px);
	vec3 glow = c * l.z;
	if (mode != 10) p += floor(seed * 8.0) * 3.7;
	if (mode == 0) {
		c *= 0.94 + 0.12 * noise(p * 9.0);
		r += 0.10 * (noise(p * 23.0) - 0.5);
		c = mix(c, c * 1.5 + 0.012, edge * 0.35);
	} else if (mode == 1) {
		vec2 q = vec2(p.x * 1.4, p.y * 9.0);
		float ring = fbm(q + fbm(q * 0.6) * 1.8);
		float grain = noise(vec2(p.x * 5.0, p.y * 70.0));
		c *= 0.62 + 0.36 * (0.5 + 0.5 * sin(ring * 34.0)) + 0.34 * mix(0.5, grain, 1.0 - smoothstep(0.004, 0.02, px));
		h = grain * 0.0005 * fine;
		r += 0.16 * grain - 0.05;
		c = mix(c, c * 1.7 + vec3(0.02, 0.012, 0.006), edge * 0.45);
	} else if (mode == 2) {
		float crease = smoothstep(0.16, 0.0, cells(p * 80.0)) * (1.0 - smoothstep(0.0008, 0.0030, px));
		float worn = fbm(p * 4.0);
		c *= (0.80 + 0.40 * worn) * (1.0 - 0.16 * crease);
		c = mix(c, c * 1.9 + vec3(0.022, 0.012, 0.008), smoothstep(0.55, 0.85, worn) * 0.30 + edge * 0.30);
		h = -crease * 0.0004;
		r += 0.10 * crease - 0.06 * worn;
	} else if (mode == 3) {
		float w = 0.5 + (0.25 * sin(p.x * 1300.0) + 0.25 * sin(p.y * 1300.0)) * fine;
		c *= 0.76 + 0.22 * w + 0.22 * fbm(p * 9.0);
		h = w * 0.0002 * fine;
		spec = 0.15;
	} else if (mode == 4) {
		vec2 g = abs(fract(p * 220.0 + vec2(0.0, 0.5) * floor(p.x * 220.0)) - 0.5);
		c *= mix(0.8, 0.35 + 1.0 * step(0.28, max(g.x, g.y)), fine);
		spec = 0.2;
	} else if (mode == 5) {
		float s = noise(vec2(p.x * 3.0, p.y * 90.0));
		c *= 0.92 + 0.13 * s;
		r += 0.20 * s;
		c = mix(c, c * 1.4 + 0.02, edge * 0.5);
	} else if (mode == 6) {
		float w = fbm(p * 1.9 + fbm(p * 1.3 + 4.0) * 2.2);
		float vein = pow(1.0 - abs(2.0 * w - 1.0), 46.0) + 0.35 * pow(1.0 - abs(2.0 * fbm(p * 4.6 + w * 3.0) - 1.0), 60.0);
		bool pale = c.r > 0.2;
		c = mix(c * (0.75 + 0.5 * w), pale ? vec3(0.17, 0.16, 0.15) : vec3(0.36, 0.26, 0.12), clamp(vein, 0.0, 1.0) * (pale ? 0.50 : 0.60));
		c = mix(c, c * 1.5 + 0.02, edge * 0.4);
		spec = 0.6;
	} else if (mode == 7) {
		float blot = fbm(p * 14.0);
		c *= 0.66 + 0.6 * blot;
		h = noise(p * 160.0) * 0.0006 * fine;
		spec = 0.2;
	} else if (mode == 8) {
		c *= 0.80 + 0.28 * fbm(p * 6.0) + 0.05 * sin(p.x * 500.0) * fine;
		c = mix(c, c * 1.35, edge * 0.5);
		spec = 0.15;
	} else if (mode == 9) {
		vec2 q = vec2(p.y, p.x);
		float row = floor(q.y / 0.0085), f = fract(q.y / 0.0085);
		float word = step(0.25, noise(vec2(q.x * 95.0, row * 7.0))) * step(0.30, f) * step(f, 0.62) * step(0.16, hash(vec2(row, floor(q.x * 3.0))));
		c *= 1.0 - mix(0.12, 0.55 * word, 1.0 - smoothstep(0.001, 0.003, px));
		spec = 0.15;
	} else {
		float on;
		vec3 d = desktop(UV, fract(seed * 7.0 + open * 0.0), on);
		c = vec3(0.006, 0.007, 0.009);
		glow = d * on * l.z;
	}
	c *= 0.94 + 0.12 * fract(seed * 17.0);              // no two pieces came from the same batch
	ALBEDO = c * mix(0.55, 1.0, open);
	EMISSION = glow;
	ROUGHNESS = clamp(r, 0.05, 1.0);
	METALLIC = l.y;
	SPECULAR = spec * mix(0.4, 1.0, open);
	AO = open;
	AO_LIGHT_AFFECT = 0.55;
	if (h != 0.0) {
		vec3 dx = dFdx(VERTEX), dy = dFdy(VERTEX);
		vec3 r1 = cross(dy, NORMAL), r2 = cross(NORMAL, dx);
		float det = dot(dx, r1);
		NORMAL = normalize(abs(det) * NORMAL - sign(det) * (dFdx(h) * r1 + dFdy(h) * r2));
	}
}
