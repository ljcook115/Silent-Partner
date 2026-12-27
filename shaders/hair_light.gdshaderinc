// Shared by the strips and the fine hairs of a haircut: where each hair is, and how it catches light.
uniform sampler2D strands : filter_nearest, repeat_disable;
uniform int nodes = 8;
uniform int guides = 1000;
uniform mat4 head = mat4(1.0);
uniform vec3 lag = vec3(0.0);
uniform bool guided = false;      // follows simulated lead hairs
uniform sampler2D leads : filter_nearest, repeat_disable;
uniform sampler2D moves : filter_nearest, repeat_disable;
uniform vec3 centre = vec3(0.0);
uniform vec4 knot = vec4(0.0);     // middle and reach of a knot of hair, which faces its own way
uniform vec3 root_color : source_color = vec3(0.03, 0.02, 0.015);
uniform vec3 tip_color : source_color = vec3(0.07, 0.045, 0.03);
uniform float gloss = 1.0;
// 1 where a pixel covers many hairs. Highlights there would break up into grey specks, so they fade.
varying flat float afar;

vec3 node(int n, int s) {
	vec3 a = texelFetch(strands, ivec2(clamp(n, 0, nodes - 1), s), 0).xyz;
	if (guided) {
		vec3 id = texelFetch(leads, ivec2(0, s), 0).xyz, w = texelFetch(leads, ivec2(1, s), 0).xyz;
		n = clamp(n, 0, nodes - 1);
		vec3 d = texelFetch(moves, ivec2(n, int(id.x)), 0).xyz * w.x + texelFetch(moves, ivec2(n, int(id.y)), 0).xyz * w.y + texelFetch(moves, ivec2(n, int(id.z)), 0).xyz * w.z;
		return (head * vec4(a, 1.0)).xyz + d;
	}
	return (head * vec4(a, 1.0)).xyz + lag * pow(float(n) / float(nodes - 1), 1.6);
}
float rnd(int a, int b) {
	uvec2 v = uvec2(ivec2(a, b)) * 1664525u + 1013904223u;
	v.x += v.y * 1664525u;
	v.y += v.x * 1664525u;
	v ^= v >> 16u;
	v.x += v.y * 1664525u;
	return float((v.x ^ (v.x >> 16u)) >> 8u) / 16777215.0;
}
// Which way is out: away from the skull above the ears, away from the neck below them.
vec3 outward(vec3 p) {
	vec3 c = (head * vec4(centre, 1.0)).xyz, up = normalize(head[1].xyz);
	vec3 d = p - c, k = p - (head * vec4(knot.xyz, 1.0)).xyz;
	if (dot(k, k) < knot.w * knot.w) return normalize(k + vec3(0.0, 1e-5, 0.0));
	return normalize(d - up * min(dot(d, up), 0.0) * 0.85 + vec3(0.0, 1e-5, 0.0));
}
float bell(float b, float x) { return exp(-0.5 * x * x / (b * b)) / (2.5066 * b); }
float fresnel(float c) { return 0.0465 + 0.9535 * pow(1.0 - c, 5.0); }

// Light off a hair fibre: off the surface, straight through it, and once round the inside. After Marschner,
// with the approximations published for Unreal's hair. T runs along the hair.
vec3 fibre(vec3 T, vec3 N, vec3 L, vec3 V, vec3 col, float rough, float shift, float open) {
	float sl = dot(T, L), sv = dot(T, V);
	// Never quite zero: light coming straight down the hair would otherwise divide by nothing and flare.
	float cd = max(0.2, cos(0.5 * abs(asin(clamp(sv, -1.0, 1.0)) - asin(clamp(sl, -1.0, 1.0)))));
	vec3 lp = L - sl * T, vp = V - sv * T;
	float cp = dot(lp, vp) * inversesqrt(dot(lp, lp) * dot(vp, vp) + 1e-4);
	float ch = sqrt(clamp(0.5 + 0.5 * cp, 0.0, 1.0));
	float b = rough * rough;
	float np = 1.19 / cd + 0.36 * cd;
	float m = sl + sv;
	// Off the surface: pale and sharp, tilted toward the root.
	float r = bell(b * 1.414 * max(ch, 0.15) + 0.02, m + 0.07 + shift) * 0.25 * ch * fresnel(sqrt(clamp(0.5 + 0.5 * dot(V, L), 0.0, 1.0)));
	vec3 s = vec3(r) * gloss * smoothstep(-0.25, 0.55, dot(N, L));
	// Straight through: the glow of hair lit from behind.
	float a = 1.0 / np;
	float h = ch * (1.0 + a * (0.6 - 0.8 * cp));
	float f = fresnel(cd * sqrt(clamp(1.0 - h * h, 0.0, 1.0)));
	s += bell(b * 0.5 + 0.02, m - 0.035) * exp(-3.65 * cp - 3.98) * (1.0 - f) * (1.0 - f) * pow(col, vec3(0.5 * sqrt(max(0.0, 1.0 - h * h * a * a)) / cd)) * open * 0.6;
	// Round the inside: the broad coloured sheen, tilted toward the tip.
	f = fresnel(cd * 0.5);
	s += bell(b * 2.0 + 0.02, m - 0.14 + shift) * exp(17.0 * cp - 16.78) * (1.0 - f) * (1.0 - f) * f * pow(col, vec3(0.8 / cd)) * 2.2;
	return min(s, vec3(4.0));
}
// Light that has bounced between many hairs before reaching the eye.
vec3 scatter(vec3 T, vec3 N, vec3 L, vec3 V, vec3 col, float open) {
	// A hair pointing straight at the camera has no side to face it with, so lean on the normal.
	vec3 fake = normalize(mix(normalize(V - T * dot(V, T) + N * 1e-3), N, 0.65) + N * 1e-3);
	float wrap = clamp((dot(fake, L) + 0.6) / 2.56, 0.0, 1.0);
	float across = 1.0 - abs(dot(T, L));
	float lum = max(dot(col, vec3(0.3, 0.6, 0.1)), 1e-4);
	return sqrt(col) * mix(wrap, across * wrap * 1.6, 0.35) * 0.3183 * pow(col / lum, vec3(0.5 * (1.0 - open))) * mix(0.55, 1.0, sqrt(lum)) * mix(1.0, smoothstep(0.0, 0.10, lum) * 0.45 + 0.42, afar);
}
// How much of a light reaches a hair through the ones above it. `occ` is how open it is looking straight out.
float reach(float occ, vec3 N, vec3 L) { return pow(clamp(occ, 0.02, 1.0), 0.30 + 1.5 * clamp(0.5 - 0.6 * dot(N, L), 0.0, 1.0)); }
// Godot's projection is upside down, hence abs: without it every distance comes out negative.
float from_afar(vec3 at, mat4 projection, vec2 screen) { return smoothstep(0.0007, 0.0035, -2.0 * at.z / (abs(projection[1][1]) * screen.y)); }
