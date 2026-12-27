shader_type spatial;
render_mode cull_disabled;
// The partners' clothes. Folds are real geometry from the cloth simulation; grain comes from painted textures, which stay
// clean at a distance, unlike the pixel-by-pixel bumps of shaders/garment.gdshader.
uniform sampler2D diff : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D norm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grain : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D blotch : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(0.1);
uniform float mean = 0.05;
uniform float depth = 1.0;
uniform bool leather = false;
uniform bool textured = true;
uniform float size = 0.03;       // metres one repeat of the grain covers
uniform float grit = 0.5;

varying vec3 rest;
varying vec3 way;
varying float fold;

void vertex() {
	rest = vec3(COLOR.b - 0.5, UV2.y, UV2.x);
	way = NORMAL;
	fold = COLOR.g > 0.001 ? COLOR.g : 0.5;
}
void fragment() {
	vec3 w = pow(abs(normalize(way)), vec3(5.0));
	w /= w.x + w.y + w.z;
	vec3 q = rest / size;
	vec3 g = texture(grain, q.zy).rgb * w.x + texture(grain, q.xz).rgb * w.y + texture(grain, q.xy).rgb * w.z;
	vec3 b = texture(blotch, rest.zy * 1.7).rgb * (w.x + w.y) + texture(blotch, rest.xy * 1.7).rgb * w.z;
	float lum = textured ? clamp(dot(texture(diff, UV).rgb, vec3(0.3, 0.6, 0.1)) / mean, 0.25, 1.7) : 1.0;
	float hollow = smoothstep(0.52, 0.80, fold), ridge = smoothstep(0.48, 0.28, fold);
	vec3 c = tint * mix(1.0, lum, leather ? 0.75 : 0.85);
	float rough, spec;
	if (leather) {
		c *= 0.78 + 0.40 * b.r;
		c = mix(c, c * 1.55 + vec3(0.012), ridge * 0.45 * smoothstep(0.35, 0.7, b.g));      // rubbed where it creases
		c *= mix(1.0, 0.80, smoothstep(0.55, 0.15, g.b));
		rough = 0.40 + 0.20 * b.g - 0.06 * ridge + 0.10 * (1.0 - g.b);
		spec = 0.45;
	} else {
		c *= (0.90 + 0.20 * b.r) * (0.86 + 0.28 * g.b);
		rough = 0.88;
		spec = 0.18;
		RIM = 0.25;
		RIM_TINT = 0.7;
	}
	c *= 1.0 - (leather ? 0.40 : 0.22) * hollow;
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = spec;
	AO = 1.0 - (leather ? 0.50 : 0.30) * hollow;
	AO_LIGHT_AFFECT = 0.35;
	if (!FRONT_FACING) { NORMAL = -NORMAL; ALBEDO *= 0.4; }
	vec3 n = NORMAL;
	if (textured) {
		vec3 m = texture(norm, UV).rgb * 2.0 - 1.0;
		n = normalize(n + (TANGENT * m.x + BINORMAL * m.y) * depth);
	}
	vec2 e = (0.5 - g.rg) * grit;
	NORMAL = normalize(n + TANGENT * e.x + BINORMAL * e.y);
}
