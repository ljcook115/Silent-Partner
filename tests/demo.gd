extends SceneTree
## Runs the real game in a window with a scripted player, saving screenshots and frame timing.
##   godot --path . --script tests/demo.gd -- <out dir> <floor> <mode: sneak|fight|title|menus> <character 0-3> <interface 0-2>

var out := ""
var floor_no := 1
var mode := "fight"
var main: Node
var clock := 0.0
var shot := 0
var next := 1.2
var times: Array[float] = []
var path := PackedVector2Array()
var pi := 0
var re := 0.0
var used := false
var skip := false
var before := ""
var strip: Array[Image] = []
var strip_t := 0.0


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	floor_no = int(a[1])
	mode = a[2]
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1600, 900)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	AudioServer.set_bus_mute(0, true)
	seed(7)
	main = load("res://main.tscn").instantiate()
	main.pilot = _pilot
	root.add_child(main)


func _process(dt: float) -> bool:
	if clock == 0.0:
		seed(7)
		var a := OS.get_cmdline_user_args()
		main.keep = false
		if a.size() > 3:
			main.partner = int(a[3])
			main._choose(0)
		if a.size() > 4 and a[4].is_valid_int():
			main.hud.wear(int(a[4]))
		if mode != "title":
			main._new_run()
			main.floor_no = floor_no
			main.run_seed = 4242
			main._start_floor()
	clock += dt
	if mode.begins_with("reel"):
		return _reel(dt)
	if clock > 1.0 and not skip:
		times.append(dt * 1000.0)
		if dt > 0.04:
			print("hitch %.0f ms at %.1f s: %s broken %d, before %s" % [dt * 1000.0, clock, main.sim.stats, main.sim.level.broken.size(), before])
	skip = false
	if clock > next and shot < 6:
		next += 2.2
		skip = true   # saving the picture is slow, not the game
		root.get_texture().get_image().save_png("%s/%s_f%d_%d.png" % [out, mode, floor_no, shot])
		shot += 1
		if mode == "menus":
			if shot == 1: main._pause(true)
			if shot == 2:
				main._pause(false)
				main.hud.show_clear(1, ["mag", "vest", "shadow"])
			if shot == 3: main.hud.show_dead(1)
			if shot == 4: shot = 6
	if shot >= 6 or clock > 20.0:
		times.sort()
		print("%s floor %d: median %.1f ms, 99th %.1f ms, worst %.1f ms, state %d, stats %s" % [mode, floor_no,
			times[times.size() / 2], times[int(times.size() * 0.99)], times[-1], main.state, main.sim.stats])
		return true
	return false


## Contact sheet of frames cropped around the action: reel_kill, reel_vault, reel_cover, reel_take, reel_run.
func _reel(dt: float) -> bool:
	var s: Sim = main.sim
	if not used:
		used = true
		_stage(s)
	strip_t += dt
	if mode in ["reel_blood", "reel_dry"]:
		if clock > 1.35 and strip.is_empty() or clock > 4.5:
			var img := root.get_texture().get_image()
			strip.append(img)
			var c: Vector2 = main.cam.unproject_position(Vector3(s.player.pos.x, 0.8, s.player.pos.y - 2.6)) * (img.get_width() / root.get_visible_rect().size.x)
			img.get_region(Rect2i(int(c.x) - 600, maxi(0, int(c.y) - 500), 1200, 1000)).save_png("%s/%s_%d.png" % [out, mode, strip.size()])
		return clock > 4.5
	if clock > (1.0 if mode != "reel_run" else 0.6) and strip_t > 0.065 and strip.size() < 12:
		strip_t = 0.0
		var img := root.get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		var c: Vector2 = main.cam.unproject_position(Vector3(s.player.pos.x, 0.8, s.player.pos.y)) * (img.get_width() / root.get_visible_rect().size.x)
		if mode == "reel_kill":
			c = main.cam.unproject_position(Vector3(s.player.pos.x + 3.6, 0.8, s.player.pos.y)) * (img.get_width() / root.get_visible_rect().size.x)
		var r := 480 if main.height < 10.0 else 170
		var cut := img.get_region(Rect2i(clampi(int(c.x) - r, 0, img.get_width() - r * 2), clampi(int(c.y) - r, 0, img.get_height() - r * 2), r * 2, r * 2))
		cut.resize(520, 520, Image.INTERPOLATE_LANCZOS)
		strip.append(cut)
	if strip.size() < 12:
		return false
	var sheet := Image.create(520 * 4, 520 * 3, false, Image.FORMAT_RGB8)
	for i in 12:
		sheet.blit_rect(strip[i], Rect2i(0, 0, 520, 520), Vector2i(i % 4, i / 4) * 520)
	sheet.save_png("%s/%s%s.png" % [out, mode, OS.get_cmdline_user_args()[3] if OS.get_cmdline_user_args().size() > 3 else ""])
	print(mode, " saved")
	return true


