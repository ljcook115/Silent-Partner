shader_type spatial;
// The scalp under the hair: tinted like hair in shadow, thinning into single follicles at the hairline.
uniform vec3 root_color : source_color = vec3(0.03, 0.02, 0.015);
uniform vec3 tip_color : source_color = vec3(0.07, 0.045, 0.03);
uniform float full = 0.0;           // 1 under hair long enough to hide it, so gaps between strips read as more hair
varying float thick;
float hash(vec2 p) {
	uvec2 v = uvec2(ivec2(floor(p))) * 1664525u + 1013904223u;
	v.x += v.y * 1664525u;
	v.y += v.x * 1664525u;
	v ^= v >> 16u;
	v.x += v.y * 1664525u;
	return float((v.x ^ (v.x >> 16u)) >> 8u) / 16777215.0;
}
void vertex() { thick = COLOR.r; }
void fragment() {
	vec2 r = vec2(UV2.x + (COLOR.b - 0.5) * 0.37, UV2.y + (COLOR.b - 0.5) * 0.21) * 2600.0;
	float near = clamp(1.4 / max(length(fwidth(r)), 1e-4), 0.0, 1.0);
	float a = smoothstep(0.25, 0.95, thick);
	ALPHA = clamp(mix(a, smoothstep(0.35, 0.65, a + (hash(r) - 0.5) * 0.9 * (1.0 - 0.7 * a)), near), 0.0, 1.0);
	// Solid rather than see-through: skin glows, and would tint every hair in front of a see-through layer.
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ALPHA_ANTIALIASING_EDGE = 0.25;
	ALPHA_TEXTURE_COORDINATE = r;
	// Close-cropped hair shows its dark roots, which also keeps fair hair from reading as bare skin from overhead.
	ALBEDO = mix(root_color * mix(0.62, 0.7 + 0.5 * hash(r + 71.0), near), mix(root_color, tip_color, 0.35), full * smoothstep(0.5, 1.0, thick));
	ROUGHNESS = 0.8;
	SPECULAR = 0.10;
	AO = 0.55;
	AO_LIGHT_AFFECT = 0.7;
}
