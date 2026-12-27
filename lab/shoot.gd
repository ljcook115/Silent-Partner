extends SceneTree
## Photographs characters in a soft studio, or films them moving:
##   godot --path . --script lab/shoot.gd -- <out.png or folder> <who:way,...> <view> [film]
## who is player_suit, player_red, player_coat, guard_a... way is now (the old look) or new.

const VIEWS := {   # camera from, looking at, field of view
	"face": [Vector3(3.0, 1.74, 0.75), Vector3(0.05, 1.68, 0), 8.6], "three": [Vector3(2.5, 1.80, 1.9), Vector3(0.05, 1.68, 0), 8.6],
	"side": [Vector3(0.4, 1.80, 3.1), Vector3(0.03, 1.68, 0), 8.6], "back": [Vector3(-2.7, 2.1, 1.5), Vector3(0, 1.66, 0), 9.6],
	"bust": [Vector3(3.2, 1.70, 1.0), Vector3(0, 1.52, 0), 19.0], "body": [Vector3(4.6, 1.5, 1.4), Vector3(0, 0.96, 0), 27.0],
	"rear": [Vector3(-4.6, 1.7, 1.6), Vector3(0, 0.96, 0), 27.0], "game": [Vector3(0, 11.0, 3.1), Vector3(0, 0.9, 0), 15.0], "over": [Vector3(0, 12.0, 3.4), Vector3(0.05, 1.7, 0), 3.0], "top": [Vector3(0.3, 4.2, 1.2), Vector3(0, 1.6, 0), 11.0]}
var out := ""
var view := ""
var film := false
var figs: Array[Figure] = []
var ways: Array[String] = []
var vp := SubViewport.new()
var cam := Camera3D.new()
var t := 0.0
var frame := 0
var on := -1
var shots := 0
var lamps: Array[SpotLight3D] = []
var reel := []                       # finished pictures, or frames, of each person


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	view = a[2]
	film = a.size() > 3 and a[3] == "film"
	root.mode = Window.MODE_WINDOWED
	root.unfocusable = true
	root.size = Vector2i(200, 120)
	root.position = Vector2i(0, 0)
	var who := a[1].split(",")
	var tall := 620 if film else 60 if view == "over" else 1000
	vp.size = Vector2i(int(tall * {"body": 0.52, "rear": 0.52, "game": 1.0}.get(view, 0.82)), tall)
	vp.msaa_3d = Viewport.MSAA_4X
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var e := WorldEnvironment.new()
	var en := Environment.new()
	en.background_mode = Environment.BG_COLOR
	en.background_color = Color("3a3d42")
	en.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	en.ambient_light_color = Color("aab4c4")
	en.ambient_light_energy = 0.38
	en.tonemap_mode = Environment.TONE_MAPPER_AGX
	en.ssao_enabled = true
	en.ssao_radius = 0.25
	en.ssao_intensity = 2.0
	e.environment = en
	vp.add_child(e)
	_lamp(Vector3(2.3, 3.0, 2.0), 3.4, Color("fff1e2"), 0.30)
	_lamp(Vector3(2.4, 1.5, -2.6), 0.9, Color("c4d4ff"), 0.6)
	_lamp(Vector3(-2.4, 2.9, -1.4), 2.4, Color("dfe8ff"), 0.35)
	var fl := MeshInstance3D.new()
	fl.mesh = PlaneMesh.new()
	fl.mesh.size = Vector2(160, 160)
	fl.material_override = Models.plain(Color("8a8d92"))
	vp.add_child(fl)
	vp.add_child(cam)
	cam.make_current()
	for i in who.size():
		var p := who[i].split(":")
		var way := p[1] if p.size() > 1 else "now"
		ways.append(way)
		figs.append(_person(p[0], way))
		vp.add_child(figs[i])
		figs[i].position = _spot(i)
		if view in ["game", "over", "top"]:        # as much hair as the game draws from there
			figs[i].hair.detail(0.147 if p[0].begins_with("player_") else 0.05)
	RenderingServer.viewport_set_measure_render_time(vp.get_viewport_rid(), true)


