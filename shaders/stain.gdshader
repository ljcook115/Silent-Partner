shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, skip_vertex_transform;
// Everything that ends up on a surface, all from one quad: stains, pools, runs, footprints, smears, slaps, bullet holes
// and glass litter. Blood has a thickness, so it has a rounded edge that catches the light, and pools ripple to the kick
// drum like a tray of water on a speaker.
// INSTANCE_CUSTOM: seed, birth time, kind + 16 * door leaf, parameter
#include "blood.gdshaderinc"
#include "damage.gdshaderinc"
uniform float now = 0.0;
uniform sampler2D hinges : filter_nearest, repeat_disable; // for each door leaf: where it hangs, how far it has turned
varying flat vec4 d;
varying flat vec2 size;  // metres along and across
varying vec3 wp;
varying vec3 up;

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

void vertex() {
	d = INSTANCE_CUSTOM;
	int leaf = int(d.z + 0.5) / 16;
	d.z = float(int(d.z + 0.5) % 16);
	size = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[2].xyz));
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up = normalize(MODEL_MATRIX[1].xyz);
	vec3 along = MODEL_MATRIX[0].xyz / max(size.x, 1e-6);
	if (leaf > 0) {
		// It is on a door, and goes where the door goes.
		vec4 h = texelFetch(hinges, ivec2(leaf - 1, 0), 0);
		float c = cos(h.z), s = sin(h.z);
		mat2 turn = mat2(vec2(c, -s), vec2(s, c));
		wp.xz = h.xy + turn * (wp.xz - h.xy);
		up.xz = turn * up.xz;
		along.xz = turn * along.xz;
	}
	VERTEX = (VIEW_MATRIX * vec4(wp, 1.0)).xyz;
	NORMAL = (VIEW_MATRIX * vec4(up, 0.0)).xyz;
	TANGENT = (VIEW_MATRIX * vec4(along, 0.0)).xyz;
	BINORMAL = cross(NORMAL, TANGENT);
}

// Beats since the kick.
float since() { return -log(max(beat, 0.012)) / 4.5; }

// Liquid on a speaker: rings run out from the middle on each kick, over standing waves cut into petals.
float ripple(vec2 q, float seed) {
	float r = length(q), a = atan(q.y, q.x);
	float k = beat * follow;
	float ring = (r - since() * 0.95) * 11.0;
	float petals = 0.55 + 0.45 * cos(a * floor(4.0 + fract(seed) * 5.0) + seed);
	return (sin(r * 70.0 - now * 3.0) * petals * k * 0.9 + sin(ring * 4.5) * exp(-ring * ring) * follow * step(0.02, beat) * 1.3
		+ sin(q.x * 9.0 + now * 0.9 + seed) * sin(q.y * 8.0 - now * 0.7) * 0.8) * 0.0012;
}

