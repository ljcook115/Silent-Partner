shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// Blood stains, pools, drips, footprints, smears, bullet holes and glass litter, all from one quad.
// INSTANCE_CUSTOM: seed, birth time, kind, parameter
uniform float now = 0.0;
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
float fbm(vec2 p) { return noise(p) * 0.55 + noise(p * 2.2 + 5.0) * 0.29 + noise(p * 4.7 + 9.0) * 0.16; }

void vertex() { d = INSTANCE_CUSTOM; }

void fragment() {
	vec2 p = UV * 2.0 - 1.0; // +x is the direction the drop was travelling
	float seed = d.x * 91.7;
	float age = max(0.0, now - d.y);
	int kind = int(d.z + 0.5);
	float a = 0.0;
	float rim = 0.0;
	float dry = smoothstep(4.0, 70.0, age);
	vec3 blood = mix(vec3(0.165, 0.0015, 0.005), vec3(0.052, 0.006, 0.005), dry);
	vec3 c = blood;
	float rough = mix(0.07, 0.42, dry);
	float metal = 0.0;
	if (kind == 0) {
		// Impact stain. d.w is length / width = 1 / sin(impact angle): glancing drops grow a tail.
		float glance = smoothstep(1.15, 3.0, d.w);
		vec2 q = p + vec2(mix(0.0, 0.34, glance), 0.0);
		float ang = atan(q.y, q.x);
		float spine = (noise(vec2(ang * 3.2 + seed, seed)) - 0.4) * 0.34 * (1.0 - glance * 0.6);
		float body = length(q / vec2(mix(0.72, 0.60, glance), 0.72)) - spine;
		a = 1.0 - smoothstep(0.90, 1.0, body);
		float along = clamp((p.x + 0.34) / 1.26, 0.0, 1.0);
		float tail = 0.5 * pow(1.0 - along, 1.4);
		a = max(a, glance * step(0.0, p.x + 0.34) * (1.0 - smoothstep(tail * 0.8, tail + 0.02, abs(p.y + 0.05 * sin(p.x * 9.0 + seed)))));
		a = max(a, 1.0 - smoothstep(0.05, 0.08, length((p - vec2(0.90, 0.10 * sin(seed))) * vec2(0.7, 1.0))));
		rim = smoothstep(0.65, 0.92, body);
	} else if (kind == 1) {
		// Pool: creeps outward and slows as it thickens.
		float grow = d.w * (1.0 - exp(-age * 0.42));
		float r = length(p) + (fbm(p * 2.6 + seed) - 0.5) * 0.42;
		a = 1.0 - smoothstep(grow * 0.80 - 0.02, grow * 0.80, r);
		rim = smoothstep(grow * 0.80 - 0.10, grow * 0.80, r);
	} else if (kind == 2) {
		// Drips running down a wall. +y in the quad is down.
		float col = floor((p.x * 0.5 + 0.5) * 9.0);
		float k = hash(vec2(col, seed));
		float x = fract((p.x * 0.5 + 0.5) * 9.0) - 0.5 + (hash(vec2(col, seed + 4.0)) - 0.5) * 0.4;
		float run = -1.0 + 2.0 * k * k * (1.0 - exp(-age * (0.25 + 0.5 * k)));
		float w = 0.13 + 0.05 * sin(p.y * 7.0 + k * 20.0);
		a = step(0.35, k) * (1.0 - smoothstep(w, w + 0.10, abs(x))) * step(p.y, run);
		a = max(a, step(0.35, k) * (1.0 - smoothstep(0.17, 0.25, length(vec2(x, (p.y - run) * 2.2)))));
	} else if (kind == 3) {
		// Shoe print: sole and heel, fading as the blood wears off.
		float sole = length((p - vec2(0.30, 0.0)) / vec2(0.62, 0.78));
		float heel = length((p + vec2(0.68, 0.0)) / vec2(0.26, 0.60));
		a = (1.0 - smoothstep(0.86, 1.0, min(sole, heel))) * (0.35 + 0.65 * step(0.42, fract(p.x * 7.0)));
		a *= d.w * (0.4 + 0.6 * noise(p * 6.0 + seed));
	} else if (kind == 4) {
		// Drag smear.
		float streak = noise(vec2(p.x * 1.1 + seed, p.y * 13.0)) * 0.7 + noise(vec2(p.x * 3.0, p.y * 30.0 + seed)) * 0.3;
		a = smoothstep(0.30, 0.62, streak) * (1.0 - smoothstep(0.55, 1.0, abs(p.y))) * (1.0 - smoothstep(0.7, 1.0, abs(p.x))) * d.w;
	} else if (kind == 5) {
		// Bullet hole. d.w: 0 stone, 1 drywall, 2 wood
		float r = length(p) + (noise(vec2(atan(p.y, p.x) * 2.5 + seed, seed)) - 0.5) * 0.35;
		vec3 chip = d.w < 0.5 ? vec3(0.42, 0.40, 0.37) : (d.w < 1.5 ? vec3(0.80, 0.78, 0.72) : vec3(0.48, 0.30, 0.15));
		a = 1.0 - smoothstep(0.80, 0.95, r);
		c = mix(vec3(0.008), chip * (0.7 + 0.4 * noise(p * 5.0 + seed)), smoothstep(0.26, 0.40, r));
		rough = 0.95;
	} else {
		// Broken glass scattered on the floor.
		vec2 q = p * 9.0;
		vec2 i = floor(q);
		vec2 f = fract(q) - 0.5;
		float k = hash(i + seed);
		float t = k * 6.283;
		f = mat2(vec2(cos(t), sin(t)), vec2(-sin(t), cos(t))) * f;
		float tri = max(abs(f.x) * 1.7 + f.y, -f.y) - 0.10 - 0.16 * hash(i + seed + 2.0);
		a = step(length(p) * 0.8 + 0.1 * k, k) * (1.0 - smoothstep(-0.02, 0.02, tri)) * 0.85;
		c = vec3(0.50, 0.66, 0.70) * (0.5 + 0.8 * k);
		rough = 0.06;
		metal = 0.55;
	}
	if (kind < 5) c *= 1.0 - 0.45 * rim;
	if (a < 0.02) discard;
	ALBEDO = c;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = 0.6;
	ALPHA = a * (kind < 3 ? 0.96 : 0.9);
}
