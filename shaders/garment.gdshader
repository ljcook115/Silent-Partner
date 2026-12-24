shader_type spatial;
render_mode cull_disabled;
// Tailored clothes. The garment's own texture supplies seams and shading; colour and fabric are set here.
// fabric: 0 wool, 1 leather, 2 cotton, 3 silk, 4 denim, 5 printed cotton, 6 armour, 7 varsity jacket
uniform sampler2D diff : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D norm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(0.1);
uniform vec3 tint2 : source_color = vec3(0.6);
uniform float mean = 0.05;     // average brightness of this piece in the texture
uniform float depth = 1.0;     // strength of the texture's normal map
uniform int fabric = 0;
uniform bool textured = true;

varying vec3 rest;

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
float fbm(vec2 p) { return noise(p) * 0.5 + noise(p * 2.1 + 3.0) * 0.28 + noise(p * 4.3 + 7.0) * 0.15 + noise(p * 8.9) * 0.07; }
// Distance to cell borders: the pebbled grain of leather.
float cells(vec2 p) {
	vec2 g = floor(p), f = fract(p);
	float a = 9.0, b = 9.0;
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 o = vec2(float(x), float(y));
		vec2 d = o + vec2(hash(g + o), hash(g + o + 31.0)) - f;
		float l = dot(d, d);
		if (l < a) { b = a; a = l; } else if (l < b) b = l;
	}
	return sqrt(b) - sqrt(a);
}

// Soft creases: across the sleeves and behind the elbow, down the trouser legs, out from the buttons.
float creases(vec2 r) {
	float x = abs(r.x);
	vec2 arm = vec2((x - r.y) * 0.7071, (x + r.y) * 0.7071);
	float sleeve = smoothstep(0.23, 0.29, x);
	float leg = smoothstep(0.98, 0.86, r.y) * (1.0 - sleeve);
	float a = noise(vec2(arm.x * 34.0 + 2.2 * noise(arm * 11.0), arm.y * 9.0 + 3.0));
	float l = noise(vec2(r.x * 13.0 + 5.0, r.y * 15.0 + 1.6 * noise(r * 9.0)));
	float b = noise(vec2(r.x * 9.0, (r.y + 0.35 * r.x * sign(r.x)) * 24.0 + 1.5 * noise(r * 7.0)));
	float f = mix(mix(b, l, leg), a, sleeve);
	return f * f * (3.0 - 2.0 * f);
}

void vertex() { rest = vec3(UV2, 0.0); }

