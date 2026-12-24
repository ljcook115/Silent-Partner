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
signal look_changed(by: int)
signal hair_changed(which: int, by: int)
signal syllable(who: String)
signal call_ended

const IVORY := Color("f4efe4")
const BRASS := Color("c8a35a")
const BLOOD := Color("d4213d")

const CONTROLS := [
	["Move", [["WASD", "Move"], ["Shift / C", "Sneak, or toggle it"], ["Space", "Vault a desk, or dodge roll"], ["Into a wall", "Take cover. Aim to lean out"]]],
	["Shoot", [["Left click", "Fire, or swing the bat"], ["Right click", "Aim. At the floor in front of them: legs"], ["R", "Reload"], ["X  1  2", "Switch weapon"], ["G", "Throw what you're holding"]]],
	["Hand to hand", [["F, unseen", "Neck snap. Choke if you sneak up"], ["F face to face", "Strike. Three make a combo"], ["F while reeling", "Finisher: kick, throw or suplex"]]],
	["Other", [["E", "Take a weapon, drag a body, copy files"], ["Q", "Toss a coin to lure guards"], ["Mouse wheel", "Camera height"], ["V", "Show the job and your kit"], ["F2", "Change the interface"], ["F1", "Lighting window"], ["Esc", "Pause"]]],
]

var sim: Sim
var look: Look = Look.make(1)
var skin := 1                    # which Look is in use
var redo := Callable()           # shows the open menu again, after the look changes
var radar := Radar.new()
var overlay := Overlay.new()
var board := Control.new()       # everything the look draws during play
var root := Control.new()
var play_ui := Control.new()
var screen: Control
var veil := ColorRect.new()
var hurt_flash := 0.0
var volumes := {"Music": 0.8, "Fx": 0.9}
var beat := 0.0                  # the music's pulse, from main.gd

# What there is to show, read by the looks. Values ending in _k fade between 0 and 1.
var floor_no := 1
var clause := ""
var target_text := ""
var file_text := ""
var toast_text := ""
var toast_col := IVORY
var toast_k := 0.0
var toast_t := 0.0
var card_sub := ""
var card_k := 0.0
var card_age := 9.0
var swing := 0.0                 # switching weapons
var kick := 0.0                  # firing
var goal_k := 0.0                # the job has just changed
var goal_t := 0.0
var gun_k := 0.0                 # the gun matters right now
var gun_t := 0.0
var peek := false                # V held
var peek_k := 0.0
var streak := 0                  # people put down in quick succession
var streak_age := 9.0
var streak_k := 0.0
var hand_was := 0
var mag_was := 0
var goals_was := ""

var faces: Array[Button] = []
var picked := 0
var l_partner: Label
var l_partner2: Label
var l_arm: Label
var arm_art: TextureRect
var looks_box: VBoxContainer
var bench: Node3D                # the gun on the workbench
var bench_key := ""
var bench_t := 0.0
# The call in the lift
var lines: Array = []
var line_at := 0
var line_t := 0.0
var line_n := 0                  # letters shown
var line_blip := 0
var caller := ""


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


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
	board.set_anchors_preset(Control.PRESET_FULL_RECT)
	board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board.draw.connect(func() -> void:
		if sim:
			look.play(board, self))
	play_ui.add_child(overlay)
	play_ui.add_child(radar)
	play_ui.add_child(board)
	overlay.hud = self
	wear(skin)


## Change the whole interface to another direction.
func wear(i: int) -> void:
	skin = posmod(i, Look.COUNT)
	look = Look.make(skin)
	overlay.look = look
	radar.wear(look.map())
	var r := Radar.R * 2.0 * radar.scale.x
	_pin(radar, Control.PRESET_BOTTOM_RIGHT, Vector2(-r - 36, -r - 36))
	if redo.is_valid() and screen:
		redo.call()


# ------------------------------------------------------------------ pieces

func _label(parent: Node, text: String, sz: int, col: Color, f: Font = null) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", f if f else look.body)
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _pin(c: Control, preset: Control.LayoutPreset, off: Vector2) -> void:
	c.set_anchors_preset(preset)
	c.offset_left = off.x
	c.offset_top = off.y


func _gap(parent: Node, h: float) -> void:
	var c := Control.new()
	c.custom_minimum_size.y = h
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(c)


