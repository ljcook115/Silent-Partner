// Wet blood, shared by what is in the air and what has landed: how lamps shine off it, and the lights of the room
// mirrored in it, which throb with the music.
uniform float beat = 0.0;                       // 1 on the kick drum, falling to 0
uniform vec3 glow : source_color = vec3(0.12, 0.55, 0.61); // the light strips along the hallways
uniform float follow = 1.0;                     // how hard blood follows the beat
uniform float shine = 1.0;                      // how glossy it is
varying float gloss;                            // set in fragment(), 0 for anything that isn't blood

// A ceiling of strip lights, seen in the surface. `at` and `r` are in world space, r pointing away from the surface.
float strips(vec3 at, vec3 r) {
	vec2 hit = at.xz + r.xz * (2.7 - at.y) / max(r.y, 0.10);
	float across = dot(hit, vec2(0.819, 0.574)), along = dot(hit, vec2(-0.574, 0.819));
	float tube = abs(fract(across / 0.92) - 0.5) * 0.92;
	float gap = abs(fract(along / 1.7 + 0.5 * floor(across / 0.92)) - 0.5) * 1.7;
	float soft = clamp(fwidth(across), 0.012, 0.25);
	return (1.0 - smoothstep(0.055, 0.055 + soft + 0.05, tube)) * (1.0 - smoothstep(0.62, 0.70, gap)) * smoothstep(0.02, 0.35, r.y) * min(1.0, 0.16 / (soft + 0.05));
}

// What the surface gives off by itself: the room's lights in it, brighter on the kick, and a deep red swell under them.
// `swell` is how much of that red reaches this spot.
vec3 throb(vec3 at, vec3 n, vec3 view, float thick, float wet, float swell) {
	float k = beat * follow;
	float rim = pow(1.0 - clamp(dot(n, view), 0.0, 1.0), 3.0);
	float s = strips(at, reflect(-view, n));
	vec3 lit = mix(vec3(0.62, 0.72, 0.85) * 0.06, glow * 1.5, clamp(k * 1.4, 0.0, 1.0)) * (0.35 + 1.15 * k);
	return lit * (s * (0.55 + 0.45 * thick) + rim * 0.4) * wet + vec3(0.42, 0.002, 0.012) * k * swell * (0.30 + 0.35 * thick);
}

void light() {
	float nl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	DIFFUSE_LIGHT += nl * ATTENUATION * LIGHT_COLOR / PI;
	if (gloss > 0.0) {
		// The lamps' own shine is turned right down for the sake of the floors, so blood works out its own.
		vec3 h = normalize(VIEW + LIGHT);
		float a = ROUGHNESS * ROUGHNESS + 0.004;
		float nh = clamp(dot(NORMAL, h), 0.0, 1.0);
		float d = nh * nh * (a * a - 1.0) + 1.0;
		float f = 0.05 + 0.95 * pow(1.0 - clamp(dot(VIEW, h), 0.0, 1.0), 5.0);
		SPECULAR_LIGHT += min(a * a / (PI * d * d) * 0.25, 14.0) * f * nl * ATTENUATION * LIGHT_COLOR * gloss * (0.7 + 1.3 * beat * follow);
	}
}
