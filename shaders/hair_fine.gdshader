shader_type spatial;
render_mode skip_vertex_transform, cull_disabled;
// Fine hairs: each its own thin ribbon. They lie over the strips, and make up beards, eyebrows, buzz cuts and fur.
#include "hair_light.gdshaderinc"
uniform float spread = 0.0020;
uniform float frizz = 0.0008;
uniform float width = 0.00009;
uniform float fine = 0.55;         // thinnest a hair may get on screen, in pixels
uniform float stray = 0.03;

varying vec3 tang;
varying float along;
varying float occ;
varying float far;
varying flat float seed;

vec3 beside(int g, int k, float t, vec3 b1, vec3 b2, vec3 up) {
	float a = rnd(g, k) * 6.2832, q = rnd(g, k + 57);
	vec3 o = (b1 * cos(a) + b2 * sin(a)) * spread * sqrt(rnd(g, k + 113)) * mix(1.0, mix(0.30, 1.0, q), smoothstep(0.0, 1.0, t));
	o += (b1 * sin(t * (4.0 + 4.0 * q) + a * 3.0) + b2 * cos(t * (3.0 + 5.0 * q) + a * 5.0)) * frizz * t;
	float wild = step(1.0 - stray, rnd(g, k + 211));
	return o + wild * t * t * (up * (3.0 + 5.0 * q) + (b1 * cos(a) + b2 * sin(a)) * 5.0) * max(frizz, 0.0006);
}
void vertex() {
	int s = INSTANCE_ID % guides, k = INSTANCE_ID / guides, n = int(VERTEX.x + 0.5);
	float st = 1.0 / float(nodes - 1);
	far = smoothstep(0.002, 0.050, distance(node(0, s), node(n, s)));
	along = float(n) * st;
	vec3 p = node(n, s), before = node(n - 1, s), after = node(n + 1, s), up = outward(node(0, s));
	vec3 b1 = normalize(cross(up, vec3(0.31, 0.21, 0.93))), b2 = cross(up, b1);
	p += beside(s, k, along, b1, b2, up);
	before += beside(s, k, max(0.0, along - st), b1, b2, up);
	after += beside(s, k, min(1.0, along + st), b1, b2, up);
	// Hairs of one lock end at different lengths.
	float cut = 1.0 - 0.30 * rnd(s, k + 401) * step(1.0, float(k));
	mat4 mv = VIEW_MATRIX * MODEL_MATRIX;
	vec3 v = (mv * vec4(p, 1.0)).xyz;
	tang = normalize((mv * vec4(after - before, 0.0)).xyz + vec3(0.0, 1e-6, 0.0));
	occ = texelFetch(strands, ivec2(max(n, 1), s), 0).w;
	seed = clamp(texelFetch(strands, ivec2(0, s), 0).w * 0.5 + rnd(s, k + 307) * 0.5, 0.0, 1.0);
	vec3 to_eye = normalize(-v);
	vec3 side = normalize(cross(tang, to_eye) + vec3(1e-6, 0.0, 0.0));
	float px = 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y) * -v.z;
	float taper = mix(0.55, 1.0, smoothstep(0.0, 0.12, along)) * (1.0 - smoothstep(cut - 0.35, cut, along) * 0.85);
	float w = max(width * taper, min(px * fine, 0.009)) * step(along, cut + st * 0.5);
	VERTEX = v + side * VERTEX.y * w * 0.5;
	afar = from_afar(VERTEX, PROJECTION_MATRIX, VIEWPORT_SIZE);
	NORMAL = normalize((mv * vec4(outward(p), 0.0)).xyz);
}
void fragment() {
	// A hair thinner than a pixel is shaded from just outside itself, where these run past their ends. A negative one
	// has no square root, and that one bad pixel flares white through the glow.
	float open_v = clamp(occ, 0.0, 1.0), far_v = clamp(far, 0.0, 1.0);
	if (!(dot(NORMAL, NORMAL) > 0.5)) NORMAL = VIEW;
	ALBEDO = mix(root_color, tip_color, far_v) * (0.62 + 0.76 * seed);
	ROUGHNESS = 0.6;
	SPECULAR = 0.02;
	AO = mix(0.30, 1.0, sqrt(open_v));
	AO_LIGHT_AFFECT = 0.0;
}
void light() {
	float open = reach(occ, NORMAL, LIGHT);
	vec3 l = LIGHT_COLOR * ATTENUATION * open;
	vec3 lit = l * (mix(1.0, 0.12, afar) * fibre(normalize(tang), NORMAL, LIGHT, VIEW, ALBEDO, 0.34, (seed - 0.5) * 0.12, open) * vec3(0.45) + scatter(normalize(tang), NORMAL, LIGHT, VIEW, ALBEDO, open));
	// One bad pixel would bloom into a white flare across the screen.
	SPECULAR_LIGHT += dot(lit, vec3(1.0)) < 1e4 ? max(lit, vec3(0.0)) : vec3(0.0);
}
