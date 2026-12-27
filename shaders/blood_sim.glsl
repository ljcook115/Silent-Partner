#[compute]
#version 450
// Blood in flight, and what it does when it lands. One thread per drop.
// Every drop has drag and weight. Drops from a squirt are strung to the one before, and the string thins and snaps
// as it stretches. A drop leaves a stain where it lands: big ones also splash, and on a wall they run down it.
// Pass 0 moves everything, pass 1 draws what is in the air, pass 2 clears stains whose wall or window is gone.
layout(local_size_x = 64, local_size_y = 1, local_size_z = 1) in;

struct Drop {
	vec4 at;        // position, size across in metres (0 = nothing here)
	vec4 vel;       // velocity, or the wall's normal while running. w = age
	ivec4 tie;      // the drop it is strung to or -1, 1 while running down a wall, that run's stain, which jet it came from
	vec4 run;       // where the run started, its width, blood left, seed
};
struct Birth { vec4 at; vec4 vel; };        // vel.w is the tick it is born on
struct Jet {
	vec4 at;        // w = seconds it has been going for, so a long squirt keeps weaving smoothly
	vec4 dir;       // w = half angle of the cone
	vec4 carry;     // velocity of whatever is bleeding. w = seconds this batch took to leave
	vec4 range;     // slowest, fastest, smallest, largest
	vec4 more;      // how rare big drops are, seed, 1 when the drops are strung together, 0
	ivec4 slots;    // first slot, how many, the slot to string the first one to or -1, id
};

layout(set = 0, binding = 0, std430) restrict buffer Drops { Drop drops[]; };
layout(set = 0, binding = 1, std430) restrict buffer Births { Birth births[]; };
layout(set = 0, binding = 2, std430) restrict readonly buffer Grid { vec4 grid[]; };    // see Gore._cell
layout(set = 0, binding = 3, std430) restrict readonly buffer Jets { Jet jets[]; };
layout(set = 0, binding = 4, std430) restrict writeonly buffer Shown { vec4 shown[]; }; // a MultiMesh, three rows each
layout(set = 0, binding = 5, std430) restrict buffer Stains { vec4 stains[]; };         // a MultiMesh, three rows and custom data
layout(set = 0, binding = 6, std430) restrict buffer Tally { uint made; uint born; uint flying; uint spare; } tally;
layout(set = 0, binding = 7, std140) uniform Params {
	vec4 time;      // seconds this frame, seconds since the floor began, tick, how many jets
	vec4 size;      // cells across, cells down, metres per cell, 0
	ivec4 cap;      // slots for jets, slots for splashes, stains
} u;
layout(push_constant, std430) uniform Push { int pass_no; int a; int b; int c; } push;

const float DRAG = 0.022;
const int DROP = 0, POOL = 1, RUN = 2;

uint state = 1u;
float rnd() {
	state = state * 747796405u + 2891336453u;
	uint w = ((state >> ((state >> 28u) + 4u)) ^ state) * 277803737u;
	return float((w >> 22u) ^ w) / 4294967295.0;
}
void sow(uint a, uint b) {
	state = a * 1664525u + b * 1013904223u + 77u;
	rnd();
	rnd();
}
float hash1(float n) { return fract(sin(n * 127.1) * 43758.5453); }
// Smooth from -1 to 1.
float wave(float x) {
	float i = floor(x), f = x - i;
	return mix(hash1(i), hash1(i + 1.0), f * f * (3.0 - 2.0 * f)) * 2.0 - 1.0;
}

vec3 across(vec3 d) { return normalize(cross(d, abs(d.y) < 0.9 ? vec3(0, 1, 0) : vec3(1, 0, 0))); }

uint claim() { return atomicAdd(tally.made, 1u) % uint(u.cap.z); }

// The quad's +x, normal and +z, its middle, and what the stain shader needs to know.
void put(uint n, vec3 x, vec3 y, vec3 z, vec3 at, vec4 custom) {
	uint b = n * 4u;
	stains[b] = vec4(x.x, y.x, z.x, at.x);
	stains[b + 1u] = vec4(x.y, y.y, z.y, at.y);
	stains[b + 2u] = vec4(x.z, y.z, z.z, at.z);
	stains[b + 3u] = custom;
}

vec4 cell(ivec2 c) {
	if (c.x < 0 || c.y < 0 || c.x >= int(u.size.x) || c.y >= int(u.size.y)) return vec4(-99.0, 0.0, 0.0, 0.0);
	return grid[c.y * int(u.size.x) + c.x];
}

