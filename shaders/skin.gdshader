shader_type spatial;
// Skin and eyes. Facial features are painted in rest-pose space: UV = (z, y), UV2.x = x, in metres.
uniform vec3 color : source_color = vec3(0.7, 0.5, 0.4);
uniform vec3 hair : source_color = vec3(0.05);
uniform float stubble = 0.35;
uniform bool eye = false;

float hash(vec2 p) {
	uvec2 v = uvec2(ivec2(floor(p * 256.0 + 0.5))) * 1664525u + 1013904223u;
	v.x += v.y * 1664525u;
	v.y += v.x * 1664525u;
	v ^= v >> 16u;
	v.x += v.y * 1664525u;
	v.y += v.x * 1664525u;
	return float((v.x ^ (v.x >> 16u)) >> 8u) / 16777215.0;
}
float band(float d, float w) { return 1.0 - smoothstep(w * 0.6, w, abs(d)); }

void fragment() {
	vec3 r = vec3(UV2.x, UV.y, UV.x);
	float az = abs(r.z);
	vec3 c = color;
	float rough = 0.5;
	if (eye) {
		float d = length(vec2(az - 0.0305, r.y - 1.6915));
		vec3 ball = mix(vec3(0.62, 0.60, 0.57), vec3(0.11, 0.075, 0.045), 1.0 - smoothstep(0.0048, 0.0058, d));
		ball = mix(ball, vec3(0.005), 1.0 - smoothstep(0.0022, 0.0028, d));
		float lid = max(smoothstep(1.6955, 1.6965, r.y), smoothstep(1.6872, 1.6862, r.y));
		c = mix(ball, color * 0.72, lid);
		rough = mix(0.08, 0.5, lid);
	} else if (r.y > 1.55 && r.x > 0.0) {
		float t = (az - 0.031) / 0.021;
		float brow = band(r.y - (1.7150 - 0.0035 * t * t + 0.0015 * t), 0.0046) * (1.0 - smoothstep(0.8, 1.05, abs(t)));
		vec2 e = vec2((az - 0.0305) / 0.0165, (r.y - 1.6915) / 0.0085);
		float el = length(e);
		float lash = smoothstep(0.55, 0.85, el) * (1.0 - smoothstep(1.0, 1.35, el)) * (r.y > 1.6915 ? 0.75 : 0.3);
		float hollow = (1.0 - smoothstep(0.8, 2.3, el)) * 0.22;
		float lips = 1.0 - smoothstep(0.7, 1.0, length(vec2(r.z / 0.025, (r.y - 1.6265) / 0.0085)));
		float mouth = band(r.y - 1.6270 + 2.5 * r.z * r.z, 0.0017) * (1.0 - smoothstep(0.019, 0.026, az));
		float beard = smoothstep(1.662, 1.640, r.y) * smoothstep(0.0, 0.03, r.x) + band(r.y - 1.640, 0.007) * (1.0 - smoothstep(0.016, 0.03, az));
		float cheek = 1.0 - smoothstep(0.0, 0.03, length(vec2(az - 0.045, r.y - 1.655)));
		float nostril = 1.0 - smoothstep(0.0022, 0.0040, length(vec2(az - 0.0070, r.y - 1.6480)));
		c *= 1.0 - hollow;
		c = mix(c, c * vec3(1.10, 0.86, 0.82), cheek * 0.6);
		c = mix(c, mix(c, hair, 0.55), clamp(beard, 0.0, 1.0) * stubble * (0.75 + 0.5 * hash(floor(UV * 1400.0))));
		c = mix(c, color * vec3(0.82, 0.55, 0.52), lips * 0.75);
		c = mix(c, color * 0.25, mouth * 0.85);
		c = mix(c, color * 0.25, nostril * 0.8 * step(0.09, r.x));
		c = mix(c, hair * 0.6, lash * step(0.05, r.x));
		c = mix(c, hair, brow * 0.92);
	}
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = 0.4;
	SSS_STRENGTH = eye ? 0.0 : 0.2;
}
