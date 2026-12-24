shader_type spatial;
// The solid layer under the strands: a shell sunk just below where the hair turns opaque, so scalp never
// shows between locks. Streaked to read as more hair in shadow.
uniform vec3 root_color : source_color = vec3(0.03, 0.02, 0.015);
uniform vec3 tip_color : source_color = vec3(0.07, 0.045, 0.03);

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

void fragment() {
	vec3 r = vec3(COLOR.b - 0.5, UV2.y, UV2.x);
	float s = noise(vec2(r.z * 900.0, (r.x + r.y) * 70.0)) * 0.6 + noise(vec2(r.z * 2100.0 + 7.0, (r.x + r.y) * 130.0)) * 0.4;
	ALBEDO = mix(root_color, tip_color, 0.25 + s * 0.6) * 0.95;
	ROUGHNESS = 0.75;
	SPECULAR = 0.12;
	AO = 0.72;
	AO_LIGHT_AFFECT = 0.6;
}
