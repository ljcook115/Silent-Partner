shader_type spatial;
// Skin: photographed colour, pores, subsurface scattering, oily highlights and beard shadow.
// UV2 is the rest-pose position (z, y), used for features placed by hand.
uniform sampler2D diff : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D norm : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 tint : source_color = vec3(1.0);
uniform vec3 hair : source_color = vec3(0.03);
uniform float shadow = 0.0;          // beard shadow
uniform float scalp = 0.0;           // darkens the scalp under the hair
uniform float chrome = 0.0;          // cybernetic seams
uniform vec3 mouth = vec3(0.09, 1.66, 0.0);  // x, y of the mouth, and the chin height
uniform float crown = 1.75;

varying vec3 paint;   // where hair grows, where the beard grows, rest-pose depth

float hash(vec2 p) {
	uvec2 v = uvec2(ivec2(floor(p * 256.0 + 0.5))) * 1664525u + 1013904223u;
	v.x += v.y * 1664525u;
	v.y += v.x * 1664525u;
	v ^= v >> 16u;
	v.x += v.y * 1664525u;
	v.y += v.x * 1664525u;
	return float((v.x ^ (v.x >> 16u)) >> 8u) / 16777215.0;
}
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

// Shaved hairs: a dark speck somewhere in each cell of the skin's own texture, which lies evenly over the jaw.
float speck(vec2 p) {
	p += 0.35 * sin(p.yx * 0.73 + 1.7 * sin(p * 0.31));                        // so the cells don't line up in rows
	vec2 i = floor(p);
	float size = 0.10 + 0.32 * hash(i + 0.71);
	return (1.0 - smoothstep(size * 0.4, size, length(fract(p) - 0.5 - 0.62 * (vec2(hash(i), hash(i + 0.37)) - 0.5)))) * smoothstep(0.10, 0.45, hash(i + 0.13));
}
// How plainly the specks show: not from afar, nor where the texture is stretched, as under the jaw, and they would grow into freckles.
float plain(vec2 p, vec3 at) { float d = max(length(fwidth(p)), 0.0001); return smoothstep(1.5, 4.0, 1.0 / d) * smoothstep(0.0017, 0.0012, length(fwidth(at)) / d); }

void vertex() { paint = COLOR.rgb; }

float seam(float d, float w) { return 1.0 - smoothstep(w * 0.5, w, abs(d)); }

void fragment() {
	vec2 r = UV2;
	float az = abs(r.x);
	vec3 t = texture(diff, UV).rgb;
	vec3 c = t * tint;
	float near = clamp(0.0012 / max(length(fwidth(r)), 0.00001), 0.0, 1.0);
	float pore = noise(r * 2300.0) * 0.6 + noise(r * 4700.0) * 0.4;
	float blotch = noise(r * 60.0) * 0.6 + noise(r * 140.0) * 0.4;
	c *= 0.94 + 0.10 * blotch;
	c.r *= 1.0 + 0.05 * (blotch - 0.5);
	// The texture's scalp is darker and greyer than the face.
	float ahead = paint.b - 0.5;
	float grain = mix(0.75, 0.55 + 0.6 * hash(floor(r * 1500.0)), near);
	vec2 cell = UV * 1000.0;
	float shaved = mix(0.75, 0.58 + 1.50 * speck(cell), plain(cell, VERTEX));
	float beard = clamp(shadow * smoothstep(0.02, 0.75, paint.g) * shaved, 0.0, 1.0);
	c = mix(c, c * 0.42 + hair * 0.30, beard);
	float under = clamp(scalp * smoothstep(0.02, 0.35, paint.r) * grain, 0.0, 1.0);
	c = mix(c, c * 0.06 + hair * 0.45, under);
	float rough = 0.60 - 0.12 * smoothstep(0.03, 0.0, az) + 0.10 * pore * near;
	float metal = 0.0;
	float h = pore * 0.00011 * near;
	if (chrome > 0.0) {
		// Panel seams along the cheekbone, down the jaw and across the bridge of the nose.
		float y = r.y - mouth.y;
		float d = seam(y - 0.050 - 0.35 * max(0.0, az - 0.034), 0.0015) * smoothstep(0.018, 0.024, az) * step(az, 0.075);
		d = max(d, seam(az - 0.040 + 0.10 * (y - 0.052), 0.0014) * step(y, 0.052) * step(-0.030, y));
		d = max(d, seam(y - 0.068, 0.0012) * step(az, 0.022));
		d = max(d, seam(az - 0.058, 0.0014) * step(y, 0.075) * step(0.055, y));
		d *= chrome * smoothstep(0.02, 0.04, ahead);
		c = mix(c, vec3(0.012, 0.010, 0.010), d * 0.92);
		rough = mix(rough, 0.35, d);
		h -= d * 0.0007;
	}
	ALBEDO = c;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = 0.36 * (1.0 - 0.85 * max(under, beard * 0.6));
	SSS_STRENGTH = 0.16;
	vec3 m = texture(norm, UV).rgb * 2.0 - 1.0;
	vec3 n = normalize(NORMAL + (TANGENT * m.x + BINORMAL * m.y) * 0.5);
	vec3 dx = dFdx(VERTEX), dy = dFdy(VERTEX);
	vec3 r1 = cross(dy, n), r2 = cross(n, dx);
	float det = dot(dx, r1);
	NORMAL = normalize(abs(det) * n - sign(det) * (dFdx(h) * r1 + dFdy(h) * r2));
}
