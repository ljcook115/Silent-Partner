extends SceneTree
## Stages the gameplay trailer's shots inside the real game, one shot per run, to be recorded frame by frame:
##   godot --path . --write-movie <file.avi> --fixed-fps 60 --script tools/trailer.gd -- <shot>
## tools/make_trailer.ps1 records every shot, cuts them to the music and adds the sound.
## Everything on screen is the game playing itself: the script only says who stands where and which keys are held.

const PRE := 45                  # frames before the cut, for the scene to settle
const BAR := 107.4627            # frames in a bar at 134 beats a minute
const BEAT := BAR / 4.0
# shot: [bars, floor, seed, character, haircut, colour, camera height]
const SHOTS := {
	"call": [4, 1, 11, 0, 0, 0, 9.0], "cast": [4, 3, 5, 0, 0, 0, 9.0],
	"drop": [1, 1, 11, 0, 0, 0, 12.0], "guns": [2, 3, 21, 0, 0, 0, 9.5], "snap": [1, 4, 8, 1, 0, 0, 9.0], "bat": [1, 3, 33, 3, 0, 0, 9.0],
	"window": [1, 4, 17, 2, 2, 0, 10.0], "choke": [1, 2, 9, 0, 1, 0, 8.5], "roll": [1, 5, 41, 1, 2, 8, 9.0], "spray": [1, 6, 6, 2, 2, 0, 10.0],
	"body": [2, 3, 14, 1, 0, 0, 10.0], "bull": [1, 4, 25, 3, 0, 0, 9.0], "bar": [1, 5, 12, 3, 0, 0, 8.5], "throw": [1, 6, 30, 1, 3, 0, 8.5],
	"deal": [2, 4, 40, 1, 3, 0, 9.0], "title": [4, 3, 5, 3, 0, 0, 9.0],
}
const LEN := {"guns": 9.0, "spray": 7.0, "body": 9.0, "bull": 7.0, "deal": 8.0}

var shot := ""
var main: Node
var s: Sim
var f := -PRE - 6
var last := 0
var at := Vector2.ZERO           # where the player starts
var way := Vector2.RIGHT         # which way the action goes
var foes: Array[Sim.Guard] = []
var top := CanvasLayer.new()     # titles laid over the picture
var board := Control.new()
var look := LookNeon.new()
var name_ := ""
var done := {}


func _initialize() -> void:
	shot = OS.get_cmdline_user_args()[0]
	seed(7)
	last = roundi(SHOTS[shot][0] * BAR) + 12
	root.content_scale_size = Vector2i(1600, 900)      # the interface at its usual size, whatever is recorded
	root.scaling_3d_scale = 1.75                        # single hairs are thinner than a pixel at 1080p
	main = load("res://main.tscn").instantiate()
	main.keep = false
	main.pilot = _pilot
	root.add_child(main)
	top.layer = 20
	root.add_child(top)
	board.set_anchors_preset(Control.PRESET_FULL_RECT)
	board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board.draw.connect(_draw_top)
	top.add_child(board)


func _process(_dt: float) -> bool:
	f += 1
	if f == -PRE - 4:
		_open()
	look.time += 1.0 / 60.0
	look.beat = exp(-fposmod(f / BEAT, 1.0) * 4.0) if f >= 0 else 0.0
	main.hud.beat = look.beat
	board.queue_redraw()
	if f > -PRE:
		_direct()
	return f >= last


func _open() -> void:
	var q: Array = SHOTS[shot]
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Music"), true)
	main.partner = q[3]
	Wardrobe.picked[Wardrobe.PARTNERS[q[3]].model] = [q[4], q[5]]
	main.hud.wear(1)
	main.height = q[6]
	main.told = {"reel": 1, "take": 1, "heavy": 1}
	if shot in ["cast", "title"]:
		main._title()
		main.hud.visible = false
		return
	main.perks = {}
	main.floor_no = q[1]
	main.run_seed = q[2]
	if shot == "call":
		main.pilot = Callable()
		main._start_floor()
		main.hud.show_call([["V", "Five people signed the agreement that built Ostrander Pike. Four of them have corner offices."],
			["P", "My wife audited this firm. She took the stairs down. All of them at once."]], "The Widower")
		return
	main._start_floor()
	s = main.sim
	main.height_now = main.height
	main.hero.hair.detail(0.35)
	main.hud.card_age = 9.0
	main.hud.card_k = 0.0
	if shot == "drop":
		main.state = 5
		main.hero.close_up(true)
		main.vision.cover.visible = false
		main.hud.play_ui.visible = false
		return
	# Clear the floor, and cast it again with only who the shot needs.
	for g in s.guards:
		main.figures[g.id].visible = false
	s.guards.clear()
	_find()
	s.player.pos = at
	s.player.ang = way.angle()
	main.focus = at + way * 1.5
	_cast()
	if s.need_kill and s.target == null or not s.guards.has(s.target):
		var far := s.level.exit
		for a in s.level.areas:
			var c := s.level.center(s.level.nearest_nav(s.level.center(a.rect.get_center())))
			if c.distance_to(at) > far.distance_to(at):
				far = c
		s.target = _enter("target", far, 0.0)
		foes.erase(s.target)
	s.radio_cd = 99.0
	main.was.clear()