// Stains on a door remember which leaf they are on, so they swing with it.
float leaf(vec4 g, vec3 at) {
	if (g.w < 0.5) return 0.0;
	int code = int(g.w + 0.5) - 1;
	int half_ = code % 4;
	if (half_ >= 2) {
		float k = half_ == 2 ? at.x : at.z;
		half_ = k < (floor(k / u.size.z) + 0.5) * u.size.z ? 0 : 1;
	}
	return float(code / 4 * 2 + half_ + 1) * 16.0;
}

// A drop the size of `size` lands at `at`, moving at `v`.
void mark(vec3 at, vec3 n, vec3 v, float size, float on) {
	float speed = length(v);
	float sine = clamp(abs(dot(v, n)) / max(speed, 0.01), 0.16, 1.0);
	float width = size * (2.1 + min(speed, 12.0) * 0.19);
	vec3 along = v - n * dot(v, n);
	along = length(along) > 0.02 ? normalize(along) : across(n);
	float force = floor(clamp(speed * size * 26.0, 0.0, 15.0));
	put(claim(), along * (width / sine), n, cross(along, n) * width, at + n * 0.006, vec4(rnd(), u.time.y, on + float(DROP), 1.0 / sine + 16.0 * force));
}

void splash(vec3 at, vec3 n, vec3 v, float size) {
	float speed = length(v);
	if (size < 0.015 || speed < 2.0) return;
	int k = int(1.0 + rnd() * min(6.0, size * speed * 34.0));
	vec3 flat_ = v - n * dot(v, n);
	vec3 s = across(n), t = cross(s, n);
	for (int i = 0; i < k; i++) {
		float a = rnd() * 6.2832;
		vec3 out_ = (s * cos(a) + t * sin(a)) * mix(0.4, 1.9, rnd()) + flat_ * mix(0.15, 0.45, rnd()) + n * mix(0.7, 2.3, rnd()) * (n.y > 0.5 ? 1.0 : 0.6);
		uint b = atomicAdd(tally.born, 1u) % uint(u.cap.y);
		births[b].at = vec4(at + n * 0.02, size * mix(0.22, 0.42, rnd()));
		births[b].vel = vec4(out_ * min(1.0, speed / 6.0), u.time.z + 1.0);
	}
}

// Did it hit something between p and q?
bool land(inout Drop d, vec3 p, vec3 q) {
	ivec2 c = ivec2(floor(q.xz / u.size.z));
	vec4 g = cell(c);
	float top = g.x, size = d.at.w;
	vec3 v = d.vel.xyz;
	if (top < -9.0) return false;
	if (q.y < top && p.y < top - 0.001 && q.y > 0.0 && top > 0.1) {
		ivec2 w = ivec2(floor(p.xz / u.size.z));
		d.at.w = 0.0;
		if (w == c) return true;             // began inside something solid
		bool side = w.x != c.x && (w.y == c.y || abs(v.x) > abs(v.z));
		vec3 n = side ? vec3(-sign(v.x), 0, 0) : vec3(0, 0, -sign(v.z));
		float half_ = side ? g.y : g.z;
		half_ = half_ < 0.0 ? (q.y > 0.4 ? -half_ : 0.25) : half_;
		vec3 at = q;
		vec2 mid = (vec2(c) + 0.5) * u.size.z;
		if (side) at.x = mid.x + n.x * half_;
		else at.z = mid.y + n.z * half_;
		float on = leaf(g, at);
		mark(at, n, v, size, on);
		splash(at, n, v, size);
		if (size > 0.015 && at.y > 0.2 && rnd() < 0.30 + size * 14.0) {
			// Too heavy to stay where it is.
			d.at = vec4(at, size);
			d.vel = vec4(n, 0.0);
			d.tie = ivec4(-1, 1, int(claim()), int(on));
			d.run = vec4(at.y, clamp(size * 0.95, 0.012, 0.05), 0.12 + size * 30.0 * (0.4 + rnd()), rnd());
			put(uint(d.tie.z), vec3(0), vec3(0), vec3(0), vec3(0), vec4(0));
		}
		return true;
	}
	if (q.y <= top && p.y >= top - 0.05) {
		vec3 at = mix(p, q, clamp((p.y - top) / max(p.y - q.y, 1e-4), 0.0, 1.0));
		if (top > 0.05) at.xz = clamp(at.xz, vec2(c) * u.size.z + 0.002, vec2(c + 1) * u.size.z - 0.002);
		at.y = top;
		mark(at, vec3(0, 1, 0), v, size, leaf(g, at));
		splash(at, vec3(0, 1, 0), v, size);
		d.at.w = 0.0;
		return true;
	}
	return false;
}

