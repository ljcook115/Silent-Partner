extends SceneTree
## Blood, acted out in the real game: film strips of each kind of hit, and checks on where it all ends up.
##   godot --path . --script tests/gore.gd -- <out dir> <scene or all> [near | far] [interface 0-2]
## Scenes: head chest leg blunt suplex punch bat beat glass storm

const SCENES := ["head", "chest", "leg", "blunt", "suplex", "punch", "bat", "beat", "glass", "storm"]
## When to take each of the twelve pictures, in seconds after the hit.
const WHEN := [0.02, 0.05, 0.09, 0.14, 0.2, 0.3, 0.45, 0.7, 1.0, 1.6, 2.4, 3.6]

var out := ""
var scene := ""
var queue: Array = []
var far := false
var main: Node
var fails := 0
var clock := -1.2                # seconds of game time after the hit
var shots: Array[Image] = []
var at := Vector2.ZERO
var way := Vector2.UP            # toward the nearest wall
var guard: Sim.Guard
var most := 0
var fed := 0.0
var times: Array[float] = []
var calm: Array[float] = []      # frame times before the hit, to compare with


func check(ok: bool, what: String) -> void:
	print("ok    " if ok else "FAIL  ", what)
	fails += int(not ok)


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	queue = SCENES.duplicate() if a.size() < 2 or a[1] == "all" else Array(a[1].split(","))
	far = a.size() > 2 and a[2] == "far"
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1600, 900)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	AudioServer.set_bus_mute(0, true)
	seed(7)
	main = load("res://main.tscn").instantiate()
	main.keep = false
	main.calls = false
	main.pilot = _pilot
	root.add_child(main)


func _pilot(_s: Sim) -> Dictionary:
	var inp: Dictionary = main.IDLE.duplicate()
	inp.aim = at + way * 4.0
	if scene == "bat" and clock > 0.0:
		inp.fire = fposmod(clock, 0.9) < 0.05
	if scene == "beat" and clock > 1.0:
		inp.aim = at + way * 4.0
	return inp


func _process(dt: float) -> bool:
	if scene == "":
		if queue.is_empty():
			print("gore RESULT: ", "ALL PASS" if fails == 0 else "%d FAILED" % fails)
			quit(int(fails > 0))
			return true
		scene = queue.pop_front()
		_stage()
		return false
	var was := clock
	clock += minf(dt, 0.05) * main.slow
	main.hud.visible = false
	if was < 0.0 and clock >= 0.0:
		_act()
	if clock < 0.0:
		if clock > -0.4:
			calm.append(dt * 1000.0)
		return false
	if clock > 0.1:
		times.append(dt * 1000.0)
	most = maxi(most, main.gore.tally()[2]) if Engine.get_process_frames() % 6 == 0 and scene != "storm" else most   # reading it back holds up the frame
	if scene == "storm" and clock < 3.0 and fed < clock:
		fed += 0.25
		_hit("head" if randf() < 0.5 else "chest", Vector2.from_angle(randf() * TAU), at + Vector2.from_angle(randf() * TAU) * randf() * 1.5)
	if scene == "beat":
		return _beat()
	if shots.size() < WHEN.size() and clock >= WHEN[shots.size()]:
		shots.append(_picture())
		times.pop_back()
	Engine.time_scale = 3.0 if scene == "head" and clock > 4.0 else 1.0   # only waiting for the last of it to settle
	if clock > 13.0 or scene != "head" and clock > 4.0:
		_finish()
	return false


func _picture() -> Image:
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	var c: Vector2 = main.cam.unproject_position(Vector3(at.x + way.x * 2.6, 0.4, at.y + way.y * 2.6)) * (img.get_width() / root.get_visible_rect().size.x)
	var r := 300 if far else 440
	var cut := img.get_region(Rect2i(clampi(int(c.x) - r, 0, img.get_width() - r * 2), clampi(int(c.y) - r, 0, img.get_height() - r * 2), r * 2, r * 2))
	cut.resize(520, 520, Image.INTERPOLATE_LANCZOS)
	return cut


func _sheet(name_: String) -> void:
	var sheet := Image.create(520 * 4, 520 * 3, false, Image.FORMAT_RGB8)
	for i in shots.size():
		sheet.blit_rect(shots[i], Rect2i(0, 0, 520, 520), Vector2i(i % 4, i / 4) * 520)
	sheet.save_png("%s/%s_%s.png" % [out, name_, "far" if far else "near"])


# ------------------------------------------------------------------ scenes

