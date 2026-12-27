extends SceneTree
## Renders characters in a studio for checking models:
##   godot --path . --script tests/portrait.gd -- <out dir> <kind or model,...> <face|body|back|run|top>
var out := ""
var who := PackedStringArray()
var view := "face"
var figs: Array[Figure] = []
var cam := Camera3D.new()
var t := 0.0
var lamps := []
var hide := ""               # leave out "strands", "cap" or "shadows" to see what each layer does


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	who = a[1].split(",")
	view = a[2]
	hide = a[3] if a.size() > 3 else ""
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1500, 860)
	var e := WorldEnvironment.new()
	e.environment = Environment.new()
	var en := e.environment
	en.background_mode = Environment.BG_COLOR
	en.background_color = Color("23262b")
	en.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	en.ambient_light_color = Color("8fa0b8")
	en.ambient_light_energy = 0.45
	en.tonemap_mode = Environment.TONE_MAPPER_ACES
	en.ssao_enabled = true
	root.add_child(e)
	_light(Vector3(2.2, 3.0, 1.9), 5.0, Color("fff0e0"))
	_light(Vector3(1.6, 1.4, -2.4), 1.5, Color("a8c4ff"))
	_light(Vector3(-2.2, 2.6, -1.2), 6.0, Color("cfe0ff"))
	var fl := MeshInstance3D.new()
	fl.mesh = PlaneMesh.new()
	fl.mesh.size = Vector2(30, 30)
	fl.material_override = Models.plain(Color("3a3d42"))
	root.add_child(fl)
	root.add_child(cam)
	cam.make_current()
	for i in who.size():
		var f: Figure
		if who[i].begins_with("player_"):
			# player_bull#1/2 wears the second mask in its third colour
			var pick := who[i].get_slice("#", 1).split("/") if "#" in who[i] else PackedStringArray(["0"])
			Wardrobe.picked = [int(pick[0]), int(pick[1]) if pick.size() > 1 else 0]
			Figure.partner = who[i].get_slice("#", 0)
			f = Figure.new("player")
		else:
			var p := who[i].split(":")
			f = Figure.new(p[0], int(p[1]) if p.size() > 1 else i)
		root.add_child(f)
		f.position = Vector3(0, 0, (i - (who.size() - 1) * 0.5) * _gap())
		figs.append(f)
		if hide == "strands":
			f.hair.visible = false
		if hide == "cap":
			var d := Models.fetch(f.model)
			for s in d.slots.size():
				if d.slots[s] == Models.HAIR:
					var m := StandardMaterial3D.new()
					m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
					m.albedo_color = Color(0, 0, 0, 0)
					f.body.set_surface_override_material(s, m)


func _gap() -> float:
	return 0.52 if view == "face" else 0.42 if view.begins_with("cuts") else 1.05


func _light(p: Vector3, k: float, c: Color) -> void:
	var l := SpotLight3D.new()
	l.light_energy = k
	l.light_color = c
	l.spot_range = 9.0
	l.spot_angle = 50.0
	l.shadow_enabled = hide != "shadows"
	l.light_size = 0.12
	cam.add_sibling(l) if cam.get_parent() else root.add_child(l)
	l.look_at_from_position(p, Vector3(0, 1.3, 0))
	lamps.append([l, p])


func _process(dt: float) -> bool:
	t += dt
	for f in figs:
		var v := Vector2.ZERO
		f.want_ready = 0.0
		if view in ["run", "top"]:
			v = Vector2(4.2, 0)
			f.position.x += dt * 4.2
		if view in ["aim", "grip", "grip_left", "grip_top"]:
			f.want_ready = 1.0
			f.want_ads = 1.0
		f.wind = Vector3(-1.5, 0, 2.5) if view == "wind" else Vector3.ZERO
		f.animate(dt, v, 0.0)
	var x := figs[0].position.x
	for l: Array in lamps:
		l[0].position = l[1] + Vector3(x, 0, 0)
	var w := who.size() * _gap()
	match view:
		"head":
			cam.fov = 7
			cam.position = Vector3(3.0, 1.80, 0.75)
			cam.look_at(Vector3(0, 1.76, 0))
		"face":
			cam.fov = 18
			cam.position = Vector3(3.0, 1.74, 0.55)
			cam.look_at(Vector3(0, 1.66, 0))
		"side":
			cam.fov = 18
			cam.position = Vector3(1.4, 1.80, 3.0)
			cam.look_at(Vector3(0, 1.62, 0))
		"cuts":
			cam.fov = 26
			cam.position = Vector3(5.2, 1.86, 1.2)
			cam.look_at(Vector3(0, 1.72, 0))
		"cuts_back":
			cam.fov = 26
			cam.position = Vector3(-4.6, 2.3, 2.4)
			cam.look_at(Vector3(0, 1.70, 0))
		"back":
			cam.fov = 30
			cam.position = Vector3(-4.2, 2.0, -1.2)
			cam.look_at(Vector3(0, 1.05, 0))
		"top":
			cam.fov = 14
			cam.position = Vector3(x, 11, 3.2)
			cam.look_at(Vector3(x, 0.9, 0))
		"run":
			cam.fov = 30
			cam.position = Vector3(x + 1.6, 1.7, 4.3)
			cam.look_at(Vector3(x, 1.0, 0))
		"grip", "grip_left", "grip_top":
			cam.fov = 14 if figs.size() == 1 else 30
			var at := figs[0].position + figs[0].gun_at * Vector3(0.08, 0.02, 0)
			cam.look_at_from_position(at + {"grip": Vector3(0.7, 0.35, 1.9), "grip_left": Vector3(0.7, 0.35, -1.9), "grip_top": Vector3(-0.2, 2.0, 0.25)}[view], at)
		"hands":
			cam.fov = 12
			cam.position = Vector3(2.6, 1.7, 0.9)
			cam.look_at(Vector3(0.25, 1.2, 0))
		_:
			cam.fov = 26 if w < 2.2 else 34
			cam.position = Vector3(4.6, 1.6, 0.9)
			cam.look_at(Vector3(0, 0.98, 0))
	if t > (1.4 if view != "wind" else 2.0):
		root.get_texture().get_image().save_png("%s/p_%s%s%s.png" % [out, view, hide, "_" + who[0].replace("#", "_").replace("/", "_") if view.begins_with("grip") or view.begins_with("cuts") else ""])
		return true
	return false
