shader_type spatial;
render_mode unshaded, fog_disabled;
// Night city towers below the office floor: lit windows on the sides, dark roofs.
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
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec3 c = vec3(0.006, 0.008, 0.013);
	if (abs(wn.y) < 0.5) {
		float u = abs(wn.x) > 0.5 ? wp.z : wp.x;
		vec2 q = vec2(u / 1.3, wp.y / 1.7);
		vec2 f = fract(q);
		float h = hash(floor(q) + floor(wp.xz * 0.02 + wn.xz * 3.0));
		float on = step(0.66, h) * step(0.18, f.x) * step(f.x, 0.82) * step(0.25, f.y) * step(f.y, 0.75);
		vec3 warm = mix(vec3(1.0, 0.62, 0.28), vec3(0.55, 0.75, 1.0), step(0.93, h));
		c += warm * on * (0.03 + 0.17 * fract(h * 17.0)) * smoothstep(-75.0, -8.0, wp.y);
	}
	ALBEDO = c;
}
