class_name LookClean
extends Look
## Nothing Personal: as little as possible, and only when it matters. White type, one red, no panels. Rounds ring
## your feet while the gun is up, the count sits beside the crosshair, and the job is shown when it changes.
## Hold V to see everything.

const RED := Color("ee3b32")
const WHITE := Color("f7f7f5")


func _init() -> void:
	title = "Nothing Personal"
	line = "Almost nothing on screen. Hold V to see everything"
	head = Look.font(["Segoe UI Light", "Segoe UI", "Helvetica Neue", "Arial"], 300)
	body = Look.font(["Segoe UI", "Helvetica Neue", "Arial"])
	bold = Look.font(["Segoe UI Semibold", "Segoe UI", "Helvetica Neue", "Arial"], 600)
	num = head
	text = WHITE
	dim = Color(WHITE, 0.62)
	accent = WHITE
	accent2 = WHITE
	danger = RED
	share = 0.42
	margin = Vector2(110, 84)
	align = BoxContainer.ALIGNMENT_END
	head_size = 1.0
	button_gap = 0
	on_card = WHITE
	on_card_dim = Color(WHITE, 0.72)


static func soft(c: CanvasItem, f: Font, at: Vector2, s: String, size: int, col: Color, where := 0.0) -> float:
	return Look.put(c, f, at, s, size, col, where, 5, Color(0, 0, 0, 0.42 * col.a))


func play(c: Control, h: Hud) -> void:
	var s := h.sim
	var p := s.player
	var view := c.size
	var all := h.peek_k
	# The job: on arrival, when something changes, or on V.
	var a := maxf(all, h.goal_k)
	if a > 0.01:
		var rows := h.goals()
		var y := view.y - 64.0 - (rows.size() - 1) * 34.0
		if h.card_k > 0.0 or all > 0.0:
			soft(c, body, Vector2(64, y - 78), h.clause, 20, Color(WHITE, 0.7 * a))
			soft(c, head, Vector2(60, y - 34), "Floor %d" % h.floor_no, 52, Color(WHITE, a))
		for r: Array in rows:
			var col := Color(WHITE, a * (0.38 if r[1] or not r[2] else 1.0))
			var w := soft(c, body, Vector2(64, y), r[0], 23, col)
			if r[1]:
				c.draw_line(Vector2(62, y - 7), Vector2(66 + w, y - 7), Color(RED, a), 2.0, true)
			elif r[2]:
				c.draw_rect(Rect2(48, y - 17, 4, 21), Color(RED, a))
			y += 34
	# Rounds round your feet while the gun is up.
	var arm: Sim.Arm = p.slots[p.hand]
	var g := maxf(all, h.gun_k)
	var me := h.overlay.at(p.pos, 0.05)
	if arm and arm.size > 0 and p.alive:
		var low := arm.mag <= maxi(2, arm.size / 5)
		if g > 0.01:
			var gap := minf(0.16, 3.6 / arm.size)
			var wide := minf(2.4, gap * 28.0)       # thinner when there are a lot of them
			for i in arm.size:
				var ang := PI * 0.5 + (i - (arm.size - 1) * 0.5) * -gap
				var d := Vector2.from_angle(ang)
				var on := i < arm.mag
				if p.reload > 0.0:
					on = float(i) / arm.size < maxf(float(arm.mag) / arm.size, 1.0 - p.reload / p.reload_len)
				c.draw_line(me + d * 50, me + d * (60 if on else 54), Color(0, 0, 0, 0.35 * g), wide + 2.1, true)
				c.draw_line(me + d * 50, me + d * (60 if on else 54), Color(RED if low else WHITE, g if on else 0.35 * g), wide, true)
		var m := c.get_local_mouse_position()
		soft(c, bold, m + Vector2(22, 34), str(arm.mag), 19, Color(RED if low else WHITE, maxf(g, 0.55 if low else 0.0)))
		if all > 0.0:
			soft(c, body, m + Vector2(22, 54), "+%d" % p.reserve, 14, Color(WHITE, 0.7 * all))
	if p.vest and p.alive:
		c.draw_arc(me, 44, 0, TAU, 48, Color(WHITE, 0.16 + 0.5 * all), 1.6, true)
	if all > 0.01:
		var x := view.x * 0.5 - 200.0
		for i in 2:
			var q: Sim.Arm = p.slots[i]
			if q:
				Look.gun(c, q.kind, Rect2(x + i * 220, view.y - 78, 160, 42), Color(WHITE, all * (1.0 if i == p.hand else 0.45)))
		for i in p.coins:
			c.draw_circle(Vector2(view.x * 0.5 + 250 + i * 16, view.y - 54), 5, Color(WHITE, all), true, -1.0, true)
		var k := 0
		for key: String in s.perks:
			Icons.icon(c, key, Vector2(76 + k * 40, 60), 12.0, Color(WHITE, all))
			k += 1
	if s.radio > 0.05:
		soft(c, bold, Vector2(view.x * 0.5, 54), "They're calling it in", 24, WHITE, 0.5)
		c.draw_rect(Rect2(view.x * 0.5 - 110, 66, 220 * s.radio, 3), RED)
	if h.toast_k > 0.0:
		var lines := Look.wrap(body, h.toast_text, 22, 640)
		for i in lines.size():
			soft(c, body, Vector2(view.x * 0.5, view.y - 112 + i * 30), lines[i], 22, Color(RED.lightened(0.2) if h.toast_col == danger else WHITE, h.toast_k), 0.5)


