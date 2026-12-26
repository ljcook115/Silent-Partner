class_name LookPaper
extends Look
## Paper Trail: the whole interface is the contract file. Typed clauses, tally marks in pen, rubber stamps,
## sticky notes and label tape, lying slightly crooked on top of the game.

const PAPER := Color("e8dfc9")
const INK := Color("211d1a")
const PEN := Color("b01e28")
const BLUE := Color("27407e")
const MANILA := Color("c9a566")
const STICKY := [Color("f0d95a"), Color("f2a7b8"), Color("a9d8a0"), Color("9fd0e8")]
var hand := Look.font(["Segoe Print", "Ink Free", "Bradley Hand ITC", "Comic Sans MS"], 700)
var stamp := Look.font(["Stencil", "Rockwell Extra Bold", "Impact"])
static var grain: NoiseTexture2D


func _init() -> void:
	title = "Paper Trail"
	line = "The contract file itself: typed clauses, tally marks, rubber stamps"
	head = Look.font(["Courier New", "Courier Prime", "monospace"], 700)
	body = Look.font(["Courier New", "Courier Prime", "monospace"], 700)
	bold = body
	num = hand
	text = INK
	dim = Color(INK, 0.68)
	accent = PEN
	accent2 = BLUE
	danger = PEN
	share = 0.47
	margin = Vector2(96, 60)
	head_size = 0.68
	button_gap = 4
	on_card = INK
	on_card_dim = Color(INK, 0.80)
	if grain == null:
		grain = NoiseTexture2D.new()
		grain.width = 256
		grain.height = 256
		grain.seamless = true
		var n := FastNoiseLite.new()
		n.frequency = 0.09
		n.fractal_octaves = 4
		grain.noise = n


## A sheet of paper. `torn` roughens the bottom edge. Drawing after this is in the page's own coordinates.
func page(c: CanvasItem, at: Vector2, size: Vector2, turn: float, col := PAPER, torn := 0.0, seed_ := 1) -> void:
	c.draw_set_transform(at, turn)
	Look.quad(c, Vector2(5, 7), Vector2(size.x + 6, 7), Vector2(size.x + 6, size.y + 7), Vector2(5, size.y + 7), Color(0, 0, 0, 0.34))
	var pts := PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0)])
	var n := maxi(2, int(size.x / 9.0)) if torn > 0.0 else 1
	for i in n + 1:
		var x := size.x * (1.0 - float(i) / n)
		pts.append(Vector2(x, size.y + torn * (sin(i * 12.9 + seed_ * 3.1) * 0.6 + sin(i * 5.3 + seed_) * 0.5)))
	c.draw_colored_polygon(pts, col)
	c.draw_texture_rect(grain, Rect2(Vector2.ZERO, size - Vector2(0, torn)), true, Color(0.35, 0.25, 0.12, 0.10))


static func off(c: CanvasItem) -> void:
	c.draw_set_transform(Vector2.ZERO, 0.0)


## Rubber stamp: a hollow box and stencil letters with patches where the ink didn't take.
func stamped(c: CanvasItem, at: Vector2, s: String, size: int, turn: float, col := PEN, a := 0.86, fill := false) -> void:
	var w := Look.wide(stamp, s, size) + size * 0.9
	var h := size * 1.45
	c.draw_set_transform(at, turn)
	var r := Rect2(-w * 0.5, -h * 0.5, w, h)
	if fill:
		c.draw_rect(r.grow(size * 0.10), Color(PAPER, 0.94))
	c.draw_rect(r, Color(col, a), false, maxf(2.0, size * 0.09))
	c.draw_rect(r.grow(-size * 0.17), Color(col, a * 0.8), false, maxf(1.0, size * 0.035))
	Look.put(c, stamp, Vector2(0, size * 0.36), s, size, Color(col, a), 0.5)
	for i in int(w / 13.0):
		var q := Vector2(fposmod(i * 37.7 + s.length() * 11.0, w) - w * 0.5, fposmod(i * 23.3, h) - h * 0.5)
		c.draw_circle(q, 0.8 + fposmod(i * 0.77, 1.5), Color(PAPER, 0.55 if fill else 0.25))
	off(c)