## The best-lit straight stretch of floor long enough for the shot, or one that ends at a window or glass.
func _find() -> void:
	var l := s.level
	var need := int(LEN.get(shot, 5.0) / Level.CELL)
	var best := -1.0
	for dir: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
		var side := Vector2i(-dir.y, dir.x)
		for z in range(3, l.H - 3):
			for x in range(3, l.W - 3):
				var c := Vector2i(x, z)
				var free := 0
				var glass := -1
				for i in need:
					var q := c + dir * i
					if not l._inside(q):
						break
					var t := l.type[q.y * l.W + q.x]
					if t == Level.GLASS and shot == "roll" and glass < 0 and i >= 4:
						glass = i
					elif t != Level.FLOOR or l.type[(q + side).y * l.W + (q + side).x] != Level.FLOOR or l.type[(q - side).y * l.W + (q - side).x] != Level.FLOOR:
						if not (glass >= 0 and absi(i - glass) <= 0):
							break
					free += 1
				var rank := 0.0
				if shot == "window":
					var e := c + dir * free
					if free < 7 or free > 10 or not l._inside(e) or l.type[e.y * l.W + e.x] != Level.WINDOW:
						continue
					rank = 1.0
				elif free < need or shot == "roll" and glass < 0:
					continue
				var a: int = l.area_at[z * l.W + x]
				rank += l.light_at(l.center(c + dir * 3)) + l.light_at(l.center(c + dir * mini(need, 8)))
				if a >= 0 and not l.areas[a].corridor:
					rank += 0.35
				if dir.y == 0:
					rank += 0.4        # across the screen shows more than up it
				if rank > best:
					best = rank
					at = l.center(c + dir)
					way = Vector2(dir)
	if best < 0.0:
		print("SHOT ", shot, ": no place found on this floor")


func _enter(type: String, p: Vector2, ang: float) -> Sim.Guard:
	var g := s._spawn(type, 0)
	g.pos = p
	g.ang = ang
	g.look = ang
	g.route = [p]
	g.wait = 99.0
	var fig := Figure.new(type, g.id if type != "target" else s.floor_no)
	main.world.add_child(fig)
	fig.position = Vector3(p.x, 0, p.y)
	fig.hair.detail(0.30)
	main.figures[g.id] = fig
	main.seen[g.id] = 0.0
	foes.append(g)
	return g


func _cast() -> void:
	var side := way.orthogonal()
	var to := way.angle()
	match shot:
		"guns":
			for q: Array in [[4.6, -0.7, "guard"], [6.0, 0.6, "guard"], [7.4, -0.3, "elite"]]:
				var g := _enter(q[2], at + way * q[0] + side * q[1], to + PI)
				g.state = Sim.COMBAT
				g.react = 9.0
		"snap", "choke", "bar":
			_enter("elite" if shot == "bar" else "guard", at + way * (3.4 if shot == "snap" else 2.1), to)
		"bat":
			for q: Array in [[2.6, 0.35], [3.2, -0.55], [4.6, 0.1]]:
				var g := _enter("guard", at + way * q[0] + side * q[1], to + PI)
				g.state = Sim.COMBAT
				g.react = 9.0
			s.perks = {"nails": 1, "tape": 1}
			main.perks = s.perks
		"window":
			var g := _enter("guard", at + way * 2.3, to + PI)
			s._reel(g, "daze", Vector2.ZERO, 9.0, 0.0)
		"throw":
			var g := _enter("guard", at + way * 1.0, to)
			s._reel(g, "leg", Vector2.ZERO, 9.0, 0.0)
		"roll":
			var g := _enter("guard", at + way * 4.6, to + PI)
			g.state = Sim.COMBAT
			g.react = 9.0
		"spray":
			for q: Array in [[2.5, -1.0], [3.1, 0.7], [3.8, -0.4], [4.4, 0.9], [5.0, -0.8]]:
				var g := _enter("guard" if q[0] < 4.2 else "elite", at + way * q[0] + side * q[1] * 0.55, to + PI)
				g.state = Sim.COMBAT
				g.react = 9.0
			s.player.mag = 20
		"body":
			var b := _enter("guard", at + way * 3.2, 0.0)
			_enter("guard", at + way * 6.6, to + PI)
			_enter("guard", at + way * 7.4 + side * 0.9, to + PI)
			s._kill(b, "shot", side, "chest", b.pos, 3.0)
			b.found = true
		"bull":
			var g := _enter("guard", at + way * 4.6, to + PI)
			g.react = 9.0
		"deal":
			s.target = _enter("target", at + way * 4.2, to + PI)
			s.need_kill = true


