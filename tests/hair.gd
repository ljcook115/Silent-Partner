extends SceneTree
## Watches a character's head from the game's own camera, frame by frame, for flashes: one broken pixel in a hair
## shader turns into a white flare through the glow.
##   godot --path . --script tests/hair.gd -- <out dir> <character 0-3> [still | turn | walk] [camera height] [seconds]
const JUMP := 0.30                # the most brightness may change from one frame to the next, out of 1
var a: PackedStringArray
var main: Node
var clock := 0.0
var bright := PackedFloat32Array()
var crops: Array[Image] = []


func _arg(i: int, usual: String) -> String:
	return a[i] if a.size() > i else usual


func _initialize() -> void:
	a = OS.get_cmdline_user_args()
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1600, 900)
	AudioServer.set_bus_mute(0, true)
	seed(7)
	main = load("res://main.tscn").instantiate()
	main.pilot = _pilot
	main.keep = false
	root.add_child(main)


func _pilot(s: Sim) -> Dictionary:
	var inp: Dictionary = main.IDLE.duplicate()
	var how := _arg(2, "turn")
	s.player.safe = 1.0
	inp.aim = s.player.pos + Vector2.from_angle(0.6 if how == "still" else clock * 1.3) * 4.0
	if how == "walk":
		inp.move = Vector2.from_angle(sin(clock * 1.7) * 3.0)
	return inp


func _process(dt: float) -> bool:
	if clock == 0.0:
		main.partner = int(_arg(1, "0"))
		main.height = float(_arg(3, "12.7"))
		main.height_now = main.height
		main.floor_no = 3
		main.run_seed = 4242
		main._start_floor()
		main.hud.visible = false       # the floor's title card would pass over the head and look like a flash
		# The brightest glow and bounced light in the lighting window, where a bad pixel shows most.
		main.lighting.use("Neon")
		for g in main.sim.guards:
			g.pos = Vector2(-50, -50)
			g.held = true
	clock += dt
	if clock < 1.2:
		return false
	if clock > 1.2 + float(_arg(4, "6")):
		return _report()
	var h: Figure = main.hero
	var img := root.get_texture().get_image()
	var c: Vector2 = main.cam.unproject_position(h.global_position + h.pos[Figure.HEAD] + Vector3(0, 0.10, 0)) * (img.get_width() / root.get_visible_rect().size.x)
	var at := Rect2i(int(c.x) - 32, int(c.y) - 32, 64, 64)
	if not Rect2i(Vector2i.ZERO, img.get_size()).encloses(at):
		return false
	var cut := img.get_region(at)
	cut.convert(Image.FORMAT_RGB8)
	crops.append(cut)
	var sum := 0.0
	var n := 0
	for y in range(18, 46, 2):
		for x in range(18, 46, 2):
			if Vector2(x - 32, y - 32).length() < 14.0:
				sum += cut.get_pixel(x, y).get_luminance()
				n += 1
	bright.append(sum / n)
	return false


func _report() -> bool:
	var worst := 0.0
	var when := 0
	for i in range(1, bright.size()):
		if absf(bright[i] - bright[i - 1]) > worst:
			worst = absf(bright[i] - bright[i - 1])
			when = i
	var ok := worst < JUMP and bright.size() > 60
	var sheet := Image.create(12 * 128, 4 * 128, false, Image.FORMAT_RGB8)
	var from := clampi(when - 6, 0, maxi(0, crops.size() - 48))
	for i in mini(48, crops.size() - from):
		var q := crops[from + i].duplicate() as Image
		q.resize(128, 128, Image.INTERPOLATE_NEAREST)
		sheet.blit_rect(q, Rect2i(0, 0, 128, 128), Vector2i(i % 12, i / 12) * 128)
	sheet.save_png("%s/hair_%s_%s.png" % [a[0], _arg(1, "0"), _arg(2, "turn")])
	print("character %s, %s: %d frames, biggest jump %.3f" % [_arg(1, "0"), _arg(2, "turn"), bright.size(), worst])
	print("hair RESULT: ", "ALL PASS" if ok else "FAILED, it flashes")
	return true
