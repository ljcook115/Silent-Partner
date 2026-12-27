class_name LookNeon
extends Look
## After Hours: the trading floor at three in the morning. Heavy slanted letters in layers of hot colour that move
## with the music, a stock ticker across the top, and names for what you do to a room full of people.

const HOT := Color("ff2f7e")
const SUN := Color("ffb02e")
const ICE := Color("27e8e4")
const DEEP := Color("16041f")
const VIOLET := Color("6a21d8")
const STREAK := ["", "", "DOWNSIZING", "LAYOFFS", "RESTRUCTURING", "HOSTILE TAKEOVER", "MARKET CRASH"]


func _init() -> void:
	title = "After Hours"
	line = "Hot slanted type, a stock ticker, everything moving with the music"
	head = Look.font(["Impact", "Haettenschweiler", "Anton", "Arial Black"])
	body = Look.font(["Bahnschrift", "Arial Narrow", "Segoe UI"], 700)
	bold = Look.font(["Impact", "Haettenschweiler", "Arial Black"])
	num = bold
	text = Color("fff3e6")
	dim = Color("d9a8ff", 0.85)
	accent = SUN
	accent2 = ICE
	danger = HOT
	share = 0.54
	margin = Vector2(74, 40)
	head_size = 1.18
	on_card = Color("fff3e6")
	on_card_dim = Color("f0cfff", 0.92)


## Sliding between the three hot colours.
func tone(k: float) -> Color:
	k = fposmod(k, 1.0) * 3.0
	var a: Color = [HOT, SUN, ICE][int(k) % 3]
	return a.lerp([HOT, SUN, ICE][(int(k) + 1) % 3], smoothstep(0.0, 1.0, fposmod(k, 1.0)))


static func slant(c: CanvasItem, at: Vector2, size := 1.0, lean := -0.20, turn := 0.0) -> void:
	c.draw_set_transform_matrix(Transform2D(turn, Vector2(size, size), lean, at))


static func off(c: CanvasItem) -> void:
	c.draw_set_transform(Vector2.ZERO, 0.0)


## Letters stacked three deep, the back ones sliding apart on the beat.
func loud(c: CanvasItem, at: Vector2, s: String, size: int, where := 0.0, shift := 0.0, a := 1.0, top := Color("fff3e6"), f: Font = null) -> float:
	f = f if f else bold
	var d := size * (0.045 + 0.035 * beat)
	Look.put(c, f, at + Vector2(d * 2.0, d * 2.0), s, size, Color(VIOLET, a), where, int(size * 0.10), Color(DEEP, a))
	Look.put(c, f, at + Vector2(d, d), s, size, Color(tone(time * 0.10 + shift), a), where)
	return Look.put(c, f, at, s, size, Color(top, a), where)


func strip(c: CanvasItem, r: Rect2, col: Color, lean := 12.0) -> void:
	Look.quad(c, r.position + Vector2(lean, 0), r.position + Vector2(r.size.x + lean, 0), r.end + Vector2(-lean, 0) + Vector2(lean, 0) - Vector2(lean, 0), r.position + Vector2(-lean, r.size.y), col)


