extends SceneTree
## Proves every control in the lighting window reaches the picture. Also times the presets.
##   godot --path . --script tests/lighting.gd -- <out dir> <controls | presets | window | cost | views>
const SETTLE := 5                # frames to wait after a change

var out := ""
var mode := "controls"
var main: Node
var lit: Lighting
var panel: LightPanel
var fails := 0
var step := 0
var wait := 0
var queue: Array = []
var ref: Image
var noise := 0.0
var cost := 0.0
var need := {"ssil_intensity": "ssil_on", "ssil_radius": "ssil_on", "gi_energy": "gi_on", "gi_bounce": "gi_on", "eye_target": "eye_on"}


func check(ok: bool, what: String) -> void:
	print("ok    " if ok else "FAIL  ", what)
	fails += int(not ok)


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	mode = a[1]
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1600, 900)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	AudioServer.set_bus_mute(0, true)
	seed(7)
	main = load("res://main.tscn").instantiate()
	main.keep = false
	main.calls = false
	root.add_child(main)


func _key(code: Key) -> void:
	for down: bool in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = code
		e.keycode = code
		e.pressed = down
		Input.parse_input_event(e)


func _mouse(at: Vector2, button: MouseButton, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.pressed = down
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if down and button == MOUSE_BUTTON_LEFT else 0
	e.position = root.get_final_transform() * at
	e.global_position = e.position
	Input.parse_input_event(e)


func _slide(at: Vector2, by: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = root.get_final_transform() * at
	e.global_position = e.position
	e.relative = by
	e.button_mask = MOUSE_BUTTON_MASK_LEFT
	Input.parse_input_event(e)


func _shot() -> Image:
	var i := root.get_texture().get_image()
	i.convert(Image.FORMAT_RGB8)
	i.resize(480, 270, Image.INTERPOLATE_BILINEAR)
	return i


## Average brightness change per pixel, 0 to 255.
func _differ(a: Image, b: Image) -> float:
	var x := a.get_data()
	var y := b.get_data()
	var s := 0
	for i in range(0, x.size(), 3):
		s += absi(x[i] - y[i]) + absi(x[i + 1] - y[i + 1]) + absi(x[i + 2] - y[i + 2])
	return s / float(x.size())


func _row(k: String) -> LightPanel.Row:
	for r in panel.rows:
		if r.spec[0] == k:
			return r
	return null


func _stage() -> void:
	seed(7)
	main._new_run()
	main.floor_no = 3
	main.run_seed = 4242
	main._start_floor()
	lit = main.lighting
	panel = main.panel
	# Stand in a lit hallway with someone nearby, so shadows, floor and people are all in frame.
	var lamp: Dictionary = main.sim.level.lamps[0]
	for l in main.sim.level.lamps:
		if l.corridor and mode not in ["presets", "cost", "views"]:
			lamp = l
	if mode in ["presets", "cost", "views"]:
		# The most furnished room shows shadows best.
		var most := 0
		for l in main.sim.level.lamps:
			var n := 0
			for f in main.sim.level.furniture:
				n += int(((Vector2(f.rect.position) + Vector2(f.rect.size) * 0.5) * Level.CELL).distance_to(l.pos) < 4.0)
			if n > most and not l.corridor:
				most = n
				lamp = l
	main.sim.player.pos = main.sim.level.center(main.sim.level.nearest_nav(lamp.pos + Vector2(1.2, 0.4)))
	main.focus = main.sim.player.pos
	main.sim.player.safe = 60.0
	main.height = 12.0
	main.height_now = 12.0


func _process(_dt: float) -> bool:
	step += 1
	if step == 3:
		_stage()
	if step < 40:
		return false
	match mode:
		"window": return _window()
		"presets": return _presets()
		"cost": return _cost()
		"views": return _views()
	return _controls()


# ------------------------------------------------------------- real input

func _window() -> bool:
	match step:
		40: _key(KEY_F1)
		44:
			check(panel.visible, "F1 opens the window")
			check(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "the pointer appears")
			set_meta("time", main.sim.time)
		50:
			check(main.sim.time == get_meta("time"), "the game is frozen while it is open")
			var r := _row("lamp_energy")
			var at := r.global_position + Vector2(r.X0 + 44, 14)
			_mouse(at, MOUSE_BUTTON_LEFT, true)
			_slide(at + Vector2(88, 0), Vector2(88, 0))
			_mouse(at + Vector2(88, 0), MOUSE_BUTTON_LEFT, false)
		54:
			check(is_equal_approx(lit.v.lamp_energy, 3.0), "dragging a slider changes it (%.2f)" % lit.v.lamp_energy)
			check(is_equal_approx(main.view.lamps[0].light.light_energy, main.view.lamps[0].energy * 3.0), "the lamps follow")
			check(main.sim.stats.shots == 0, "clicking the window doesn't fire the gun")
			root.get_texture().get_image().save_png(out + "/panel.png")
			_mouse(_row("lamp_energy").global_position + Vector2(230, 14), MOUSE_BUTTON_RIGHT, true)
			_mouse(_row("lamp_energy").global_position + Vector2(230, 14), MOUSE_BUTTON_RIGHT, false)
			_mouse(_row("lamp_shadow").global_position + Vector2(200, 14), MOUSE_BUTTON_LEFT, true)
			_mouse(_row("lamp_shadow").global_position + Vector2(200, 14), MOUSE_BUTTON_LEFT, false)
		58:
			check(lit.v.lamp_energy == 1.0, "right-click resets a control")
			check(lit.v.lamp_shadow == false and not main.view.lamps[0].light.shadow_enabled, "a switch turns shadows off")
			check(lit.as_text() == "lamp_shadow = false", "changes copy as text")
			lit.compare(true)
			check(main.view.lamps[0].light.shadow_enabled, "holding compare shows the original")
			lit.compare(false)
			check(not main.view.lamps[0].light.shadow_enabled, "letting go brings the changes back")
			lit.use("Noir")
			check(lit.preset() == "Noir", "presets are recognised")
			main._start_floor()
			check(is_equal_approx(main.view.lamps[0].light.light_energy, main.view.lamps[0].energy * 1.7), "settings carry over to the next floor")
			lit.use("Original")
			set_meta("time", main.sim.time)
			panel.frozen = false
		66:
			check(main.sim.time > get_meta("time"), "the game can run with the window open")
			_key(KEY_ESCAPE)
		70:
			check(not panel.visible and main.state == 1, "Esc closes the window without pausing")
			check(Input.mouse_mode == Input.MOUSE_MODE_CONFINED_HIDDEN, "the pointer hides again")
			_key(KEY_ESCAPE)
		74:
			check(main.state == 2, "Esc then pauses as usual")
			main.hud.lighting_pressed.emit()
		78:
			check(main.state == 1 and panel.visible, "the pause menu opens the window too")
			# What is saved is what loads.
			var t := Lighting.new()
			var cfg := ConfigFile.new()
			cfg.set_value("lighting", "exposure", 2.0)
			cfg.set_value("lighting", "tone", "nonsense")
			cfg.save("user://lighting_test.cfg")
			var back := ConfigFile.new()
			back.load("user://lighting_test.cfg")
			check(back.get_value("lighting", "exposure") == 2.0 and typeof(back.get_value("lighting", "tone")) != typeof(t.base.tone), "damaged saved values are told apart")
			DirAccess.remove_absolute(ProjectSettings.globalize_path("user://lighting_test.cfg"))
			print("window RESULT: ", "ALL PASS" if fails == 0 else "FAILED")
			quit(int(fails > 0))
			return true
	return false


# ---------------------------------------------------------------- presets

func _presets() -> bool:
	var names := Lighting.PRESETS.keys()
	if step == 40:
		panel.toggle()
		panel.frame.visible = false
	var i := (step - 41) / 50
	var k := (step - 41) % 50
	if i >= names.size():
		return true
	if k == 0:
		lit.use(names[i])
		cost = 0.0
	elif k > 18:
		cost += RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())
	if k == 49:
		root.get_texture().get_image().save_png("%s/preset_%d.png" % [out, i])
		print("%-14s GPU %.1f ms" % [names[i], cost / 31.0])
	return false


## What each part of the High fidelity preset costs, by putting parts back to normal one group at a time.
func _cost() -> bool:
	var parts := [[], ["shadow_filter"], ["shadow_res"], ["lamp_size", "moon_soft"], ["ssil_on"], ["ao_quality"], ["ssr_steps"], ["fog_density", "fog_beams"], ["lamp_spec", "lamp_energy", "lamp_falloff"]]
	if step == 40:
		panel.toggle()
		panel.frame.visible = false
	var i := (step - 41) / 130
	var k := (step - 41) % 130
	if i >= parts.size():
		return true
	if k == 0:
		lit.use("High fidelity")
		for p: String in parts[i]:
			lit.put(p, lit.base[p])
		cost = 0.0
	elif k >= 30:
		cost += RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())
	if k == 129:
		print("without %-46s GPU %.1f ms" % [str(parts[i]), cost / 100.0])
	return false