void fragment() {
	if (abs(up.y) < 0.5) {
		// A mark on a wall goes when that part of the wall does.
		vec3 at = wp - up * 0.05;
		vec2 hurt = texture(damage, at.xz / extent).rg;
		if (hurt.g < 0.25 && missing(hurt.r, at) > -0.02) discard;
	}
	vec2 p = UV * 2.0 - 1.0; // +x is the direction the drop was travelling
	float seed = d.x * 91.7;
	float age = max(0.0, now - d.y);
	int kind = int(d.z + 0.5);
	float a = 0.0;
	float thick = 0.0;       // 0 at the edge, 1 where it is deepest
	float deep = 0.0;        // how deep that is, in metres
	float wave = 0.0;
	float swell = 0.75;      // how much of the red glow on the beat shows here
	float dry = smoothstep(30.0, 260.0, age) * 0.75;
	float wet = 1.0 - dry * 0.8;
	vec3 c = vec3(0.0);
	float metal = 0.0;
	float rough = mix(0.09, 0.40, dry);
	vec2 m = p * size * 0.5; // metres from the middle
	float px = max(length(fwidth(m)), 1e-5);
	if (kind == 0) {
		// Impact stain. Glancing drops grow a tail, hard ones throw out spines and specks.
		float glance = smoothstep(1.15, 3.0, mod(d.w, 16.0));
		float force = floor(d.w / 16.0);
		vec2 q = p + vec2(0.34 * glance, 0.0);
		vec2 w = q / vec2(mix(1.0, 0.86, glance), 1.0);
		float l = length(w);
		vec2 dir = w / max(l, 1e-4);
		float spines = pow(noise(dir * 4.2 + seed), 3.0) * smoothstep(0.5, 6.0, force) * (1.0 - glance * 0.7);
		float edge = 0.60 + (noise(dir * 1.5 + seed) - 0.5) * 0.20 + spines * 0.62;
		float body = l / edge;
		float soft = clamp(px / (size.y * 0.5 * edge), 0.02, 0.6);
		a = 1.0 - smoothstep(1.0 - soft, 1.0 + soft, body);
		thick = 1.0 - body * body * body * body;   // flat on top, round at the edge
		float along = clamp((p.x + 0.34) / 1.26, 0.0, 1.0);
		float tail = 0.5 * pow(1.0 - along, 1.4);
		float t = glance * step(0.0, p.x + 0.34) * (1.0 - smoothstep(tail * 0.8, tail + 0.02 + soft * 0.3, abs(p.y + 0.05 * sin(p.x * 9.0 + seed))));
		thick = max(thick, t * 0.35);
		a = max(a, t);
		float speck = 1.0 - smoothstep(0.045, 0.075, length((p - vec2(0.90, 0.10 * sin(seed))) * vec2(0.7, 1.0)));
		for (int i = 0; i < 4; i++) {
			float k = seed + float(i) * 1.7, turn = hash(vec2(k, 1.0)) * 6.283;
			vec2 o = vec2(cos(turn), sin(turn)) * mix(0.74, 0.93, hash(vec2(k, 2.0)));
			speck = max(speck, step(float(i) * 2.0 + 1.0, force) * (1.0 - glance) * (1.0 - smoothstep(0.03, 0.07, length(p - o) * mix(0.7, 1.3, hash(vec2(k, 3.0))))));
		}
		a = max(a, speck);
		deep = size.y * 0.13;
	} else if (kind == 1) {
		// Pool: creeps outward and slows as it thickens.
		float grow = d.w * (1.0 - exp(-age * 0.42)) * 0.76;
		float r = length(p) + (fbm(p * 2.6 + seed) - 0.5) * 0.46;
		float soft = clamp(px / (size.y * 0.5), 0.006, 0.3);
		a = 1.0 - smoothstep(grow - soft, grow + soft * 0.3, r);
		thick = smoothstep(0.0, 1.0, (grow - r) / 0.13);
		deep = min(0.012, size.y * 0.05);
		wave = ripple(m, seed) * smoothstep(0.08, 0.5, size.y) * thick;
		// The glow runs outward from the middle too, a little behind the ring.
		float front = length(m) - 0.08 - since() * 0.95;
		swell = mix(0.75, 0.22 + 0.75 * exp(-front * front * 42.0) + 0.35 * (1.0 - thick), smoothstep(0.08, 0.5, size.y));
	} else if (kind == 2) {
		// A run down a wall. +y in the quad is down, d.w is how many times longer than wide it is.
		float y = p.y * d.w;
		float x = p.x + (noise(vec2(y * 0.8, seed)) - 0.5) * 0.42 * smoothstep(-d.w, 1.0 - d.w, y);
		float w = 0.15 + 0.11 * noise(vec2(y * 1.4, seed + 3.0));
		float bead = length(vec2(x, (y - d.w + 0.42) * 0.8)) / 0.36;
		float line = abs(x) / w + step(d.w - 0.42, y) * 9.0;
		float l = min(line, bead);
		a = 1.0 - smoothstep(0.8, 1.05, l);
		thick = max(0.0, 1.0 - l * l) * (bead < line ? 1.0 : 0.55);
		deep = size.x * 0.10;
	} else if (kind == 3) {
		// Shoe print: sole and heel, fading as the blood wears off.
		float sole = length((p - vec2(0.30, 0.0)) / vec2(0.62, 0.78));
		float heel = length((p + vec2(0.68, 0.0)) / vec2(0.26, 0.60));
		a = (1.0 - smoothstep(0.86, 1.0, min(sole, heel))) * (0.35 + 0.65 * step(0.42, fract(p.x * 7.0)));
		a *= d.w * (0.4 + 0.6 * noise(p * 6.0 + seed));
		thick = 0.25;
		wet *= 0.6;
	} else if (kind == 4) {
		// Drag smear.
		float streak = noise(vec2(p.x * 1.1 + seed, p.y * 13.0)) * 0.7 + noise(vec2(p.x * 3.0, p.y * 30.0 + seed)) * 0.3;
		a = smoothstep(0.30, 0.62, streak) * (1.0 - smoothstep(0.55, 1.0, abs(p.y))) * (1.0 - smoothstep(0.7, 1.0, abs(p.x))) * d.w;
		thick = streak * 0.6;
		deep = 0.002;
		wet *= 0.7;
	} else if (kind == 5) {
		// Bullet hole. d.w: 0 stone, 1 drywall, 2 wood
		float r = length(p) + (noise(vec2(atan(p.y, p.x) * 2.5 + seed, seed)) - 0.5) * 0.35;
		vec3 chip = d.w < 0.5 ? vec3(0.42, 0.40, 0.37) : (d.w < 1.5 ? vec3(0.80, 0.78, 0.72) : vec3(0.48, 0.30, 0.15));
		a = 1.0 - smoothstep(0.80, 0.95, r);
		c = mix(vec3(0.008), chip * (0.7 + 0.4 * noise(p * 5.0 + seed)), smoothstep(0.26, 0.40, r));
		rough = 0.95;
	} else if (kind == 6) {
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
	} else {
		// Something bloody hit here: a torn middle and rays flung out of it, each ending in a bead.
		vec2 q = p / min(1.0, 0.35 + age * 9.0);
		float r = length(q);
		vec2 dir = q / max(r, 1e-4);
		float core = r + (fbm(q * 3.4 + seed) - 0.5) * 0.55 - (noise(dir * 3.0 + seed) - 0.5) * 0.22;
		float mid = 0.20 + 0.13 * d.w;
		a = 1.0 - smoothstep(mid - 0.02, mid + 0.015, core);
		thick = smoothstep(0.0, 0.16, mid - core);
		for (int ply = 0; ply < 2; ply++) {
			float many = ply == 0 ? 17.0 : 29.0;
			float turn = (atan(q.y, q.x) / 6.28319 + 0.5) * many;
			float id = floor(turn);
			float reach = mix(0.34, 0.97, pow(hash(vec2(id, seed + float(ply))), 1.6)) * (0.75 + 0.25 * d.w);
			float off = (fract(turn) - 0.5 + (hash(vec2(id + 7.0, seed)) - 0.5) * 0.5) * 6.28319 / many * r;
			float w = mix(0.034, 0.006, clamp(r / reach, 0.0, 1.0));
			float ray = (1.0 - smoothstep(w * 0.7, w + 0.006, abs(off))) * step(r, reach) * step(0.25, hash(vec2(id, seed + 5.0)));
			float bead = 1.0 - smoothstep(0.018, 0.028, length(vec2(off, (r - reach) * 0.6)));
			a = max(a, max(ray, bead));
			thick = max(thick, max(ray * 0.4, bead * 0.7));
		}
		deep = 0.008;
	}
	if (a < 0.02) discard;
	vec3 n = NORMAL;
	gloss = 0.0;
	if (kind < 5 || kind == 7) {
		thick = clamp(thick, 0.0, 1.0);
		// Thin blood lets the floor's light back through it. Deep blood is nearly black.
		c = mix(vec3(0.23, 0.0028, 0.007), vec3(0.085, 0.0010, 0.0035), pow(thick, 0.6));
		c = mix(c, vec3(0.050, 0.006, 0.005), dry);
		float h = sqrt(thick) * deep + wave * wet;
		vec3 dx = dFdx(VERTEX), dy = dFdy(VERTEX);
		vec3 r1 = cross(dy, NORMAL), r2 = cross(NORMAL, dx);
		float det = dot(dx, r1);
		vec3 bent = normalize(abs(det) * NORMAL - sign(det) * (dFdx(h) * r1 + dFdy(h) * r2));
		// A stain a couple of pixels wide has no shape to speak of.
		// Stains that ran together lie flatter than one big pool with an edge all round it.
		float round_ = clamp(min(size.x, size.y) / px / 14.0, 0.0, 1.0);
		n = normalize(mix(NORMAL, bent, round_ * (kind == 0 ? 0.55 : 1.0)));
		gloss = wet * shine * mix(0.25, 1.0, round_);
		vec3 nw = normalize((INV_VIEW_MATRIX * vec4(n, 0.0)).xyz);
		vec3 vw = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
		EMISSION = throb(wp, nw, vw, thick, wet * shine * mix(0.10, 1.0, round_), swell);
	}
	NORMAL = n;
	ALBEDO = c;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = 0.6;
	ALPHA = a * (kind < 3 || kind == 7 ? 0.97 : 0.9);
}
