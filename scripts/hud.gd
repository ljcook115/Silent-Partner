class_name Hud
extends CanvasLayer
## Status readouts and every menu screen.

signal start_pressed
signal partner_changed(by: int)
signal resume_pressed
signal lighting_pressed
signal retry_pressed
signal title_pressed
signal quit_pressed
signal perk_chosen(key: String)
signal volume_changed(bus: String, value: float)

const IVORY := Color("f4efe4")
const BRASS := Color("c8a35a")
const BLOOD := Color("d4213d")
const TEAL := Color("5fc7bd")
const DIM := Color(0.957, 0.937, 0.894, 0.62)
const INK := Color(0.018, 0.022, 0.032, 0.86)

const CONTROLS := [
	["Move", [["WASD", "Move"], ["Shift / C", "Sneak, or toggle it"], ["Space", "Vault a desk, or dodge roll"], ["Into a wall", "Take cover. Aim to lean out"]]],
	["Shoot", [["Left click", "Fire, or swing the bat"], ["Right click", "Aim. At the floor in front of them: legs"], ["R", "Reload"], ["X  1  2", "Switch weapon"], ["G", "Throw what you're holding"]]],
	["Hand to hand", [["F behind them", "Silent takedown"], ["F face to face", "Strike. Three make a combo"], ["F while reeling", "Finisher: kick, throw or suplex"]]],
	["Other", [["E", "Take a weapon, drag a body, copy files"], ["Q", "Toss a coin to lure guards"], ["Mouse wheel", "Camera height"], ["F1", "Lighting window"], ["Esc", "Pause"]]],
]

var sim: Sim
var serif := SystemFont.new()
var sans := SystemFont.new()
var bold := SystemFont.new()
var radar := Radar.new()
var overlay := Overlay.new()
var status := Status.new()
var meter := LightMeter.new()
var root := Control.new()
var play_ui := Control.new()
var screen: Control
var veil := ColorRect.new()
var hurt_flash := 0.0
var volumes := {"Music": 0.8, "Fx": 0.9}

var goals := Control.new()
var floor_text := ""
var target_text := ""
var l_card: Label
var l_card2: Label
var l_toast: Label
var toast_box: PanelContainer
var toast_tween: Tween
var faces: Array[Button] = []
var picked := 0
var l_partner: Label
var l_partner2: Label
var l_arm: Label
var arm_art: TextureRect
var bench: Node3D                # the gun on the workbench
var bench_key := ""
var bench_t := 0.0


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	serif.font_names = PackedStringArray(["Bodoni MT", "Didot", "Playfair Display", "Georgia", "serif"])
	sans.font_names = PackedStringArray(["Bahnschrift", "DIN Alternate", "Segoe UI", "sans-serif"])
	bold.font_names = sans.font_names
	bold.font_weight = 700


func _ready() -> void:
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.color = Color(0, 0, 0, 0)
	play_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	play_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(play_ui)
	root.add_child(veil)
	for c: Control in [overlay, status, meter]:
		c.set("font", sans)
		c.set("bold", bold)
	play_ui.add_child(overlay)

	goals.mouse_filter = Control.MOUSE_FILTER_IGNORE
	goals.position = Vector2(34, 28)
	goals.draw.connect(_draw_goals)
	play_ui.add_child(goals)
	play_ui.add_child(status)
	_pin(status, Control.PRESET_BOTTOM_LEFT, Vector2(34, -Status.new().size.y - 14))
	play_ui.add_child(meter)
	_pin(meter, Control.PRESET_CENTER_BOTTOM, Vector2(-LightMeter.SIZE.x * 0.5, -LightMeter.SIZE.y - 10))
	play_ui.add_child(radar)
	_pin(radar, Control.PRESET_BOTTOM_RIGHT, Vector2(-Radar.R * 2 - 36, -Radar.R * 2 - 36))

	l_card = _center(_label(play_ui, "", 72, IVORY, serif), 0.26, 0)
	l_card2 = _center(_label(play_ui, "", 24, BRASS), 0.26, 92)
	toast_box = PanelContainer.new()
	toast_box.add_theme_stylebox_override("panel", _plate(INK, 26, 10))
	toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	play_ui.add_child(toast_box)
	l_toast = _label(toast_box, "", 22, IVORY)
	l_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l_card.modulate.a = 0.0
	l_card2.modulate.a = 0.0
	toast_box.modulate.a = 0.0


