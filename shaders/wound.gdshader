shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;
// A bullet hole and the blood soaking out of it, drawn on a patch cut from the person's own clothes or skin so that it
// bends with them. UV is metres from the middle of the hole, with +y up the body.
instance uniform float soak = 0.0;      // 0 just hit, 1 soaked through
instance uniform float seed = 0.0;
instance uniform float bore = 0.007;    // radius of the hole in metres
instance uniform float cloth = 1.0;     // 1 soaks in, 0 lies wet on skin
instance uniform float spread = 0.05;   // how far the blood gets

float hash(vec2 p) {
	uvec2 v = uvec2(ivec2(floor(p))) * 1664525u + 1013904223u;
	v.x += v.y * 1664525u;
	v.y += v.x * 1664525u;
	v ^= v >> 16u;
	v.x += v.y * 1664525u;
	return float((v.x ^ (v.x >> 16u)) >> 8u) / 16777215.0;
}
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() { VERTEX += NORMAL * 0.0016; }

void fragment() {
	vec2 p = UV;
	float r = length(p);
	vec2 way = p / max(r, 1e-5);
	float rag = noise(way * 3.0 + seed * 71.0) * 0.6 + noise(way * 8.0 + seed * 37.0) * 0.4;
	// It runs down more than it climbs.
	float reach = mix(bore * 2.2, spread, soak) * (0.85 + 0.3 * rag) * (1.0 + 0.45 * max(0.0, -way.y) * soak);
	float px = max(fwidth(r), 1e-5);
	float blot = noise(p * 42.0 + seed * 50.0) * 0.6 + noise(p * 110.0 + seed * 20.0) * 0.4;
	float full = r / reach + (blot - 0.5) * 0.75 * smoothstep(0.3, 0.8, r / reach);
	float wet = 1.0 - smoothstep(0.86, 1.0 + px / reach, full);
	float drops = step(0.80, noise(p * 210.0 + seed * 90.0)) * (1.0 - smoothstep(spread * 0.7, spread * 1.25, r));
	float edge = bore * (0.75 + 0.5 * rag);
	float hole = 1.0 - smoothstep(edge - px, edge + px, r);
	float torn = (1.0 - smoothstep(edge * 1.3, edge * 2.1 + px, r)) * (1.0 - hole);
	vec3 c = mix(vec3(0.135, 0.0025, 0.005), vec3(0.055, 0.001, 0.002), smoothstep(1.0, 0.25, full));
	c = mix(c, vec3(0.20, 0.012, 0.012), torn * 0.7);
	ALBEDO = mix(c, vec3(0.004, 0.001, 0.001), hole);
	ALPHA = clamp(max(max(wet * mix(0.90, 0.86, cloth), drops * 0.7), hole), 0.0, 1.0);
	ROUGHNESS = mix(mix(0.24, 0.62, cloth), 0.95, hole);
	SPECULAR = mix(mix(0.5, 0.3, cloth), 0.0, hole);
}