## Side by side, square to the camera.
func _spot(i: int) -> Vector3:
	var v: Array = VIEWS[view]
	var along := (v[1] - v[0]) as Vector3
	along.y = 0.0
	var right := Vector3.RIGHT if view == "game" else along.normalized().cross(Vector3.UP)
	return right * i * 6.0


func _person(model: String, way: String) -> Figure:
	NewLook.wanted = way != "now"
	Wardrobe.dressed.clear()
	Wardrobe.picked = [0, 0]
	if "#" in model:            # player_bull#1 wears the second mask, player_bull#1.2 wears it in its third colour
		var p := model.get_slice("#", 1).split(".")
		model = model.get_slice("#", 0)
		Wardrobe.picked = [int(p[0]), int(p[1]) if p.size() > 1 else 0]
	if model.begins_with("player_"):
		Figure.partner = model
		return Figure.new("player")
	for k: String in Figure.CAST:
		if model in Figure.CAST[k]:
			return Figure.new(k, Figure.CAST[k].find(model))
	return null


func _lamp(p: Vector3, k: float, c: Color, size: float) -> void:
	var l := SpotLight3D.new()
	l.light_energy = k
	l.light_color = c
	l.spot_range = 12.0
	l.spot_angle = 42.0
	l.light_size = size
	l.shadow_enabled = true
	l.shadow_bias = 0.02
	vp.add_child(l)
	l.look_at_from_position(p, Vector3(0, 1.3, 0))
	l.set_meta("home", p)
	lamps.append(l)


func _move(steps: int) -> void:
	var dt := 1.0 / 60.0
	for step in steps:
		t += dt
		for f in figs:
			if film:
				# Looks round sharply, runs on the spot, stops dead.
				var face := 0.0 if t < 0.5 else 1.5 if t < 1.0 else -1.2 if t < 1.6 else 0.0
				var run := t > 2.1 and t < 3.5
				f.animate(dt, Vector2(4.4, 0) if run else Vector2.ZERO, face)
				if run:
					f.position.x += 4.4 * dt
			else:
				f.animate(dt, Vector2.ZERO, 0.0)


func _process(_dt: float) -> bool:
	if on < 0:
		_move(1)
	frame += 1
	if frame < (4 if film else 60):
		_aim(0)
		return false
	# Each person has their own spot; the camera and lamps go round them, and the pictures are put side by side.
	if on >= 0:
		reel.append(vp.get_texture().get_image())
	on += 1
	if on < figs.size():
		_aim(on)
		return false
	var w: int = vp.size.x
	var sheet := Image.create(w * reel.size(), vp.size.y, false, reel[0].get_format())
	for i in reel.size():
		sheet.blit_rect(reel[i], Rect2i(0, 0, w, vp.size.y), Vector2i(w * i, 0))
	reel.clear()
	if not film:
		sheet.save_png(out)
		print("%s %s: %.2f ms on the graphics card, %s hairs" % [out.get_file(), ways, RenderingServer.viewport_get_measured_render_time_gpu(vp.get_viewport_rid()), figs.map(func(f: Figure) -> int: return f.hair.total() if f.hair.has_method("total") else f.hair.sets.reduce(func(n: int, m: MultiMesh) -> int: return n + (m.instance_count if m else 0), 0))])
		return true
	shots += 1
	sheet.save_jpg("%s/%04d.jpg" % [out, shots], 0.92)
	on = 0
	_move(2)
	_aim(0)
	return t > 4.6


func _aim(i: int) -> void:
	var v: Array = VIEWS[view]
	var off := figs[i].position
	cam.fov = v[2]
	cam.look_at_from_position(v[0] + off, v[1] + off)
	for l in lamps:
		l.position = l.get_meta("home") + off