# ------------------------------------------------------------------ pieces

## The leaning plate every panel and button is cut from.
func _plate(col: Color, side := 20, top := 12, edge := Color(0, 0, 0, 0), lean := 0.20) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = col
	s.skew = Vector2(lean, 0)
	s.content_margin_left = side
	s.content_margin_right = side
	s.content_margin_top = top
	s.content_margin_bottom = top
	if edge.a > 0.0:
		s.border_color = edge
		s.border_width_left = 6
	return s


func _label(parent: Node, text: String, sz: int, col: Color, f: Font = null) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", f if f else sans)
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _pin(c: Control, preset: Control.LayoutPreset, off: Vector2) -> void:
	c.set_anchors_preset(preset)
	c.offset_left = off.x
	c.offset_top = off.y


func _center(l: Label, y: float, off: float) -> Label:
	l.anchor_left = 0.0
	l.anchor_right = 1.0
	l.anchor_top = y
	l.anchor_bottom = y
	l.offset_top = off
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func _gap(parent: Node, h: float) -> void:
	var c := Control.new()
	c.custom_minimum_size.y = h
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(c)


func _button(parent: Node, text: String, cb: Callable, primary := false, wide := 330.0) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_override("font", bold)
	b.add_theme_font_size_override("font_size", 23)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.custom_minimum_size = Vector2(wide, 52)
	var base := BLOOD if primary else Color(0.09, 0.10, 0.125, 0.92)
	for st: String in ["normal", "hover", "pressed", "focus"]:
		var s := _plate(base, 26, 8, IVORY if primary else BRASS)
		if st in ["hover", "pressed"]:
			s.bg_color = Color("f23a56") if primary else Color(0.20, 0.21, 0.25, 0.96)
			s.border_width_left = 12
		if st == "focus":
			s.draw_center = false
			s.set_border_width_all(2)
			s.border_color = Color(IVORY, 0.8)
		b.add_theme_stylebox_override(st, s)
	b.add_theme_color_override("font_color", IVORY)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


# ---------------------------------------------------------------- in play

func attach(s: Sim, cam: Camera3D) -> void:
	sim = s
	overlay.sim = s
	overlay.cam = cam
	overlay.pings.clear()
	status.sim = s
	status.was = s.player.hand
	meter.sim = s
	radar.setup(s)


## What the floor is about, shown on arrival and kept top left.
func brief(n: int, who: String) -> void:
	floor_text = "FLOOR %d" % n
	target_text = "Eliminate %s" % who
	var jobs := PackedStringArray()
	if sim.need_kill:
		jobs.append(target_text)
	if sim.need_intel:
		jobs.append("Copy the files from the corner office")
	card("Floor %d" % n, ".  ".join(jobs))


func toast(text: String, col := IVORY, hold := 1.7) -> void:
	l_toast.text = text
	l_toast.add_theme_color_override("font_color", col)
	l_toast.autowrap_mode = TextServer.AUTOWRAP_OFF
	l_toast.custom_minimum_size.x = 0
	var w := sans.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	if w > 760.0:
		l_toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l_toast.custom_minimum_size.x = 720
	toast_box.reset_size()
	if toast_tween:
		toast_tween.kill()
	var t := create_tween()
	toast_tween = t
	t.tween_property(toast_box, "modulate:a", 1.0, 0.12)
	t.tween_interval(hold)
	t.tween_property(toast_box, "modulate:a", 0.0, 0.5)


func card(title: String, sub: String) -> void:
	l_card.text = title
	l_card2.text = sub
	var t := create_tween()
	t.tween_property(l_card, "modulate:a", 1.0, 0.5)
	t.parallel().tween_property(l_card2, "modulate:a", 1.0, 0.9)
	t.tween_interval(2.4)
	t.tween_property(l_card, "modulate:a", 0.0, 0.8)
	t.parallel().tween_property(l_card2, "modulate:a", 0.0, 0.8)