## Things that happen at a given moment of the shot.
func _direct() -> void:
	match shot:
		"call":
			if f == roundi(BAR * 2):
				main.hud.line_at = 1
				main.hud._next_line()
		"cast", "title":
			if f >= 0:
				_dress(int(f / BAR), int(fposmod(f / BEAT, 4.0)))
		"drop":
			if f == -1:
				main._open_doors()
				main.hud.play_ui.visible = true
				main.rise = 0.0
				main.hud.card_age = 0.0
		"body":
			for i in 3:
				var g := foes[i]
				g.detect = 0.0
				g.body_check = 9.0
				if g.alive and g.state != Sim.PATROL:
					# They have eyes only for their friend.
					g.state = Sim.INVESTIGATE
					g.poi = foes[0].pos + way * (0.55 if i == 1 else 1.3) + way.orthogonal() * (0.0 if i == 1 else 0.7)
					if g.pos.distance_to(g.poi) < 0.5:
						g.vel = Vector2.ZERO
						g.stun = 0.1
						g.ang = (foes[0].pos - g.pos).angle()
			_say(4, foes[1], "Reyes? ...REYES!", 2)
			_say(roundi(BAR * 0.95), foes[2], "Lock the lifts! Nobody leaves!", 1)
			if f == 4:
				s._investigate(foes[1], foes[0].pos, true)
				main.sound.at("alert", foes[1].pos, -3.0)
			if f == 26:
				s._investigate(foes[2], foes[0].pos + way * 0.8, true)
		"bull":
			if f < 2:
				main.hud.overlay.says.clear()
			_say(2, foes[0], "Is that a BULL?", 2)
		"deal":
			_say(2, foes[0], "Whatever they're paying you, it's deductible! I'll double it!", 2)
			if f == 2:
				foes[0].state = Sim.FLEE
				foes[0].poi = foes[0].pos + way * 2.2
				foes[0].wait = 20.0
		"spray":
			s.player.mag = maxi(s.player.mag, 4)
	if s and shot != "drop":
		s.radio = 0.0
		main.hud.toast_t = 0.0          # no tips in a trailer
		s.player.safe = 1.0
		for g in foes:
			if g.alive and g.state == Sim.COMBAT:
				g.react = 9.0


func _say(when: int, g: Sim.Guard, line: String, mood: int) -> void:
	if f == when and g.alive:
		main.hud.overlay.says.clear()
		main.hud.overlay.say(g, line, mood)
		main.sound.say(g.type, g.id, g.pos, line, mood)


## The four of them, a bar each, with a change of hair on every beat.
func _dress(bar: int, beat: int) -> void:
	var key := bar * 10 + beat if shot == "cast" else 0
	if done.has(key):
		return
	done[key] = true
	var who := clampi(bar, 0, 3) if shot == "cast" else 3
	var model: String = Wardrobe.PARTNERS[who].model
	var cuts: Array = [[[0, 0], [3, 0], [2, 1], [4, 5]], [[0, 0], [2, 8], [3, 6], [4, 7]], [[0, 0], [1, 0], [2, 0], [4, 7]], [[0, 0], [0, 1], [0, 2], [0, 4]]][who]
	Wardrobe.picked[model] = cuts[beat]
	name_ = Wardrobe.PARTNERS[who].name
	var old: Figure = main.hero
	main.partner = who
	main._dress_hero()
	main.hero.time = old.time
	old.queue_free()
	if beat == 0:
		main.sound.ui("stamp", -2.0)


