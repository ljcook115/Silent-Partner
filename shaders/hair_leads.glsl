#[compute]
#version 450
// Simulates a few hundred lead hairs and writes how far each point has moved from its groomed place. Every drawn hair
// follows its three nearest leads, so hair swings in locks and keeps its style.
layout(local_size_x = 64, local_size_y = 1, local_size_z = 1) in;
layout(set = 0, binding = 0, std430) restrict readonly buffer Rest { vec4 rest[]; };
layout(set = 0, binding = 1, std430) restrict buffer Cur { vec4 cur[]; };
layout(set = 0, binding = 2, std430) restrict buffer Old { vec4 old[]; };
layout(rgba32f, set = 0, binding = 3) uniform restrict writeonly image2D img;
layout(set = 0, binding = 4, std140) uniform Params {
	mat4 head;
	mat4 was;       // the head a frame ago
	vec4 shift;     // xyz the character moved, w = seconds per step
	vec4 wind;      // w = time
	vec4 skull;     // w = 1 to snap to the groom
	vec4 radii;     // w = floor
	vec4 cap_a[3];
	vec4 cap_b[3];
	vec4 cfg;       // leads, nodes, steps, stiffness
	vec4 feel;      // share of the head's motion carried directly, drag, weight, spring of the bend
} u;

mat3 arc(vec3 a, vec3 b) {   // the turn that takes direction a to b
	vec3 v = cross(a, b);
	float c = dot(a, b), k = 1.0 / max(1.0 + c, 0.05);
	return mat3(v.x * v.x * k + c, v.x * v.y * k + v.z, v.x * v.z * k - v.y, v.y * v.x * k - v.z, v.y * v.y * k + c, v.y * v.z * k + v.x, v.z * v.x * k + v.y, v.z * v.y * k - v.x, v.z * v.z * k + c);
}
vec3 collide(vec3 q, mat3 R, float room) {
	vec3 h = transpose(R) * (q - u.head[3].xyz) - u.skull.xyz;
	float l = length(h / (u.radii.xyz + room));
	if (l < 1.0) q = u.head[3].xyz + R * (u.skull.xyz + h / max(l, 0.05));
	for (int i = 0; i < 3; i++) {
		vec3 a = u.cap_a[i].xyz, d = u.cap_b[i].xyz - a;
		vec3 c = a + d * clamp(dot(q - a, d) / max(dot(d, d), 1e-6), 0.0, 1.0), o = q - c;
		float r = length(o), w = u.cap_a[i].w + room;
		if (r < w) q = c + o * (w / max(r, 1e-4));
	}
	q.y = max(q.y, u.radii.w);
	return q;
}
void main() {
	int s = int(gl_GlobalInvocationID.x), n = int(u.cfg.y), steps = int(u.cfg.z);
	if (s >= int(u.cfg.x)) return;
	int b = s * n;
	mat3 R = mat3(u.head), W = mat3(u.was);
	bool snap = u.skull.w > 0.5;
	float dt = u.shift.w, seed = rest[b].w;
	vec3 pull = (vec3(0.0, -9.8, 0.0) - R * vec3(0.0, -9.8, 0.0)) * u.feel.z;
	vec3 gust = u.wind.xyz * (0.55 + 0.45 * sin(u.wind.w * (2.1 + seed * 1.7) + seed * 40.0));
	// Part of the head's movement carries the hair along with it; the rest it has to catch up with.
	for (int i = 0; i < n; i++) {
		vec3 q = cur[b + i].xyz - u.shift.xyz * (1.0 - u.feel.x * 0.55);
		vec3 o = old[b + i].xyz - u.shift.xyz * (1.0 - u.feel.x * 0.55);
		vec3 carried = u.head[3].xyz + R * (transpose(W) * (cur[b + i].xyz - u.was[3].xyz));
		vec3 d = (carried - cur[b + i].xyz) * u.feel.x;
		cur[b + i] = vec4(q + d, 0.0);
		old[b + i] = vec4(o + d, 0.0);
	}
	for (int k = 0; k < steps; k++) {
		vec3 before = vec3(0.0);
		mat3 turn = R;
		for (int i = 0; i < n; i++) {
			vec3 r = rest[b + i].xyz, g = (u.head * vec4(r, 1.0)).xyz, p = cur[b + i].xyz, o = old[b + i].xyz;
			if (snap || i < 2) {
				cur[b + i] = old[b + i] = vec4(g, 0.0);
				before = g;
				continue;
			}
			float t = float(i) / float(n - 1);
			vec3 seg = r - rest[b + i - 1].xyz;
			vec3 q = p + (p - o) * u.feel.y + (pull + gust * t) * dt * dt;
			q = mix(q, g, u.cfg.w * mix(0.34, 0.030, pow(t, 0.65)));
			q = mix(q, before + normalize(turn * seg + R * seg) * length(seg), min(0.9, u.cfg.w * u.feel.w * mix(1.0, 0.40, t)));
			vec3 d = q - before;
			q = before + d * (length(seg) / max(length(d), 1e-5));
			// Leads stay as far off the skin as the groom had them, up to a point, so the hair keeps its thickness.
			vec3 h = (r - u.skull.xyz) / u.radii.xyz;
			float room = clamp((length(h) - 1.0) * u.radii.x * 0.7, 0.0, 0.012);
			vec3 c = collide(q, R, room);
			old[b + i] = vec4(c != q ? mix(p, c, 0.45) : p, 0.0);
			cur[b + i] = vec4(c, 0.0);
			turn = arc(normalize(turn * seg), normalize(c - before)) * turn;
			before = c;
		}
	}
	for (int i = 0; i < n; i++) imageStore(img, ivec2(i, s), vec4(cur[b + i].xyz - (u.head * vec4(rest[b + i].xyz, 1.0)).xyz, 0.0));
}
