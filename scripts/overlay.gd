class_name Overlay
extends Control
## Everything drawn over the world: crosshair, what guards are thinking and saying, and what you could do next.
## Only ever marks guards the player's character can actually see. How it all looks is up to the Look.

const IVORY := Color("f4efe4")
const BRASS := Color("e8b85c")
const AMBER := Color("f0b03c")
const RED := Color("ff2d43")

var sim: Sim
var cam: Camera3D
var look: Look
var says: Array[Dictionary] = []     # lines being spoken: {who, text, mood, t, len}
var sneak := 0.0
var spread := 0.0
var kick := 0.0
var hit_mark := 0.0
var reflex := 0.0
var seen := {}                       # guard id -> seconds since last in view
var pings: Array[Dictionary] = []    # footsteps heard through walls
var pops: Array[Dictionary] = []     # points from people who have just gone down: {pos, text, t}


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(dt: float) -> void:
	kick = maxf(0.0, kick - dt * 6.0)
	hit_mark = maxf(0.0, hit_mark - dt * 4.0)
	for p in pings:
		p.t += dt * 1.8
	pings = pings.filter(func(p: Dictionary) -> bool: return p.t < 1.0)
	for q in pops:
		q.t += dt
	pops = pops.filter(func(q: Dictionary) -> bool: return q.t < 1.1)
	for q in says:
		q.t += dt
	says = says.filter(func(q: Dictionary) -> bool: return q.t < q.len and q.who.alive)
	queue_redraw()


## How lit you are, less for crouching and cover. Guards go by the same light.
static func exposure(p: Sim.Player) -> float:
	return p.light * (0.6 if p.crouch else 1.0) * (0.75 if p.cover != Vector2.ZERO else 1.0)


func ping(p: Vector2, strength: float) -> void:
	pings.append({"pos": p, "t": 0.0, "k": strength})


func pop(p: Vector2, n: int) -> void:
	pops.append({"pos": p, "text": "+%s" % Look.commas(n), "t": 0.0})


func at(p: Vector2, y := 1.0) -> Vector2:
	return cam.unproject_position(Vector3(p.x, y, p.y))


