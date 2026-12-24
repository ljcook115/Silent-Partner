shader_type canvas_item;
// Runs over a top-down map of the floor. Each pixel walks the grid toward the player's eyes and
// is lit only if nothing opaque is in between. Red channel: 1 = seen.
uniform sampler2D grid : filter_nearest, repeat_disable;
uniform vec2 cells = vec2(1.0);
uniform vec2 eye = vec2(0.0); // in cells

float seen(vec2 a, vec2 b) {
	vec2 d = b - a;
	float len = length(d);
	if (len < 0.01) return 1.0;
	vec2 dir = d / len;
	vec2 inv = 1.0 / max(abs(dir), vec2(1e-5));
	ivec2 c = ivec2(floor(a));
	ivec2 s = ivec2(dir.x > 0.0 ? 1 : -1, dir.y > 0.0 ? 1 : -1);
	vec2 f = fract(a);
	vec2 t = vec2(dir.x > 0.0 ? 1.0 - f.x : f.x, dir.y > 0.0 ? 1.0 - f.y : f.y) * inv;
	bool solid = false;
	for (int i = 0; i < 220; i++) {
		if (min(t.x, t.y) >= len) return 1.0;
		if (t.x < t.y) { c.x += s.x; t.x += inv.x; } else { c.y += s.y; t.y += inv.y; }
		bool block = texelFetch(grid, c, 0).r > 0.5;
		if (solid && !block) return 0.0; // came out the far side of a wall
		solid = solid || block;
	}
	return 0.0;
}

void fragment() {
	vec2 p = UV * cells;
	float v = seen(eye, p) * 0.36;
	v += seen(eye + vec2(0.2, 0.0), p) * 0.16;
	v += seen(eye - vec2(0.2, 0.0), p) * 0.16;
	v += seen(eye + vec2(0.0, 0.2), p) * 0.16;
	v += seen(eye - vec2(0.0, 0.2), p) * 0.16;
	COLOR = vec4(v, v, v, 1.0);
}