func _views() -> bool:
	if step == 40:
		panel.toggle()
		panel.frame.visible = false
		lit.use("High fidelity")
	var i := (step - 41) / 12
	if i >= LightPanel.VIEWS.size() + 2:
		return true
	if (step - 41) % 12 == 0:
		panel.show_view(i if i < LightPanel.VIEWS.size() else 0)
		if i == LightPanel.VIEWS.size():
			lit.use("Original")
			lit.put("eye_on", true)
		elif i > LightPanel.VIEWS.size():
			lit.use("Original")
			lit.put("gi_on", true)
	if (step - 41) % 12 == 11:
		root.get_texture().get_image().save_png("%s/view_%d.png" % [out, i])
	return false


# --------------------------------------------------------------- controls
func _controls() -> bool:
	if step == 40:
		panel.toggle()
		panel.frame.visible = false
		# Both of these move with the music, and only the lighting is being compared.
		main.hud.visible = false
		main.sound.player.stop()
		# Plants never stop swaying, so they would drown out the subtler controls.
		for n in main.view.find_children("*", "MultiMeshInstance3D", true, false):
			if n.multimesh.mesh.surface_get_material(0) == Flora.leaf:
				n.visible = false
		var o := OmniLight3D.new()
		check(is_equal_approx(o.shadow_bias, lit.base.lamp_bias), "the default contact gap matches the engine's (%.3f)" % o.shadow_bias)
		o.free()
		for s: Array in Lighting.SECTIONS:
			for r: Array in s[1]:
				if not r[0] in ["flash_energy", "led_pulse", "blood_shine", "blood_pulse"]:  # only visible on a shot, a beat or a body
					queue.append(r)
		wait = 30
		return false
	if wait > 0:
		wait -= 1
		return false
	if not has_meta("phase"):
		set_meta("phase", "ref")
		var one := _shot()
		ref = one
		set_meta("phase", "noise")
		wait = SETTLE
		return false
	match get_meta("phase"):
		"noise":
			noise = _differ(ref, _shot())
			print("picture noise between identical frames: %.3f" % noise)
			set_meta("phase", "next")
		"next":
			if queue.is_empty():
				print("controls RESULT: ", "ALL PASS" if fails == 0 else "%d FAILED" % fails)
				quit(int(fails > 0))
				return true
			var r: Array = queue[0]
			lit.use("Original")
			if need.has(r[0]):
				lit.put(need[r[0]], true)
			if r[0].begins_with("moon") and r[0] != "moon_on":
				lit.put("moon_energy", 1.5)
			if r[0] == "white":
				lit.put("lamp_energy", 3.0)
			set_meta("phase", "before")
			wait = 45 if need.get(r[0], "") == "gi_on" else SETTLE
		"before":
			ref = _shot()
			var r: Array = queue[0]
			var x: Variant = lit.v[r[0]]
			if r[2] is bool:
				lit.put(r[0], not x)
			elif r[2] is Array:
				lit.put(r[0], 0 if int(x) > 0 else r[2].size() - 1)
			else:
				lit.put(r[0], r[3] if absf(r[3] - x) > absf(x - r[2]) else r[2])
				set_meta("other", r[2] if lit.v[r[0]] == r[3] else r[3])
			set_meta("phase", "after")
			wait = 45 if r[0].begins_with("gi") or r[0].begins_with("eye") else SETTLE
		"after":
			var r: Array = queue[0]
			var d := _differ(ref, _shot())
			if d <= maxf(noise * 1.6, 0.02) and has_meta("other"):
				lit.put(r[0], get_meta("other"))
				remove_meta("other")
				wait = SETTLE
				return false
			if has_meta("other"):
				remove_meta("other")
			queue.pop_front()
			check(d > maxf(noise * 1.6, 0.02), "%-16s %-28s changes the picture by %6.3f" % [r[0], "(%s)" % str(lit.v[r[0]]), d])
			set_meta("phase", "next")
	return false