func play(c: Control, h: Hud) -> void:
	var s := h.sim
	var p := s.player
	var view := c.size
	# The ticker.
	c.draw_rect(Rect2(0, 0, view.x, 36), Color(DEEP, 0.92))
	c.draw_rect(Rect2(0, 36, view.x, 3), tone(time * 0.10))
	var bits := []
	bits.append(["OSTRANDER PIKE  FL %d" % h.floor_no, text])
	for r: Array in h.goals():
		bits.append([("%s  SOLD" if r[1] else "%s  SELL" if r[2] else "%s  HOLD") % r[0].to_upper(), ICE if r[1] else HOT if r[2] else dim])
	bits.append(["STAFF %d" % s.guards.filter(func(g: Sim.Guard) -> bool: return g.alive).size(), SUN])
	var long := 0.0
	for b: Array in bits:
		long += Look.wide(body, b[0], 19) + 64
	var x := -fposmod(time * 70.0, long)
	while x < view.x:
		for b: Array in bits:
			var w := Look.wide(body, b[0], 19)
			if x + w > 0.0 and x < view.x:
				var up: bool = b[1] != HOT
				c.draw_colored_polygon(PackedVector2Array([Vector2(x, 24 if up else 13), Vector2(x + 12, 24 if up else 13), Vector2(x + 6, 13 if up else 24)]), b[1])
				Look.put(c, body, Vector2(x + 20, 25), b[0], 19, b[1])
			x += w + 64
	# What to do next, big.
	var next := ""
	for r: Array in h.goals():
		if not r[1] and r[2]:
			next = r[0]
			break
	var size := Look.fit(bold, next.to_upper(), 34, 620)
	slant(c, Vector2(34, 84))
	loud(c, Vector2.ZERO, next.to_upper(), size, 0.0, 0.1)
	off(c)
	_kit(c, h, view)
	# The score, and the combo under way: what it is called, its points, how many times over they count, and how
	# long is left to put the next one down. When it ends, what it came to.
	slant(c, Vector2(view.x - 50, 84), 1.0 + 0.25 * h.score_kick)
	var wide_ := loud(c, Vector2.ZERO, Look.commas(roundi(h.score_shown)), 34, 1.0, 0.5)
	Look.put(c, body, Vector2(-wide_ - 14, 0), "SCORE", 17, dim, 1.0, 5, Color(DEEP, 0.8))
	off(c)
	if h.streak_k > 0.0 and h.streak >= 2:
		var pop := 1.0 + 0.5 * exp(-h.streak_age * 9.0)
		slant(c, Vector2(view.x - 60, 152), pop, -0.20, -0.05)
		loud(c, Vector2.ZERO, streak_name(h.streak), 56, 1.0, 0.3, h.streak_k)
		if h.cashed > 0:
			loud(c, Vector2(-8, 60), "+%s" % Look.commas(h.cashed), 54, 1.0, 0.6, h.streak_k, SUN)
		else:
			var w := loud(c, Vector2(-8, 60), "x%d" % h.streak, 54, 1.0, 0.6, h.streak_k)
			loud(c, Vector2(-w - 26, 60), Look.commas(h.streak_points), 34, 1.0, 0.8, h.streak_k, SUN)
			c.draw_rect(Rect2(-228, 76, 220, 8), Color(DEEP, 0.8 * h.streak_k))
			c.draw_rect(Rect2(-8 - 220 * h.streak_left, 76, 220 * h.streak_left, 8), Color(HOT if h.streak_left < 0.3 else ICE, h.streak_k))
		off(c)
	if s.radio > 0.05:
		var on := sin(time * 18.0) > -0.3
		slant(c, Vector2(view.x * 0.5, 92))
		loud(c, Vector2.ZERO, "THEY'RE CALLING IT IN", 38, 0.5, 0.0, 1.0 if on else 0.5)
		c.draw_rect(Rect2(-200, 14, 400, 9), Color(DEEP, 0.8))
		c.draw_rect(Rect2(-200, 14, 400 * s.radio, 9), HOT)
		off(c)
	if h.toast_k > 0.0:
		var lines := Look.wrap(bold, h.toast_text.to_upper(), 27, 760)
		for i in lines.size():
			var y := view.y - 118 - (lines.size() - 1 - i) * 42
			var w := Look.wide(bold, lines[i], 27) + 48
			strip(c, Rect2(view.x * 0.5 - w * 0.5 - (1.0 - h.toast_k) * 500, y - 30, w, 40), Color(DEEP, 0.90 * h.toast_k), 7)
			slant(c, Vector2(view.x * 0.5 - (1.0 - h.toast_k) * 500, y))
			Look.put(c, bold, Vector2.ZERO, lines[i], 27, Color(HOT.lightened(0.15) if h.toast_col == danger else SUN, h.toast_k), 0.5, 0, Color.BLACK, Rect2(-w * 0.5, -30, w, 40))
			off(c)
	if h.card_k > 0.0:
		var pop := 1.0 + 2.2 * exp(-h.card_age * 8.0)
		strip(c, Rect2(-40, view.y * 0.24 - 90, view.x + 80, 210), Color(DEEP, 0.78 * h.card_k), 0)
		c.draw_rect(Rect2(0, view.y * 0.24 - 94, view.x, 5), Color(tone(time * 0.3), h.card_k))
		c.draw_rect(Rect2(0, view.y * 0.24 + 118, view.x, 5), Color(tone(time * 0.3 + 0.5), h.card_k))
		slant(c, Vector2(view.x * 0.5, view.y * 0.24 + 42), pop, -0.20, -0.02)
		loud(c, Vector2.ZERO, "FLOOR %d" % h.floor_no, 132, 0.5, 0.0, h.card_k)
		off(c)
		slant(c, Vector2(view.x * 0.5, view.y * 0.24 + 94))
		var sub := h.card_sub.to_upper()
		Look.put(c, bold, Vector2.ZERO, sub, Look.fit(bold, sub, 30, view.x - 200), Color(SUN, h.card_k), 0.5)
		off(c)


