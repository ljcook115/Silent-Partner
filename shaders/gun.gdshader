shader_type spatial;
// Gun finishes. UV2.y says how sharp the surface is there: over 0.5 on outer edges, under it in creases.
// kind: 0 metal, 1 polymer, 2 wood, 3 flat paint, 4 wood with the grain running down the barrel, 5 horn
uniform int kind = 0;
uniform vec3 tint : source_color = vec3(0.1);
uniform vec3 worn : source_color = vec3(0.45);   // what shows where the finish has rubbed off
uniform float wear = 0.4;
uniform float rough = 0.4;
uniform float metal = 0.8;
varying vec3 lp;

float hash(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float noise(vec3 p) {
	vec3 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() { lp = VERTEX; }

void fragment() {
	float edge = clamp((UV2.y - 0.5) * 2.0, 0.0, 1.0);
	float crease = clamp((0.5 - UV2.y) * 2.0, 0.0, 1.0);
	float blot = noise(lp * 90.0) * 0.6 + noise(lp * 310.0) * 0.4;
	vec3 c = tint;
	float r = rough, m = metal;
	if (kind == 0) {
		float brush = noise(lp * vec3(60.0, 1500.0, 1500.0));
		c *= 0.90 + 0.20 * brush;
		r += 0.12 * (brush - 0.5) + 0.10 * (blot - 0.5);
		float rub = smoothstep(0.25, 0.75, edge * (0.6 + 0.9 * blot)) * wear;
		c = mix(c, worn, rub);
		r = mix(r, 0.24, rub);
	} else if (kind == 1) {
		c *= 0.88 + 0.24 * noise(lp * 1100.0);
		c = mix(c, worn, smoothstep(0.3, 0.9, edge) * wear * 0.5);
		r += 0.10 * (blot - 0.5);
	} else if (kind == 2 || kind == 4) {
		vec3 q = kind == 2 ? lp * vec3(260.0, 40.0, 260.0) : lp * vec3(8.0, 210.0, 210.0);
		float ring = kind == 2 ? 0.5 + 0.5 * sin(noise(q * 0.35) * 22.0 + lp.y * 90.0) : 0.62 + 0.38 * sin(noise(q * 0.30) * 9.0 + lp.z * 260.0);
		c *= 0.55 + 0.55 * ring + 0.30 * noise(q * 3.0);
		c = mix(c, worn, smoothstep(0.3, 0.9, edge) * wear * 0.4);
		r += 0.12 * (1.0 - ring);
	}
	float dirt = 1.0 - (kind == 5 ? 0.12 : 0.75) * crease;
	ALBEDO = c * dirt;
	ROUGHNESS = clamp(r + 0.3 * crease, 0.08, 1.0);
	METALLIC = m;
	SPECULAR = 0.5;
	AO = dirt;
	AO_LIGHT_AFFECT = 0.6;
}
