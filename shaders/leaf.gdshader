shader_type spatial;
render_mode cull_disabled;
// Foliage. Vertex colour holds the leaf tint; alpha is how freely it moves (0 = trunk).
varying vec4 col;
varying vec3 world;
// Leaves between the camera and the player thin out, so a plant never hides them.
uniform vec3 hero = vec3(0.0, -99.0, 0.0);
uniform vec3 eye = vec3(0.0, 99.0, 0.0);

void vertex() {
	col = vec4(pow(COLOR.rgb, vec3(2.2)), COLOR.a);
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world = w;
	float t = TIME * 1.1 + w.x * 1.3 + w.z * 1.7;
	VERTEX.x += sin(t + VERTEX.y * 2.0) * 0.012 * COLOR.a;
	VERTEX.z += sin(t * 0.83 + VERTEX.y * 2.6 + 1.7) * 0.012 * COLOR.a;
}

void fragment() {
	vec3 ray = normalize(hero - eye);
	float off = length(world - hero - ray * dot(world - hero, ray));
	float dither = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))));
	if (dither > mix(0.12, 1.0, smoothstep(0.55, 0.95, off))) discard;
	ALBEDO = col.rgb;
	ROUGHNESS = mix(0.85, 0.42, step(0.05, col.a));
	SPECULAR = 0.35;
	BACKLIGHT = col.rgb * 0.5 * step(0.05, col.a);
	if (!FRONT_FACING) NORMAL = -NORMAL;
}
