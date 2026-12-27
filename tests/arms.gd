extends SceneTree
## Checks that arms and hands stay outside the body, using the real skinned mesh, and draws every pose.
##   godot --path . --script tests/arms.gd -- <out dir> <model> [sheet] [gun=<weapon>]
## From each point on the forearms and hands a ray goes straight out from the spine. If it meets the front
## of the torso first, that point is under the clothes, by the length of the ray.

const POSES := ["relaxed", "walk", "run", "ready", "aim", "aim_walk", "crouch", "crouch_aim", "crouch_run", "tuck", "reload", "choke", "snap", "bar", "got_choke", "roll", "vault", "drag", "held", "cower", "turn"]
const LIMIT := 0.012              # cloth and skin give a little where an arm rests on them

var out := ""
var model := ""
var fig: Figure
var cam := Camera3D.new()
var arm_v := PackedInt32Array()
var torso := PackedInt32Array()
var verts: Array[PackedVector3Array] = []
var bones: Array[PackedInt32Array] = []
var weights: Array[PackedFloat32Array] = []
var arm_s := PackedInt32Array()
var torso_s := PackedInt32Array()
var pose := 0
var t := 0.0
var worst := {}
var sheet: Image
var draw := false
var gun := ""
var next := 0.0
var shots := 0


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	model = a[1]
	draw = a.has("sheet")
	for x in a:
		if x.begins_with("gun="):
			gun = x.trim_prefix("gun=")
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(900, 900)
	var e := WorldEnvironment.new()
	e.environment = Environment.new()
	e.environment.background_mode = Environment.BG_COLOR
	e.environment.background_color = Color("2b2f36")
	e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.environment.ambient_light_color = Color("a8b4c8")
	e.environment.ambient_light_energy = 0.9
	root.add_child(e)
	for q: Array in [[Vector3(2.2, 3.0, 1.9), 6.0], [Vector3(-2.0, 2.6, -1.6), 5.0]]:
		var l := SpotLight3D.new()
		l.light_energy = q[1]
		l.spot_range = 9.0
		l.spot_angle = 50.0
		root.add_child(l)
		l.look_at_from_position(q[0], Vector3(0, 1.1, 0))
	root.add_child(cam)
	cam.make_current()
	if draw:
		sheet = Image.create(300 * 9, 300 * 4, false, Image.FORMAT_RGB8)
	_next()


func _next() -> void:
	# Only players dodge and take people down.
	while POSES[pose] in ["roll", "choke", "snap", "bar"] and not model.begins_with("player_"):
		pose += 1
	if fig:
		fig.free()
	if model.begins_with("player_"):
		Figure.partner = model
		fig = Figure.new("player")
	else:
		var p := model.split(":")
		fig = Figure.new(p[0], int(p[1]))
	root.add_child(fig)
	fig.hair.visible = draw
	if gun != "":
		fig.wield(gun)
	if verts.is_empty():
		_read()
	t = 0.0
	next = 0.5
	shots = 0
	worst[POSES[pose]] = [0.0, "", 0]


func _read() -> void:
	var mesh := fig.body.mesh as ArrayMesh
	for s in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(s)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var b: PackedInt32Array = arr[Mesh.ARRAY_BONES]
		var w: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
		verts.append(v)
		bones.append(b)
		weights.append(w)
		var part := PackedByteArray()
		part.resize(v.size())
		for i in v.size():
			var top := 0
			for k in 4:
				if w[i * 4 + k] > w[i * 4 + top]:
					top = k
			var bone := b[i * 4 + top]
			if bone in [Figure.R_FORE, Figure.L_FORE, Figure.R_TWIST, Figure.L_TWIST, Figure.R_HAND, Figure.L_HAND] or bone >= Figure.FING:
				part[i] = 1
				if i % 9 == 0:
					arm_v.append(i)
					arm_s.append(s)
			elif bone in [Figure.HIPS, Figure.SPINE, Figure.CHEST]:
				part[i] = 2
		var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		for i in range(0, ix.size(), 3):
			if part[ix[i]] == 2 and part[ix[i + 1]] == 2 and part[ix[i + 2]] == 2:
				for k in 3:
					torso.append(ix[i + k])
					torso_s.append(s)


func _skin(s: int, i: int) -> Vector3:
	var p := Vector3.ZERO
	for k in 4:
		var w := weights[s][i * 4 + k]
		if w > 0.0:
			var b := bones[s][i * 4 + k]
			p += (fig.pos[b] + fig.rot[b] * (verts[s][i] - fig.joints[b])) * w
	return p