## Clear the start of the floor and set up one situation in a lit room.
func _stage(s: Sim) -> void:
	var lamp: Dictionary = s.level.lamps[0]
	for l in s.level.lamps:
		if l.corridor:
			lamp = l
	var at: Vector2 = s.level.center(s.level.nearest_nav(lamp.pos))
	s.player.pos = at
	main.focus = at
	main.hud.visible = false
	var far := OS.get_cmdline_user_args().size() > 4
	main.height = 18.0 if far else 7.5
	main.height_now = main.height
	main.hero.hair.detail(clampf(1.6 / main.height, 0.05, 1.0))
	for n in main.view.get_children():
		if n is MultiMeshInstance3D and n.multimesh.mesh.surface_get_material(0) == Flora.leaf:
			n.visible = false
	for g in s.guards:
		g.pos = Vector2(-50, -50)
		g.held = true
	var g := s.guards[1]
	g.held = false
	g.route = [g.pos]
	g.wait = 99.0
	for z in range(-3, 4):
		for x in range(-3, 14):
			var c := s.level.cell_of(at) + Vector2i(x, z)
			if s.level._inside(c) and mode == "reel_kill" and c.x < s.level.W - 1:
				s.level.type[c.y * s.level.W + c.x] = Level.FLOOR
	match mode:
		"reel_blood", "reel_dry":
			# The best lit spot on the floor with a wall just north of it and room to shoot from the south.
			var lv := s.level
			var best := 1e9
			var want := Level.DRY
			for c in range(lv.W * 8, lv.W * (lv.H - 8)):
				if lv.type[c] != Level.FLOOR or lv.type[c - lv.W * 3] != want:
					continue
				var ok := true
				for k in range(-2, 7):
					for side in [-1, 0, 1]:
						ok = ok and lv.type[c + k * lv.W + side] == Level.FLOOR
				if not ok:
					continue
				var q := lv.center(Vector2i(c % lv.W, c / lv.W))
				for l in lv.lamps:
					var d: float = l.pos.distance_to(q + Vector2(0, 0.5))
					if d < best and lv.los(l.pos, q, Level.SEE_OVER):
						best = d
						at = q
			g.pos = at if mode == "reel_blood" else at + Vector2(0, -2.4)
			g.ang = PI / 2
			g.look = g.ang
			s.player.pos = at + Vector2(0, 2.6)
			main.focus = s.player.pos
		"reel_kill":
			g.pos = at + Vector2(3.0, 0.1)
			g.ang = 0.0
			g.look = 0.0
		"reel_take":
			g.pos = at + Vector2(1.0, 0)
			g.ang = 0.0
			g.look = 0.0
		"reel_vault", "reel_cover":
			var kind := Level.LOW if mode == "reel_vault" else Level.WALL
			for z in range(-3, 1):
				var c := s.level.cell_of(at + Vector2(1.5, 0)) + Vector2i(0, z)
				s.level.type[c.y * s.level.W + c.x] = kind
				var b := MeshInstance3D.new()
				b.mesh = BoxMesh.new()
				b.mesh.size = Vector3(0.5, Level.TOP[kind], 0.5)
				b.material_override = Models.surface(4, Color("5a3420"))
				var q := s.level.center(c)
				b.position = Vector3(q.x, Level.TOP[kind] * 0.5, q.y)
				main.world.add_child(b)


func _pilot(s: Sim) -> Dictionary:
	if mode.begins_with("reel"):
		return _direct(s)
	var inp := {"move": Vector2.ZERO, "aim": s.player.pos + Vector2.RIGHT, "fire": false, "melee": false, "sneak": mode == "sneak",
		"roll": false, "use": false, "use_held": true, "reload": s.player.mag < 2, "coin": false, "ads": false}
	var p := s.player
	if mode == "menus":
		return inp
	p.safe = 1.0
	var goal := s.level.exit
	if s.need_kill and s.target.alive:
		goal = s.target.pos
	re -= 1.0 / 60.0
	if re <= 0.0:
		re = 0.4
		path = s.level.find_path(p.pos, goal)
		pi = 0
	while pi < path.size() and p.pos.distance_to(path[pi]) < 0.3:
		pi += 1
	if pi < path.size():
		inp.move = (path[pi] - p.pos).normalized()
	inp.aim = p.pos + inp.move * 4.0
	for g in s.guards:
		if g.alive and not g.held and g.pos.distance_to(p.pos) < (3.0 if mode == "sneak" else 8.0) and s.level.los(p.pos, g.pos, Level.SEE_OVER):
			inp.aim = g.pos
			inp.ads = mode == "fight"
			inp.fire = mode == "fight" or g.pos.distance_to(p.pos) > 1.4
			inp.melee = g.pos.distance_to(p.pos) < 1.3
	return inp


func _direct(s: Sim) -> Dictionary:
	var inp := {"move": Vector2.ZERO, "aim": s.player.pos + Vector2.RIGHT * 4.0, "fire": false, "melee": false, "sneak": false,
		"roll": false, "use": false, "use_held": false, "reload": false, "coin": false, "ads": false}
	match mode:
		"reel_blood", "reel_dry":
			inp.aim = s.player.pos + Vector2(0, -5)
			inp.ads = true
			inp.fire = clock > 1.05 and s.stats.shots == 0
		"reel_kill":
			inp.ads = true
			inp.fire = clock > 1.05 and s.stats.shots == 0
		"reel_take":
			inp.melee = clock > 1.05 and s.stats.takedowns == 0 and s.player.lock <= 0.0
		"reel_run":
			inp.move = Vector2.RIGHT if clock < 1.05 else Vector2(-1, 0.4).normalized()
			inp.aim = s.player.pos + inp.move * 4.0
		"reel_vault":
			inp.move = Vector2.RIGHT if clock > 0.8 else Vector2.ZERO
			inp.roll = clock > 1.12 and s.player.vault <= 0.0 and s.player.roll_cd < -1.0
		"reel_cover":
			inp.move = Vector2.RIGHT if clock < 1.3 else Vector2.ZERO
			inp.ads = clock > 1.3
			inp.aim = s.player.pos + Vector2(5, 1.5)
	return inp
