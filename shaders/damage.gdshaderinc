// How wrecked each spot of wall is, shared by everything a wall is made of so that it all breaks along the same line.
// The map covers the whole floor. r: 0 whole, 1 gone. g: what is behind the finish, 0 drywall, 0.5 concrete, 1 brick.
uniform sampler2D damage : filter_linear, repeat_disable, hint_default_black;
uniform vec2 extent = vec2(1.0);     // building size in metres

float dhash(vec2 p) {
	uvec2 v = uvec2(ivec2(p)) * 1664525u + 1013904223u;
	v.x += v.y * 1664525u;
	v.y += v.x * 1664525u;
	v ^= v >> 16u;
	v.x += v.y * 1664525u;
	return float((v.x ^ (v.x >> 16u)) >> 8u) / 16777215.0;
}
float dnoise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	return mix(mix(dhash(i), dhash(i + vec2(1, 0)), f.x), mix(dhash(i + vec2(0, 1)), dhash(i + vec2(1, 1)), f.x), f.y);
}
// Plaster breaks along straight cracks between chunks. x: distance to the nearest crack, y: a number for the chunk.
vec2 chunk(vec2 p) {
	vec2 i = floor(p), f = fract(p), id = vec2(0.0);
	float a = 9.0, b = 9.0;
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 g = vec2(float(x), float(y));
		vec2 o = g + vec2(dhash(i + g), dhash(i + g + 31.0)) - f;
		float d = dot(o, o);
		if (d < a) { b = a; a = d; id = i + g; } else if (d < b) { b = d; }
	}
	return vec2(sqrt(b) - sqrt(a), dhash(id + 53.0));
}
// Where on the wall this is: along it and up it.
vec2 on_wall(vec3 at) { return vec2(at.x + at.z, at.y); }
// Above 0 where a piece of drywall is missing. Holes start at chest height, where the bullets go, and end up floor to
// ceiling, with a ragged stub left along the bottom.
float missing(float hurt, vec3 at) {
	if (hurt < 0.02) return -1.0;
	vec2 p = on_wall(at);
	float bits = (chunk(p * 6.5).y - 0.5) * 0.30 + (chunk(p * 17.0).y - 0.5) * 0.12 + (dnoise(p * 60.0) - 0.5) * 0.04;
	float need = 0.46 + 0.42 * smoothstep(0.05, 1.15, abs(at.y - 1.3)) + 0.5 * (1.0 - smoothstep(0.02, 0.05 + 0.06 * dnoise(p * vec2(9.0, 0.0)), at.y));
	return hurt + bits - need + 0.45 * smoothstep(0.92, 1.0, hurt);
}