func _process(dt: float) -> void:
	hurt_flash = maxf(0.0, hurt_flash - dt * 2.2)
	veil.color = Color(0.55, 0.0, 0.04, hurt_flash * 0.4)
	if bench:
		bench_t += dt
		bench.rotation = Vector3(0.10 * sin(bench_t * 0.7), 0.42 * sin(bench_t * 0.55), 0.05)
	if not sim or not play_ui.visible:
		return
	toast_box.position = Vector2(root.size.x * 0.5 - toast_box.size.x * 0.5, root.size.y - 212 - toast_box.size.y)
	goals.queue_redraw()


## A checklist. Jobs are struck off as they are done, and the way out lights up last.
func _draw_goals() -> void:
	if not sim:
		return
	var w := bold.get_string_size(floor_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	Status.plate(goals, Rect2(0, 0, w + 44, 36), Color(BLOOD, 0.95))
	goals.draw_string(bold, Vector2(24, 27), floor_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, IVORY)
	var rows := []
	if sim.need_kill:
		rows.append([target_text, not sim.target.alive, true])
	if sim.need_intel:
		rows.append(["Copy the files from the corner office", sim.intel >= 1.0, true])
	rows.append(["Leave by the lift", false, sim.objective_done()])
	var y := 46.0
	for r: Array in rows:
		var tw := sans.get_string_size(r[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		Status.plate(goals, Rect2(0, y, tw + 56, 28), Color(INK, 0.72), Color(0, 0, 0, 0))
		var box := Rect2(16, y + 7, 14, 14)
		var col := Color(IVORY, 0.45) if r[1] or not r[2] else BRASS
		goals.draw_rect(box, col, false, 2.0)
		if r[1]:
			goals.draw_polyline(PackedVector2Array([box.position + Vector2(2, 7), box.position + Vector2(6, 12), box.position + Vector2(14, -2)]), TEAL, 3.0, true)
			goals.draw_line(Vector2(38, y + 15), Vector2(38 + tw, y + 15), Color(IVORY, 0.45), 1.5)
		goals.draw_string(sans, Vector2(38, y + 20), r[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(IVORY, 0.5) if r[1] or not r[2] else IVORY)
		y += 32.0
	# Somebody on the radio: how long you have to stop them.
	if sim.radio > 0.05:
		var s := "GUARD IS CALLING IT IN"
		var rw := bold.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x + 56
		var x := root.size.x * 0.5 - goals.position.x - rw * 0.5
		Status.plate(goals, Rect2(x, 0, rw, 36), Color(INK, 0.9), BLOOD)
		Status.plate(goals, Rect2(x, 38, rw * sim.radio, 7), BLOOD)
		goals.draw_string(bold, Vector2(x + 30, 26), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, Color("ff5168"))


# ----------------------------------------------------------------- screens

func clear_screen() -> void:
	bench = null
	bench_key = ""
	faces.clear()
	if screen:
		screen.queue_free()
		screen = null


## A dark sheet with a leaning edge. `share` is how much of the width it covers.
func _new_screen(share: float, dark := 0.93) -> VBoxContainer:
	clear_screen()
	play_ui.visible = false
	screen = Control.new()
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(screen)
	var sheet := Control.new()
	sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheet.draw.connect(func() -> void:
		var z := sheet.size
		if share >= 1.0:
			sheet.draw_rect(Rect2(Vector2.ZERO, z), Color(0.012, 0.014, 0.020, dark))
		else:
			var x := z.x * share
			var cut := z.y * 0.20
			sheet.draw_colored_polygon(PackedVector2Array([Vector2.ZERO, Vector2(x + cut * 0.5, 0), Vector2(x - cut * 0.5, z.y), Vector2(0, z.y)]), Color(0.012, 0.014, 0.020, dark))
			sheet.draw_colored_polygon(PackedVector2Array([Vector2(x + cut * 0.5, 0), Vector2(x + cut * 0.5 + 7, 0), Vector2(x - cut * 0.5 + 7, z.y), Vector2(x - cut * 0.5, z.y)]), BLOOD)
			sheet.draw_colored_polygon(PackedVector2Array([Vector2(x + cut * 0.5 + 14, 0), Vector2(x + cut * 0.5 + 16, 0), Vector2(x - cut * 0.5 + 16, z.y), Vector2(x - cut * 0.5 + 14, z.y)]), Color(BRASS, 0.8)))
	screen.add_child(sheet)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 84
	v.offset_right = -84
	v.offset_top = 40
	v.offset_bottom = -40
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 10)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(v)
	return v


func _controls(parent: Node, columns := 2) -> void:
	var g := GridContainer.new()
	g.columns = columns
	g.add_theme_constant_override("h_separation", 46)
	g.add_theme_constant_override("v_separation", 18)
	parent.add_child(g)
	for group: Array in CONTROLS:
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 3)
		v.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		g.add_child(v)
		_label(v, group[0], 21, BLOOD.lightened(0.15), bold)
		for c: Array in group[1]:
			var h := HBoxContainer.new()
			v.add_child(h)
			_label(h, c[0], 17, BRASS, bold).custom_minimum_size.x = 142
			_label(h, c[1], 17, IVORY)


func show_title(best: int, partner: int) -> void:
	play_ui.visible = false
	picked = partner
	var v := _new_screen(0.50)
	_label(v, "Silent Partner", 104, IVORY, serif)
	_label(v, "Every floor is different. Every contract ends the same way.", 21, BRASS)
	_gap(v, 14)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)
	for i in Wardrobe.PARTNERS.size():
		faces.append(_face(row, i))
	_gap(v, 2)
	l_partner = _label(v, "", 42, IVORY, serif)
	l_partner2 = _label(v, "", 19, DIM)
	var kit := HBoxContainer.new()
	kit.add_theme_constant_override("separation", 20)
	v.add_child(kit)
	arm_art = TextureRect.new()
	arm_art.custom_minimum_size = Vector2(170, 54)
	arm_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	arm_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	kit.add_child(arm_art)
	l_arm = _label(kit, "", 18, IVORY)
	l_arm.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	name_partner(partner)
	_gap(v, 10)
	_button(v, "Take the contract", func() -> void: start_pressed.emit(), true).grab_focus()
	_button(v, "Controls", func() -> void: show_controls(func() -> void: show_title(best, picked)))
	_button(v, "Quit", func() -> void: quit_pressed.emit())
	if best > 0:
		_gap(v, 4)
		_label(v, "Best run: floor %d" % best, 17, DIM)


func _face(parent: Node, i: int) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(126, 156)
	b.icon = load("res://ui/face_%s.png" % Wardrobe.PARTNERS[i].model)
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.tooltip_text = Wardrobe.PARTNERS[i].name
	b.pressed.connect(func() -> void:
		if i != picked:
			partner_changed.emit(i - picked))
	parent.add_child(b)
	return b


func name_partner(i: int) -> void:
	picked = i
	var p: Dictionary = Wardrobe.PARTNERS[i]
	var w: Dictionary = Sim.WEAPONS[p.gun]
	l_partner.text = p.name
	l_partner2.text = p.line
	arm_art.texture = Status.picture(p.gun)
	l_arm.text = "%s\n%s" % [p.arm, "Swing it, throw it, pick it up again" if w.has("melee") else "%d rounds, %s" % [w.mag, "fully automatic" if w.get("auto", false) else "stops people harder" if w.stop > 1.2 else "fast and accurate"]]
	for k in faces.size():
		for st: String in ["normal", "hover", "pressed", "focus"]:
			var s := StyleBoxFlat.new()
			s.bg_color = Color(0.16, 0.06, 0.08) if k == i else Color(0.075, 0.085, 0.11) if st == "normal" else Color(0.13, 0.14, 0.18)
			s.set_border_width_all(3 if k == i else 1)
			s.border_color = BLOOD if k == i else Color(BRASS, 0.35 if st == "normal" else 0.9)
			if st == "focus":
				s.draw_center = false
				s.set_border_width_all(2)
				s.border_color = IVORY
			faces[k].add_theme_stylebox_override(st, s)
		faces[k].self_modulate = Color.WHITE if k == i else Color(0.62, 0.62, 0.66)


func show_controls(back: Callable) -> void:
	var v := _new_screen(1.0, 0.95)
	_label(v, "Controls", 72, IVORY, serif)
	_gap(v, 12)
	_controls(v)
	_gap(v, 22)
	_button(v, "Back", back, true).grab_focus()


func show_pause() -> void:
	var v := _new_screen(0.46)
	_label(v, "On hold", 84, IVORY, serif)
	_gap(v, 8)
	_button(v, "Resume", func() -> void: resume_pressed.emit(), true).grab_focus()
	_button(v, "Controls", func() -> void: show_controls(show_pause))
	_button(v, "Lighting  (F1)", func() -> void: lighting_pressed.emit())
	_button(v, "Restart floor", func() -> void: retry_pressed.emit())
	_button(v, "Abandon contract", func() -> void: title_pressed.emit())
	_gap(v, 16)
	for bus: String in ["Music", "Fx"]:
		var h := HBoxContainer.new()
		v.add_child(h)
		var l := _label(h, "Music" if bus == "Music" else "Effects", 20, IVORY)
		l.custom_minimum_size.x = 110
		var s := HSlider.new()
		s.custom_minimum_size = Vector2(300, 30)
		s.max_value = 1.0
		s.step = 0.05
		s.value = volumes[bus]
		s.value_changed.connect(func(x: float) -> void:
			volumes[bus] = x
			volume_changed.emit(bus, x))
		h.add_child(s)


func show_dead(n: int) -> void:
	var v := _new_screen(0.52, 0.86)
	_label(v, "Contract\nterminated", 92, BLOOD.lightened(0.08), serif)
	_label(v, "Floor %d. You were %s." % [n, "never seen" if sim.stats.spotted == 0 else "seen once" if sim.stats.spotted == 1 else "seen %d times" % sim.stats.spotted], 23, IVORY)
	_gap(v, 18)
	_button(v, "Try this floor again  (R)", func() -> void: retry_pressed.emit(), true).grab_focus()
	_button(v, "Back to title", func() -> void: title_pressed.emit())


static func rating(s: Dictionary, t: float) -> Array:
	if s.spotted == 0 and s.bodies == 0 and s.kills <= 1:
		return ["Silent Partner", "No witnesses. No collateral. Nobody knows you were here."]
	if s.spotted == 0 and s.bodies == 0:
		return ["Senior Partner", "Never seen, and nothing left lying around."]
	if s.spotted == 0:
		return ["Associate", "Never seen, but they found the bodies."]
	if s.spotted <= 2 and t < 150.0:
		return ["Contractor", "Loud in places. Fast enough to get away with it."]
	return ["Liability", "The whole building knows your face."]


func show_clear(n: int, choices: Array) -> void:
	var v := _new_screen(1.0, 0.90)
	var s := sim.stats
	var r := rating(s, sim.time)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 40)
	v.add_child(top)
	var head := VBoxContainer.new()
	head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_theme_constant_override("separation", 4)
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_child(head)
	_label(head, "FLOOR %d CLOSED" % n, 22, BRASS, bold)
	_label(head, r[0], 80, IVORY, serif)
	_label(head, r[1], 20, DIM)
	_gap(head, 14)
	var acc := 0 if s.shots == 0 else int(100.0 * s.hits / s.shots)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 34)
	head.add_child(row)
	for q: Array in [["%d:%02d" % [int(sim.time) / 60, int(sim.time) % 60], "Time"], [str(s.kills), "Kills"], [str(s.finishers), "Finishers"], ["%d%%" % acc, "Accuracy"], [str(s.spotted), "Times seen"], [str(s.bodies), "Bodies found"]]:
		var c := VBoxContainer.new()
		c.add_theme_constant_override("separation", -2)
		row.add_child(c)
		_label(c, q[0], 36, IVORY, bold)
		_label(c, q[1], 16, DIM)
	_workbench(top)
	_gap(v, 16)
	_label(v, "Choose one for the next floor", 22, BRASS, bold)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 20)
	v.add_child(h)
	for i in choices.size():
		var b := _card(h, choices[i])
		if i == 0:
			b.grab_focus.call_deferred()


