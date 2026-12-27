extends SceneTree
## Times hair on the graphics card at 4K with the game's smoothing, old look against new:
##   godot --path . --script lab/time.gd -- [who:now|new,...]
## who is a person, close up, or crowd: twenty guards seen from the game's camera. player_bull#1 wears the second mask.
## Prints milliseconds with hair minus milliseconds without. Hair goes on and off every few frames, so both see the
## same load and clock speed.
const FRAMES := 340
var jobs := []
var vp := SubViewport.new()
var cam := Camera3D.new()
var figs: Array[Figure] = []
var i := -1
var n := 0
var on := []
var off := []
var made := 0.0


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	jobs = Array((a[0] if a.size() else "crowd:now,crowd:new,crowd:now,crowd:new").split(","))
	root.mode = Window.MODE_WINDOWED
	root.unfocusable = true
	root.size = Vector2i(200, 120)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	vp.size = Vector2i(3840, 2160)
	vp.msaa_3d = Viewport.MSAA_4X
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	RenderingServer.viewport_set_measure_render_time(vp.get_viewport_rid(), true)
	var l := SpotLight3D.new()
	l.spot_range = 30.0
	l.light_energy = 6.0
	vp.add_child(l)
	l.look_at_from_position(Vector3(3, 9, 3), Vector3(0, 1.2, 0))
	vp.add_child(cam)
	cam.make_current()


func _process(_d: float) -> bool:
	n += 1
	if figs.is_empty() or n > FRAMES:
		if figs:
			on.sort()
			off.sort()
			var hairs := 0
			for f in figs:
				for k: MultiMeshInstance3D in f.hair.find_children("*", "MultiMeshInstance3D", true, false):
					hairs += k.multimesh.visible_instance_count if k.multimesh.visible_instance_count >= 0 else k.multimesh.instance_count
			# Other programs only ever make a frame slower, so the quicker frames are the honest ones.
			print("%-18s %7d hairs and strips | %.2f ms by the quickest tenth, %.2f by the middle (frames vary by %.2f) | made in %.0f ms" % [jobs[i], hairs, on[on.size() / 10] - off[off.size() / 10], on[on.size() / 2] - off[off.size() / 2], on[int(on.size() * 0.75)] - on[int(on.size() * 0.25)], made])
			for f in figs:
				f.free()
			figs.clear()
		n = 0
		i += 1
		if i >= jobs.size():
			return true
		on.clear()
		off.clear()
		_cast(jobs[i].get_slice(":", 0), jobs[i].get_slice(":", 1) == "new")
	for f in figs:
		f.animate(1.0 / 60.0, Vector2.ZERO, sin(n * 0.05))
		f.hair.visible = n / 12 % 2 == 0
	if n > 40 and n % 12 > 5:
		(on if figs[0].hair.visible else off).append(RenderingServer.viewport_get_measured_render_time_gpu(vp.get_viewport_rid()))
	return false


func _cast(who: String, new: bool) -> void:
	NewLook.wanted = new
	Wardrobe.dressed.clear()
	var from := Time.get_ticks_usec()
	if who == "crowd":
		for k in 20:
			var kind: String = ["guard", "guard", "guard", "elite", "target"][k % 5]
			figs.append(Figure.new(kind, k / 5 if kind != "guard" else k))
	elif who.begins_with("player_"):
		Wardrobe.picked = [int(who.get_slice("#", 1)) if "#" in who else 0, 0]
		Figure.partner = who.get_slice("#", 0)
		figs.append(Figure.new("player"))
	else:
		for k: String in Figure.CAST:
			if who in Figure.CAST[k]:
				figs.append(Figure.new(k, Figure.CAST[k].find(who)))
	made = (Time.get_ticks_usec() - from) / 1000.0
	var crowd := who == "crowd"
	for k in figs.size():
		vp.add_child(figs[k])
		if crowd:
			figs[k].position = Vector3(k % 5 * 2.0 - 4.0, 0, k / 5 * 2.0 - 3.0)
			figs[k].hair.detail(0.05)
	cam.fov = 36.0 if crowd else 12.0
	cam.look_at_from_position(Vector3(0, 14, 4.0) if crowd else Vector3(2.5, 1.8, 1.9), Vector3(0, 0.9, 0) if crowd else Vector3(0.05, 1.68, 0))