## A stroke of pen, never quite straight.
static func stroke(c: CanvasItem, a: Vector2, b: Vector2, col: Color, w := 2.4, k := 1.0) -> void:
	var pts := PackedVector2Array()
	var n := maxi(3, int(a.distance_to(b) / 16.0))
	var side := (b - a).orthogonal().normalized()
	for i in n + 1:
		var t := float(i) / n * k
		pts.append(a.lerp(b, t) + side * sin(i * 2.1 + a.x) * w * 0.45)
	c.draw_polyline(pts, col, w, true)


## Rounds as tally marks, five to a gate.
static func tally(c: CanvasItem, at: Vector2, n: int, size: int, col: Color, faint: Color, step: float) -> void:
	for i in size:
		var g := i / 5
		var k := i % 5
		var o := at + Vector2(g * step * 5.6, 0)
		var q := col if i < n else faint
		if k < 4:
			stroke(c, o + Vector2(k * step + 1.0, 0), o + Vector2(k * step - 1.0 + (i % 3), 25), q, 2.5)
		else:
			stroke(c, o + Vector2(-step * 0.7, 21), o + Vector2(step * 3.8, 4), q, 2.5)


# ------------------------------------------------------------------- in play

func play(c: Control, h: Hud) -> void:
	var s := h.sim
	var p := s.player
	var view := c.size
	# The contract, clipped to the top left corner.
	var rows := h.goals()
	var w := 300.0
	for r: Array in rows:
		w = maxf(w, Look.wide(body, r[0], 17) + 74.0)
	w = minf(w, 560.0)
	page(c, Vector2(26, 26), Vector2(w, 62 + rows.size() * 29), -0.014, PAPER, 3.0, h.floor_no)
	Look.put(c, body, Vector2(20, 26), "OSTRANDER PIKE", 13, Color(INK, 0.6))
	Look.put(c, stamp, Vector2(w - 18, 30), "FL. %d" % h.floor_no, 21, PEN, 1.0)
	c.draw_line(Vector2(18, 37), Vector2(w - 18, 37), Color(INK, 0.35), 1.0)
	for i in rows.size():
		var y := 62.0 + i * 29.0
		var done: bool = rows[i][1]
		var ready: bool = rows[i][2]
		var size := Look.fit(body, rows[i][0], 17, w - 70)
		var col := Color(INK, 0.5 if done or not ready else 1.0)
		Look.put(c, body, Vector2(20, y), "%d." % (i + 1), 17, col)
		var tw := Look.put(c, body, Vector2(48, y), rows[i][0], size, col, 0.0, 0, Color.BLACK, Rect2(0, 0, w, 62 + rows.size() * 29))
		if done:
			stroke(c, Vector2(42, y - 5), Vector2(54 + tw, y - 8), PEN, 2.8)
		elif ready and i == rows.size() - 1:
			stroke(c, Vector2(46, y + 6), Vector2(50 + tw, y + 4), PEN, 2.6)
	# A paperclip.
	for q: Array in [[Vector2(34, -12), Vector2(34, 20)], [Vector2(44, -12), Vector2(44, 24)]]:
		c.draw_line(q[0], q[1], Color("8d9299"), 2.4, true)
	c.draw_arc(Vector2(39, -12), 5, PI, TAU, 10, Color("8d9299"), 2.4, true)
	c.draw_arc(Vector2(39, 22), 5, 0, PI, 10, Color("8d9299"), 2.4, true)
	off(c)
	if s.radio > 0.05:
		page(c, Vector2(view.x * 0.5 - 170, 18), Vector2(340, 58), 0.010, Color("f0a8b4"))
		Look.put(c, body, Vector2(170, 20), "WHILE YOU WERE OUT", 12, Color(INK, 0.65), 0.5)
		Look.put(c, body, Vector2(170, 41), "a guard called it in", 18, INK, 0.5)
		stroke(c, Vector2(20, 50), Vector2(20 + 300 * s.radio, 50), PEN, 4.0)
		off(c)
	_kit(c, h, view)
	_notes(c, h, view)
	if h.toast_k > 0.0:
		var size := 19
		var lines := Look.wrap(body, h.toast_text, size, 640)
		var tw := 0.0
		for l in lines:
			tw = maxf(tw, Look.wide(body, l, size))
		var box := Vector2(tw + 56, 24 + lines.size() * 25)
		page(c, Vector2(view.x * 0.5 - box.x * 0.5, view.y - 96 - box.y + (1.0 - h.toast_k) * 60.0), box, -0.006, PAPER if h.toast_col != danger else Color("f3cdb8"), 4.0, h.toast_text.length())
		for i in lines.size():
			Look.put(c, body, Vector2(box.x * 0.5, 28 + i * 25), lines[i], size, PEN if h.toast_col == danger else INK, 0.5, 0, Color.BLACK, Rect2(Vector2.ZERO, box))
		off(c)
	if h.card_k > 0.0:
		var a := h.card_k
		var box := Vector2(640, 176)
		page(c, Vector2(view.x * 0.5 - 320, view.y * 0.20 - (1.0 - a) * 340.0), box, 0.012, PAPER, 4.0, 5)
		Look.put(c, body, Vector2(34, 40), "PARTNERSHIP AGREEMENT", 14, Color(INK, 0.55))
		Look.put(c, body, Vector2(34, 84), h.clause, Look.fit(body, h.clause, 34, 440), INK, 0.0, 0, Color.BLACK, Rect2(Vector2.ZERO, box))
		var y := 118.0
		for l in Look.wrap(body, h.card_sub, 19, 560):
			Look.put(c, body, Vector2(34, y), l, 19, Color(INK, 0.85), 0.0, 0, Color.BLACK, Rect2(Vector2.ZERO, box))
			y += 25
		off(c)
		if h.card_age > 0.45:
			stamped(c, Vector2(view.x * 0.5 + 236, view.y * 0.20 + 46), "FLOOR %d" % h.floor_no, 34, -0.16)