func _measure() -> void:
	var faces := PackedVector3Array()
	faces.resize(torso.size())
	for i in torso.size():
		faces[i] = _skin(torso_s[i], torso[i])
	var tm := TriangleMesh.new()
	tm.create_from_faces(faces)
	var a := fig.pos[Figure.HIPS]
	var b := fig.pos[Figure.NECK]
	var axis := (b - a).normalized()
	var w: Array = worst[POSES[pose]]
	var deep := 0
	for i in arm_v.size():
		var p := _skin(arm_s[i], arm_v[i])
		var h := (p - a).dot(axis)
		if h < -0.05 or h > a.distance_to(b):
			continue
		var core := a + axis * h
		var dir := (p - core).normalized()
		var hit := tm.intersect_ray(p, dir)
		if hit.is_empty():
			continue
		var d: float = p.distance_to(hit.position)
		if d > 0.4:
			continue
		if d > LIMIT:
			deep += 1
		if d > w[0]:
			w[0] = d
			var bn := bones[arm_s[i]][arm_v[i] * 4]
			w[1] = "%s %s" % ["right" if bn in [Figure.R_FORE, Figure.R_TWIST, Figure.R_HAND] or bn >= Figure.FING and bn < Figure.FING + 15 else "left", "hand" if bn in [Figure.R_HAND, Figure.L_HAND] or bn >= Figure.FING else "forearm"]
	w[2] = maxi(w[2], deep)


func _process(dt: float) -> bool:
	dt = 1.0 / 60.0
	var n: int = 1 if draw else 6
	for i in n:
		t += dt
		_act(dt)
	if t >= next:
		next += 0.31 if not draw else 10.0
		_measure()
		shots += 1
	if draw:
		# Front on the first frame, from above on the second.
		if shots == 1:
			cam.fov = 19
			cam.look_at_from_position(fig.position + Vector3(3.6, 2.5, 1.7), fig.position + Vector3(0.1, 1.05, 0))
			shots = 2
		elif shots >= 2:
			shots += 1
			if shots in [5, 8]:
				var img := root.get_texture().get_image()
				img.convert(Image.FORMAT_RGB8)
				img.resize(300, 300, Image.INTERPOLATE_LANCZOS)
				var row := pose / 9
				sheet.blit_rect(img, Rect2i(0, 0, 300, 300), Vector2i(pose % 9, row * 2 + (0 if shots == 5 else 1)) * 300)
				cam.fov = 14
				cam.look_at_from_position(fig.position + Vector3(0.9, 5.2, 0.2), fig.position + Vector3(0.15, 1.0, 0))
	if (shots >= 9 if draw else shots >= 6):
		pose += 1
		if pose >= POSES.size():
			return _done()
		_next()
	return false


func _act(dt: float) -> void:
	var p: String = POSES[pose]
	var v := Vector2.ZERO
	var face := 0.0
	fig.want_ready = 1.0 if p in ["ready", "aim", "aim_walk", "crouch_aim", "tuck", "reload", "turn"] else 0.0
	fig.want_ads = 1.0 if p in ["aim", "aim_walk", "crouch_aim"] else 0.0
	fig.crouch = p.begins_with("crouch")
	fig.tuck = 1.0 if p == "tuck" else 0.0
	fig.dragging = p == "drag"
	fig.held = p == "held"
	fig.cower = p == "cower"
	var u := fposmod(t, 1.0)
	fig.reload = u if p == "reload" and not fig.hold.has("club") else 0.0      # nobody reloads a bat
	fig.move = p if Moves.SETS.has(p) and (p != "bar" or fig.hold.has("club")) else ""
	fig.move_k = u
	fig.roll = 1.0 - u if p == "roll" else 0.0
	fig.vault = maxf(u, 0.02) if p == "vault" else 0.0
	match p:
		"walk", "drag": v = Vector2(1.7, 0)
		"run": v = Vector2(4.4, 0)
		"aim_walk": v = Vector2(0.4, 1.6)
		"crouch_run": v = Vector2(1.9, 0)
		"turn": face = sin(t * 5.0) * 1.6
	fig.position += Vector3(v.x, 0, v.y) * dt
	fig.animate(dt, v, face)


func _done() -> bool:
	var bad := 0
	for p: String in worst:
		var w: Array = worst[p]
		if w[0] > LIMIT:
			bad += 1
		print("%s %-11s %4.0f mm %-14s %d points" % ["PASS" if w[0] <= LIMIT else "FAIL", p, w[0] * 1000.0, w[1], w[2]])
	if draw:
		sheet.save_png("%s/arms_%s.png" % [out, model.replace(":", "") + gun])
	print("%s %s: %s" % [model, gun, "ALL PASS" if bad == 0 else "%d poses clip" % bad])
	return true
