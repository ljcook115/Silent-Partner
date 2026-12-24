extends SceneTree
## Draws the menu portraits and weapon pictures from the real models into ui/:
##   godot --path . --script tools/make_icons.gd
const GUNS := ["beretta", "1911", "tec9", "guard", "elite", "heavy", "bat"]
const FACES := ["player_suit", "player_red", "player_coat", "player_bull"]
var jobs: Array = []
var i := 0
var wait := 0
var vp := SubViewport.new()
var cam := Camera3D.new()
var node: Node3D
var lights: Array[Light3D] = []


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute("res://ui")
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_8X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.size = Vector2i(1400, 700)
	root.add_child(vp)
	var e := WorldEnvironment.new()
	var en := Environment.new()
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
		lights.append(l)
	vp.add_child(cam)
	cam.make_current()
	for g: String in GUNS:
		jobs.append(["gun", g])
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
	if j[0] == "gun":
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
		cam.fov = 17
		cam.look_at_from_position(Vector3(2.5, 1.76, 0.85), Vector3(0.02, 1.62, 0.0))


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