## The weapon you hold on an index card, and the other one behind it.
func _kit(c: Control, h: Hud, view: Vector2) -> void:
	var p := h.sim.player
	var arm: Sim.Arm = p.slots[p.hand]
	var other: Sim.Arm = p.slots[1 - p.hand]
	page(c, Vector2(248, view.y - 176 + 30.0 * h.swing), Vector2(170, 84), 0.075, Color("d9cfb4"))
	if other:
		Look.gun(c, other.kind, Rect2(16, 14, 104, 34), Color(INK, 0.65))
		if other.size > 0:
			Look.put(c, num, Vector2(156, 44), str(other.mag), 21, BLUE if other.mag > 0 else PEN, 1.0)
	else:
		Look.put(c, body, Vector2(20, 36), "(free hand)", 14, Color(INK, 0.5))
	Look.put(c, body, Vector2(18, 68), "X to swap", 13, Color(INK, 0.6))
	off(c)
	page(c, Vector2(28, view.y - 158 - 16.0 * h.swing), Vector2(330, 130), -0.020)
	c.draw_line(Vector2(0, 30), Vector2(330, 30), Color(PEN, 0.6), 1.4)
	for i in 3:
		c.draw_line(Vector2(0, 54 + i * 25), Vector2(330, 54 + i * 25), Color(BLUE, 0.22), 1.0)
	Look.put(c, body, Vector2(16, 21), Sim.WEAPONS[arm.kind].name if arm else "Bare hands", 16, INK)
	if arm:
		Look.gun(c, arm.kind, Rect2(16, 36, 150, 50), Color(INK, 0.95))
	if arm and arm.size > 0:
		var low := arm.mag <= maxi(2, arm.size / 5)
		var step := minf(8.0, 286.0 / (ceilf(arm.size / 5.0) * 5.6))
		var shown := arm.mag
		if p.reload > 0.0:
			shown = maxi(arm.mag, int((1.0 - p.reload / p.reload_len) * arm.size))
		tally(c, Vector2(22, 94), shown, arm.size, PEN if low else BLUE, Color(INK, 0.13), step)
		var n := str(arm.mag)
		Look.put(c, num, Vector2(250, 82), n, 44, PEN if low else BLUE, 1.0)
		if low:
			c.draw_set_transform_matrix(Transform2D(-0.020, Vector2(28, view.y - 158 - 16.0 * h.swing)) * Transform2D(0.0, Vector2(1.35, 1.0), 0.0, Vector2(250 - Look.wide(num, n, 44) * 0.5, 66)))
			c.draw_arc(Vector2.ZERO, 27, 0.3, TAU + 0.1, 30, PEN, 2.4, true)
			c.draw_set_transform(Vector2(28, view.y - 158 - 16.0 * h.swing), -0.020)
		Look.put(c, body, Vector2(262, 80), "+%d" % p.reserve, 19, Color(INK, 0.8 if p.reserve > 0 else 0.4))
	elif arm:
		Look.put(c, body, Vector2(186, 80), "G to throw", 14, Color(INK, 0.6))
	for i in p.coins:
		var q := Vector2(314 - i * 17, 13)
		c.draw_circle(q, 7.5, Color("8a6a2a"), true, -1.0, true)
		c.draw_circle(q - Vector2(0.6, 0.8), 6.4, Color("c99c44"), true, -1.0, true)
	off(c)
	if p.vest:
		stamped(c, Vector2(292, view.y - 40), "INSURED", 17, 0.10, BLUE)


