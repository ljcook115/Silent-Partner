extends SceneTree
## Bullet holes and the laser sight.
##   godot --path . --script tests/wounds.gd -- <out dir> holes     shoots every kind of guard everywhere, in every pose
##   godot --path . --script tests/wounds.gd -- <out dir> laser     follows the beam while you aim, run, turn and reload
var out := ""
var mode := "holes"
var fails := 0
var clock := 0.0
var figs: Array[Figure] = []
var cam := Camera3D.new()
var main: Node
var stage := 0
var worst := 0.0
var off := 0.0
var seen := 0
var frame := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("FAIL  ", what)


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	mode = a[1]
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1500, 860)
	AudioServer.set_bus_mute(0, true)
	seed(11)
	if mode == "laser":
		main = load("res://main.tscn").instantiate()
		main.keep = false
		main.calls = false
		main.pilot = _pilot
		root.add_child(main)
		return
	var e := WorldEnvironment.new()
	e.environment = Environment.new()
	e.environment.background_mode = Environment.BG_COLOR
	e.environment.background_color = Color("2b2f35")
	e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.environment.ambient_light_color = Color("a8b4c4")
	e.environment.ambient_light_energy = 0.7
	root.add_child(e)
	for q: Array in [[Vector3(-35, 60, 0), 1.6], [Vector3(-25, -60, 0), 0.8]]:
		var l := DirectionalLight3D.new()
		l.rotation_degrees = q[0]
		l.light_energy = q[1]
		root.add_child(l)
	root.add_child(cam)
	cam.make_current()
	cam.fov = 26
	cam.look_at_from_position(Vector3(5.6, 1.5, 0.6), Vector3(0, 1.02, 0))
	var who := [["guard", 0], ["guard", 1], ["guard", 2], ["heavy", 0], ["elite", 0], ["target", 0]]
	for i in who.size():
		var f := Figure.new(who[i][0], who[i][1])
		root.add_child(f)
		f.position = Vector3(0, 0, (i - 2.5) * 0.72)
		figs.append(f)


func _holes(dt: float) -> bool:
	for i in figs.size():
		var f := figs[i]
		f.want_ready = [0.0, 1.0, 0.7][stage % 3]
		f.crouch = stage == 1
		f.animate(dt, Vector2.ZERO, 0.0)
	if clock < 0.5 + stage * 0.6:
		return false
	if stage < 3:
		var ms := 0.0
		var n := 0
		for f in figs:
			for part: String in ["head", "chest", "arm", "leg"]:
				var from: Vector2 = Vector2.from_angle(PI + randf_range(-0.5, 0.5))      # the shot comes from in front of them
				var at: Vector2 = Vector2(f.position.x, f.position.z) + Vector2(-from.y, from.x) * {"head": 0.03, "chest": -0.08, "arm": 0.24, "leg": 0.12}[part]
				var t := Time.get_ticks_usec()
				var before := f.holes.size()
				var p := Wounds.shoot(f, part, at, from, 1.0, false)
				ms += (Time.get_ticks_usec() - t) / 1000.0
				n += 1
				check(f.holes.size() == before + 1 or before >= Wounds.MOST, "%s: a shot to the %s leaves a hole in pose %d" % [f.model, part, stage])
				var mid: Vector3 = f.global_position + (f.pos[Figure.HEAD] + f.rot[Figure.HEAD] * Vector3(0, 0.09, 0) if part == "head" else f.pos[Figure.CHEST])
				var near := 9.0
				if part in ["head", "chest"]:
					near = p.distance_to(mid)
				else:
					for g: Array in Wounds.PARTS[part]:
						var a: Vector3 = f.global_position + f.pos[g[0]]
						var b: Vector3 = f.global_position + f.pos[Wounds.NEXT[g[0]]]
						near = minf(near, Geometry3D.get_closest_point_to_segment(p, a, b).distance_to(p))
				check(near < {"head": 0.20, "chest": 0.32, "arm": 0.11, "leg": 0.14}[part], "%s: the hole is on the %s (%.2f m off) in pose %d" % [f.model, part, near, stage])
		print("pose %d: %.2f ms a hole" % [stage, ms / n])
		check(stage == 0 or ms / n < 6.0, "a hole is quick to make")
	if stage == 5:
		root.get_texture().get_image().save_png(out + "/holes.png")
		cam.fov = 9
		cam.look_at_from_position(Vector3(5.6, 1.7, -1.6), Vector3(0, 1.28, -1.45))
	if stage == 6:
		root.get_texture().get_image().save_png(out + "/holes_close.png")
		return true
	stage += 1
	return false


func _pilot(s: Sim) -> Dictionary:
	var inp: Dictionary = main.IDLE.duplicate()
	s.player.safe = 1.0
	inp.aim = s.player.pos + Vector2.from_angle(0.4 + clock * 1.1) * 5.0
	inp.ads = clock > 1.5 and clock < 3.0
	inp.move = Vector2.from_angle(clock) if clock > 3.0 and clock < 4.2 else Vector2.ZERO
	inp.sneak = clock > 4.2 and clock < 5.0
	inp.fire = clock > 5.0 and clock < 6.0
	inp.reload = clock > 6.0
	s.player.reserve = 20
	return inp


func _beam() -> bool:
	if frame == 1:
		main.partner = 0
		main._choose(0)
		main._new_run()
		main.perks = {"laser": 1}
		main._start_floor()
		main.hud.visible = false
		main.height = 8.0
		main.height_now = 8.0
		for g in main.sim.guards:
			g.held = true
			g.pos = Vector2(-50, -50)
	if clock > 1.0 and main.beam and main.beam.visible:
		seen += 1
		var g: Transform3D = main.hero.gun.global_transform.orthonormalized()
		var ray: Vector3 = main.beam.global_transform.basis.x.normalized()
		worst = maxf(worst, rad_to_deg(g.basis.x.angle_to(ray)))
		var start: Vector3 = main.beam.global_position - main.beam.global_transform.basis.x * 0.5
		var tip: Vector3 = main.hero.muzzle()
		off = maxf(off, (tip - start - ray * (tip - start).dot(ray)).length())
	for q: Array in [[0, 1.3, "low"], [1, 2.6, "aimed"], [2, 3.7, "running"], [3, 5.6, "firing"]]:
		if stage == q[0] and clock > q[1]:
			root.get_texture().get_image().save_png("%s/laser_%s.png" % [out, q[2]])
			stage += 1
	if clock > 7.0:
		print("beam seen on %d frames, at most %.3f degrees off the barrel and %.3f m from its line" % [seen, worst, off])
		check(seen > 100, "the beam shows")
		check(worst < 0.1, "the beam is parallel to the barrel")
		check(off < 0.07, "and runs right under it")
		return true
	return false


func _process(dt: float) -> bool:
	clock += dt
	frame += 1
	var done := _beam() if mode == "laser" else _holes(dt)
	if done:
		print(mode, " RESULT: ", "ALL PASS" if fails == 0 else "%d FAILED" % fails)
	return done
