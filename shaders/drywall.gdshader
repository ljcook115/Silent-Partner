shader_type spatial;
render_mode cull_disabled;
// The inside of a drywall partition, seen through the holes in it: the brown paper on the back of the boards, and
// mineral wool stuffed between the studs.
#include "damage.gdshaderinc"
varying vec3 wp;

void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	float gone = missing(texture(damage, wp.xz / extent).r, wp);
	if (gone > 0.0) discard;
	vec2 p = on_wall(wp);
	float wool = dnoise(p * vec2(16.0, 34.0)) * 0.6 + dnoise(p * vec2(41.0, 80.0)) * 0.4;
	vec3 paper = vec3(0.20, 0.155, 0.105) * (0.85 + 0.25 * dnoise(p * 30.0));
	vec3 c = mix(paper, vec3(0.40, 0.27, 0.085) * (0.45 + 0.9 * wool), smoothstep(0.35, 0.55, dnoise(p * vec2(3.0, 1.3)) + 0.12));
	// The broken edge of the board is raw plaster.
	c = mix(c, vec3(0.62, 0.60, 0.55), smoothstep(-0.045, -0.02, gone));
	if (!FRONT_FACING) NORMAL = -NORMAL;
	ALBEDO = c;
	ROUGHNESS = 0.95;
	SPECULAR = 0.15;
}