## Upgrades on sticky notes up the left edge, and the sneaking eye pencilled beside you.
func _notes(c: Control, h: Hud, view: Vector2) -> void:
	var k := 0
	for key: String in h.sim.perks:
		if key == "vest":
			continue
		var at := Vector2(30 + (k % 8) * 42, view.y - 216 - (k / 8) * 42)
		page(c, at, Vector2(36, 36), 0.05 * sin(k * 2.7 + 1.0), STICKY[k % 4])
		Icons.icon(c, key, Vector2(18, 18), 11.0, INK)
		if h.sim.perks[key] > 1:
			Look.put(c, hand, Vector2(33, 34), str(h.sim.perks[key]), 12, PEN, 1.0)
		off(c)
		k += 1


func prompt(c: CanvasItem, p: Vector2, key: String, label: String) -> void:
	# Embossed label tape.
	var s := label.to_upper()
	var ks := Look.wide(bold, key.to_upper(), 16) + 16
	var w := ks + Look.wide(bold, s, 16) + 22
	var r := Rect2(p.x - w * 0.5, p.y - 19, w, 26)
	c.draw_rect(Rect2(r.position + Vector2(2, 3), r.size), Color(0, 0, 0, 0.4))
	c.draw_rect(r, Color("1b1a1c"))
	c.draw_rect(Rect2(r.position, Vector2(ks, 26)), PEN)
	Look.put(c, bold, Vector2(r.position.x + 8, p.y), key.to_upper(), 16, Color.WHITE)
	Look.put(c, bold, Vector2(r.position.x + ks + 10, p.y), s, 16, Color("f2efe8"), 0.0, 0, Color.BLACK, r)


func finisher(c: CanvasItem, p: Vector2, key: String, label: String, left: float) -> void:
	var beat_ := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.014)
	stamped(c, p, "%s: %s" % [key, label.to_upper()], int(25 + 2.5 * beat_), -0.05, PEN, 0.96, true)
	stroke(c, p + Vector2(-80, 28), p + Vector2(-80 + 160 * left, 25), PEN, 4.0)