## Takes a button's own look away and lets the interface paint one behind its words.
func _paint(b: Button, primary: bool, side: float, painter: Callable) -> void:
	for st: String in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
		var e := StyleBoxEmpty.new()
		e.content_margin_left = side
		e.content_margin_right = side
		b.add_theme_stylebox_override(st, e)
	var back := Control.new()
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.show_behind_parent = true
	b.add_child(back)
	var state := func() -> int: return 2 if b.is_pressed() else 1 if b.is_hovered() or b.has_focus() else 0
	back.draw.connect(func() -> void: painter.call(back, state.call()))
	var fresh := func() -> void:
		var col := look.button_text(primary, state.call())
		for c: String in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
			b.add_theme_color_override(c, col)
		back.queue_redraw()
	for sig: Signal in [b.mouse_entered, b.mouse_exited, b.focus_entered, b.focus_exited, b.button_down, b.button_up]:
		sig.connect(fresh)
	fresh.call()
	if look is LookNeon:
		get_tree().process_frame.connect(back.queue_redraw)


func _button(parent: Node, text: String, cb: Callable, primary := false, wide := 330.0) -> Button:
	var b := Button.new()
	b.text = look.heading(text)
	b.add_theme_font_override("font", look.bold)
	b.add_theme_font_size_override("font_size", 23)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.custom_minimum_size = Vector2(wide, 50)
	b.pressed.connect(cb)
	parent.add_child(b)
	_paint(b, primary, 0.0 if look is LookClean else 26.0, func(c: Control, st: int) -> void: look.button(c, st, primary))
	return b


## "Hair  < Quiff >": steps through a list. `value` returns the words to show now.
func _chooser(parent: Node, what: String, value: Callable, step: Callable) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 4)
	parent.add_child(h)
	_label(h, look.heading(what), 17, look.dim, look.bold).custom_minimum_size.x = 104
	var shown := Label.new()
	var arrow := func(sign_: String, by: int) -> void:
		var b := Button.new()
		b.text = sign_
		b.add_theme_font_override("font", look.bold)
		b.add_theme_font_size_override("font_size", 20)
		b.custom_minimum_size = Vector2(34, 30)
		b.pressed.connect(func() -> void:
			step.call(by)
			if is_instance_valid(shown):
				shown.text = look.heading(value.call()))
		h.add_child(b)
		_paint(b, false, 0.0, func(c: Control, st: int) -> void:
			if st > 0:
				c.draw_rect(Rect2(Vector2(2, 2), c.size - Vector2(4, 4)), Color(look.accent, 0.9), false, 2.0))
	arrow.call("<", -1)
	shown.text = look.heading(value.call())
	shown.add_theme_font_override("font", look.bold)
	shown.add_theme_font_size_override("font_size", 19)
	shown.add_theme_color_override("font_color", look.text)
	shown.custom_minimum_size.x = 190
	shown.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.add_child(shown)
	arrow.call(">", 1)


# ---------------------------------------------------------------- in play

func attach(s: Sim, cam: Camera3D) -> void:
	sim = s
	overlay.sim = s
	overlay.cam = cam
	overlay.pings.clear()
	overlay.says.clear()
	hand_was = s.player.hand
	mag_was = s.player.mag
	streak = 0
	streak_age = 9.0
	toast_t = 0.0
	toast_k = 0.0
	radar.setup(s)


## What the floor is about, shown on arrival and kept on screen.
func brief(n: int, info: Dictionary) -> void:
	floor_no = n
	clause = info.clause
	target_text = "Eliminate %s, %s" % [info.get("name", "the target"), info.get("role", "management")]
	file_text = "Copy %s from the corner office" % info.get("file", "the files")
	var jobs := PackedStringArray()
	if sim.need_kill:
		jobs.append(target_text)
	if sim.need_intel:
		jobs.append(file_text)
	card_sub = ".  ".join(jobs)
	card_age = 0.0
	goal_t = 5.5
	goals_was = str(goals())


## The jobs on this floor: [words, done, can be done now].
func goals() -> Array:
	var rows := []
	if sim.need_kill:
		rows.append([target_text, not sim.target.alive, true])
	if sim.need_intel:
		rows.append([file_text, sim.intel >= 1.0, true])
	rows.append(["Leave by the lift", false, sim.objective_done()])
	return rows


func toast(text: String, col := IVORY, hold := 1.7) -> void:
	toast_text = text
	toast_col = look.danger if col == BLOOD else look.text
	toast_t = hold + 0.12


## Somebody went down.
func felled() -> void:
	streak = streak + 1 if streak_age < 3.2 else 1
	streak_age = 0.0


