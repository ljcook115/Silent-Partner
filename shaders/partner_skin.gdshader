shader_type spatial;
// The partners' skin: redder where blood is close, yellower on the brow, greyer where a beard is shaved; pores and lines
// from a painted texture; an oily second highlight; shadow in the eye sockets and under the lip.
uniform sampler2D diff : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D norm : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D pores : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D blotch : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform vec3 hair : source_color = vec3(0.03);
uniform float shadow = 0.0;
uniform vec3 mouth = vec3(0.09, 1.66, 0.0);
uniform vec3 eye = vec3(0.09, 1.72, 0.03);
uniform float calm = 0.80;        // how much of the source photo's orange is kept

varying vec4 paint;
varying vec3 way;
void vertex() { paint = COLOR; way = NORMAL; }

float hash(vec2 p) {
	uvec2 v = uvec2(ivec2(floor(p * 256.0 + 0.5))) * 1664525u + 1013904223u;
	v.x += v.y * 1664525u;
	v.y += v.x * 1664525u;
	v ^= v >> 16u;
	v.x += v.y * 1664525u;
	return float((v.x ^ (v.x >> 16u)) >> 8u) / 16777215.0;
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
float spot(vec2 p, vec2 c, vec2 r) { vec2 d = (p - c) / r; return exp(-dot(d, d)); }

void fragment() {
	vec2 r = UV2;
	float az = abs(r.x), front = smoothstep(eye.x - 0.07, eye.x - 0.02, paint.b - 0.5);
	vec2 f = vec2(az, r.y);
	vec3 t = texture(diff, UV).rgb;
	float fine = dot(t, vec3(0.33)) - dot(textureLod(diff, UV, 5.0).rgb, vec3(0.33));
	vec3 c = t * tint;
	c = mix(vec3(dot(c, vec3(0.3, 0.6, 0.1))), c, calm);
	c *= 1.0 + clamp(fine * 1.6, -0.25, 0.12);                                  // deepen lines and pores already in the photo
	vec3 w = pow(abs(normalize(way)), vec3(4.0));
	w /= w.x + w.y + w.z;
	vec3 q = vec3(paint.b - 0.5, r.y, r.x) / 0.030;
	vec3 g = texture(pores, q.zy).rgb * w.x + texture(pores, q.xz).rgb * w.y + texture(pores, q.xy).rgb * w.z;
	vec3 b = texture(blotch, r * 5.0).rgb;
	float blood = (spot(f, vec2(0.046, eye.y - 0.036), vec2(0.022, 0.018)) * 0.8 + spot(f, vec2(0.0, eye.y - 0.040), vec2(0.016, 0.014)) + spot(f, vec2(0.082, eye.y - 0.010), vec2(0.012, 0.032)) * 0.7) * mix(0.5, 1.0, front);
	float brow = spot(f, vec2(0.0, eye.y + 0.055), vec2(0.06, 0.025)) * front;
	c = mix(c, c * vec3(1.10, 0.82, 0.78), clamp(blood * (0.55 + 0.5 * b.r), 0.0, 1.0) * 0.75);
	c = mix(c, c * vec3(1.03, 1.0, 0.88), brow * 0.6);
	c *= 0.92 + 0.16 * b.g;
	// Sockets: the hollow round the eye, and a line of shadow along the lids.
	float socket = spot(f, eye.zy + vec2(-0.002, 0.004), vec2(0.021, 0.013)) * front;
	float crease = spot(f, eye.zy + vec2(-0.012, 0.0), vec2(0.007, 0.012)) * front;
	float lips = spot(f, vec2(0.0, mouth.y - 0.018), vec2(0.020, 0.005)) * front;
	c *= 1.0 - 0.30 * socket - 0.22 * crease - 0.25 * lips;
	c = mix(c, c * vec3(1.0, 0.86, 0.84), socket * 0.5);
	vec2 cell = UV * 1000.0;
	float dots = speck(cell), clear = plain(cell, VERTEX);
	float grain = mix(0.90, 0.74 + 1.70 * dots, clear) * (0.88 + 0.24 * b.g);
	float beard = clamp(shadow * pow(paint.g, 0.8) * grain, 0.0, 0.92);
	c = mix(c, c * mix(vec3(0.42, 0.42, 0.45), vec3(0.20), dots * clear) + hair * 0.22, beard);
	ALBEDO = c;
	float oily = spot(f, vec2(0.0, eye.y - 0.015), vec2(0.020, 0.045)) + brow * 0.6 + spot(f, vec2(0.0, mouth.y - 0.042), vec2(0.016, 0.014)) * 0.6;
	float wet = spot(f, vec2(0.0, mouth.y), vec2(0.026, 0.0085)) * front;
	ROUGHNESS = clamp(0.60 - 0.12 * oily * front + 0.14 * (1.0 - g.b) - 0.16 * wet + 0.08 * b.r, 0.25, 1.0);
	SPECULAR = 0.34 * (1.0 - 0.6 * beard) * (0.55 + 0.45 * smoothstep(0.3, 0.8, g.b));
	SSS_STRENGTH = 0.30;
	AO = 1.0 - 0.45 * socket - 0.35 * crease;
	AO_LIGHT_AFFECT = 0.5;
	vec3 m = texture(norm, UV).rgb * 2.0 - 1.0;
	vec2 e = m.xy * 0.75 + (0.5 - g.rg) * 0.55 * (1.0 - wet);
	NORMAL = normalize(NORMAL + TANGENT * e.x + BINORMAL * e.y);
}
