class_name Overlay
extends Control
## Crosshair, "who is noticing me" arcs, guard mood markers and world prompts.
## Only ever marks guards the player's character can actually see.

const IVORY := Color("f4efe4")
const BRASS := Color("e8b85c")
const AMBER := Color("f0b03c")
const RED := Color("ff2d43")

var sim: Sim
var cam: Camera3D
var font: Font
var bold: Font
var spread := 0.0
var kick := 0.0
var hit_mark := 0.0
var reflex := 0.0
var seen := {}                       # guard id -> seconds since last in view
var pings: Array[Dictionary] = []    # footsteps heard through walls


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(dt: float) -> void:
	kick = maxf(0.0, kick - dt * 6.0)
	hit_mark = maxf(0.0, hit_mark - dt * 4.0)
	for p in pings:
		p.t += dt * 1.8
	pings = pings.filter(func(p: Dictionary) -> bool: return p.t < 1.0)
	queue_redraw()


func ping(p: Vector2, strength: float) -> void:
	pings.append({"pos": p, "t": 0.0, "k": strength})


func at(p: Vector2, y := 1.0) -> Vector2:
	return cam.unproject_position(Vector3(p.x, y, p.y))


func _text(p: Vector2, s: String, col: Color, sz := 18, f: Font = null) -> void:
	f = f if f else font
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	draw_string_outline(f, p - Vector2(w * 0.5, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, 6, Color(0, 0, 0, 0.75))
	draw_string(f, p - Vector2(w * 0.5, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)


## The big one: somebody is open to a finisher.
func _call(p: Vector2, key: String, label: String, left: float) -> void:
	var s := label.to_upper()
	var ls := bold.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	var w := ls + 74.0
	var beat := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.014)
	var r := Rect2(p.x - w * 0.5, p.y - 21, w, 42)
	Status.plate(self, r.grow(3.0), Color(0, 0, 0, 0.55))
	Status.plate(self, r, Color(RED.darkened(0.25 - 0.2 * beat), 0.95))
	Status.plate(self, Rect2(r.position + Vector2(0, 42), Vector2(w * left, 5)), IVORY, Color(0, 0, 0, 0), 0.0)
	draw_rect(Rect2(r.position + Vector2(16, 8), Vector2(26, 26)), IVORY)
	draw_string(bold, r.position + Vector2(22.5, 29), key, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color("14110d"))
	draw_string(bold, r.position + Vector2(54, 29.5), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, IVORY)


func _prompt(p: Vector2, key: String, label: String) -> void:
	var ks := font.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + 14
	var ls := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
	var x := p.x - (ks + ls + 8) * 0.5
	Status.plate(self, Rect2(x - 10, p.y - 19, ks + ls + 28, 27), Color(0.02, 0.025, 0.035, 0.85))
	draw_rect(Rect2(x, p.y - 15, ks, 19), IVORY)
	draw_string(bold, Vector2(x + 7, p.y + 1), key, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color("14110d"))
	draw_string(font, Vector2(x + ks + 8, p.y + 1), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, IVORY)


func _draw() -> void:
	if not sim or not cam:
		return
	var p := sim.player
	var me := at(p.pos, 0.9)
	var view := get_viewport_rect().size
	if reflex > 0.0:
		_vignette(view, minf(1.0, reflex * 4.0))
	for k in pings:
		var r: float = 8.0 + 26.0 * k.t
		draw_arc(at(k.pos, 0.1), r, 0, TAU, 28, Color(0.75, 0.86, 0.92, k.k * 0.55 * (1.0 - k.t)), 2.0, true)
	for g in sim.guards:
		if not g.alive or g.held:
			continue
		# Arc around the player pointing at whoever is noticing them.
		if g.sees and p.alive:
			var a := (at(g.pos, 0.9) - me).angle()
			var amt := 1.0 if g.state == Sim.COMBAT else g.detect
			var w := 0.12 + 0.3 * amt
			draw_arc(me, 74, a - w, a + w, 20, Color(AMBER.lerp(RED, amt), 0.35 + 0.65 * amt), 3.0 + 4.0 * amt, true)
		if seen.get(g.id, 9.0) > 0.16:
			continue
		var s := at(g.pos, 2.0) - Vector2(0, 20)
		if g.reel > 0.0:
			# Open to a finisher: a ring that runs down as they recover.
			var c := at(g.pos, 0.9)
			draw_arc(c, 40, 0, TAU, 40, Color(0, 0, 0, 0.45), 6.0, true)
			draw_arc(c, 40, -PI / 2, -PI / 2 + TAU * clampf(g.reel / g.reel_len, 0.0, 1.0), 40, RED, 4.0, true)
			continue
		if g.state == Sim.COMBAT:
			_text(s, "!", RED, 34, bold)
		elif g.state == Sim.FLEE:
			_text(s, "!", BRASS, 28, bold)
		elif g.state != Sim.PATROL:
			_text(s, "?", AMBER, 28, bold)
		if g.state != Sim.COMBAT and g.detect > 0.04 and (g.sees or g.state != Sim.PATROL):
			draw_arc(s - Vector2(0, 9), 19, -PI / 2, -PI / 2 + TAU * g.detect, 32, AMBER.lerp(RED, g.detect), 3.5, true)
		if g == sim.target and g.state != Sim.FLEE:
			var q := at(g.pos, 2.0) - Vector2(0, 14)
			draw_colored_polygon(PackedVector2Array([q, q + Vector2(-8, -12), q + Vector2(8, -12)]), BRASS)
	if not p.alive or sim.over:
		return

	var goal := Vector2.INF
	if sim.objective_done():
		goal = sim.level.exit
	elif sim.need_kill and sim.target.alive:
		goal = sim.target.pos
	elif sim.need_intel:
		goal = sim.level.terminal
	if goal != Vector2.INF:
		var s := at(goal, 0.5)
		var box := Rect2(Vector2(60, 60), view - Vector2(120, 120))
		if not box.has_point(s):
			var c := view * 0.5
			var d := (s - c).normalized()
			var t := minf(absf(box.size.x * 0.5 / d.x) if d.x else 1e9, absf(box.size.y * 0.5 / d.y) if d.y else 1e9)
			var e := c + d * t
			var n := Vector2(-d.y, d.x)
			draw_colored_polygon(PackedVector2Array([e + d * 14, e + n * 9 - d * 4, e - n * 9 - d * 4]), BRASS)
			_text(e - d * 26 + Vector2(0, 6), "%d m" % int(goal.distance_to(p.pos)), BRASS, 15)

	var victim := sim.melee_target()
	var prompt := me + Vector2(0, 62)
	var it := sim.item_near()
	_items(p, it)
	var how := sim.melee_kind(victim) if victim else ""
	if p.lock > 0.0:
		return
	if Sim.FINISHERS.has(how):
		_call(at(victim.pos, 0.5) + Vector2(0, 66), "F", Sim.FINISHERS[how].name, clampf(victim.reel / victim.reel_len, 0.0, 1.0))
	elif how != "":
		_prompt(at(victim.pos, 0.5) + Vector2(0, 44), "F", "Take down" if how == "silent" else "Strike")
	elif sim.need_intel and sim.intel < 1.0 and p.pos.distance_to(sim.level.terminal) < 2.0:
		_prompt(prompt, "Hold E", "Copy the files")
		if sim.intel > 0.0:
			draw_arc(me, 46, -PI / 2, -PI / 2 + TAU * sim.intel, 48, Color("7fe0ea"), 5.0, true)
	elif p.drag:
		_prompt(prompt, "E", "Drop body")
	elif it:
		var full := p.slots[0] != null and p.slots[1] != null
		var same := false
		for a in p.slots:
			same = same or a and a.kind == it.arm.kind and a.kind != "bat"
		var name_: String = Sim.WEAPONS[it.arm.kind].name
		_prompt(prompt, "E", "Take %d rounds" % it.arm.mag if same else "Swap for %s" % name_ if full else "Take %s" % name_)
		if sim.body_near():
			_prompt(prompt + Vector2(0, 32), "Hold E", "Drag body")
	elif sim.body_near():
		_prompt(prompt, "E", "Drag body")
	elif p.cover != Vector2.ZERO and p.cover_low:
		_prompt(prompt, "Space", "Vault")
	_crosshair(p, victim)


## A small brass mark over every weapon you could walk to.
func _items(p: Sim.Player, near: Sim.Item) -> void:
	for i in sim.items:
		if i.t < 1.0 or i == near or i.pos.distance_to(p.pos) > 8.0 or not sim.level.los(p.pos, i.pos, Level.SEE_OVER):
			continue
		var c := at(i.pos, 0.1) - Vector2(0, 20.0 + 3.0 * sin(Time.get_ticks_msec() * 0.005 + i.id))
		var a := 1.0 - smoothstep(5.0, 8.0, i.pos.distance_to(p.pos))
		draw_colored_polygon(PackedVector2Array([c + Vector2(-7, -5), c + Vector2(7, -5), c + Vector2(0, 5)]), Color(BRASS, a))


## The gap is the true shot cone at the cursor's distance, so what you see is how accurate you are.
func _crosshair(p: Sim.Player, victim: Sim.Guard) -> void:
	var m := get_local_mouse_position()
	var dir := Vector2.from_angle(p.ang)
	var d := maxf(1.0, sim.aim_dist)
	var tip := p.eye() + dir * d
	var r := at(tip, 1.1).distance_to(at(tip + Vector2(-dir.y, dir.x) * sim.aim_spread(d) * d, 1.1))
	spread = lerpf(spread, clampf(r, 4.0, 120.0) + kick * 5.0, 0.35)
	var col := Color("ff5a5f") if victim else IVORY
	if not p.armed():
		# Nothing to shoot with: a plain ring.
		draw_arc(m, 11, 0, TAU, 28, Color(0, 0, 0, 0.6), 4.5, true)
		draw_arc(m, 11, 0, TAU, 28, col, 2.0, true)
		draw_circle(m, 1.6, col)
		return
	if p.ads > 0.02:
		_sight_line(p, dir, d)
		if sim.aiming_low():
			_text(m + Vector2(0, spread + 34), "LEGS", BRASS, 16, bold)
	var arm := 9.0 - 3.0 * p.ads
	for q: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
		draw_line(m + q * spread, m + q * (spread + arm), Color(0, 0, 0, 0.6), 4.0)
		draw_line(m + q * spread, m + q * (spread + arm), col, 2.0)
	draw_circle(m, 1.6, col)
	if hit_mark > 0.0:
		for q: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			draw_line(m + q * 6, m + q * 13, Color(1, 0.25, 0.3, hit_mark), 2.5, true)
	if p.reload > 0.0:
		draw_arc(m, 26, -PI / 2, -PI / 2 + TAU * (1.0 - p.reload / p.reload_len), 32, IVORY, 3.0, true)


## While aiming: a faint line to the cursor. It turns brass past anything the bullet will punch
## through and ends in a cross where something will stop it.
func _sight_line(p: Sim.Player, dir: Vector2, d: float) -> void:
	var e := p.eye()
	var hard := sim.level.cast(e, dir, d, Level.HARD, false)
	var thin := sim.level.cast(e, dir, d, Level.STOP_BULLET & ~(1 << Level.GLASS))
	var a := 0.30 * p.ads
	draw_line(at(e + dir * 0.7, 1.3), at(e + dir * minf(thin, hard), 1.3), Color(IVORY, a), 1.5, true)
	if thin < hard - 0.05:
		draw_line(at(e + dir * thin, 1.3), at(e + dir * hard, 1.3), Color(BRASS, a * 2.0), 2.0, true)
	if hard < d - 0.05:
		var q := at(e + dir * hard, 1.3)
		for k: Vector2 in [Vector2(5, 5), Vector2(5, -5)]:
			draw_line(q - k, q + k, Color(RED, 0.8 * p.ads), 2.0, true)


func _vignette(view: Vector2, k: float) -> void:
	var c := Color(0.02, 0.03, 0.05, 0.62 * k)
	var o := Color(c, 0.0)
	var w := view.x * 0.24
	var h := view.y * 0.26
	var quad := func(a: Vector2, b: Vector2, inner_b: Vector2, inner_a: Vector2) -> void:
		draw_polygon(PackedVector2Array([a, b, inner_b, inner_a]), PackedColorArray([c, c, o, o]))
	quad.call(Vector2.ZERO, Vector2(view.x, 0), Vector2(view.x, h), Vector2(0, h))
	quad.call(Vector2(0, view.y), view, Vector2(view.x, view.y - h), Vector2(0, view.y - h))
	quad.call(Vector2.ZERO, Vector2(0, view.y), Vector2(w, view.y), Vector2(w, 0))
	quad.call(Vector2(view.x, 0), view, Vector2(view.x - w, view.y), Vector2(view.x - w, 0))
