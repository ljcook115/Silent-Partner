class_name Icons
extends RefCounted
## Pictures of the weapons and line drawings of the upgrades, for any interface to use.

static var art := {}


static func picture(kind: String) -> Texture2D:
	if not art.has(kind):
		art[kind] = load("res://ui/gun_%s.png" % kind)
	return art[kind]


## Line drawing for each upgrade.
static func icon(c: CanvasItem, key: String, at: Vector2, r: float, col: Color) -> void:
	var w := maxf(1.5, r * 0.11)
	var line := func(pts: Array) -> void:
		var out := PackedVector2Array()
		for q: Vector2 in pts:
			out.append(at + q * r)
		c.draw_polyline(out, col, w, true)
	var round_ := func(q: Vector2, k: float) -> void: c.draw_arc(at + q * r, r * k, 0, TAU, 28, col, w, true)
	match key:
		"sight":
			line.call([Vector2(-0.8, 0.8), Vector2(0.8, 0.8), Vector2(0.8, 0.45), Vector2(-0.8, 0.45), Vector2(-0.8, 0.8)])
			line.call([Vector2(-0.55, 0.45), Vector2(-0.55, -0.55), Vector2(-0.25, -0.85), Vector2(0.25, -0.85), Vector2(0.55, -0.55), Vector2(0.55, 0.45)])
			c.draw_circle(at + Vector2(0, -0.15) * r, r * 0.15, Color("ff3148"))
		"laser":
			line.call([Vector2(-1.0, -0.3), Vector2(-0.25, -0.3), Vector2(-0.25, 0.3), Vector2(-1.0, 0.3), Vector2(-1.0, -0.3)])
			c.draw_line(at + Vector2(-0.25, 0) * r, at + Vector2(1.0, 0) * r, Color("ff3148"), w * 1.2, true)
			for d: Vector2 in [Vector2(0.25, -0.35), Vector2(0.35, 0.0), Vector2(0.25, 0.35)]:
				c.draw_line(at + Vector2(0.62, 0) * r + d * r * 0.5, at + Vector2(0.62, 0) * r + d * r * 1.1, Color("ff3148"), w, true)
		"mag":
			line.call([Vector2(-0.45, -0.95), Vector2(0.35, -0.95), Vector2(0.65, 0.95), Vector2(-0.15, 0.95), Vector2(-0.45, -0.95)])
			for i in 4:
				line.call([Vector2(-0.24 + i * 0.065, -0.6 + i * 0.38), Vector2(0.28 + i * 0.065, -0.6 + i * 0.38)])
		"spare":
			for i in 2:
				var o := Vector2(-0.45 + i * 0.75, 0.0)
				line.call([o + Vector2(-0.32, -0.8), o + Vector2(0.2, -0.8), o + Vector2(0.38, 0.8), o + Vector2(-0.14, 0.8), o + Vector2(-0.32, -0.8)])
		"well":
			line.call([Vector2(-0.45, -0.9), Vector2(-0.45, 0.2), Vector2(-0.9, 0.85), Vector2(0.9, 0.85), Vector2(0.45, 0.2), Vector2(0.45, -0.9)])
			line.call([Vector2(0, -0.1), Vector2(0, -0.75)])
			line.call([Vector2(-0.2, -0.5), Vector2(0, -0.75), Vector2(0.2, -0.5)])
		"trigger":
			round_.call(Vector2(0, 0), 0.9)
			line.call([Vector2(-0.1, -0.88), Vector2(0.12, -0.3), Vector2(0.1, 0.15), Vector2(-0.22, 0.52)])
		"barrel":
			line.call([Vector2(-1.0, -0.38), Vector2(1.0, -0.38), Vector2(1.0, 0.38), Vector2(-1.0, 0.38), Vector2(-1.0, -0.38)])
			for i in 4:
				line.call([Vector2(-0.6 + i * 0.4, -0.16), Vector2(-0.6 + i * 0.4, 0.16)])
		"sub":
			line.call([Vector2(-1.0, -0.14), Vector2(-0.45, -0.14), Vector2(-0.45, -0.38), Vector2(1.0, -0.38), Vector2(1.0, 0.38), Vector2(-0.45, 0.38), Vector2(-0.45, 0.14), Vector2(-1.0, 0.14)])
			line.call([Vector2(-0.12, -0.38), Vector2(-0.12, 0.38)])
		"hollow":
			line.call([Vector2(-0.4, 0.9), Vector2(-0.4, -0.2), Vector2(-0.25, -0.8), Vector2(0.0, -0.45), Vector2(0.25, -0.8), Vector2(0.4, -0.2), Vector2(0.4, 0.9), Vector2(-0.4, 0.9)])
			line.call([Vector2(-0.4, 0.3), Vector2(0.4, 0.3)])
		"tape":
			for i in 4:
				line.call([Vector2(-0.75 + i * 0.42, 0.55 - i * 0.1), Vector2(-0.35 + i * 0.42, -0.55 + i * 0.05)])
			line.call([Vector2(-1.0, 0.2), Vector2(1.0, -0.3)])
			line.call([Vector2(-0.95, 0.62), Vector2(1.0, 0.1)])
		"nails":
			line.call([Vector2(-1.0, 0.75), Vector2(0.75, -0.55)])
			line.call([Vector2(-0.8, 0.95), Vector2(0.95, -0.25)])
			for q: Array in [[Vector2(-0.2, 0.1), Vector2(-0.55, -0.45)], [Vector2(0.3, -0.25), Vector2(0.05, -0.85)], [Vector2(0.3, 0.2), Vector2(0.75, 0.65)], [Vector2(-0.2, 0.55), Vector2(0.15, 1.0)]]:
				line.call(q)
		"core":
			round_.call(Vector2(0, 0), 0.85)
			c.draw_circle(at, r * 0.38, col)
		"vest":
			line.call([Vector2(-0.75, -0.55), Vector2(-0.45, -0.9), Vector2(-0.2, -0.5), Vector2(0.2, -0.5), Vector2(0.45, -0.9), Vector2(0.75, -0.55), Vector2(0.62, 0.0), Vector2(0.72, 0.9), Vector2(-0.72, 0.9), Vector2(-0.62, 0.0), Vector2(-0.75, -0.55)])
			line.call([Vector2(-0.62, 0.25), Vector2(0.62, 0.25)])
			line.call([Vector2(0, -0.5), Vector2(0, 0.9)])
		"belt":
			line.call([Vector2(-1.0, -0.25), Vector2(1.0, -0.25), Vector2(1.0, 0.12), Vector2(-1.0, 0.12), Vector2(-1.0, -0.25)])
			line.call([Vector2(-0.1, 0.0), Vector2(-0.5, 0.9), Vector2(-0.2, 0.95), Vector2(0.1, 0.1)])
			line.call([Vector2(0.1, 0.0), Vector2(0.5, 0.9), Vector2(0.2, 0.95), Vector2(0.0, 0.3)])
		"arm":
			round_.call(Vector2(0.55, -0.5), 0.32)
			for i in 3:
				line.call([Vector2(-0.95, 0.55 - i * 0.35), Vector2(0.0 + i * 0.05, 0.05 - i * 0.35)])
		"scav":
			line.call([Vector2(-0.7, -0.2), Vector2(-0.85, 0.85), Vector2(0.85, 0.85), Vector2(0.7, -0.2), Vector2(-0.7, -0.2)])
			line.call([Vector2(-0.35, -0.2), Vector2(-0.3, -0.7), Vector2(0.3, -0.7), Vector2(0.35, -0.2)])
			line.call([Vector2(0, 0.1), Vector2(0, 0.6)])
			line.call([Vector2(-0.25, 0.35), Vector2(0.25, 0.35)])
		"cold":
			round_.call(Vector2.ZERO, 0.88)
			line.call([Vector2(0, -0.55), Vector2(0, 0), Vector2(0.38, 0.22)])
		"soles":
			line.call([Vector2(-0.9, -0.5), Vector2(-0.35, -0.55), Vector2(-0.1, 0.0), Vector2(0.75, 0.2), Vector2(0.9, 0.55), Vector2(-0.9, 0.55), Vector2(-0.9, -0.5)])
			line.call([Vector2(-0.9, 0.85), Vector2(0.9, 0.85)])
		"coins":
			round_.call(Vector2(-0.25, 0.15), 0.6)
			round_.call(Vector2(0.35, -0.25), 0.6)
		"radar":
			round_.call(Vector2.ZERO, 0.9)
			round_.call(Vector2.ZERO, 0.45)
			line.call([Vector2.ZERO, Vector2(0.63, -0.63)])
		"shadow":
			c.draw_arc(at, r * 0.8, PI * 0.35, PI * 1.65, 28, col, w, true)
			c.draw_arc(at + Vector2(0.5, 0) * r, r * 0.72, PI * 0.62, PI * 1.38, 24, col, w, true)