func speech(c: CanvasItem, p: Vector2, s: String, mood: int, age: float, k: float) -> void:
	var size: int = [15, 16, 19][mood]
	var lines := Look.wrap(body, s, size, 250)
	var w := 0.0
	for l in lines:
		w = maxf(w, Look.wide(body, l, size))
	var box := Vector2(w + 22, lines.size() * (size + 4) + 12)
	var grow := minf(1.0, age * 9.0)
	c.draw_set_transform(p - Vector2(box.x * 0.5, box.y + 6) * grow, -0.02 if mood < 2 else 0.03 * sin(age * 30.0) * maxf(0.0, 1.0 - age * 3.0) + 0.015, Vector2(grow, grow))
	c.draw_rect(Rect2(3, 4, box.x, box.y), Color(0, 0, 0, 0.35 * k))
	c.draw_rect(Rect2(Vector2.ZERO, box), Color(PAPER, 0.96 * k))
	c.draw_colored_polygon(PackedVector2Array([Vector2(box.x * 0.5 - 7, box.y), Vector2(box.x * 0.5 + 7, box.y), Vector2(box.x * 0.5, box.y + 9)]), Color(PAPER, 0.96 * k))
	for i in lines.size():
		Look.put(c, body, Vector2(box.x * 0.5, 4 + (i + 1) * (size + 4) - 2), lines[i], size, Color(PEN if mood == 2 else INK, k), 0.5, 0, Color.BLACK, Rect2(Vector2.ZERO, box))
	off(c)


func mark(c: CanvasItem, p: Vector2, what: String, amount: float) -> void:
	match what:
		"?", "!", "flee":
			var s := "!" if what != "?" else "?"
			Look.put(c, hand, p, s, 34 if what == "!" else 28, PEN if what != "?" else Color("e8b23c"), 0.5, 7, Color(PAPER, 0.9))
			if amount > 0.04 and what == "?":
				c.draw_arc(p - Vector2(0, 11), 19, -PI / 2, -PI / 2 + TAU * amount, 28, PEN, 2.4, true)
		"target":
			stroke(c, p + Vector2(-9, -22), p + Vector2(9, -4), PEN, 4.0)
			stroke(c, p + Vector2(9, -22), p + Vector2(-9, -4), PEN, 4.0)


func map() -> Dictionary:
	return {"round": false, "scale": 0.86, "ground": Color("17335a", 0.95), "wall": Color("dfe8f4", 0.95), "dry": Color("9fb6d6", 0.75), "glass": Color("6fb3d8", 0.8), "low": Color("5b78a4", 0.55), "tall": Color("88a2c6", 0.8), "lit": Color("7f9ac2", 0.12),
		"ring": [PAPER, Color("f0c060"), PEN], "calm": Color("bfe0ff"), "me": Color.WHITE, "goal": Color("ffd96a"), "frame": "paper"}


# -------------------------------------------------------------------- menus

func sheet(c: Control, part: float) -> void:
	var z := c.size
	c.draw_rect(Rect2(Vector2.ZERO, z), Color(0.02, 0.015, 0.01, 0.30 if part < 1.0 else 0.62))
	if part >= 1.0:
		page(c, Vector2(44, 30), Vector2(z.x - 88, z.y - 54), 0.0, MANILA)
		Look.quad(c, Vector2(70, 0), Vector2(330, 0), Vector2(352, -24), Vector2(92, -24), MANILA.darkened(0.06))
		off(c)
		page(c, Vector2(62, 44), Vector2(z.x - 124, z.y - 82), -0.002)
		off(c)
		return
	var w := z.x * part + 40.0
	page(c, Vector2(-30, 24), Vector2(w + 30, z.y - 20), 0.010, MANILA)
	off(c)
	page(c, Vector2(26, 44), Vector2(w - 60, z.y - 74), -0.008, PAPER, 3.0, 2)
	c.draw_line(Vector2(52, 0), Vector2(52, z.y - 78), Color(PEN, 0.30), 1.4)
	for i in 3:
		c.draw_circle(Vector2(26, 90 + i * (z.y - 250) * 0.5), 9.0, Color(0.10, 0.07, 0.04, 0.55), true, -1.0, true)
	off(c)