void fly(inout Drop d, float t) {
	int n = clamp(int(ceil(length(d.vel.xyz) * t / 0.10)), 1, 14);
	float h = t / float(n);
	d.vel.w += t;
	for (int i = 0; i < n; i++) {
		vec3 v = d.vel.xyz * exp(-h * DRAG / d.at.w);
		v.y -= 9.8 * h;
		vec3 p = d.at.xyz, q = p + v * h;
		d.vel.xyz = v;
		if (land(d, p, q)) return;
		d.at.xyz = q;
	}
	if (d.at.y < -14.0) d.at.w = 0.0;
}

// Down a wall in fits and starts, thinning as it goes, until it runs dry or reaches the floor.
void creep(inout Drop d, float t) {
	vec3 n = d.vel.xyz;
	d.vel.w += t;
	vec4 g = cell(ivec2(floor((d.at.xz - n.xz * 0.06) / u.size.z)));
	if (g.x < d.at.y - 0.02) {
		// Whatever it was running down has gone.
		d.vel = vec4(n * 0.3, 0.0);
		d.tie = ivec4(-1, 0, 0, 0);
		d.at.xyz += n * 0.03;
		return;
	}
	if (d.vel.w < d.run.w * 0.5) return;
	if (d.vel.w > 7.0) d.run.z = 0.0;        // set where it is
	float grip = 0.06 + smoothstep(-0.25, 0.55, wave(d.at.y * 17.0 + d.run.w * 90.0));
	float v = min(1.1, 21.0 * d.run.y * grip * (0.25 + d.run.z));
	float base = g.y < 0.0 && d.run.x > 0.4 ? 0.4 : 0.0;       // a window stands on a sill
	d.at.y = max(base, d.at.y - v * t);
	d.run.z -= v * t * (0.55 + 0.5 * d.run.w);
	float w = d.run.y * 3.0, h = d.run.x - d.at.y + d.run.y;
	vec3 mid = vec3(d.at.x, (d.run.x + d.at.y - d.run.y) * 0.5, d.at.z) + n * 0.0066;
	put(uint(d.tie.z), cross(n, vec3(0, -1, 0)) * w, n, vec3(0, -h, 0), mid, vec4(d.run.w, u.time.y - d.vel.w, float(d.tie.w) + float(RUN), h / w));
	if (d.at.y <= base) {
		float r = min(d.run.y * (4.0 + 5.0 * d.run.z), base > 0.0 ? 0.16 : 1.0);
		vec3 at = vec3(d.at.x, base + 0.006, d.at.z) + n * r * 0.25;
		put(claim(), vec3(r, 0, 0), vec3(0, 1, 0), vec3(0, 0, r), at, vec4(d.run.w, u.time.y, float(POOL), 1.0));
	}
	if (d.at.y <= base || d.run.z <= 0.0) d.at.w = 0.0;
}

// How much of this frame a new drop has already been in the air.
float leave(out Drop d, Jet j, int k) {
	float part = (float(k) + 0.5) / float(j.slots.y);
	sow(floatBitsToUint(j.more.y), uint(k) * 7919u + uint(j.slots.w));
	vec3 axis = j.dir.xyz, s = across(axis), t = cross(axis, s);
	float speed, size;
	vec2 lean;
	d.tie = ivec4(-1, 0, 0, j.slots.w);
	if (j.more.z > 0.5) {
		// A squirt. Neighbours leave at nearly the same speed and angle, so the string holds for a while.
		float at = j.at.w + part * j.carry.w, seed = j.more.y * 100.0;
		lean = vec2(wave(at * 13.0 + seed), wave(at * 11.0 + seed + 31.0)) * j.dir.w + (vec2(rnd(), rnd()) - 0.5) * 0.02;
		speed = mix(j.range.x, j.range.y, 0.5 + 0.5 * wave(at * 9.0 + seed + 67.0)) * (0.985 + 0.03 * rnd());
		size = mix(j.range.z, j.range.w, 0.5 + 0.5 * wave(at * 47.0 + seed + 11.0));
		d.tie.x = k > 0 ? (j.slots.x + k - 1) % u.cap.x : j.slots.z;
	} else {
		float a = rnd() * 6.2832;
		lean = vec2(cos(a), sin(a)) * abs(sqrt(-2.0 * log(max(rnd(), 1e-5))) * cos(6.2832 * rnd())) * j.dir.w * 0.62;
		speed = mix(j.range.x, j.range.y, rnd());
		size = mix(j.range.z, j.range.w, pow(rnd(), j.more.x));
	}
	d.at = vec4(j.at.xyz, size);
	d.vel = vec4(normalize(axis + s * tan(clamp(lean.x, -1.4, 1.4)) + t * tan(clamp(lean.y, -1.4, 1.4))) * speed + j.carry.xyz, 0.0);
	d.run = vec4(0.0);
	return j.carry.w * (1.0 - part);
}