func prompt(c: CanvasItem, p: Vector2, key: String, label: String) -> void:
	var w := Look.wide(bold, key, 18) + 10 + Look.wide(body, label, 18)
	var n := soft(c, bold, Vector2(p.x - w * 0.5, p.y), key, 18, WHITE)
	c.draw_line(Vector2(p.x - w * 0.5, p.y + 5), Vector2(p.x - w * 0.5 + n, p.y + 5), RED, 2.0)
	soft(c, body, Vector2(p.x - w * 0.5 + n + 10, p.y), label, 18, Color(WHITE, 0.92))


func finisher(c: CanvasItem, p: Vector2, key: String, label: String, left: float) -> void:
	var w := 34.0 + Look.wide(bold, label, 25)
	c.draw_rect(Rect2(p.x - w * 0.5, p.y - 20, 26, 26), RED)
	Look.put(c, bold, Vector2(p.x - w * 0.5 + 13, p.y), key, 19, WHITE, 0.5)
	soft(c, bold, Vector2(p.x - w * 0.5 + 36, p.y + 1), label, 25, WHITE)
	c.draw_rect(Rect2(p.x - w * 0.5, p.y + 12, w * left, 2), RED)


func speech(c: CanvasItem, p: Vector2, s: String, mood: int, age: float, k: float) -> void:
	var size: int = [17, 18, 21][mood]
	var f := bold if mood == 2 else body
	var lines := Look.wrap(f, s, size, 260)
	var a := k * minf(1.0, age * 8.0)
	for i in lines.size():
		soft(c, f, Vector2(p.x, p.y - (lines.size() - 1 - i) * (size + 5)), lines[i], size, Color(WHITE, a * (0.82 if mood == 0 else 1.0)), 0.5)
	if mood == 2:
		c.draw_rect(Rect2(p.x - 12, p.y + 7, 24, 2.5), Color(RED, a))


func mark(c: CanvasItem, p: Vector2, what: String, amount: float) -> void:
	match what:
		"!": c.draw_circle(p - Vector2(0, 8), 6.0, RED, true, -1.0, true)
		"flee": c.draw_arc(p - Vector2(0, 8), 6.0, 0, TAU, 20, RED, 2.0, true)
		"?":
			c.draw_arc(p - Vector2(0, 8), 7.0, 0, TAU, 24, Color(WHITE, 0.45), 1.6, true)
			c.draw_arc(p - Vector2(0, 8), 7.0, -PI / 2, -PI / 2 + TAU * maxf(amount, 0.05), 24, WHITE, 2.6, true)
		"target":
			c.draw_line(p + Vector2(-10, -6), p + Vector2(10, -6), Color(0, 0, 0, 0.5), 5.0)
			c.draw_line(p + Vector2(-10, -6), p + Vector2(10, -6), RED, 3.0)


