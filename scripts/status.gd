class_name Status
extends Control
## Bottom left: the two weapons you carry, their rounds, coins, the vest, and your upgrades.

const IVORY := Color("f4efe4")
const BRASS := Color("c8a35a")
const BLOOD := Color("d4213d")
const TEAL := Color("5fc7bd")
const INK := Color(0.018, 0.022, 0.032, 0.84)
const SLANT := 0.22
var sim: Sim
var font: Font
var bold: Font
var swing := 0.0                 # slides the plates when you switch
var was := 0
static var art := {}


func _init() -> void:
	custom_minimum_size = Vector2(520, 210)
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE


static func picture(kind: String) -> Texture2D:
	if not art.has(kind):
		art[kind] = load("res://ui/gun_%s.png" % kind)
	return art[kind]


func _process(dt: float) -> void:
	if sim and is_visible_in_tree():
		if sim.player.hand != was:
			was = sim.player.hand
			swing = 1.0
		swing = move_toward(swing, 0.0, dt * 5.0)
		queue_redraw()


## A leaning plate, the shape everything in the interface is built from.
static func plate(c: CanvasItem, r: Rect2, col: Color, edge := Color(0, 0, 0, 0), slant := SLANT) -> void:
	var s := r.size.y * slant
	c.draw_colored_polygon(PackedVector2Array([r.position + Vector2(s, 0), r.position + Vector2(r.size.x + s, 0), r.position + Vector2(r.size.x, r.size.y), r.position + Vector2(0, r.size.y)]), col)
	if edge.a > 0.0:
		c.draw_colored_polygon(PackedVector2Array([r.position + Vector2(s, 0), r.position + Vector2(s + 6, 0), r.position + Vector2(6, r.size.y), r.position + Vector2(0, r.size.y)]), edge)


func _gun(kind: String, box: Rect2, col: Color) -> void:
	var t := picture(kind)
	var k := minf(box.size.x / t.get_width(), box.size.y / t.get_height())
	var s := Vector2(t.get_width(), t.get_height()) * k
	draw_texture_rect(t, Rect2(box.position + (box.size - s) * 0.5, s), false, col)


func _draw() -> void:
	if not sim:
		return
	var p := sim.player
	var arm: Sim.Arm = p.slots[p.hand]
	var other: Sim.Arm = p.slots[1 - p.hand]
	# The one put away.
	var y := 62.0 + 26.0 * swing
	plate(self, Rect2(30, y, 226, 38), Color(INK, 0.66), Color(IVORY, 0.35))
	if other:
		_gun(other.kind, Rect2(48, y + 5, 108, 28), Color(IVORY, 0.62))
		if other.size > 0:
			draw_string(bold, Vector2(170, y + 26), "%d" % other.mag, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(IVORY, 0.7) if other.mag > 0 else BLOOD)
		_key(Vector2(214, y + 19), "X")
	else:
		draw_string(font, Vector2(56, y + 25), "Free hand", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(IVORY, 0.42))
	# The one in use.
	var top := 106.0 - 14.0 * swing
	var low := arm != null and arm.size > 0 and arm.mag <= maxi(2, arm.size / 5)
	plate(self, Rect2(2, top, 356, 76), INK, BLOOD if low else BRASS)
	if arm:
		_gun(arm.kind, Rect2(30, top + 12, 186, 52), Color(1.0, 0.97, 0.90, 1.0 - 0.6 * swing))
	else:
		draw_string(bold, Vector2(40, top + 46), "Bare hands", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, IVORY)
	if arm and arm.size > 0:
		var num := "%d" % arm.mag
		var w := bold.get_string_size(num, HORIZONTAL_ALIGNMENT_LEFT, -1, 50).x
		draw_string(bold, Vector2(292 - w, top + 55), num, HORIZONTAL_ALIGNMENT_LEFT, -1, 50, BLOOD if low else IVORY)
		draw_string(bold, Vector2(300, top + 54), "+%d" % p.reserve, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(IVORY, 0.75) if p.reserve > 0 else Color(IVORY, 0.35))
	elif arm:
		_key(Vector2(246, top + 38), "G")
		draw_string(font, Vector2(264, top + 44), "throw", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(IVORY, 0.7))
	# Rounds, one mark each.
	if arm and arm.size > 0:
		var step := minf(15.0, 350.0 / arm.size)
		var filling := 1.0 - p.reload / p.reload_len if p.reload > 0.0 else 0.0
		for i in arm.size:
			var c := (BLOOD if low else IVORY) if i < arm.mag else Color(1, 1, 1, 0.16)
			if p.reload > 0.0 and i >= arm.mag and float(i) / arm.size < filling:
				c = BRASS
			var x := 3.0 + i * step
			draw_colored_polygon(PackedVector2Array([Vector2(x + 2.6, top + 83), Vector2(x + step - 1.4, top + 83), Vector2(x + step - 4.0, top + 95), Vector2(x, top + 95)]), c)
	# Coins and the vest.
	var cx := 392.0
	for i in p.coins:
		var at := Vector2(cx + (i % 5) * 15, top + 60 - (i / 5) * 18)
		draw_circle(at, 8.5, Color(0, 0, 0, 0.55))
		draw_circle(at, 7.0, BRASS)
		draw_arc(at, 4.5, 0, TAU, 16, Color("7a5f2c"), 1.2, true)
	if p.vest:
		icon(self, "vest", Vector2(400, top + 22), 17.0, TEAL)
	# Upgrades you carry.
	var k := 0
	for key: String in sim.perks:
		if key == "vest":
			continue
		var at := Vector2(26 + k * 38, 28)
		plate(self, Rect2(at - Vector2(19, 16), Vector2(32, 32)), Color(INK, 0.7))
		icon(self, key, at, 11.0, BRASS if Sim.PERKS[key].kind != "self" else TEAL)
		if sim.perks[key] > 1:
			draw_string(bold, at + Vector2(8, 17), "%d" % sim.perks[key], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, IVORY)
		k += 1


func _key(at: Vector2, s: String) -> void:
	draw_rect(Rect2(at - Vector2(10, 10), Vector2(20, 20)), Color(IVORY, 0.85))
	var w := bold.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	draw_string(bold, at + Vector2(-w * 0.5, 5.5), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("14110d"))


## Line drawing for each upgrade, used here and on the cards.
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