func _pilot(sim: Sim) -> Dictionary:
	var p := sim.player
	var inp := {"move": Vector2.ZERO, "aim": p.pos + way * 4.0, "fire": false, "fire_held": false, "melee": false, "sneak": false, "roll": false,
		"use": false, "use_held": false, "reload": false, "coin": false, "ads": false, "toss": false, "swap": false, "slot": -1}
	var foe: Sim.Guard = null
	for g in foes:
		if g.alive and g.pos.distance_to(p.pos) < 12.0 and (foe == null or g.pos.distance_to(p.pos) < foe.pos.distance_to(p.pos)):
			foe = g
	var on := func(beat: float) -> bool: return f == roundi(beat * BEAT)
	if foe:
		inp.aim = foe.pos
	match shot:
		"drop":
			var path := sim.level.find_path(p.pos, sim.level.exit)
			var i := 0
			while i < path.size() and p.pos.distance_to(path[i]) < 0.6:
				i += 1
			if f > 14 and i < path.size():
				inp.move = (path[i] - p.pos).normalized()
			inp.aim = p.pos + (inp.move if inp.move != Vector2.ZERO else Vector2.from_angle(p.ang)) * 4.0
		"guns":
			inp.ads = true
			inp.move = way * 0.6
			inp.fire = on.call(1.0) or on.call(2.0) or on.call(3.0) or on.call(4.0) or on.call(4.5) or on.call(5.0)
		"snap":
			inp.move = way if f > -20 and p.lock <= 0.0 else Vector2.ZERO
			inp.melee = foe != null and p.lock <= 0.0 and f >= 6 and foe.pos.distance_to(p.pos) < 1.45
		"choke", "bar":
			inp.sneak = true
			inp.move = way if f > -30 and p.lock <= 0.0 else Vector2.ZERO
			inp.melee = foe != null and p.lock <= 0.0 and f >= 2 and foe.pos.distance_to(p.pos) < 1.45
		"bat":
			inp.move = way if f > -8 else Vector2.ZERO
			inp.fire = foe != null and foe.pos.distance_to(p.pos) < 1.7
		"throw": inp.melee = f == 6
		"window":
			# At a run it is a flying kick, straight through the glass.
			inp.move = way if f > -14 and p.lock <= 0.0 else Vector2.ZERO
			inp.melee = foe != null and p.lock <= 0.0 and foe.pos.distance_to(p.pos) < 1.7
		"roll":
			inp.move = way if f < 50 else Vector2.ZERO
			inp.roll = f == 6
			inp.ads = f > 36
			inp.fire = on.call(2.0) or on.call(2.5) or on.call(3.0)
		"spray":
			inp.ads = true
			inp.fire_held = f >= 4
			inp.fire = f == 4
			inp.move = way.orthogonal() * (0.5 if f % 60 < 30 else -0.5)
		"body": inp.sneak = true
		"bull":
			inp.move = way * 0.9 if f > -10 and f < roundi(BEAT * 1.6) else Vector2.ZERO
			inp.toss = on.call(2.0)
		"deal":
			inp.move = way * 0.42
			inp.ads = f > BAR * 0.6
			inp.fire = f >= roundi(BAR * 1.25) and f % 12 == 0 and foe == foes[0]
	return inp


func _draw_top() -> void:
	var z := board.size
	match shot:
		"cast":
			if f < 0:
				return
			look.sheet(board, 0.40)
			var words := name_.to_upper().split(" ")
			for i in words.size():
				LookNeon.slant(board, Vector2(70, z.y * 0.46 + i * 150), 1.0 + 0.05 * look.beat, -0.20, -0.02)
				look.loud(board, Vector2.ZERO, words[i], 96 if i == 0 else 138, 0.0, i * 0.3)
				LookNeon.off(board)
		"title":
			board.draw_rect(Rect2(Vector2.ZERO, z), Color(LookNeon.DEEP, 0.50))
			var pop := 1.0 + 1.6 * exp(-maxf(f, 0.0) * 0.14)
			for i in 5:
				var y: float = z.y * 0.5 + [-176.0, -160.0, 178.0, 196.0, 210.0][i]
				board.draw_rect(Rect2(0, y, z.x, [10.0, 4.0, 12.0, 6.0, 3.0][i]), look.tone(look.time * 0.12 + i * 0.2))
			LookNeon.slant(board, Vector2(z.x * 0.5, z.y * 0.5 + 62), pop, -0.20, -0.02)
			look.loud(board, Vector2.ZERO, "SILENT PARTNER", 206, 0.5)
			LookNeon.off(board)
			if f > BAR:
				LookNeon.slant(board, Vector2(z.x * 0.5, z.y * 0.5 + 142), 1.0, -0.20, -0.02)
				Look.put(board, look.bold, Vector2.ZERO, "EVERY CONTRACT ENDS THE SAME WAY", 40, LookNeon.SUN, 0.5)
				LookNeon.off(board)
			var out := smoothstep(BAR * 3.2, BAR * 3.95, f)
			board.draw_rect(Rect2(Vector2.ZERO, z), Color(0, 0, 0, out))