func _process(dt: float) -> void:
	hurt_flash = maxf(0.0, hurt_flash - dt * 2.2)
	veil.color = Color(0.55, 0.0, 0.04, hurt_flash * 0.4)
	look.time += dt
	look.beat = beat
	if bench:
		bench_t += dt
		bench.rotation = Vector3(0.10 * sin(bench_t * 0.7), 0.42 * sin(bench_t * 0.55), 0.05)
	if screen and (look is LookNeon or not lines.is_empty()):
		for c in screen.get_children():
			if c is Control:
				c.queue_redraw()
	if not lines.is_empty():
		_talk(dt)
	if not sim or not play_ui.visible:
		return
	var p := sim.player
	var ease_ := func(now: float, on: bool, up: float, down: float) -> float: return move_toward(now, 1.0 if on else 0.0, dt * (up if on else down))
	toast_t -= dt
	toast_k = ease_.call(toast_k, toast_t > 0.0, 9.0, 3.0)
	card_age += dt
	card_k = ease_.call(card_k, card_age < 2.9, 4.0, 2.0)
	if hand_was != p.hand:
		hand_was = p.hand
		swing = 1.0
		gun_t = 2.0
	if p.mag != mag_was:
		if p.mag < mag_was:
			kick = 1.0
		mag_was = p.mag
		gun_t = 2.0
	if p.ads > 0.05 or p.reload > 0.0:
		gun_t = maxf(gun_t, 0.8)
	swing = move_toward(swing, 0.0, dt * 5.0)
	kick = move_toward(kick, 0.0, dt * 9.0)
	gun_t -= dt
	gun_k = ease_.call(gun_k, gun_t > 0.0, 9.0, 2.5)
	if str(goals()) != goals_was:
		goals_was = str(goals())
		goal_t = 4.0
	goal_t -= dt
	goal_k = ease_.call(goal_k, goal_t > 0.0, 4.0, 1.6)
	peek_k = ease_.call(peek_k, peek, 8.0, 5.0)
	streak_age += dt
	streak_k = ease_.call(streak_k, streak_age < 1.9, 20.0, 3.0)
	var quiet: float = look.map().get("quiet", 1.0)
	radar.modulate.a = lerpf(radar.modulate.a, 1.0 if peek or sim.tension() > 0 else quiet, 1.0 - exp(-5.0 * dt))
	board.queue_redraw()


# ------------------------------------------------------------ the lift phone

## Plays a call: letters appear one by one, and any key or click moves on.
func show_call(what: Array, name_: String) -> void:
	clear_screen()
	play_ui.visible = false
	redo = Callable()
	screen = Control.new()
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(screen)
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void:
		if line_at < lines.size():
			look.call_box(c, lines[line_at][0], lines[line_at][1], line_n, clause, caller)
			Look.put(c, look.body, Vector2(c.size.x - 40, 40), "Space: next    Esc: skip", 17, Color(1, 1, 1, 0.62), 1.0, 5))
	screen.add_child(c)
	lines = what
	caller = name_
	line_at = 0
	_next_line()


func _next_line() -> void:
	line_t = 0.0
	line_n = 0
	line_blip = 0


func _talk(dt: float) -> void:
	line_t += dt
	var s: String = lines[line_at][1]
	line_n = mini(s.length(), int(line_t * 42.0))
	var full := line_n >= s.length()
	if not full and line_n / 6 > line_blip:
		line_blip = line_n / 6
		if s[line_n] != " ":
			syllable.emit(lines[line_at][0])
	# It carries on by itself, given time to read.
	if full and line_t > s.length() / 42.0 + 1.3 + s.length() * 0.022:
		press_on()


## Finish the line, then go to the next, then hang up.
func press_on(skip := false) -> void:
	if lines.is_empty():
		return
	if not skip and line_n < (lines[line_at][1] as String).length():
		line_t = 99.0
		line_n = 9999
		line_t = (lines[line_at][1] as String).length() / 42.0
		return
	line_at += 1
	if skip or line_at >= lines.size():
		lines = []
		call_ended.emit()
	else:
		_next_line()


# ----------------------------------------------------------------- screens

func clear_screen() -> void:
	bench = null
	bench_key = ""
	faces.clear()
	lines = []
	if screen:
		screen.queue_free()
		screen = null


