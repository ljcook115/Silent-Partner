shader_type spatial;
render_mode skip_vertex_transform, cull_disabled;
// Hair strands as camera-facing ribbons. Positions come from a texture, one row per strand, written
// either by the groom file or by hair_sim.glsl. VERTEX.x is the node, VERTEX.y the side.
uniform sampler2D strands : filter_nearest, repeat_disable;
uniform int nodes = 8;
uniform int guides = 1000;
uniform float spread = 0.0022;      // how far drawn strands stand from their guide
uniform float frizz = 0.0010;
uniform bool live = false;          // positions are already posed by the simulation
uniform mat4 head = mat4(1.0);
uniform vec3 lag = vec3(0.0);       // short hair: how far the tips trail behind
uniform vec3 centre = vec3(0.0);    // skull centre in head space
uniform float width = 0.00035;
uniform float body = 1.8;            // how much thicker than life each strand is drawn, so hair reads as full
uniform vec3 root_color : source_color = vec3(0.03, 0.02, 0.015);
uniform vec3 tip_color : source_color = vec3(0.07, 0.045, 0.03);
uniform float gloss = 1.0;

varying vec3 tang;
varying float along;
varying float occ;
varying flat float seed;
varying float bury;

vec3 node(int n, int s) {
	vec3 a = texelFetch(strands, ivec2(clamp(n, 0, nodes - 1), s), 0).xyz;
	return live ? a : (head * vec4(a, 1.0)).xyz + lag * pow(float(n) / float(nodes - 1), 1.6);
}

float rnd(int a, int b) {
	uvec2 v = uvec2(ivec2(a, b)) * 1664525u + 1013904223u;
	v.x += v.y * 1664525u;
	v.y += v.x * 1664525u;
	v ^= v >> 16u;
	v.x += v.y * 1664525u;
	return float((v.x ^ (v.x >> 16u)) >> 8u) / 16777215.0;
}

// Strands drawn round a guide: rooted beside it, drawing together toward the tip, a little wayward.
vec3 beside(int g, int k, float t, vec3 up, vec3 b1, vec3 b2) {
	float a = rnd(g, k) * 6.2832, q = rnd(g, k + 57);
	float r = spread * sqrt(rnd(g, k + 113)) * mix(1.0, mix(0.25, 1.25, q), smoothstep(0.1, 1.0, t));
	vec3 o = (b1 * cos(a) + b2 * sin(a)) * r;
	float w = frizz * t;
	o += (b1 * sin(t * (5.0 + 5.0 * q) + a * 3.0) + b2 * cos(t * (4.0 + 6.0 * q) + a * 5.0)) * w;
	// About one in twenty escapes the groom.
	float stray = step(0.95, rnd(g, k + 211));
	return o + stray * t * t * (up * (4.0 + 5.0 * q) + (b1 * cos(a) + b2 * sin(a)) * 4.0) * frizz;
}

void vertex() {
	int s = INSTANCE_ID % guides, k = INSTANCE_ID / guides, n = int(VERTEX.x + 0.5);
	vec3 c = (head * vec4(centre, 1.0)).xyz;
	vec3 p = node(n, s), before = node(n - 1, s), after = node(n + 1, s);
	float step_t = 1.0 / float(nodes - 1);
	along = float(n) * step_t;
	if (k > 0) {
		vec3 up = normalize(node(0, s) - c);
		vec3 b1 = normalize(cross(up, vec3(0.31, 0.21, 0.93)));
		vec3 b2 = cross(up, b1);
		p += beside(s, k, along, up, b1, b2);
		before += beside(s, k, max(0.0, along - step_t), up, b1, b2);
		after += beside(s, k, min(1.0, along + step_t), up, b1, b2);
	}
	mat4 mv = VIEW_MATRIX * MODEL_MATRIX;
	vec3 v = (mv * vec4(p, 1.0)).xyz;
	tang = normalize((mv * vec4(after - before, 0.0)).xyz + vec3(0.0, 1e-6, 0.0));
	occ = texelFetch(strands, ivec2(max(n, 1), s), 0).w;
	seed = clamp(texelFetch(strands, ivec2(0, s), 0).w * 0.65 + rnd(s, k + 307) * 0.35, 0.0, 1.0);
	bury = sqrt(occ) * smoothstep(-0.35, 0.40, along);
	bool ortho = PROJECTION_MATRIX[3][3] > 0.5;
	vec3 to_eye = ortho ? vec3(0.0, 0.0, 1.0) : normalize(-v);
	vec3 side = normalize(cross(tang, to_eye) + vec3(1e-6, 0.0, 0.0));
	float px = 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y) * (ortho ? 1.0 : -v.z);
	// Far away fewer strands are drawn, and each has to cover more scalp.
	float full = width * body * clamp(pow(width / 0.0002, 0.45), 1.0, 2.2);
	float w = max(full * (1.0 - 0.70 * smoothstep(0.60, 1.0, along)), min(px * 0.95, 0.006));
	VERTEX = v + side * VERTEX.y * w * 0.5;
	// Light the whole head of hair as one rounded mass, bent toward each strand.
	vec3 out_n = normalize((mv * vec4(p - c, 0.0)).xyz);
	NORMAL = normalize(out_n - tang * dot(out_n, tang) * 0.8 + to_eye * 0.15);
}
void fragment() {
	// Roots are only a little darker than the lengths. Most variation is from strand to strand.
	vec3 c = mix(mix(root_color, tip_color, 0.45), tip_color, smoothstep(0.0, 0.5, along)) * (0.58 + 0.84 * seed);
	ALBEDO = c;
	ROUGHNESS = 0.55;
	SPECULAR = 0.25;
	AO = mix(0.50, 1.0, bury);
	AO_LIGHT_AFFECT = 0.65;
}

float lobe(vec3 t, vec3 h, float e) {
	float d = dot(t, h);
	return smoothstep(-1.0, 0.0, d) * pow(sqrt(max(0.0, 1.0 - d * d)), e);
}

void light() {
	vec3 T = normalize(tang);
	vec3 H = normalize(LIGHT + VIEW);
	float tl = dot(T, LIGHT);
	float across = sqrt(max(0.0, 1.0 - tl * tl));
	float wrap = clamp((dot(NORMAL, LIGHT) + 0.35) / 1.35, 0.0, 1.0);
	vec3 l = LIGHT_COLOR * ATTENUATION;
	float deep = mix(0.50, 1.0, bury);
	DIFFUSE_LIGHT += l * wrap * mix(0.45, 1.0, across) * 0.30 * deep;
	// Two highlights: a pale one off the cuticle, and a coloured one that has passed through the hair.
	float shift = (seed - 0.5) * 0.16;
	float a = lobe(normalize(T + NORMAL * (0.10 + shift)), H, 90.0) * 0.020;
	float b = lobe(normalize(T - NORMAL * (0.14 - shift)), H, 16.0) * 0.34;
	// Backlight glowing through the edges.
	float through = pow(clamp(dot(-LIGHT, VIEW), 0.0, 1.0), 6.0) * 0.8;
	SPECULAR_LIGHT += SPECULAR_AMOUNT * l * gloss * wrap * deep * (vec3(a) + ALBEDO * b) + l * ALBEDO * through * across;
}