static func streak_name(n: int) -> String:
	return STREAK[mini(n, STREAK.size() - 1)]


func _kit(c: Control, h: Hud, view: Vector2) -> void:
	var p := h.sim.player
	var arm: Sim.Arm = p.slots[p.hand]
	var other: Sim.Arm = p.slots[1 - p.hand]
	var base := Vector2(34, view.y - 40)
	var low := arm != null and arm.size > 0 and arm.mag <= maxi(2, arm.size / 5)
	if arm:
		var o := base + Vector2(0, -196 + 18.0 * h.swing)
		for q: Array in [[Vector2(7, 7), VIOLET], [Vector2(3.5, 3.5), tone(time * 0.10 + 0.2)], [Vector2.ZERO, text]]:
			Look.gun(c, arm.kind, Rect2(o + q[0], Vector2(210, 62)), q[1])
	if arm and arm.size > 0:
		slant(c, base, 1.0 + 0.12 * h.kick)
		var n := loud(c, Vector2.ZERO, str(arm.mag), 124, 0.0, 0.0, 1.0, HOT if low and sin(time * 14.0) > 0.0 else text)
		loud(c, Vector2(n + 20, 0), "/%d" % p.reserve, 44, 0.0, 0.4, 1.0 if p.reserve > 0 else 0.45)
		off(c)
		if p.reload > 0.0:
			slant(c, base + Vector2(6, 16))
			c.draw_rect(Rect2(0, 0, 220 * (1.0 - p.reload / p.reload_len), 10), ICE)
			off(c)
	else:
		slant(c, base)
		loud(c, Vector2.ZERO, "SWING" if arm else "FISTS", 84)
		off(c)
	if other:
		Look.gun(c, other.kind, Rect2(base + Vector2(252, -70), Vector2(110, 34)), Color(ICE, 0.85))
		Look.put(c, bold, base + Vector2(372, -42), str(other.mag) if other.size > 0 else "", 26, ICE)
		Look.put(c, body, base + Vector2(254, -14), Keys.label("swap").to_upper(), 17, dim)
	for i in p.coins:
		c.draw_circle(base + Vector2(262 + i * 20, 8), 8, SUN, true, -1.0, true)
		c.draw_circle(base + Vector2(262 + i * 20, 8), 4, DEEP, true, -1.0, true)
	if p.vest:
		Icons.icon(c, "vest", base + Vector2(410, -20), 20.0, ICE)
	var k := 0
	for key: String in h.sim.perks:
		if key == "vest":
			continue
		var at := base + Vector2(18 + (k % 9) * 42, -226 - (k / 9) * 42)
		c.draw_rect(Rect2(at - Vector2(18, 18), Vector2(36, 36)), Color(DEEP, 0.85))
		Icons.icon(c, key, at, 12.0, tone(k * 0.21 + time * 0.05))
		k += 1


