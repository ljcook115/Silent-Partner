shader_type spatial;
// Blood in the air: beads and strings, placed by blood_sim.glsl.
#include "blood.gdshaderinc"
varying vec3 wp;

void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 v = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	// Thin at the edges, so light gets through.
	ALBEDO = mix(vec3(0.34, 0.006, 0.012), vec3(0.17, 0.002, 0.006), clamp(dot(n, v), 0.0, 1.0));
	ROUGHNESS = 0.10;
	SPECULAR = 0.6;
	gloss = 1.2 * shine;
	EMISSION = throb(wp, n, v, 0.6, 0.22 * shine, 0.6);
}
