extends SceneTree
## Pictures of walls coming apart and of the lifts, from the game itself:
##   godot --path . --script tests/wreck.gd -- <out dir> <wall|side|lift|title|call|cost> [gun] [camera height] [partner 0-3]
var out := ""
var mode := "wall"
var gun := "ak"
var tall := 9.0
var main: Node
var clock := 0.0
var shot := 0
var stage := 0
var at := Vector2.ZERO
var face := Vector2.UP
var gap := -1.0
var times: Array[float] = []


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	mode = a[1]
	gun = a[2] if a.size() > 2 else "ak"
	tall = float(a[3]) if a.size() > 3 else 9.0
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1600, 900)
	AudioServer.set_bus_mute(0, true)
	seed(7)
	main = load("res://main.tscn").instantiate()
	main.pilot = _pilot
	main.keep = false
	main.calls = false
	root.add_child(main)


func _snap(what: String) -> void:
	root.get_texture().get_image().save_png("%s/%s_%s_%d_%s.png" % [out, mode, gun, shot, what])
	shot += 1


## The best lit drywall with room to stand in front of it. Facing the camera, or running up the screen for "side".
func _find(lv: Level) -> void:
	var best := 1e9
	var d := Vector2i(0, -1) if mode in ["wall", "cost"] else Vector2i(1, 0)
	for z in range(6, lv.H - 6):
		for x in range(6, lv.W - 6):
			var c := Vector2i(x, z)
			if not lv.breakable(c + d * 3):
				continue
			var ok := true
			for k in range(-3, 3):
				for s in [-2, -1, 0, 1, 2]:
					ok = ok and lv.type[lv._ci(c + d * k + Vector2i(d.y, d.x) * s)] == Level.FLOOR
			for s in [-2, -1, 1, 2]:
				ok = ok and lv.breakable(c + d * 3 + Vector2i(d.y, d.x) * s)
			for k in [4, 5]:
				ok = ok and lv.type[lv._ci(c + d * k)] == Level.FLOOR
			if not ok:
				continue
			for l in lv.lamps:
				var far: float = l.pos.distance_to(lv.center(c + d * 2))
				if far < best and lv.los(l.pos, lv.center(c), Level.SEE_OVER):
					best = far
					at = lv.center(c)
					face = Vector2(d)


func _process(dt: float) -> bool:
	if clock == 0.0:
		main.partner = int(OS.get_cmdline_user_args()[4]) if OS.get_cmdline_user_args().size() > 4 else 0
		main.height = tall
		main.height_now = tall
		main._choose(0)
		if mode == "call":
			main.pilot = Callable()
			main.calls = true
		if mode != "title":
			main._new_run()
			main.floor_no = 3
			main.run_seed = 4242
			main._start_floor()
			main.hud.visible = mode == "call"
			var s: Sim = main.sim
			for g in s.guards:
				g.pos = Vector2(-50, -50)
				g.held = true
			if mode in ["wall", "side", "cost"]:
				_find(s.level)
				while at == Vector2.ZERO and main.run_seed < 4262:
					main.run_seed += 1
					main._start_floor()
					s = main.sim
					for g in s.guards:
						g.pos = Vector2(-50, -50)
						g.held = true
					_find(s.level)
				s.player.pos = at
				main.focus = at + face
				s.player.slots[0] = Sim.Arm.make(gun, 999, 999)
	clock += dt
	if clock > 1.2:
		times.append(dt)
	if mode == "cost":
		return _cost(dt)
	match mode:
		"title":
			if clock > 1.5:
				_snap("title")
				return true
		"call":
			if stage < 5 and clock > [1.6, 1.75, 1.95, 2.3, 3.2][stage]:
				_snap(["phone", "ring_off", "rise", "over", "out"][stage])
				stage += 1
				if stage == 1:
					main.pilot = _pilot
					main._hang_up()
			return stage >= 5
		"lift":
			return _lift()
		_:
			return _wall()
	return false


func _wall() -> bool:
	var s: Sim = main.sim
	if stage == 0 and clock > 1.0:
		_snap("whole")
		stage = 1
	elif stage == 1 and clock > 1.5:
		_snap("hurt")
		stage = 2
	elif stage == 2 and not s.level.gaps.is_empty():
		_snap("falling")
		gap = clock
		stage = 3
	elif stage == 3 and clock > gap + 0.18:
		_snap("dust")
		stage = 4
	elif stage == 4 and clock > gap + 3.0:
		_snap("open")
		stage = 5
	elif stage == 5 and clock > gap + 4.6:
		_snap("through")
		times.sort()
		print("%s %s: median %.1f ms, worst %.1f ms, %d shots" % [mode, gun, times[times.size() / 2] * 1000.0, times[-1] * 1000.0, s.stats.shots])
		return true
	return clock > 20.0


func _lift() -> bool:
	var s: Sim = main.sim
	var when := [0.12, 0.62, 1.6, 2.4, 3.1, 4.4, 5.05, 5.6]
	var what := ["shut", "opening", "out", "exit_shut", "exit_opening", "exit_open", "closing", "gone"]
	if stage == 3 and clock > 1.7 and s.player.pos.distance_to(s.level.exit) > 4.0:
		s.player.pos = s.level.exit + Vector2(s.level.lifts[1].out) * 2.4
		main.focus = s.player.pos
		s.need_kill = true
	if clock > 2.8:
		s.need_kill = false
		s.need_intel = false
	if stage < when.size() and clock > when[stage]:
		_snap(what[stage])
		stage += 1
	return stage >= when.size()


func _pilot(s: Sim) -> Dictionary:
	var inp: Dictionary = main.IDLE.duplicate()
	s.player.safe = 1.0
	if mode == "lift":
		var l: Dictionary = s.level.lifts[0 if clock < 1.7 else 1]
		inp.aim = s.player.pos + Vector2(l.out) * 4.0 * (1.0 if clock < 3.4 else -1.0)
		inp.move = Vector2(l.out) if clock < 1.5 and clock > 0.9 else -Vector2(l.out) if clock > 3.5 else Vector2.ZERO
		return inp
	var step := face * 4.0
	inp.aim = s.player.pos + step + Vector2(-face.y, face.x) * sin(clock * 5.0) * 0.22
	inp.ads = stage < 4
	inp.fire_held = stage in [1, 2] and mode != "cost"
	inp.fire = stage in [1, 2] and fmod(clock, 0.3) < 0.03
	if stage == 5:
		inp.move = face
	return inp


## Brings a wall down every half second, takes no pictures, and reports the slowest frame after each.
var slow: Array[float] = []
var quiet: Array[float] = []
var last := -1.0


func _cost(dt: float) -> bool:
	var s: Sim = main.sim
	if clock < 1.5:
		return false
	if last < 0.0 or clock > last + 0.5:
		if slow.size() >= 12:
			quiet.sort()
			print("walls coming down: slowest frame after each ", slow.map(func(t: float) -> String: return "%.0f" % (t * 1000.0)), " ms, usually %.0f ms" % (quiet[quiet.size() / 2] * 1000.0))
			return true
		last = clock
		slow.append(0.0)
		var here := s.level.cell_of(s.player.pos)
		var best := Vector2i(-1, -1)
		for z in range(here.y - 16, here.y + 17):
			for x in range(here.x - 16, here.x + 17):
				var c := Vector2i(x, z)
				if s.level.breakable(c) and (best.x < 0 or Vector2(c - here).length() < Vector2(best - here).length()):
					best = c
		if best.x >= 0:
			s.burst(best, face)
	elif clock > last + 0.3:
		quiet.append(dt)
	slow[-1] = maxf(slow[-1], dt)
	return false
