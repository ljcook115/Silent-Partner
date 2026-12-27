shader_type spatial;
// The partners' eyes: wet but not glassy, shaded by the lid above and pinker toward the corners.
uniform sampler2D diff : source_color, filter_linear_mipmap_anisotropic;
uniform vec3 eye = vec3(0.09, 1.72, 0.03);
void fragment() {
	vec4 t = texture(diff, UV);
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	vec2 d = vec2(abs(UV2.x) - eye.z, UV2.y - eye.y);
	float white = smoothstep(0.35, 0.7, min(t.r, min(t.g, t.b)));
	vec3 c = t.rgb * mix(vec3(0.62, 0.66, 0.62), vec3(0.56, 0.53, 0.51), white);
	c = mix(c, vec3(dot(c, vec3(0.3, 0.6, 0.1))) * vec3(1.25, 1.0, 0.75), 0.45 * (1.0 - white));
	c *= mix(vec3(1.0), vec3(0.92, 0.72, 0.68), smoothstep(0.007, 0.014, abs(d.x)) * white);
	float lid = smoothstep(0.0065, -0.0015, d.y) * smoothstep(-0.0085, -0.004, d.y);
	ALBEDO = c * mix(0.28, 1.0, lid);
	AO = mix(0.35, 1.0, lid);
	AO_LIGHT_AFFECT = 0.6;
	ROUGHNESS = 0.16;
	SPECULAR = 0.10 * lid;
}