## A menu page. `part` is how much of the width it covers.
func _new_screen(part: float) -> VBoxContainer:
	clear_screen()
	play_ui.visible = false
	screen = Control.new()
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(screen)
	var sheet := Control.new()
	sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheet.draw.connect(func() -> void: look.sheet(sheet, part))
	screen.add_child(sheet)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_left = look.margin.x
	v.offset_right = -look.margin.x
	v.offset_top = look.margin.y
	v.offset_bottom = -look.margin.y
	v.alignment = look.align if part < 1.0 else BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", look.button_gap)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(v)
	return v


func _heading(parent: Node, s: String, sz: int, col: Color) -> Label:
	return _label(parent, look.heading(s), int(sz * look.head_size), col, look.head)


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
		_label(v, look.heading(group[0]), 21, look.danger, look.bold)
		for c: Array in group[1]:
			var h := HBoxContainer.new()
			v.add_child(h)
			_label(h, c[0], 17, look.accent, look.bold).custom_minimum_size.x = 142
			_label(h, c[1], 17, look.text)


func show_title(best: int, partner: int) -> void:
	play_ui.visible = false
	picked = partner
	var v := _new_screen(look.share)
	redo = func() -> void: show_title(best, picked)
	_heading(v, "Silent Partner", 100, look.text)
	_label(v, "Every floor is different. Every contract ends the same way.", 19 if look is LookPaper else 21, look.dim if look is LookPaper else look.accent)
	_gap(v, 8)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)
	for i in Wardrobe.PARTNERS.size():
		faces.append(_face(row, i))
	_gap(v, 2)
	l_partner = _heading(v, "", 40, look.text)
	l_partner2 = _label(v, "", 18, look.dim)
	var kit := HBoxContainer.new()
	kit.add_theme_constant_override("separation", 20)
	v.add_child(kit)
	arm_art = TextureRect.new()
	arm_art.custom_minimum_size = Vector2(150, 46)
	arm_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	arm_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	arm_art.modulate = look.text
	kit.add_child(arm_art)
	l_arm = _label(kit, "", 17, look.text)
	l_arm.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	looks_box = VBoxContainer.new()
	looks_box.add_theme_constant_override("separation", 2)
	v.add_child(looks_box)
	name_partner(partner)
	_gap(v, 6)
	_button(v, "Take the contract", func() -> void: start_pressed.emit(), true).grab_focus()
	_button(v, "Controls", func() -> void: show_controls(func() -> void: show_title(best, picked)))
	_button(v, "Quit", func() -> void: quit_pressed.emit())
	if best > 0:
		_label(v, "Best run: floor %d" % best, 16, look.dim)


func _face(parent: Node, i: int) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(112, 138)
	b.icon = load("res://ui/face_%s.png" % Wardrobe.PARTNERS[i].model)
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.tooltip_text = Wardrobe.PARTNERS[i].name
	b.pressed.connect(func() -> void:
		if i != picked:
			partner_changed.emit(i - picked))
	parent.add_child(b)
	_paint(b, false, 4.0, func(c: Control, st: int) -> void: look.portrait(c, i == picked, st))
	return b


func name_partner(i: int) -> void:
	picked = i
	var p: Dictionary = Wardrobe.PARTNERS[i]
	var w: Dictionary = Sim.WEAPONS[p.gun]
	l_partner.text = look.heading(p.name)
	l_partner2.text = p.line
	arm_art.texture = Icons.picture(p.gun)
	l_arm.text = "%s\n%s" % [p.arm, "Swing it, throw it, pick it up again" if w.has("melee") else "%d rounds, %s" % [w.mag, "fully automatic" if w.get("auto", false) else "stops people harder" if w.stop > 1.2 else "fast and accurate"]]
	for k in faces.size():
		faces[k].self_modulate = Color.WHITE if k == i else Color(0.72, 0.72, 0.76)
		for c in faces[k].get_children():
			c.queue_redraw()
	for c in looks_box.get_children():
		c.queue_free()
	if Wardrobe.CUTS.has(p.model):
		_chooser(looks_box, "Hair", func() -> String: return Wardrobe.names_of(p.model)[0], func(by: int) -> void: hair_changed.emit(0, by))
		_chooser(looks_box, "Colour", func() -> String: return Wardrobe.names_of(p.model)[1], func(by: int) -> void: hair_changed.emit(1, by))
	else:
		_chooser(looks_box, "Mask", func() -> String: return Wardrobe.names_of(p.model)[1], func(by: int) -> void: hair_changed.emit(1, by))
	_chooser(looks_box, "Interface", func() -> String: return look.title, func(by: int) -> void: look_changed.emit(by))


