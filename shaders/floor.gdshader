shader_type spatial;
// Procedural office floors, patterned in world space. mode: 0 carpet, 1 marble, 2 wood, 3 raised tile
uniform int mode = 0;
uniform vec3 tint : source_color = vec3(0.2);
varying vec3 wp;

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
float fbm(vec2 p) { return noise(p) * 0.5 + noise(p * 2.1) * 0.27 + noise(p * 4.3) * 0.15 + noise(p * 8.7) * 0.08; }

void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec2 p = wp.xz;
	vec3 c = tint;
	float rough = 0.9;
	float spec = 0.3;
	float h = 0.0;
	if (mode == 0) {
		vec2 tile = floor(p);
		float weave = noise(p * 42.0) * 0.5 + noise(p * vec2(9.0, 60.0) * (mod(tile.x + tile.y, 2.0) < 0.5 ? 1.0 : -1.0)) * 0.5;
		c *= 0.78 + 0.34 * weave + 0.07 * hash(tile);
		h = weave * 0.0022;
		rough = 0.96;
		spec = 0.1;
	} else if (mode == 1) {
		vec2 q = p / 1.5;
		vec2 g = abs(fract(q) - 0.5);
		float line = smoothstep(0.492, 0.497, max(g.x, g.y));
		vec2 o = floor(q) * 7.3;
		float vein = pow(1.0 - abs(fbm(p * 0.9 + o + fbm(p * 1.7 + o) * 1.6) * 2.0 - 1.0), 9.0);
		c = c * (0.85 + 0.25 * fbm(p * 2.0 + o)) + vec3(0.13, 0.12, 0.10) * vein;
		c = mix(c, vec3(0.30, 0.21, 0.10), line * 0.55);
		rough = 0.20 + 0.16 * fbm(p * 3.0) + line * 0.3;
		spec = 0.6;
	} else if (mode == 2) {
		float row = floor(p.y / 0.16);
		float off = hash(vec2(row, 3.0)) * 2.0;
		float plank = floor((p.x + off) / 1.6);
		float k = hash(vec2(row, plank));
		float grain = noise(vec2(p.x * 3.0 + k * 40.0, p.y * 60.0));
		float gap = step(0.94, fract(p.y / 0.16)) + step(0.99, fract((p.x + off) / 1.6));
		c *= (0.72 + 0.4 * k + 0.22 * grain) * (1.0 - 0.6 * min(gap, 1.0));
		h = grain * 0.0004 - min(gap, 1.0) * 0.0015;
		rough = 0.34 + 0.2 * grain;
		spec = 0.5;
	} else {
		vec2 g = abs(fract(p / 0.6) - 0.5);
		float line = smoothstep(0.47, 0.49, max(g.x, g.y));
		c *= (0.9 + 0.15 * hash(floor(p / 0.6))) * (1.0 - line * 0.6);
		c *= 0.86 + 0.3 * fbm(p * 3.0);
		h = -line * 0.0025;
		rough = 0.30 + 0.3 * fbm(p * 5.0);
	}
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = spec;
	vec3 dx = dFdx(VERTEX), dy = dFdy(VERTEX);
	vec3 r1 = cross(dy, NORMAL), r2 = cross(NORMAL, dx);
	float det = dot(dx, r1);
	NORMAL = normalize(abs(det) * NORMAL - sign(det) * (dFdx(h) * r1 + dFdy(h) * r2));
}