func prompt(c: CanvasItem, p: Vector2, key: String, label: String) -> void:
	var s := label.to_upper()
	var ks := Look.wide(bold, key.to_upper(), 20) + 18
	var w := ks + Look.wide(bold, s, 20) + 26
	strip(c, Rect2(p.x - w * 0.5, p.y - 22, w, 31), Color(DEEP, 0.9), 5)
	strip(c, Rect2(p.x - w * 0.5, p.y - 22, ks, 31), SUN, 5)
	Look.put(c, bold, Vector2(p.x - w * 0.5 + 8, p.y + 2), key.to_upper(), 20, DEEP)
	Look.put(c, bold, Vector2(p.x - w * 0.5 + ks + 10, p.y + 2), s, 20, text, 0.0, 0, Color.BLACK, Rect2(p.x - w * 0.5, p.y - 22, w, 31))


func finisher(c: CanvasItem, p: Vector2, key: String, label: String, left: float) -> void:
	var shake := Vector2(sin(time * 61.0), cos(time * 47.0)) * 2.0
	slant(c, p + shake, 1.0 + 0.10 * beat, -0.20, -0.04)
	loud(c, Vector2(0, 12), "%s  %s!" % [key, label.to_upper()], 40, 0.5)
	c.draw_rect(Rect2(-110, 24, 220 * left, 8), HOT)
	off(c)


func speech(c: CanvasItem, p: Vector2, s: String, mood: int, age: float, k: float) -> void:
	var size: int = [18, 21, 27][mood]
	s = s.to_upper() if mood > 0 else s
	var lines := Look.wrap(bold, s, size, 300)
	var pop := 1.0 + (0.6 if mood == 2 else 0.2) * exp(-age * 12.0)
	var shake := Vector2(sin(age * 70.0), cos(age * 53.0)) * (3.0 * exp(-age * 4.0) if mood == 2 else 0.0)
	slant(c, p + shake - Vector2(0, (lines.size() - 1) * size + 6), pop, -0.14, -0.03)
	for i in lines.size():
		Look.put(c, bold, Vector2(2.5, i * (size + 3) + 2.5), lines[i], size, Color(VIOLET, k), 0.5, 9, Color(DEEP, k))
		Look.put(c, bold, Vector2(0, i * (size + 3)), lines[i], size, Color([text, SUN, HOT.lightened(0.25)][mood], k), 0.5)
	off(c)


func mark(c: CanvasItem, p: Vector2, what: String, amount: float) -> void:
	match what:
		"!": loud(c, p, "!", 42, 0.5, 0.0, 1.0, HOT)
		"flee": loud(c, p, "!", 34, 0.5, 0.0, 1.0, SUN)
		"?":
			loud(c, p, "?", 32, 0.5, 0.0, 1.0, SUN)
			if amount > 0.04:
				c.draw_rect(Rect2(p.x - 18, p.y + 5, 36, 5), Color(DEEP, 0.8))
				c.draw_rect(Rect2(p.x - 18, p.y + 5, 36 * amount, 5), HOT)
		"target":
			var y := p.y - 6 + 4 * sin(time * 6.0)
			c.draw_colored_polygon(PackedVector2Array([Vector2(p.x - 14, y - 20), Vector2(p.x + 14, y - 20), Vector2(p.x, y)]), DEEP)
			c.draw_colored_polygon(PackedVector2Array([Vector2(p.x - 10, y - 18), Vector2(p.x + 10, y - 18), Vector2(p.x, y - 4)]), SUN)


func points(c: CanvasItem, p: Vector2, s: String, age: float, k: float) -> void:
	slant(c, p - Vector2(0, 46.0 * (1.0 - exp(-age * 4.0))), 1.0 + 0.8 * exp(-age * 14.0), -0.20, -0.04)
	loud(c, Vector2.ZERO, s, 28, 0.5, 0.0, k, SUN)
	off(c)