## Your weapon on a dark cloth, with the attachment you are considering already fitted.
func _workbench(parent: Node) -> void:
	var box := SubViewportContainer.new()
	box.stretch = true
	box.custom_minimum_size = Vector2(620, 300)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(box)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	box.add_child(vp)
	var e := WorldEnvironment.new()
	e.environment = Environment.new()
	e.environment.background_mode = Environment.BG_COLOR
	e.environment.background_color = Color(0, 0, 0, 0)
	e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.environment.ambient_light_color = Color("8fa4c4")
	e.environment.ambient_light_energy = 0.6
	vp.add_child(e)
	for q: Array in [[Vector3(-40, 25, 0), 2.4, "fff0dc"], [Vector3(-10, 165, 0), 2.8, "a9c4ff"], [Vector3(-75, -70, 0), 1.0, "ffd9b0"]]:
		var l := DirectionalLight3D.new()
		l.rotation_degrees = q[0]
		l.light_energy = q[1]
		l.light_color = Color(q[2])
		vp.add_child(l)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.near = 0.05
	cam.position = Vector3(0, 0.0, 2.0)
	vp.add_child(cam)
	bench = Node3D.new()
	vp.add_child(bench)
	_lay_out("")


func _lay_out(key: String) -> void:
	if not bench or not sim or key == bench_key and bench.get_child_count() > 0:
		return
	bench_key = key
	for c in bench.get_children():
		c.queue_free()
	var kit := sim.perks.duplicate()
	if key != "" and Sim.PERKS[key].kind != "self":
		kit[key] = kit.get(key, 0) + 1
	var g := Figure.assemble(sim.own, kit)
	var a := g.mesh.get_aabb()
	for c: MeshInstance3D in g.get_children():
		a = a.merge(c.transform * c.mesh.get_aabb())
	g.position = -a.get_center()
	bench.add_child(g)
	var cam := bench.get_viewport().get_camera_3d() if bench.is_inside_tree() else null
	if cam == null:
		for n in bench.get_parent().get_children():
			if n is Camera3D:
				cam = n
	cam.size = maxf(a.size.x * 0.60, a.size.y * 1.45)


