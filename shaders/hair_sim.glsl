#[compute]
#version 450
// Simulates hair one strand per thread. Positions are relative to the character, who only ever
// translates, so "shift" is how far they moved. Each node keeps its momentum, is pulled toward the
// groomed shape (firmly at the root, loosely at the tip), keeps its length, and is pushed out of the body.
layout(local_size_x = 64, local_size_y = 1, local_size_z = 1) in;

layout(set = 0, binding = 0, std430) restrict readonly buffer Rest { vec4 rest[]; };
layout(set = 0, binding = 1, std430) restrict buffer Cur { vec4 cur[]; };
layout(set = 0, binding = 2, std430) restrict buffer Old { vec4 old[]; };
layout(rgba32f, set = 0, binding = 3) uniform restrict writeonly image2D img;
layout(set = 0, binding = 4, std140) uniform Params {
	mat4 head;
	vec4 shift;     // xyz this frame, w = seconds per step
	vec4 wind;      // xyz m/s2, w = time
	vec4 skull;     // centre in head space, w = 1 to snap to rest
	vec4 radii;     // w = floor height
	vec4 cap_a[3];  // body capsules: xyz, w = radius
	vec4 cap_b[3];
	vec4 cfg;       // strands, nodes, steps, stiffness
} u;

vec3 collide(vec3 q, mat3 R) {
	vec3 h = transpose(R) * (q - u.head[3].xyz) - u.skull.xyz;
	vec3 e = h / u.radii.xyz;
	float l = length(e);
	if (l < 1.0) q = u.head[3].xyz + R * (u.skull.xyz + h / max(l, 0.05));
	for (int i = 0; i < 3; i++) {
		vec3 a = u.cap_a[i].xyz, d = u.cap_b[i].xyz - a;
		vec3 c = a + d * clamp(dot(q - a, d) / max(dot(d, d), 1e-6), 0.0, 1.0);
		vec3 o = q - c;
		float r = length(o);
		if (r < u.cap_a[i].w) q = c + o * (u.cap_a[i].w / max(r, 1e-4));
	}
	q.y = max(q.y, u.radii.w);
	return q;
}

void main() {
	int s = int(gl_GlobalInvocationID.x), n = int(u.cfg.y), steps = int(u.cfg.z);
	if (s >= int(u.cfg.x)) return;
	int b = s * n;
	mat3 R = mat3(u.head);
	bool snap = u.skull.w > 0.5;
	float dt = u.shift.w;
	// The groomed shape already hangs under gravity, so only the change when the head tilts matters.
	vec3 pull = vec3(0.0, -9.8, 0.0) - R * vec3(0.0, -9.8, 0.0);
	float seed = rest[b].w;
	vec3 gust = u.wind.xyz * (0.55 + 0.45 * sin(u.wind.w * (2.1 + seed * 1.7) + seed * 40.0));
	for (int k = 0; k < steps; k++) {
		vec3 before = vec3(0.0);
		for (int i = 0; i < n; i++) {
			vec3 r = rest[b + i].xyz;
			vec3 g = (u.head * vec4(r, 1.0)).xyz;
			vec3 p = cur[b + i].xyz - u.shift.xyz / float(steps);
			vec3 o = old[b + i].xyz - u.shift.xyz / float(steps);
			if (snap || i < 2) {
				p = g;
				o = g;
			} else {
				float t = float(i) / float(n - 1);
				vec3 q = p + (p - o) * 0.935 + (pull + gust * t) * dt * dt;
				float hold = u.cfg.w * mix(0.24, 0.016, pow(t, 0.6));
				q = mix(q, g, hold);
				vec3 seg = R * (r - rest[b + i - 1].xyz);
				q = mix(q, before + seg, u.cfg.w * mix(0.32, 0.060, t));
				vec3 d = q - before;
				q = before + d * (length(seg) / max(length(d), 1e-5));
				vec3 c = collide(q, R);
				// Hair resting on skin or cloth drags instead of sliding freely.
				o = c != q ? mix(p, c, 0.35) : p;
				p = c;
			}
			cur[b + i] = vec4(p, 0.0);
			old[b + i] = vec4(o, 0.0);
			before = p;
		}
	}
	for (int i = 0; i < n; i++) imageStore(img, ivec2(i, s), vec4(cur[b + i].xyz, rest[b + i].w));
}
