shader_type spatial;
render_mode unshaded, depth_test_disabled, cull_disabled, fog_disabled, shadows_disabled;
// Drawn over the finished picture: darkens every point of the building the player cannot see.
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D sight : filter_linear, repeat_disable;
uniform vec2 extent = vec2(1.0); // building size in metres
uniform float dark = 0.86;

void vertex() { POSITION = vec4(VERTEX.xy, 1.0, 1.0); }

void fragment() {
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_tex, SCREEN_UV).r, 1.0);
	vec3 w = (INV_VIEW_MATRIX * vec4(v.xyz / v.w, 1.0)).xyz;
	vec2 uv = w.xz / extent;
	bool inside = uv.x > 0.0 && uv.y > 0.0 && uv.x < 1.0 && uv.y < 1.0 && w.y > -0.4;
	vec2 o = vec2(0.09) / extent;
	float s = texture(sight, uv).r * 0.4;
	s += (texture(sight, uv + vec2(o.x, 0.0)).r + texture(sight, uv - vec2(o.x, 0.0)).r) * 0.15;
	s += (texture(sight, uv + vec2(0.0, o.y)).r + texture(sight, uv - vec2(0.0, o.y)).r) * 0.15;
	ALBEDO = vec3(0.004, 0.006, 0.011);
	ALPHA = inside ? dark * (1.0 - smoothstep(0.08, 0.92, s)) : 0.0;
}
