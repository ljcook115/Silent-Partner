extends SceneTree
## Draws the menu portraits and weapon pictures from the real models into ui/:
##   godot --path . --script tools/make_icons.gd [-- mp5,ak]     name guns to redraw only those, or say faces
const GUNS := ["beretta", "1911", "tec9", "guard", "elite", "mp5", "uzi", "p90", "m4", "ak", "aug", "heavy", "sawn", "spas", "striker", "bat"]
## Where the camera looks for each portrait, and its field of view: closer in on hair than on horns.
const FACES := {"player_suit": [Vector3(0.03, 1.650, -0.015), 12.6], "player_red": [Vector3(0.03, 1.665, -0.02), 12.6], "player_coat": [Vector3(0.03, 1.690, -0.02), 12.6], "player_bull": [Vector3(0.05, 1.685, -0.055), 17.6]}
var jobs: Array = []
var i := 0
var wait := 0
var vp := SubViewport.new()
var cam := Camera3D.new()
var node: Node3D
var en := Environment.new()
var bench: Array[Light3D] = []   # lights for the guns
var studio: Array[Light3D] = []  # and for the faces


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute("res://ui")
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_8X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.size = Vector2i(1400, 700)
	root.add_child(vp)
	var e := WorldEnvironment.new()
	en.background_mode = Environment.BG_COLOR
	en.background_color = Color(0, 0, 0, 0)
	en.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	en.ambient_light_color = Color("9fb2cc")
	en.ambient_light_energy = 0.5
	e.environment = en
	vp.add_child(e)
	for q: Array in [[Vector3(-35, 35, 0), 2.2, "fff0dc"], [Vector3(-12, 160, 0), 2.6, "a9c4ff"], [Vector3(-70, -60, 0), 0.8, "ffffff"]]:
		var l := DirectionalLight3D.new()
		l.rotation_degrees = q[0]
		l.light_energy = q[1]
		l.light_color = Color(q[2])
		vp.add_child(l)
		bench.append(l)
	# Soft and warm from one side, a cool edge from behind. Low enough that silver hair keeps its strands.
	for q: Array in [[Vector3(2.3, 3.0, 2.0), 3.5, "fff1e2", 0.25], [Vector3(2.4, 1.5, -2.6), 1.6, "c4d4ff", 0.6], [Vector3(-2.4, 2.9, -1.4), 3.0, "b9ccff", 0.3]]:
		var l := SpotLight3D.new()
		l.light_energy = q[1]
		l.light_color = Color(q[2])
		l.light_size = q[3]
		l.spot_range = 12.0
		l.spot_angle = 30.0
		l.shadow_enabled = true
		l.shadow_bias = 0.02
		vp.add_child(l)
		l.look_at_from_position(q[0], Vector3(0, 1.5, 0))
		studio.append(l)
	vp.add_child(cam)
	cam.make_current()
	var only := OS.get_cmdline_user_args()
	var faces := only.size() > 0 and only[0] == "faces"
	for g: String in ([] if faces else only[0].split(",") if only.size() else GUNS):
		jobs.append(["gun", g])
	if faces or only.is_empty():
		for m: String in FACES:
			jobs.append(["face", m])


func _process(_dt: float) -> bool:
	if wait == 0:
		if node:
			node.free()
		if i >= jobs.size():
			return true
		_stage(jobs[i])
	wait += 1
	if jobs[i][0] == "face":
		(node as Figure).animate(1.0 / 60.0, Vector2.ZERO, 0.0)
	if wait >= (8 if jobs[i][0] == "gun" else 80):
		_save(jobs[i])
		i += 1
		wait = 0
	return false


func _stage(j: Array) -> void:
	var gun: bool = j[0] == "gun"
	for l in bench:
		l.visible = gun
	for l in studio:
		l.visible = not gun
	en.tonemap_mode = Environment.TONE_MAPPER_LINEAR if gun else Environment.TONE_MAPPER_ACES
	en.ambient_light_energy = 0.5 if gun else 0.9
	if gun:
		node = Models.gun(j[1])
		vp.add_child(node)
		vp.size = Vector2i(1400, 700)
		var box := (node as MeshInstance3D).mesh.get_aabb()
		var c := box.get_center()
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = maxf(box.size.y * 1.1, box.size.x * 0.52)
		cam.near = 0.05
		cam.look_at_from_position(c + Vector3(0, 0.05, 1), c)
	else:
		Figure.partner = j[1]
		node = Figure.new("player")
		vp.add_child(node)
		vp.size = Vector2i(720, 900)
		cam.projection = Camera3D.PROJECTION_PERSPECTIVE
		cam.fov = FACES[j[1]][1]
		cam.look_at_from_position(Vector3(2.5, 1.76, 0.85), FACES[j[1]][0])


func _save(j: Array) -> void:
	var img := vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	if j[0] == "gun":
		# A pale engraving: shape from alpha, shading from brightness.
		for y in img.get_height():
			for x in img.get_width():
				var c := img.get_pixel(x, y)
				if c.a > 0.0:
					var v := clampf(0.42 + 1.1 * sqrt(c.get_luminance()), 0.0, 1.0)
					img.set_pixel(x, y, Color(v, v, v, c.a))
		img = img.get_region(img.get_used_rect().grow(4))
		img.resize(int(img.get_width() * 220.0 / img.get_height()) if img.get_width() < img.get_height() * 3 else 660, 220 if img.get_width() < img.get_height() * 3 else int(660.0 * img.get_height() / img.get_width()), Image.INTERPOLATE_LANCZOS)
	else:
		img.resize(360, 450, Image.INTERPOLATE_LANCZOS)
	img.save_png("res://ui/%s_%s.png" % [j[0], j[1]])
	print("ui/%s_%s.png %s" % [j[0], j[1], img.get_size()])
