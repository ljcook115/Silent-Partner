shader_type spatial;
render_mode cull_back;
// Suit cloth. UV/UV2 carry the rest-pose position, so weave and stripes stick to the body as it moves.
uniform vec3 color : source_color = vec3(0.1);
uniform float stripe = 0.0;
uniform float sheen = 0.4;
uniform float rough = 0.78;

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
	vec2 p = vec2(UV.x + UV2.x * 0.6, UV.y);
	float fold = noise(p * vec2(14.0, 9.0)) * 0.6 + noise(p * 31.0) * 0.4;
	float weave = 0.5 + 0.25 * sin(p.x * 1900.0) + 0.25 * sin(p.y * 1900.0);
	float w = fwidth(p.x) * 1.2;
	float line = 1.0 - smoothstep(0.0007, 0.0007 + w, abs(fract(UV.x / 0.02) - 0.5) * 0.02);
	vec3 c = color * (0.84 + 0.22 * fold + 0.08 * weave);
	c = mix(c, c + vec3(0.18), line * stripe * clamp(0.004 / max(w, 0.0001), 0.0, 1.0));
	ALBEDO = c;
	ROUGHNESS = rough + 0.1 * (fold - 0.5);
	SPECULAR = 0.3;
	RIM = sheen;
	RIM_TINT = 0.55;
}