func _text(p: Vector2, s: String, col: Color, sz := 18, f: Font = null) -> void:
	f = f if f else look.body
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	draw_string_outline(f, p - Vector2(w * 0.5, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, 6, Color(0, 0, 0, 0.75))
	draw_string(f, p - Vector2(w * 0.5, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)


## Somebody speaks. Out of sight, they are only heard, from their direction and not too far away.
func say(g: Sim.Guard, text: String, mood: int) -> void:
	says = says.filter(func(q: Dictionary) -> bool: return q.who != g)
	says.append({"who": g, "text": text, "mood": mood, "t": 0.0, "len": 1.5 + text.length() * 0.045})
	while says.size() > 4:
		says.pop_front()


func _speech() -> void:
	var p := sim.player
	for q in says:
		var g: Sim.Guard = q.who
		var k: float = minf(1.0, (q.len - q.t) * 3.5)
		if seen.get(g.id, 9.0) < 0.3:
			look.speech(self, at(g.pos, 2.0) - Vector2(0, 34), q.text, q.mood, q.t, k)
		else:
			var d := at(g.pos, 1.0) - at(p.pos, 1.0)
			var edge := at(p.pos, 1.0) + d.limit_length(235.0) * Vector2(1.25, 1.0)
			look.speech(self, edge, q.text, q.mood, q.t, k * 0.62)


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
	var fight := sim.tension() == 2
	for g in sim.guards:
		if not g.alive or g.held:
			continue
		# A short arc beside the player, toward whoever is starting to notice them.
		if g.sees and p.alive and g.state != Sim.COMBAT and g.detect > 0.12:
			var a := (at(g.pos, 0.9) - me).angle()
			var w := 0.10 + 0.22 * g.detect
			draw_arc(me, 64, a - w, a + w, 16, Color(AMBER.lerp(RED, g.detect), 0.25 + 0.6 * g.detect), 2.0 + 2.0 * g.detect, true)
		if seen.get(g.id, 9.0) > 0.16:
			continue
		var s := at(g.pos, 2.0) - Vector2(0, 20)
		if g.reel > 0.0:
			# Open to a finisher: a ring that runs down as they recover.
			var c := at(g.pos, 0.9)
			draw_arc(c, 40, 0, TAU, 40, Color(0, 0, 0, 0.45), 6.0, true)
			draw_arc(c, 40, -PI / 2, -PI / 2 + TAU * clampf(g.reel / g.reel_len, 0.0, 1.0), 40, look.danger, 4.0, true)
			continue
		var talking := says.any(func(q: Dictionary) -> bool: return q.who == g)
		if talking:
			continue
		if g.state == Sim.COMBAT:
			# In a fight everybody has found you. Only the moment it happens is worth marking.
			if g.lost <= 0.0 and g.react > 0.0:
				look.mark(self, s, "!", 1.0)
		elif g.state == Sim.FLEE:
			look.mark(self, s, "flee", 1.0)
		elif g.state != Sim.PATROL:
			look.mark(self, s, "?", g.detect)
		elif g == sim.target:
			look.mark(self, s, "target", 0.0)
	_speech()
	for q in pops:
		look.points(self, at(q.pos, 1.8), q.text, q.t, minf(1.0, (1.1 - q.t) * 3.5))
	# Sneaking up on people is a choice, so how lit you are only shows while you make it.
	sneak = move_toward(sneak, 1.0 if p.crouch and p.alive and not fight else 0.0, get_process_delta_time() * 4.0)
	if sneak > 0.0:
		var x := exposure(p)
		Look.eye(self, me + Vector2(0, 46), 12.0, x, Color(look.accent.lerp(Color.WHITE, 0.55) if x < 0.55 else AMBER, 0.85 * sneak))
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
	var use := Keys.label("use")
	if p.lock > 0.0:
		return
	if Sim.FINISHERS.has(how):
		look.finisher(self, at(victim.pos, 0.5) + Vector2(0, 66), Keys.label("melee"), Sim.FINISHERS[how].name, clampf(victim.reel / victim.reel_len, 0.0, 1.0))
	elif how != "":
		look.prompt(self, at(victim.pos, 0.5) + Vector2(0, 44), Keys.label("melee"), ("Choke" if p.crouch or p.kind() == "bat" else "Snap neck") if how == "silent" else "Strike")
	elif sim.need_intel and sim.intel < 1.0 and p.pos.distance_to(sim.level.terminal) < 2.0:
		look.prompt(self, prompt, "Hold " + use, "Copy the files")
		if sim.intel > 0.0:
			draw_arc(me, 46, -PI / 2, -PI / 2 + TAU * sim.intel, 48, Color("7fe0ea"), 5.0, true)
	elif p.drag:
		look.prompt(self, prompt, use, "Drop body")
	elif it:
		var full := p.slots[0] != null and p.slots[1] != null
		var same := false
		for a in p.slots:
			same = same or a and a.kind == it.arm.kind and a.kind != "bat"
		var name_: String = Sim.WEAPONS[it.arm.kind].name
		look.prompt(self, prompt, use, "Take %d rounds" % it.arm.mag if same else "Swap for %s" % name_ if full else "Take %s" % name_)
		if sim.body_near():
			look.prompt(self, prompt + Vector2(0, 32), "Hold " + use, "Drag body")
	elif sim.body_near():
		look.prompt(self, prompt, use, "Drag body")
	elif p.cover != Vector2.ZERO and p.cover_low:
		look.prompt(self, prompt, Keys.label("roll"), "Vault")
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
			_text(m + Vector2(0, spread + 34), "LEGS", BRASS, 16, look.bold)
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