## A fresh floor with everybody sent away, and one guard between the player and a wall in good light.
func _stage() -> void:
	main.partner = 3 if scene == "bat" else 0
	main.perks = {}
	main.floor_no = 1
	main.run_seed = 4242
	main._start_floor()
	main.rise = 1.0
	var s: Sim = main.sim
	var lv := s.level
	var best := 1e9
	for c in range(lv.W * 8, lv.W * (lv.H - 9)):
		if not lv.type[c - lv.W * 3] in [Level.DRY, Level.WALL] or lv.door_at[c - lv.W * 3] >= 0:
			continue
		var ok := true
		for z in range(-2, 7):
			for x in range(-3, 4):
				ok = ok and lv.type[c + z * lv.W + x] == Level.FLOOR
		if not ok:
			continue
		var q := lv.center(Vector2i(c % lv.W, c / lv.W))
		for l in lv.lamps:
			var d: float = l.pos.distance_to(q + Vector2(0, 0.8)) - l.energy * 6.0 - (l.color.r - l.color.b) * 4.0
			if d < best and lv.los(l.pos, q, Level.SEE_OVER):
				best = d
				at = q + Vector2(0, 2.4)
	s.player.pos = at
	main.focus = at + way * 2.0
	main.height = 18.0 if far else 8.0
	main.height_now = main.height
	for g in s.guards:
		g.pos = Vector2(-50, -50)
		g.held = true
	guard = s.guards[1]
	guard.held = false
	guard.pos = at + way * (1.0 if scene in ["bat", "punch"] else 2.0)
	guard.ang = way.angle() + PI
	guard.look = guard.ang
	guard.route = [guard.pos]
	guard.wait = 99.0
	guard.stun = 99.0
	clock = -0.5
	fed = 0.0
	most = 0
	shots.clear()
	times.clear()
	calm.clear()


func _hit(part: String, dir := Vector2.ZERO, from := Vector2.INF) -> void:
	main.gore.shot(Vector3(guard.pos.x if from == Vector2.INF else from.x, 1.3, guard.pos.y if from == Vector2.INF else from.y), Vector3(dir.x, 0, dir.y), part)


func _act() -> void:
	var s: Sim = main.sim
	match scene:
		"head": s._kill(guard, "head", way, "head", guard.pos, 15.0)
		"beat":
			for i in 5:
				_hit(["head", "chest"][i % 2], Vector2.from_angle(i * 1.9), at + Vector2(i - 2, -1.2 - (i % 2) * 1.5))
			main.gore.pool(at + Vector2(-1.2, -1.6), 0.75)
			main.gore.pool(at + Vector2(1.3, -2.2), 0.6)
			guard.pos = Vector2(-50, -50)
		"chest": s._kill(guard, "shot", way.rotated(0.25), "chest", guard.pos, 15.0)
		"blunt": s._kill(guard, "blunt", way.rotated(-0.7), "head", guard.pos, 14.0)
		"suplex": s._kill(guard, "finisher", way, "neck", guard.pos, 5.0, "suplex")
		"leg":
			s.events.append({"t": "wound", "pos": guard.pos, "id": guard.id, "part": "leg", "dir": way, "at": guard.pos + Vector2(0.1, 0)})
			s._reel(guard, "leg", way, 2.6, 1.8)
		"punch": s.events.append({"t": "blow", "pos": guard.pos, "id": guard.id, "move": "elbow", "dir": way.rotated(1.0), "hard": true})
		"glass":
			# Both faces of a real pane, then break it.
			for i in s.level.W * s.level.H:
				if s.level.type[i] == Level.GLASS:
					var c := Vector2i(i % s.level.W, i / s.level.W)
					var q := s.level.center(c)
					for n: Vector2 in [Vector2.LEFT, Vector2.UP]:
						if s.level.type[s.level.idx(q - n * 0.5)] == Level.FLOOR and s.level.type[s.level.idx(q + n * 0.5)] == Level.FLOOR:
							set_meta("pane", [c, n])
			if has_meta("pane"):
				var q: Vector2 = s.level.center(get_meta("pane")[0]) + get_meta("pane")[1] * 1.0
				_hit("head", -get_meta("pane")[1], q)


## The same blood through a beat, then how much brighter it is on the kick than just before the next one.
func _beat() -> bool:
	Engine.time_scale = 3.0 if clock < 5.0 else 1.0
	if clock < 5.5:
		return false
	main.sound.mode = "combat"
	var b: float = main.gore.beat          # what the picture on screen was drawn with
	var want: float = [0.95, 0.8, 0.6, 0.4, 0.2, 0.03][shots.size() % 6]
	if absf(b - want) > 0.05:
		return false
	shots.append(_picture())
	if shots.size() < 12:
		return false
	_sheet("beat")
	var lit := [0.0, 0.0]
	for y in range(0, 520, 2):
		for x in range(0, 520, 2):
			var off := shots[5].get_pixel(x, y)
			if off.r > off.g * 1.8 and off.r > 0.08:
				lit[0] += shots[0].get_pixel(x, y).get_luminance()
				lit[1] += off.get_luminance()
	check(lit[0] > lit[1] * 1.4, "blood is %.2f times brighter on the kick" % (lit[0] / maxf(lit[1], 0.001)))
	scene = ""
	return false


