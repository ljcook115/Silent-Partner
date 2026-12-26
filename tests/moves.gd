extends SceneTree
## Film strips of every strike, finisher and bat swing, with an opponent and the ragdoll they become:
##   godot --path . --script tests/moves.gd -- <out dir> <player model> <move,move,...>
const N := 10
const S := 420
var out := ""
var model := ""
var list := PackedStringArray()
var row := 0
var f := 0
var hero: Figure
var foe: Figure
var doll: Ragdoll
var cam := Camera3D.new()
var sheet: Image
var level: Level
var t := 0.0
var col := 0
var close := false
var turn := 0.0               # which way a roll goes
const AT := Vector3(8, 0, 10)


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	model = a[1]
	list = a[2].split(",")
	close = a.size() > 3 and a[3] == "close"
	turn = float(a[4]) if a.size() > 4 else 0.0
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(800, 800)
	var e := WorldEnvironment.new()
	e.environment = Environment.new()
	e.environment.background_mode = Environment.BG_COLOR
	e.environment.background_color = Color("3a3f48")
	e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.environment.ambient_light_color = Color("b4bece")
	e.environment.ambient_light_energy = 0.8
	root.add_child(e)
	for q: Array in [[Vector3(-55, 40, 0), 1.6], [Vector3(-25, 200, 0), 0.8]]:
		var l := DirectionalLight3D.new()
		l.rotation_degrees = q[0]
		l.light_energy = q[1]
		l.shadow_enabled = q[1] > 1.0
		root.add_child(l)
	var fl := MeshInstance3D.new()
	fl.mesh = PlaneMesh.new()
	fl.mesh.size = Vector2(40, 40)
	fl.material_override = Models.plain(Color("565b64"))
	root.add_child(fl)
	fl.position = AT
	root.add_child(cam)
	cam.make_current()
	cam.fov = 30
	level = Level.new()
	level.W = 40
	level.H = 40
	level.type.resize(1600)
	level.type.fill(Level.WALL)
	for z in range(1, 39):
		for x in range(1, 39):
			level.type[z * 40 + x] = Level.FLOOR
	level.door_at.resize(1600)
	level.door_at.fill(-1)
	sheet = Image.create(S * N, S * list.size(), false, Image.FORMAT_RGB8)


func _start() -> void:
	for n: Node in [hero, foe]:
		if n:
			n.free()
	doll = null
	Figure.partner = model
	hero = Figure.new("player")
	foe = Figure.new("guard", 0)
	root.add_child(hero)
	root.add_child(foe)
	var m := list[row]
	var gap: float = Sim.FINISHERS[m].gap if Sim.FINISHERS.has(m) else Sim.SILENT[m].gap if Sim.SILENT.has(m) else 1.05
	hero.position = AT
	foe.position = AT + Vector3(gap, 0, 0)
	hero.want_ready = 1.0
	foe.want_ready = 1.0
	if Sim.FINISHERS.has(m):
		foe.reel_kind = {"roundhouse": "leg", "thrust": "leg", "osoto": "arm", "seoi": "daze", "suplex": "leg"}[m]
		foe.reel_want = 1.0
	for i in 40:
		hero.animate(1.0 / 60.0, Vector2.ZERO, 0.0)
		foe.animate(1.0 / 60.0, Vector2.ZERO, 0.0 if m == "suplex" or Sim.SILENT.has(m) else PI)
	foe.visible = m != "roll"
	if Sim.SILENT.has(m):
		hero.foe = foe
		foe.foe = hero
	t = 0.0
	col = 0


func _process(_dt: float) -> bool:
	if f == 0:
		_start()
	var m := list[row]
	var fin: bool = Sim.FINISHERS.has(m)
	var quiet: bool = Sim.SILENT.has(m)
	var len_: float = Sim.SILENT[m].len if quiet else Sim.ROLL if m == "roll" else Sim.FINISHERS[m].len if fin else Sim.WEAPONS.bat.swing if m == "swing" else Sim.STRIKES[m].len
	var hit: float = Sim.SILENT[m].hit if quiet else 9.0 if m == "roll" else Sim.FINISHERS[m].hit if fin else 0.40 if m == "swing" else Sim.STRIKES[m].hit
	var total := len_ + (0.5 if fin or m == "swing" else 0.3 if quiet else 0.0 if m == "roll" else 0.1)
	var dt := total / (N - 1) / 4.0
	if f % 5 != 4:
		t += dt
		var k := minf(t / len_, 1.0)
		hero.move = m if k < 1.0 and m != "roll" else ""
		if m == "roll":
			hero.roll = maxf(0.001, 1.0 - k)
			hero.roll_dir = Vector2.RIGHT.rotated(turn)
		hero.move_k = k
		hero.animate(dt, Vector2.ZERO, 0.0)
		if doll:
			doll.step(dt)
			foe.follow_doll(dt)
		else:
			if fin:
				foe.carry = {"move": m, "k": k / hit, "by": hero.global_position, "dir": Vector3.RIGHT}
			if quiet:
				foe.move = "got_" + m
				foe.move_k = k
			foe.animate(dt, Vector2.ZERO, 0.0 if m == "suplex" or quiet else PI)
			if k >= hit and (fin or quiet or m == "swing"):
				doll = foe.collapse(level, Vector2.ZERO)
				Moves.launch(doll, m, Vector3.RIGHT)
				foe.snapped = 1.2 if m == "snap" else 0.0
				hero.foe = null
			elif k >= hit and foe.reel_want == 0.0:
				foe.reel_kind = "down" if m == "teep" else "daze"
				foe.reel_want = 1.0
		if close:
			cam.look_at_from_position(AT + (Vector3(2.3, 2.1, 2.9) if m != "roll" else Vector3(0.6, 1.5, 3.8)), AT + Vector3(0.15, 0.95 if m != "roll" else 0.6, 0))
		else:
			cam.look_at_from_position(AT + Vector3(0.35, 2.3, 5.4), AT + Vector3(0.35, 0.95, 0))
	else:
		var img := root.get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		var q := mini(img.get_width(), img.get_height())
		img = img.get_region(Rect2i((img.get_width() - q) / 2, (img.get_height() - q) / 2, q, q))
		img.resize(S, S, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(img, Rect2i(0, 0, S, S), Vector2i(col, row) * S)
		col += 1
	f += 1
	if col >= N:
		row += 1
		f = 0
		if row >= list.size():
			sheet.save_png("%s/moves_%s_%s%s.png" % [out, model, list[0], "_close" if close else ""])
			return true
	return false
