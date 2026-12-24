extends SceneTree
## Renders each gun on its own from both sides, above and three-quarter view:
##   godot --path . --script tests/guns.gd -- <out dir> <gun,gun,...>
var out := ""
var cam := Camera3D.new()
var list := PackedStringArray()
var f := 0
var node: MeshInstance3D
var sheet: Image
const VIEWS := [Vector3(0, 0.1, 1), Vector3(0, 0.1, -1), Vector3(0.7, 0.5, 0.8), Vector3(-0.8, 0.7, -0.5)]


func _initialize() -> void:
	out = OS.get_cmdline_user_args()[0]
	list = OS.get_cmdline_user_args()[1].split(",")
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1200, 720)
	root.msaa_3d = Viewport.MSAA_4X
	var e := WorldEnvironment.new()
	e.environment = Environment.new()
	var en := e.environment
	var sky := Sky.new()
	var pm := ProceduralSkyMaterial.new()
	pm.sky_top_color = Color("d8dde6")
	pm.sky_horizon_color = Color("5a606a")
	pm.ground_bottom_color = Color("101216")
	pm.ground_horizon_color = Color("3a3e46")
	sky.sky_material = pm
	en.sky = sky
	en.background_mode = Environment.BG_COLOR
	en.background_color = Color("4a4e56")
	en.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	en.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	en.tonemap_mode = Environment.TONE_MAPPER_ACES
	en.ssao_enabled = true
	en.ssao_radius = 0.03
	root.add_child(e)
	for q: Array in [[Vector3(-50, 40, 0), 1.6], [Vector3(-20, 200, 0), 0.9]]:
		var l := DirectionalLight3D.new()
		l.rotation_degrees = q[0]
		l.light_energy = q[1]
		root.add_child(l)
	root.add_child(cam)
	cam.make_current()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	sheet = Image.create(1200 * 2, 720 * 2 * list.size(), false, Image.FORMAT_RGB8)


func _process(_dt: float) -> bool:
	var g := f / 24
	var v := (f % 24) / 6
	if f % 24 == 0:
		if node:
			node.free()
		node = Models.gun(list[g])
		root.add_child(node)
	if f % 6 == 0:
		var box := node.mesh.get_aabb()
		var c := box.get_center()
		cam.size = maxf(box.size.x * 0.66, box.size.y * 1.15)
		cam.look_at_from_position(c + (VIEWS[v] as Vector3).normalized(), c)
		cam.near = 0.05
	if f % 6 == 5:
		var img := root.get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		img.resize(1200, 720, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(img, Rect2i(0, 0, 1200, 720), Vector2i(1200 * (v % 2), 720 * (g * 2 + v / 2)))
	f += 1
	if f >= list.size() * 24:
		sheet.save_png(out + "/guns.png")
		return true
	return false