# ------------------------------------------------------------------ checks

## Every stain the graphics card laid down: [position, normal, kind, door leaf].
func _stains() -> Array:
	var got := []
	var b := RenderingServer.multimesh_get_buffer_rd_rid(main.gore.stains.get_rid())
	var f: PackedFloat32Array = main.gore.rd.buffer_get_data(b).to_float32_array()
	for i in mini(main.gore.tally()[0], Gore.MAX_STAINS):
		var k := i * 16
		var n := Vector3(f[k + 1], f[k + 5], f[k + 9])
		if n.length() > 0.5:
			got.append([Vector3(f[k + 3], f[k + 7], f[k + 11]), n, int(f[k + 14]) % 16, int(f[k + 14]) / 16])
	return got


func _finish() -> void:
	_sheet(scene)
	var lv: Level = main.sim.level
	var all := _stains()
	var loose := 0
	var where := ""
	var kinds := {}
	for s: Array in all:
		kinds[s[2]] = kinds.get(s[2], 0) + 1
		var p: Vector3 = s[0] - s[1] * 0.06
		var q := Vector2(p.x, p.z)
		if not lv.contains(q):
			loose += 1
			continue
		var t := lv.type[lv.idx(q)]
		var top: float = Level.TOP[t]
		if lv.door_at[lv.idx(q)] >= 0 and (s[0].y > 0.1 or s[1].y < 0.5):
			top = 2.1
		elif t == Level.WINDOW and not lv.broken.has(lv.idx(q)):
			top = 2.4
		var bad: bool = s[0].y > top
		if s[1].y > 0.5:
			# A thin wall doesn't fill its cell: there is floor along the foot of it.
			var off := q - lv.center(lv.cell_of(q))
			bad = absf(s[0].y - top) > 0.03 and not (t == Level.WINDOW and absf(s[0].y - 0.4) < 0.03) and not (s[0].y < 0.02 and maxf(absf(off.x), absf(off.y)) > 0.13)
		loose += int(bad)
		if bad:
			where = "kind %d at %s, facing %s, top %.2f" % [s[2], s[0], s[1], top]
	times.sort()
	calm.sort()
	var t := main.gore.tally() as PackedInt32Array
	print("%s: %d stains %s, %d splashes, up to %d in the air, median %.1f ms (%.1f before the hit), 99th %.1f ms" % [scene, t[0], kinds, t[1], most, times[times.size() / 2], calm[calm.size() / 2], times[int(times.size() * 0.99)]])
	check(t[0] > (20 if scene in ["punch", "bat"] else 60), "%s: it leaves blood" % scene)
	check(loose == 0, "%s: every stain is on something solid (%d are not) %s" % [scene, loose, where])
	if scene == "head":
		check(t[2] == 0, "head: nothing is left hanging in the air (%d)" % t[2])
		if t[2] > 0:
			var b: PackedByteArray = main.gore.rd.buffer_get_data(main.gore.bufs[0])
			var f := b.to_float32_array()
			var shown := 0
			for i in f.size() / 16:
				if f[i * 16 + 3] > 0.0 and shown < 6:
					shown += 1
					print("  slot %d at %s size %.3f, going %s for %.2f s, running %d" % [i, Vector3(f[i * 16], f[i * 16 + 1], f[i * 16 + 2]), f[i * 16 + 3],
						Vector3(f[i * 16 + 4], f[i * 16 + 5], f[i * 16 + 6]), f[i * 16 + 7], b.decode_s32(i * 64 + 36)])
		check(kinds.get(Gore.RUN, 0) > 0, "head: some of it runs down the wall")
	if scene == "glass":
		if has_meta("pane"):
			var c: Vector2i = get_meta("pane")[0]
			var on := func() -> int: return _stains().filter(func(s: Array) -> bool: return s[1].y < 0.5 and lv.cell_of(Vector2(s[0].x - s[1].x * 0.06, s[0].z - s[1].z * 0.06)) == c).size()
			var before: int = on.call()
			main.gore.broke(lv.shatter(c))
			check(before > 0 and on.call() == 0, "glass: the blood on a pane goes with it (%d before, %d after)" % [before, on.call()])
		else:
			print("no glass on this floor")
	scene = ""