## An upgrade card. Everything inside is laid out by containers, and the card grows to fit its words.
func _card(parent: Node, key: String) -> Button:
	var pk: Dictionary = Sim.PERKS[key]
	var own: bool = pk.kind != "self"
	var col := BRASS if own else TEAL
	var b := Button.new()
	b.custom_minimum_size = Vector2(350, 250)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for st: String in ["normal", "hover", "pressed", "focus"]:
		var s := StyleBoxFlat.new()
		s.bg_color = Color(0.055, 0.063, 0.082, 0.96) if st == "normal" else Color(0.105, 0.115, 0.145, 0.98)
		s.border_color = Color(col, 0.45) if st == "normal" else col
		s.set_border_width_all(1)
		s.border_width_top = 6
		if st == "focus":
			s.draw_center = false
			s.set_border_width_all(2)
			s.border_width_top = 6
		b.add_theme_stylebox_override(st, s)
	b.pressed.connect(func() -> void: perk_chosen.emit(key))
	b.mouse_entered.connect(func() -> void: _lay_out(key))
	b.focus_entered.connect(func() -> void: _lay_out(key))
	parent.add_child(b)
	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for q: Array in [["margin_left", 24], ["margin_right", 24], ["margin_top", 22], ["margin_bottom", 20]]:
		m.add_theme_constant_override(q[0], q[1])
	b.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(v)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 18)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(h)
	var art := Control.new()
	art.custom_minimum_size = Vector2(64, 64)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.draw.connect(func() -> void: Status.icon(art, key, Vector2(32, 32), 27.0, col))
	h.add_child(art)
	var side := VBoxContainer.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	side.add_theme_constant_override("separation", 0)
	side.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(side)
	_label(side, "%s attachment" % Sim.WEAPONS[sim.own].name if own else "Ability", 16, col, bold)
	var have: int = sim.perks.get(key, 0)
	if pk.max > 1:
		_label(side, "Level %d of %d" % [have + 1, pk.max], 16, DIM)
	for t: Array in [[pk.name, 30, IVORY, serif], [pk.desc, 19, Color(IVORY, 0.78), sans]]:
		var l := _label(v, t[0], t[1], t[2], t[3])
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var fit := func() -> void: b.custom_minimum_size.y = maxf(250.0, m.get_combined_minimum_size().y)
	m.minimum_size_changed.connect(fit)
	fit.call_deferred()
	return b