void fragment() {
	vec3 t = textured ? texture(diff, UV).rgb : vec3(mean);
	float lum = min(dot(t, vec3(0.3, 0.6, 0.1)) / mean, 1.7);
	vec3 c = tint;
	float rough = 0.85, spec = 0.3, h = 0.0;
	float near = clamp(0.004 / max(length(fwidth(rest.xy)), 0.00001), 0.0, 1.0);  // fine detail fades with distance
	RIM = 0.0;
	if (fabric == 7) {
		// Wool body, leather sleeves, striped cuffs and hem, and a pair of horns across the back.
		float x = abs(rest.x);
		float sleeve = smoothstep(0.212, 0.216, x);
		float down = (x - 0.19 + 1.52 - rest.y) * 0.7071;
		float cuff = smoothstep(0.455, 0.460, down) * sleeve;
		vec3 wool = tint * mix(1.0, lum, 0.7) * (0.86 + 0.28 * fbm(rest.xy * 60.0));
		vec3 hide = tint2 * mix(1.0, lum, 0.55) * (0.94 + 0.12 * fbm(rest.xy * 20.0));
		c = mix(wool, hide, sleeve);
		vec2 q = vec2(x, rest.y - 1.335);
		float horn = abs(length(q - vec2(0.0, 0.055)) - 0.082) - 0.016 * smoothstep(0.100, 0.0, q.y + 0.02);
		horn = max(horn, q.y - 0.062);
		float face = max(abs(q.x) * 1.15 + abs(q.y + 0.075) * 0.55 - 0.036, -0.2);
		c = mix(c, tint2 * 1.05, (1.0 - smoothstep(-0.001, 0.001, min(horn, face))) * (1.0 - sleeve));
		float rib = 0.75 + 0.25 * sin(rest.x * 1500.0);
		float bands = step(0.5, fract(down / 0.022));
		c = mix(c, mix(tint, tint2, bands) * rib, cuff);
		rough = mix(0.92, 0.46, sleeve * (1.0 - cuff));
		spec = mix(0.2, 0.45, sleeve * (1.0 - cuff));
		h = fbm(rest.xy * 90.0) * 0.0006 * (1.0 - sleeve);
	} else if (fabric == 0) {
		c *= mix(1.0, lum, 0.8);
		float w = 0.5 + 0.25 * sin((rest.x + rest.y) * 3400.0) + 0.25 * sin((rest.x - rest.y) * 3400.0);
		c *= 1.0 + 0.10 * (w - 0.5) * near;
		c *= 0.93 + 0.14 * fbm(rest.xy * 9.0);
		h = creases(rest.xy) * 0.0042;
		rough = 0.80;
		RIM = 0.45;
		RIM_TINT = 0.6;
	} else if (fabric == 1) {
		float fine = clamp(0.0007 / max(length(fwidth(rest.xy)), 0.00001), 0.0, 1.0);
		float g = cells(rest.xy * 950.0);
		float crease = fbm(vec2(rest.x * 22.0 + fbm(rest.xy * 9.0) * 3.0, rest.y * 7.0));
		float wear = smoothstep(0.52, 0.80, fbm(rest.xy * 13.0 + 4.0)) * 0.6 + smoothstep(1.05, 1.5, lum) * 0.5;
		c *= mix(1.0, lum, 0.75) * (0.80 + 0.42 * crease);
		c = mix(c, c * 1.7 + vec3(0.02), wear * 0.30);
		c *= mix(1.0, 0.82 + 0.22 * smoothstep(0.02, 0.28, g), fine);
		h = smoothstep(0.0, 0.3, g) * 0.00007 * fine + crease * 0.0016 + creases(rest.xy) * 0.0022;
		rough = 0.40 + 0.14 * crease + 0.08 * wear;
		spec = 0.5;
	} else if (fabric == 2) {
		c *= mix(1.0, lum, 0.7);
		c *= 0.95 + 0.10 * fbm(rest.xy * 14.0);
		h = creases(rest.xy) * 0.0030;
		rough = 0.72;
	} else if (fabric == 3) {
		c *= mix(1.0, lum, 0.35);
		float twill = 0.5 + 0.5 * sin((rest.x + rest.y) * 2600.0);
		c *= 1.0 + 0.25 * (twill - 0.5) * near;
		rough = 0.46;
		spec = 0.45;
		RIM = 0.5;
		RIM_TINT = 0.4;
	} else if (fabric == 4) {
		c *= mix(1.0, lum, 0.7);
		rough = 0.9;
	} else if (fabric == 5) {
		// A loud print: torn photographs in two colours.
		vec2 p = rest.xy * vec2(1.0, 1.0) + vec2(0.013 * sin(rest.y * 70.0), 0.011 * sin(rest.x * 90.0));
		vec2 id = floor(p * vec2(15.0, 11.0) + vec2(fbm(p * 21.0), fbm(p * 19.0 + 5.0)) * 1.3);
		float k = hash(id);
		float img = smoothstep(0.38, 0.62, fbm(p * 46.0 + id * 3.7));
		vec3 pale = vec3(0.62, 0.58, 0.60), ink = vec3(0.045, 0.035, 0.05);
		c = k < 0.34 ? mix(tint, tint * 0.25, img) : k < 0.62 ? mix(tint2, ink, img) : k < 0.86 ? mix(pale, ink, img) : mix(tint, pale, img);
		c *= 0.8 + 0.3 * fbm(rest.xy * 14.0);
		rough = 0.45;
		spec = 0.5;
	} else {
		c *= 0.75 + 0.5 * fbm(rest.xy * 24.0);
		h = fbm(rest.xy * 160.0) * 0.00025;
		rough = 0.42 + 0.2 * fbm(rest.xy * 40.0);
		spec = 0.5;
	}
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = spec;
	if (!FRONT_FACING) { NORMAL = -NORMAL; ALBEDO *= 0.45; }
	vec3 n = NORMAL;
	if (textured) {
		vec3 m = texture(norm, UV).rgb * 2.0 - 1.0;
		n = normalize(NORMAL + (TANGENT * m.x + BINORMAL * m.y) * depth);
	}
	vec3 dx = dFdx(VERTEX), dy = dFdy(VERTEX);
	vec3 r1 = cross(dy, n), r2 = cross(n, dx);
	float det = dot(dx, r1);
	NORMAL = normalize(abs(det) * n - sign(det) * (dFdx(h) * r1 + dFdy(h) * r2));
}
