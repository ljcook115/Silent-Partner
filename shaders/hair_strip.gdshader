shader_type spatial;
render_mode skip_vertex_transform, cull_disabled;
// The body of a haircut: ribbons a finger wide, each painted with a lock of hair (tools/strips.py), in overlapping layers.
#include "hair_light.gdshaderinc"
uniform sampler2D atlas : filter_linear_mipmap_anisotropic, repeat_disable;
uniform float card = 0.019;        // how wide a card is at the root, in metres
uniform float bow = 0.30;          // how far its edges curl in toward the head
uniform float slim = 0.45;         // how much it narrows toward the tip
uniform bool rope = false;         // a loc: always turned to the camera and lit as if it were round

varying vec3 tang;
varying vec3 side_v;
varying float along;
varying float occ;
varying float far;
varying flat float seed;
varying flat float cell;

void vertex() {
	int s = INSTANCE_ID, n = int(VERTEX.x + 0.5);
	along = float(n) / float(nodes - 1);
	vec3 p = node(n, s), a = node(n - 1, s), b = node(n + 1, s);
	far = smoothstep(0.002, 0.050, distance(node(0, s), p));
	vec3 t = normalize(b - a + vec3(0.0, 1e-7, 0.0)), up = outward(p);
	// Hair standing straight up has no sideways of its own, so borrow the head's.
	up += head[0].xyz * 0.12;
	up = normalize(up - t * dot(up, t) + head[2].xyz * 1e-4);
	vec3 side = normalize(cross(t, up) + vec3(1e-6, 0.0, 0.0));
	up = cross(side, t);
	float roll = (rnd(s, 5) - 0.5) * 0.9 * smoothstep(0.0, 0.4, along);
	vec3 sd = side * cos(roll) + up * sin(roll), u2 = up * cos(roll) - side * sin(roll);
	mat4 mv = VIEW_MATRIX * MODEL_MATRIX;
	if (rope) {
		u2 = normalize(inverse(mat3(mv)) * -(mv * vec4(p, 1.0)).xyz);
		sd = normalize(cross(t, u2) + vec3(1e-6, 0.0, 0.0));
		u2 = cross(sd, t);
	}
	float open = texelFetch(strands, ivec2(nodes / 2, s), 0).w;
	float w = card * mix(0.70, 1.25, rnd(s, 9)) * (1.0 - slim * along) * mix(0.6, 1.0, smoothstep(0.0, 0.15, along));
	float y = VERTEX.y;
	if (rope) w *= 1.0 + 0.10 * sin(along * 38.0 + float(s) * 2.1);
	p += sd * y * w * 0.5 - (rope ? vec3(0.0) : u2 * y * y * w * bow);
	// Dense cards underneath, thin wispy ones on the surface.
	float kind = clamp(open * 6.5 + (rnd(s, 13) - 0.5) * 3.0, 0.0, 6.99);
	kind = rnd(s, 17) > 0.96 ? 7.0 : floor(kind);
	cell = kind;
	UV = vec2((kind + 0.5 + y * 0.49 * (rnd(s, 21) > 0.5 ? 1.0 : -1.0)) / 8.0, along);
	VERTEX = (mv * vec4(p, 1.0)).xyz;
	tang = normalize((mv * vec4(t, 0.0)).xyz);
	side_v = normalize((mv * vec4(sd, 0.0)).xyz) * (rnd(s, 21) > 0.5 ? 1.0 : -1.0);
	afar = from_afar(VERTEX, PROJECTION_MATRIX, VIEWPORT_SIZE);
	NORMAL = normalize((mv * vec4(normalize(rope ? u2 * sqrt(max(0.05, 1.0 - y * y)) + sd * y : u2 + sd * y * bow * 2.0 + up * 0.6), 0.0)).xyz);
	occ = texelFetch(strands, ivec2(max(n, 1), s), 0).w;
	seed = rnd(s, 31);
}
varying vec3 fib;
varying float open_px;
void fragment() {
	// A hair thinner than a pixel is shaded from just outside itself, where these run past their ends. A negative one
	// has no square root, and that one bad pixel flares white through the glow.
	float open_v = clamp(occ, 0.0, 1.0), far_v = clamp(far, 0.0, 1.0);
	if (!(dot(NORMAL, NORMAL) > 0.5)) NORMAL = VIEW;
	// The engine turns the normal round on cards seen from behind, which made them mirror the room as grey flecks.
	if (!FRONT_FACING) NORMAL = -NORMAL;
	vec4 a = texture(atlas, UV);
	vec2 sz = vec2(textureSize(atlas, 0));
	vec2 dx = dFdx(UV) * sz, dy = dFdy(UV) * sz;
	float mip = max(0.0, 0.5 * log2(max(dot(dx, dx), dot(dy, dy))));
	ALPHA = clamp(a.a * (1.0 + mip * 0.30) * (rope ? 1.0 : smoothstep(0.0, 0.03, along + 0.02 - 0.05 * a.r)), 0.0, 1.0);   // each hair starts at its own height
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	ALPHA_ANTIALIASING_EDGE = 0.25;
	ALPHA_TEXTURE_COORDINATE = UV * sz;
	float id = mix(seed, a.r, 0.65);
	ALBEDO = mix(root_color, tip_color, far_v) * (0.62 + 0.76 * id) * (rope ? mix(0.35, 0.85, a.g) : 1.0);
	fib = normalize(tang + side_v * (a.b - 0.5) * 0.7);
	open_px = open_v * mix(0.45, 1.0, a.g);
	ROUGHNESS = 0.6;
	SPECULAR = 0.02;
	AO = mix(0.30, 1.0, sqrt(open_px));
	AO_LIGHT_AFFECT = 0.0;
}
void light() {
	float open = reach(open_px, NORMAL, LIGHT);
	vec3 l = LIGHT_COLOR * ATTENUATION * open;
	vec3 lit = l * (mix(1.0, 0.12, afar) * fibre(normalize(fib), NORMAL, LIGHT, VIEW, ALBEDO, 0.36, (seed - 0.5) * 0.14, open) + scatter(normalize(fib), NORMAL, LIGHT, VIEW, ALBEDO, open));
	// One bad pixel would bloom into a white flare across the screen.
	SPECULAR_LIGHT += dot(lit, vec3(1.0)) < 1e4 ? max(lit, vec3(0.0)) : vec3(0.0);
}