func show_controls(back: Callable) -> void:
	var v := _new_screen(1.0)
	redo = func() -> void: show_controls(back)
	_heading(v, "Controls", 72, look.text)
	_gap(v, 12)
	_controls(v)
	_gap(v, 18)
	_button(v, "Back", back, true).grab_focus()


func show_pause() -> void:
	var v := _new_screen(minf(look.share, 0.47))
	redo = show_pause
	_heading(v, "On hold", 84, look.text)
	_gap(v, 8)
	_button(v, "Resume", func() -> void: resume_pressed.emit(), true).grab_focus()
	_button(v, "Controls", func() -> void: show_controls(show_pause))
	_button(v, "Lighting  (F1)", func() -> void: lighting_pressed.emit())
	_button(v, "Restart floor", func() -> void: retry_pressed.emit())
	_button(v, "Abandon contract", func() -> void: title_pressed.emit())
	_gap(v, 12)
	_chooser(v, "Interface", func() -> String: return look.title, func(by: int) -> void: look_changed.emit(by))
	_label(v, look.line, 16, look.dim)
	_gap(v, 6)
	for bus: String in ["Music", "Fx"]:
		var h := HBoxContainer.new()
		v.add_child(h)
		var l := _label(h, "Music" if bus == "Music" else "Effects", 20, look.text)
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
	var v := _new_screen(look.share)
	redo = func() -> void: show_dead(n)
	_heading(v, "Contract\nterminated", 92, look.danger)
	_label(v, "Floor %d. You put down %d of them first." % [n, sim.stats.kills] if sim.stats.kills > 0 else "Floor %d. They didn't even have to stand up." % n, 21, look.text)
	_gap(v, 18)
	_button(v, "Try this floor again  (R)", func() -> void: retry_pressed.emit(), true, 380.0).grab_focus()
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
	var v := _new_screen(1.0)
	redo = func() -> void: show_clear(n, choices)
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
	_label(head, "FLOOR %d CLOSED" % n, 22, look.accent, look.bold)
	_heading(head, r[0], 76, look.text)
	_label(head, r[1], 18, look.dim)
	_gap(head, 14)
	var acc := 0 if s.shots == 0 else int(100.0 * s.hits / s.shots)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 34)
	head.add_child(row)
	for q: Array in [["%d:%02d" % [int(sim.time) / 60, int(sim.time) % 60], "Time"], [str(s.kills), "Kills"], [str(s.finishers), "Finishers"], ["%d%%" % acc, "Accuracy"], [str(s.spotted), "Times seen"], [str(s.bodies), "Bodies found"]]:
		var c := VBoxContainer.new()
		c.add_theme_constant_override("separation", -2)
		row.add_child(c)
		_label(c, q[0], 34, look.text, look.bold)
		_label(c, q[1], 15, look.dim)
	_workbench(top)
	_gap(v, 16)
	_label(v, look.heading("Choose one for the next floor"), 22, look.accent, look.bold)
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
	var col := look.accent if own else look.accent2
	var b := Button.new()
	b.custom_minimum_size = Vector2(350, 250)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(func() -> void: perk_chosen.emit(key))
	b.mouse_entered.connect(func() -> void: _lay_out(key))
	b.focus_entered.connect(func() -> void: _lay_out(key))
	parent.add_child(b)
	_paint(b, false, 0.0, func(c: Control, st: int) -> void: look.card(c, st, own))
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
	art.draw.connect(func() -> void: Icons.icon(art, key, Vector2(32, 32), 27.0, col))
	h.add_child(art)
	var side := VBoxContainer.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	side.add_theme_constant_override("separation", 0)
	side.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(side)
	_label(side, "%s attachment" % Sim.WEAPONS[sim.own].name if own else "Ability", 16, col, look.bold)
	var have: int = sim.perks.get(key, 0)
	if pk.max > 1:
		_label(side, "Level %d of %d" % [have + 1, pk.max], 16, look.on_card_dim)
	for t: Array in [[look.heading(pk.name), 27, look.on_card, look.bold], [pk.desc, 18, look.on_card_dim, look.body]]:
		var l := _label(v, t[0], t[1], t[2], t[3])
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var fit := func() -> void: b.custom_minimum_size.y = maxf(250.0, m.get_combined_minimum_size().y)
	m.minimum_size_changed.connect(fit)
	fit.call_deferred()
	return b