void move(int i) {
	Drop d = drops[i];
	float t = u.time.x;
	if (i < u.cap.x) {
		for (int k = 0; k < int(u.time.w); k++) {
			int n = (i - jets[k].slots.x + u.cap.x) % u.cap.x;
			if (n < jets[k].slots.y) t = leave(d, jets[k], n);
		}
	} else if (births[i - u.cap.x].vel.w == u.time.z) {
		Birth b = births[i - u.cap.x];
		d.at = b.at;
		d.vel = vec4(b.vel.xyz, 0.0);
		d.tie = ivec4(-1, 0, 0, 0);
		d.run = vec4(0.0);
	}
	if (d.at.w <= 0.0) return;
	sow(uint(i), uint(u.time.z));
	if (d.tie.y == 1) creep(d, t);
	else fly(d, t);
	drops[i] = d;
}

void draw(int i) {
	Drop d = drops[i];
	vec3 x = vec3(0), y = vec3(0), z = vec3(0), at = vec3(0);
	if (d.at.w > 0.0) atomicAdd(tally.flying, 1u);
	if (d.at.w > 0.0 && d.tie.y == 0) {
		at = d.at.xyz;
		float size = d.at.w * 1.15;
		x = d.vel.xyz * size * 0.30;
		if (length(x) < size) x = normalize(d.vel.xyz + vec3(1e-4, 0, 0)) * size;
		else x += normalize(x) * size;
		if (d.tie.x >= 0) {
			Drop o = drops[d.tie.x];
			vec3 gap = o.at.xyz - at;
			float l = length(gap);
			// The longer the string, the thinner it is, until it beads and breaks.
			if (o.at.w > 0.0 && o.tie.y == 0 && o.tie.w == d.tie.w && l < 0.34 && l > 1e-4) {
				at += gap * 0.5;
				x = gap / l * max(l * mix(2.7, 1.2, smoothstep(0.03, 0.16, l)), size * mix(2.4, 1.0, smoothstep(0.03, 0.16, l)));
				size *= mix(1.0, 0.42, smoothstep(0.05, 0.34, l));
			}
		}
		vec3 a = normalize(x), s = across(a);
		y = cross(s, a) * size;
		z = s * size;
	}
	int b = i * 3;
	shown[b] = vec4(x.x, y.x, z.x, at.x);
	shown[b + 1] = vec4(x.y, y.y, z.y, at.y);
	shown[b + 2] = vec4(x.z, y.z, z.z, at.z);
}

// Blood on a window goes when the window does.
void wipe(uint i) {
	uint b = i * 4u;
	vec3 at = vec3(stains[b].w, stains[b + 1u].w, stains[b + 2u].w);
	vec3 n = vec3(stains[b].y, stains[b + 1u].y, stains[b + 2u].y);
	if (dot(n, n) < 0.25 || n.y > 0.5 && at.y < 0.1 || stains[b + 3u].z > 15.5) return;
	vec4 g = cell(ivec2(floor((at.xz - n.xz * 0.06) / u.size.z)));
	if (g.x < at.y - (n.y > 0.5 ? 0.05 : 0.0)) for (uint k = 0u; k < 4u; k++) stains[b + k] = vec4(0.0);
}

void main() {
	int i = int(gl_GlobalInvocationID.x);
	if (push.pass_no == 2) {
		if (i < u.cap.z) wipe(uint(i));
	} else if (i < u.cap.x + u.cap.y) {
		if (push.pass_no == 0) move(i);
		else draw(i);
	}
}