func button(c: Control, state: int, primary: bool) -> void:
	var z := c.size
	if primary:
		c.draw_rect(Rect2(3, 4, z.x, z.y), Color(0, 0, 0, 0.25))
		c.draw_rect(Rect2(Vector2.ZERO, z), PEN if state == 0 else PEN.lightened(0.12))
		c.draw_rect(Rect2(4, 4, z.x - 8, z.y - 8), Color(PAPER, 0.7), false, 1.4)
	elif state > 0:
		stroke(c, Vector2(16, z.y - 9), Vector2(minf(z.x, 250), z.y - 12), PEN, 3.0)
		stroke(c, Vector2(-4, z.y * 0.5 - 7), Vector2(9, z.y * 0.5), PEN, 3.0)
		stroke(c, Vector2(9, z.y * 0.5), Vector2(-4, z.y * 0.5 + 8), PEN, 3.0)


func button_text(primary: bool, state: int) -> Color:
	return Color("fbf6ea") if primary else PEN if state > 0 else INK


func card(c: Control, state: int, own: bool) -> void:
	var z := c.size
	page(c, Vector2(0, 0 if state == 0 else -6), z, 0.0, Color("f5eedb") if state == 0 else Color.WHITE)
	c.draw_rect(Rect2(0, 0, z.x, 8), PEN if own else BLUE)
	if state > 0:
		c.draw_rect(Rect2(Vector2(2, 2), z - Vector2(4, 4)), PEN, false, 3.0)
	off(c)


func portrait(c: Control, picked: bool, state: int) -> void:
	# A polaroid.
	var z := c.size
	c.draw_rect(Rect2(3, 5, z.x, z.y), Color(0, 0, 0, 0.35))
	c.draw_rect(Rect2(Vector2.ZERO, z), Color("fbf8f0"))
	c.draw_rect(Rect2(7, 7, z.x - 14, z.y - 30), Color("2b2f36") if not picked else Color("57312c"))
	if picked:
		stroke(c, Vector2(14, z.y - 12), Vector2(z.x - 14, z.y - 14), PEN, 4.0)
	elif state > 0:
		c.draw_rect(Rect2(Vector2.ZERO, z), Color(PEN, 0.8), false, 2.0)


func call_box(c: Control, who: String, s: String, shown: int, clause: String, name_: String) -> void:
	var z := c.size
	var box := Vector2(minf(980.0, z.x - 160), 214)
	page(c, Vector2(z.x * 0.5 - box.x * 0.5, z.y - box.y - 54), box, -0.006, PAPER, 4.0, 3)
	Look.put(c, body, Vector2(36, 38), "TRANSCRIPT, LIFT PHONE. " + clause.to_upper(), 14, Color(INK, 0.55), 0.0, 0, Color.BLACK, Rect2(Vector2.ZERO, box))
	c.draw_line(Vector2(34, 50), Vector2(box.x - 34, 50), Color(INK, 0.3), 1.0)
	Look.put(c, body, Vector2(36, 86), ("UNKNOWN CALLER" if who == "V" else name_.to_upper()) + ":", 17, PEN if who == "V" else BLUE)
	var y := 120.0
	for l in Look.wrap(body, s, 24, box.x - 80):
		if shown <= 0:
			break
		Look.put(c, body, Vector2(36, y), l.left(shown), 24, INK, 0.0, 0, Color.BLACK, Rect2(Vector2.ZERO, box))
		shown -= l.length() + 1
		y += 33
	off(c)