func map() -> Dictionary:
	return {"ground": Color(DEEP, 0.92), "wall": Color("ff5fa2", 0.95), "dry": Color("b04be0", 0.8), "glass": Color(ICE, 0.7), "low": Color("5a2a86", 0.7), "tall": Color("8a3fc0", 0.8), "lit": Color("ff9ad0", 0.08),
		"ring": [ICE, SUN, HOT], "calm": ICE, "me": Color.WHITE, "goal": SUN}


func sheet(c: Control, part: float) -> void:
	var z := c.size
	if part >= 1.0:
		c.draw_rect(Rect2(Vector2.ZERO, z), Color(DEEP, 0.94))
	var edge := z.x * minf(part, 1.0)
	var lean := z.y * 0.24
	if part < 1.0:
		Look.quad(c, Vector2.ZERO, Vector2(edge + lean * 0.5, 0), Vector2(edge - lean * 0.5, z.y), Vector2(0, z.y), Color(DEEP, 0.95))
	# Bars of colour, sliding.
	for i in 5:
		var w: float = [34.0, 20.0, 12.0, 7.0, 3.0][i] * (1.0 + 0.25 * beat)
		var x: float = edge + [6.0, 48.0, 76.0, 96.0, 110.0][i] if part < 1.0 else z.x - [90.0, 60.0, 40.0, 26.0, 16.0][i]
		Look.quad(c, Vector2(x + lean * 0.5, 0), Vector2(x + lean * 0.5 + w, 0), Vector2(x - lean * 0.5 + w, z.y), Vector2(x - lean * 0.5, z.y), tone(time * 0.12 + i * 0.16))
	for y in range(0, int(z.y), 4):
		c.draw_line(Vector2(0, y), Vector2(z.x if part >= 1.0 else edge + lean * (0.5 - y / z.y), y), Color(0, 0, 0, 0.16), 1.0)


func button(c: Control, state: int, primary: bool) -> void:
	var z := c.size
	if primary or state > 0:
		var push := 14.0 if state > 0 else 0.0
		Look.quad(c, Vector2(8, 6), Vector2(z.x + 8 + push, 6), Vector2(z.x - 8 + push, z.y + 6), Vector2(-8, z.y + 6), VIOLET)
		Look.quad(c, Vector2(8, 0), Vector2(z.x + 8 + push, 0), Vector2(z.x - 8 + push, z.y), Vector2(-8, z.y), tone(time * 0.12) if primary else ICE)
	else:
		Look.quad(c, Vector2(8, 0), Vector2(z.x + 8, 0), Vector2(z.x - 8, z.y), Vector2(-8, z.y), Color("2c0b3f", 0.9))


func slider(c: Control, k: float, state: int) -> void:
	var z := c.size
	var top := z.y * 0.5 - 7.0
	var bar := func(from: float, to: float, col: Color) -> void:
		Look.quad(c, Vector2(from + 4, top), Vector2(to + 4, top), Vector2(to - 4, top + 14), Vector2(from - 4, top + 14), col)
	bar.call(0.0, z.x, Color("2c0b3f"))
	if k > 0.0:
		bar.call(0.0, z.x * k, ICE if state > 0 else tone(time * 0.12))
	bar.call(clampf(z.x * k - 6.0, 0.0, z.x - 12.0), clampf(z.x * k + 6.0, 12.0, z.x), text)


func slot(c: Control, state: int, waiting: bool) -> void:
	var r := Rect2(Vector2.ZERO, c.size)
	c.draw_rect(r, tone(time * 0.5) if waiting else ICE if state > 0 else Color("2c0b3f", 0.9))
	c.draw_rect(r, text if waiting else Color(ICE, 0.35 if state == 0 else 1.0), false, 2.0)


func button_text(primary: bool, state: int) -> Color:
	return DEEP if primary or state > 0 else text