func map() -> Dictionary:
	return {"round": true, "scale": 0.66, "ground": Color(0.02, 0.02, 0.025, 0.42), "wall": Color(WHITE, 0.8), "dry": Color(WHITE, 0.34), "glass": Color(WHITE, 0.26), "low": Color(WHITE, 0.10), "tall": Color(WHITE, 0.24), "lit": Color(WHITE, 0.03),
		"ring": [Color(WHITE, 0.0), Color(WHITE, 0.5), RED], "calm": WHITE, "me": RED, "goal": WHITE, "frame": "none", "quiet": 0.85}


func sheet(c: Control, part: float) -> void:
	var z := c.size
	if part >= 1.0:
		c.draw_rect(Rect2(Vector2.ZERO, z), Color(0.035, 0.035, 0.04, 0.96))
		return
	# Darkness that thins out across the picture, instead of an edge.
	for q: Array in [[0.0, part * 0.8, 0.90, 0.80], [part * 0.8, part + 0.24, 0.80, 0.0]]:
		var x0: float = z.x * q[0]
		var x1: float = z.x * q[1]
		c.draw_polygon(PackedVector2Array([Vector2(x0, 0), Vector2(x1, 0), Vector2(x1, z.y), Vector2(x0, z.y)]), PackedColorArray([Color(0.02, 0.02, 0.025, q[2]), Color(0.02, 0.02, 0.025, q[3]), Color(0.02, 0.02, 0.025, q[3]), Color(0.02, 0.02, 0.025, q[2])]))


func button(c: Control, state: int, primary: bool) -> void:
	if state > 0:
		c.draw_rect(Rect2(0, c.size.y - 6, minf(c.size.x, 230), 2), RED)
	elif primary:
		c.draw_rect(Rect2(0, c.size.y - 6, 54, 2), RED)


func button_text(primary: bool, state: int) -> Color:
	return WHITE if primary or state > 0 else Color(WHITE, 0.66)


func card(c: Control, state: int, _own: bool) -> void:
	var z := c.size
	c.draw_rect(Rect2(Vector2.ZERO, z), Color(WHITE, 0.045 if state == 0 else 0.11))
	c.draw_rect(Rect2(0, 0, z.x if state > 0 else 40.0, 3), RED)


func portrait(c: Control, picked: bool, state: int) -> void:
	var z := c.size
	c.draw_rect(Rect2(Vector2.ZERO, z), Color(WHITE, 0.14 if picked else 0.05 + 0.05 * state))
	if picked:
		c.draw_rect(Rect2(0, z.y - 3, z.x, 3), RED)


func call_box(c: Control, who: String, s: String, shown: int, clause: String, name_: String) -> void:
	var z := c.size
	c.draw_polygon(PackedVector2Array([Vector2(0, z.y - 380), Vector2(z.x, z.y - 380), z, Vector2(0, z.y)]), PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0, 0, 0, 0.88), Color(0, 0, 0, 0.88)]))
	Look.put(c, body, Vector2(z.x * 0.5, z.y - 196), clause, 18, Color(WHITE, 0.5), 0.5)
	var lines := Look.wrap(head, s, 34, 1000)
	var y := z.y - 142
	for l in lines:
		if shown <= 0:
			break
		var w := Look.wide(head, l, 34)
		Look.put(c, head, Vector2(z.x * 0.5 - w * 0.5, y), l.left(shown), 34, WHITE if who == "V" else RED.lightened(0.45), 0.0, 0, Color.BLACK, Rect2(Vector2.ZERO, z))
		shown -= l.length() + 1
		y += 46