func heading(s: String) -> String:
	return s.to_upper()


func card(c: Control, state: int, own: bool) -> void:
	var z := c.size
	var col := HOT if own else ICE
	if state > 0:
		c.draw_rect(Rect2(Vector2(10, 10), z), VIOLET)
	c.draw_rect(Rect2(Vector2.ZERO, z), Color("260836") if state == 0 else Color("3d0f55"))
	c.draw_rect(Rect2(0, 0, z.x, 10), col)
	c.draw_rect(Rect2(Vector2.ZERO, z), Color(col, 0.6 if state == 0 else 1.0), false, 2.0 if state == 0 else 4.0)


func portrait(c: Control, picked: bool, state: int) -> void:
	var z := c.size
	if picked:
		c.draw_rect(Rect2(8, 8, z.x, z.y), VIOLET)
	c.draw_rect(Rect2(Vector2.ZERO, z), tone(time * 0.12) if picked else Color("2c0b3f") if state == 0 else Color("571a78"))
	c.draw_rect(Rect2(Vector2.ZERO, z), text if picked else Color(ICE, 0.4 + 0.6 * state), false, 3.0)


func call_box(c: Control, who: String, s: String, shown: int, clause: String, name_: String) -> void:
	var z := c.size
	var top := z.y - 236
	c.draw_rect(Rect2(0, top, z.x, 206), Color(DEEP, 0.92))
	c.draw_rect(Rect2(0, top - 6, z.x, 6), tone(time * 0.12))
	c.draw_rect(Rect2(0, top + 206, z.x, 6), tone(time * 0.12 + 0.5))
	slant(c, Vector2(110, top + 52))
	loud(c, Vector2.ZERO, "LINE 5" if who == "V" else name_.to_upper(), 40, 0.0, 0.0 if who == "V" else 0.5)
	off(c)
	Look.put(c, body, Vector2(z.x - 100, top + 42), clause.to_upper(), 19, dim, 1.0)
	var y := top + 100
	for l in Look.wrap(body, s, 29, z.x - 260):
		if shown <= 0:
			break
		Look.put(c, body, Vector2(104, y), l.left(shown), 29, text if who == "V" else ICE, 0.0, 0, Color.BLACK, Rect2(0, top, z.x, 206))
		shown -= l.length() + 1
		y += 40
	if who == "V":
		# The line, humming.
		var pts := PackedVector2Array()
		for i in 60:
			pts.append(Vector2(z.x - 460 + i * 6, top + 180 + sin(i * 0.9 + time * 22.0) * 9.0 * (0.2 + absf(sin(time * 5.0 + i * 0.1))) * (1.0 if shown < 0 or shown < s.length() else 0.3)))
		c.draw_polyline(pts, HOT, 2.5, true)


func start_box(c: Control, floor_no: int, jobs: String, key: String, age: float) -> void:
	var z := c.size
	var top := z.y - 236
	c.draw_rect(Rect2(0, top, z.x, 206), Color(DEEP, 0.92))
	c.draw_rect(Rect2(0, top - 6, z.x, 6), tone(time * 0.12))
	c.draw_rect(Rect2(0, top + 206, z.x, 6), tone(time * 0.12 + 0.5))
	slant(c, Vector2(110, top + 92), 1.0 + 0.6 * exp(-age * 9.0))
	loud(c, Vector2.ZERO, "FLOOR %d" % floor_no, 78)
	off(c)
	var job := jobs.to_upper()
	Look.put(c, bold, Vector2(104, top + 146), job, Look.fit(bold, job, 28, z.x - 620), SUN, 0.0, 0, Color.BLACK, Rect2(0, top, z.x, 206))
	slant(c, Vector2(z.x - 110, top + 122), 1.0 + 0.06 * beat)
	loud(c, Vector2.ZERO, "PRESS %s TO START" % key.to_upper(), 46, 1.0, 0.4, 0.72 + 0.28 * sin(age * 5.0))
	off(c)
