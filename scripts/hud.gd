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
signal volume_let_go(bus: String)
signal options_shown(on: bool)
signal keys_changed
signal full_pressed
signal turned(by: float)
signal mask_changed(which: int, by: int)
signal syllable(who: String)
signal call_ended

const IVORY := Color("f4efe4")
const BRASS := Color("c8a35a")
const BLOOD := Color("d4213d")

## The volumes on the options screen: bus -> what it is called.
const VOLUMES := {"Master": "Master volume", "Music": "Music", "Fx": "Sound effects", "Voice": "Voices"}

var sim: Sim
var look: Look = LookNeon.new()
var radar := Radar.new()
var overlay := Overlay.new()
var board := Control.new()       # everything the look draws during play
var root := Control.new()
var play_ui := Control.new()
var screen: Control
var veil := ColorRect.new()
var hurt_flash := 0.0
var volumes := {"Master": 1.0, "Music": 0.8, "Fx": 0.9, "Voice": 0.9}
var full := false                # full screen, from main.gd
var beat := 0.0                  # the music's pulse, from main.gd

# What there is to show, read by the look. Values ending in _k fade between 0 and 1.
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
var streak := 0                  # people in the combo under way, or in the one that has just ended
var streak_age := 9.0
var streak_k := 0.0
var streak_left := 0.0           # how much of the time to carry it on is left, 1 to 0
var streak_points := 0
var cashed := 0                  # what the combo that has just ended came to, 0 while one is under way
var earned := 0                  # points from the floors below this one
var score_shown := 0.0
var score_kick := 0.0
var hand_was := 0
var mag_was := 0
# Nothing sets these any more. They are here so that look_clean.gd, which the game no longer uses, still compiles.
var goal_k := 0.0
var gun_k := 0.0
var peek_k := 0.0

var faces: Array[Button] = []
var picked := 0
var l_partner: Label
var l_partner2: Label
var l_arm: Label
var arm_art: TextureRect
var mask_box: VBoxContainer      # the Broker's choices, beside his portrait
var l_mask: Label
var l_hide: Label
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
var standby := false             # the call is over and the doors wait for you
var standby_t := 0.0
# The options screen
var back := Callable()           # where Esc goes from the page that is open
var waiting := []                # the key being changed: [action, which of its two]
var slots := {}                  # action -> {name, buttons}
var l_full: Button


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
	overlay.look = look
	radar.wear(look.map())
	_pin(radar, Control.PRESET_BOTTOM_RIGHT, Vector2.ONE * (-Radar.R * 2.0 - 36))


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
	_paint(b, primary, 26.0, func(c: Control, st: int) -> void: look.button(c, st, primary))
	return b


## "Mask" over "< Bull >": steps through a list. Returns the label for the name between the arrows.
func _chooser(parent: Node, what: String, step: Callable) -> Label:
	_label(parent, look.heading(what), 16, look.dim, look.bold).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 4)
	parent.add_child(h)
	var arrow := func(sign_: String, by: int) -> void:
		var b := Button.new()
		b.text = sign_
		b.add_theme_font_override("font", look.bold)
		b.add_theme_font_size_override("font_size", 20)
		b.custom_minimum_size = Vector2(34, 30)
		b.pressed.connect(func() -> void: step.call(by))
		h.add_child(b)
		_paint(b, false, 0.0, func(c: Control, st: int) -> void:
			if st > 0:
				c.draw_rect(Rect2(Vector2(2, 2), c.size - Vector2(4, 4)), Color(look.accent, 0.9), false, 2.0))
	arrow.call("<", -1)
	var shown := _label(h, "", 19, look.text, look.bold)
	shown.custom_minimum_size.x = 170
	shown.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	arrow.call(">", 1)
	return shown


# ---------------------------------------------------------------- in play

func attach(s: Sim, cam: Camera3D) -> void:
	sim = s
	overlay.sim = s
	overlay.cam = cam
	overlay.pings.clear()
	overlay.says.clear()
	overlay.pops.clear()
	hand_was = s.player.hand
	mag_was = s.player.mag
	streak = 0
	streak_age = 9.0
	streak_k = 0.0
	cashed = 0
	score_shown = earned + s.score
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


## A combo is over. One person on their own isn't much of a combo, so that only goes on the score.
func combo_over(n: int, points: int) -> void:
	score_kick = 1.0
	if n >= 2:
		streak = n
		cashed = points
		streak_age = 0.0


func _process(dt: float) -> void:
	hurt_flash = maxf(0.0, hurt_flash - dt * 2.2)
	veil.color = Color(0.55, 0.0, 0.04, hurt_flash * 0.4)
	look.time += dt
	look.beat = beat
	if bench:
		bench_t += dt
		bench.rotation = Vector3(0.10 * sin(bench_t * 0.7), 0.42 * sin(bench_t * 0.55), 0.05)
	if screen:
		for c in screen.get_children():
			if c is Control:
				c.queue_redraw()
	if standby:
		standby_t += dt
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
	if p.mag != mag_was:
		if p.mag < mag_was:
			kick = 1.0
		mag_was = p.mag
	swing = move_toward(swing, 0.0, dt * 5.0)
	kick = move_toward(kick, 0.0, dt * 9.0)
	if sim.chain > 0:
		if sim.chain != streak or cashed > 0:
			streak_age = 0.0
		if sim.chain >= 2 or streak_k <= 0.0:
			streak = sim.chain
			cashed = 0
		streak_points = sim.chain_points
		streak_left = clampf(sim.chain_t / Sim.COMBO_TIME, 0.0, 1.0)
	streak_age += dt
	streak_k = ease_.call(streak_k, sim.chain >= 2 or cashed > 0 and streak_age < 1.8, 20.0, 3.0)
	var total := float(earned + sim.score)
	score_shown = move_toward(score_shown, total, maxf(absf(total - score_shown) * 7.0, 60.0) * dt)
	score_kick = move_toward(score_kick, 0.0, dt * 4.0)
	board.queue_redraw()


# ------------------------------------------------------------ the lift phone

## Plays a call: letters appear one by one. Nothing moves on until you say so, and nor do the doors at the end.
func show_call(what: Array, name_: String) -> void:
	clear_screen()
	play_ui.visible = false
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
			if line_n >= (lines[line_at][1] as String).length():
				look.prompt(c, Vector2(c.size.x - 160, c.size.y - 262 - 3.0 * sin(look.time * 5.0)), "Space", "Continue")
			Look.put(c, look.body, Vector2(c.size.x - 40, 40), "Esc: skip the call", 17, Color(1, 1, 1, 0.62), 1.0, 5)
		elif standby:
			look.start_box(c, floor_no, card_sub, "Space", standby_t))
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


## Finish the line, then go to the next, then wait to be told to start. Skipping goes straight to the waiting.
func press_on(skip := false) -> void:
	if standby:
		# Not on the same burst of presses that got through the call.
		if not skip and standby_t > 0.35:
			standby = false
			call_ended.emit()
		return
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
		standby = true
		standby_t = 0.0
	else:
		_next_line()


# ----------------------------------------------------------------- screens

func clear_screen() -> void:
	bench = null
	bench_key = ""
	faces.clear()
	lines = []
	standby = false
	back = Callable()
	waiting = []
	slots.clear()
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


## What there is to do and how, with the keys as they are now.
static func _moves() -> Array:
	var hit := Keys.label("melee")
	var wasd := Keys.labels(["up", "left", "down", "right"], "")
	var wheel: bool = Keys.binds.closer[0] == -MOUSE_BUTTON_WHEEL_UP and Keys.binds.further[0] == -MOUSE_BUTTON_WHEEL_DOWN
	return [
		["Move", [[wasd if wasd.length() == 4 else Keys.labels(["up", "left", "down", "right"], " "), "Move"], [Keys.labels(["sneak", "crouch"], " / "), "Sneak, or toggle it"], [Keys.label("roll"), "Vault a desk, or dodge roll"], ["Into a wall", "Take cover. Aim to lean out"]]],
		["Shoot", [[Keys.label("fire"), "Fire, or swing the bat"], [Keys.label("ads"), "Aim. At the floor in front of them: legs"], [Keys.label("reload"), "Reload"], [Keys.labels(["swap", "first", "second"]), "Switch weapon"], [Keys.label("toss"), "Throw what you're holding"]]],
		["Hand to hand", [["%s, unseen" % hit, "Neck snap. Choke if you sneak up"], ["%s face to face" % hit, "Strike. Three make a combo"], ["%s while reeling" % hit, "Finisher: kick, throw or suplex"]]],
		["Other", [[Keys.label("use"), "Take a weapon, drag a body, copy files"], [Keys.label("coin"), "Toss a coin to lure guards"], ["Mouse wheel" if wheel else Keys.labels(["closer", "further"], " / "), "Camera height"], ["F1", "Lighting window"], ["F11", "Full screen"], ["Esc", "Pause"]]],
		["Score", [["Combos", "Put the next one down before the bar runs out"], ["", "The points add up, times how many went down"]]],
		["Slow motion", [["When spotted", "They slow down. Your hands don't"], ["Cold Blood", "Neither does the rest of you, for twice as long"]]],
	]


func _controls(parent: Node, columns := 2) -> void:
	var g := GridContainer.new()
	g.columns = columns
	g.add_theme_constant_override("h_separation", 46)
	g.add_theme_constant_override("v_separation", 18)
	parent.add_child(g)
	for group: Array in _moves():
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 3)
		v.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		g.add_child(v)
		_label(v, look.heading(group[0]), 21, look.danger, look.bold)
		for c: Array in group[1]:
			var h := HBoxContainer.new()
			v.add_child(h)
			_label(h, c[0], Look.fit(look.bold, c[0], 17, 136), look.accent, look.bold).custom_minimum_size.x = 142
			_label(h, c[1], 17, look.text)


func show_title(best: int, partner: int, top := 0) -> void:
	play_ui.visible = false
	picked = partner
	var v := _new_screen(look.share)
	_turntable()
	var again := func() -> void: show_title(best, picked, top)
	_heading(v, "Silent Partner", 100, look.text)
	_label(v, "Every floor is different. Every contract ends the same way.", 21, look.accent)
	_gap(v, 8)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)
	for i in Wardrobe.PARTNERS.size():
		faces.append(_face(row, i))
	mask_box = VBoxContainer.new()
	mask_box.add_theme_constant_override("separation", 1)
	mask_box.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(mask_box)
	# Nothing to choose between until there is more than one animal.
	var many := Wardrobe.MASKS.size() > 1
	l_mask = null
	if many:
		l_mask = _chooser(mask_box, "Mask", func(by: int) -> void: mask_changed.emit(0, by))
		_gap(mask_box, 10)
	l_hide = _chooser(mask_box, "Colour" if many else "Mask colour", func(by: int) -> void: mask_changed.emit(1, by))
	name_mask()
	_gap(v, 2)
	l_partner = _heading(v, "", 40, look.text)
	l_partner2 = _label(v, "", 18, look.dim)
	_gap(v, 0)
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
	name_partner(partner)
	_gap(v, 10)
	_button(v, "Take the contract", func() -> void: start_pressed.emit(), true).grab_focus()
	_button(v, "Options", func() -> void: show_options(again))
	_button(v, "How to play", func() -> void: show_controls(again))
	_button(v, "Quit", func() -> void: quit_pressed.emit())
	if best > 0:
		_label(v, "Best floor: %d%s" % [best, "    Best score: %s" % Look.commas(top) if top > 0 else ""], 16, look.dim)


## The empty side of the title screen, where dragging turns whoever is standing there.
func _turntable() -> void:
	var t := Control.new()
	t.set_anchors_preset(Control.PRESET_FULL_RECT)
	t.anchor_left = look.share
	t.mouse_default_cursor_shape = Control.CURSOR_DRAG
	screen.add_child(t)
	screen.move_child(t, 1)          # over the backdrop, under the menu
	var hand := {"on": false, "speed": 0.0, "at": 0}
	t.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			# Let go while still moving and they carry on round for a moment.
			if not e.pressed and hand.on and Time.get_ticks_msec() - hand.at < 60:
				turned.emit(hand.speed * 0.14)
			hand.on = e.pressed
		elif e is InputEventMouseMotion and hand.on:
			turned.emit(-e.relative.x * 0.009)
			hand.speed = clampf(-e.velocity.x * 0.009, -14.0, 14.0)
			hand.at = Time.get_ticks_msec())
	var l := _label(t, "Drag to turn", 17, look.dim)
	l.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	l.offset_left = -140
	l.offset_top = -44


func _face(parent: Node, i: int) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(112, 138)
	b.icon = load("res://ui/face_%s.png" % Wardrobe.PARTNERS[i].model)
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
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
	mask_box.visible = p.model == "player_bull"


## The Broker's mask and its colour. Both change with the mask, since every animal has its own colours.
func name_mask() -> void:
	if l_mask:
		l_mask.text = look.heading(Wardrobe.mask().name)
	l_hide.text = look.heading(Wardrobe.hide_now()[0])


func show_controls(to: Callable) -> void:
	var v := _new_screen(1.0)
	back = to
	_heading(v, "How to play", 72, look.text)
	_gap(v, 4)
	_controls(v)
	_gap(v, 8)
	_button(v, "Back", go_back, true).grab_focus()


func go_back() -> void:
	var to := back
	options_shown.emit(false)
	to.call()


## Volumes, full screen, and every key. `to` is the screen to go back to.
func show_options(to: Callable) -> void:
	var v := _new_screen(1.0)
	back = to
	options_shown.emit(true)
	_heading(v, "Options", 72, look.text)
	_gap(v, 4)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 64)
	v.add_child(cols)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 6)
	cols.add_child(left)
	_label(left, look.heading("Sound"), 21, look.danger, look.bold)
	for bus: String in VOLUMES:
		_volume(left, bus)
	_gap(left, 16)
	_label(left, look.heading("Screen"), 21, look.danger, look.bold)
	l_full = _button(left, "", func() -> void: full_pressed.emit())
	name_full()
	_label(left, "F11 does the same at any time", 16, look.dim)
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 6)
	cols.add_child(right)
	_label(right, look.heading("Keys"), 21, look.danger, look.bold)
	_label(right, "Click one, then press the key or mouse button you want. Backspace leaves it empty, Esc changes nothing.", 16, look.dim)
	_gap(right, 2)
	var g := HBoxContainer.new()
	g.add_theme_constant_override("separation", 40)
	right.add_child(g)
	var half := ceili(Keys.ACTIONS.size() * 0.5)
	for i in 2:
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 5)
		g.add_child(col)
		for a: String in Keys.ACTIONS.keys().slice(i * half, (i + 1) * half):
			_key_row(col, a)
	name_keys()
	_gap(v, 10)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 26)
	v.add_child(h)
	_button(h, "Back", go_back, true).grab_focus()
	_button(h, "Reset keys", func() -> void:
		Keys.binds = Keys.fresh()
		waiting = []
		name_keys()
		keys_changed.emit(), false, 260.0)


## One volume: its name, how loud, and a bar to drag.
func _volume(parent: Node, bus: String) -> void:
	var h := HBoxContainer.new()
	parent.add_child(h)
	_label(h, VOLUMES[bus], 18, look.text).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var shown := _label(h, "%d%%" % roundi(volumes[bus] * 100.0), 18, look.accent, look.bold)
	var s := HSlider.new()
	s.name = bus
	s.custom_minimum_size = Vector2(330, 26)
	s.max_value = 1.0
	s.step = 0.05
	s.value = volumes[bus]
	# Its own look is taken away, and the interface paints one over it.
	for st: String in ["slider", "grabber_area", "grabber_area_highlight"]:
		s.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	var none := ImageTexture.create_from_image(Image.create_empty(1, 1, false, Image.FORMAT_RGBA8))
	for ic: String in ["grabber", "grabber_highlight", "grabber_disabled"]:
		s.add_theme_icon_override(ic, none)
	s.draw.connect(func() -> void: look.slider(s, s.value, 1 if s.has_focus() or Rect2(Vector2.ZERO, s.size).has_point(s.get_local_mouse_position()) else 0))
	get_tree().process_frame.connect(s.queue_redraw)
	s.value_changed.connect(func(x: float) -> void:
		volumes[bus] = x
		shown.text = "%d%%" % roundi(x * 100.0)
		volume_changed.emit(bus, x))
	s.drag_ended.connect(func(_new: bool) -> void: volume_let_go.emit(bus))
	parent.add_child(s)


## What an action is called and the two keys that do it.
func _key_row(parent: Node, a: String) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	parent.add_child(h)
	var l := _label(h, Keys.ACTIONS[a][0], 17, look.text)
	l.custom_minimum_size.x = 168
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var two: Array[Button] = []
	for i in 2:
		var b := Button.new()
		b.custom_minimum_size = Vector2(116, 34)
		b.add_theme_font_override("font", look.bold)
		b.clip_text = true
		b.pressed.connect(func() -> void:
			waiting = [a, i]
			name_keys())
		h.add_child(b)
		_paint(b, false, 4.0, func(c: Control, st: int) -> void: look.slot(c, st, waiting == [a, i]))
		two.append(b)
	slots[a] = {"name": l, "buttons": two}


## Writes the keys on their buttons. An action left with none stands out.
func name_keys() -> void:
	for a: String in slots:
		var none: bool = Keys.binds[a] == [0, 0]
		slots[a].name.add_theme_color_override("font_color", look.danger if none else look.text)
		for i in 2:
			var s := look.heading("Press a key" if waiting == [a, i] else Keys.title(Keys.binds[a][i]))
			slots[a].buttons[i].text = s
			slots[a].buttons[i].add_theme_font_size_override("font_size", Look.fit(look.bold, s, 17, 104))


func name_full() -> void:
	if is_instance_valid(l_full):
		l_full.text = look.heading("Full screen: %s" % ("on" if full else "off"))


## While a key is being changed, the next press is the new one and does nothing else.
func _input(e: InputEvent) -> void:
	if waiting.is_empty() or not (e is InputEventKey or e is InputEventMouseButton) or not e.is_pressed() or e.is_echo():
		return
	var c := Keys.code(e)
	if e is InputEventMouseButton and not (slots[waiting[0]].buttons[waiting[1]] as Button).get_global_rect().has_point(e.position):
		if e.button_index == MOUSE_BUTTON_LEFT:
			# Clicking somewhere else means they changed their mind.
			waiting = []
			name_keys()
			return
	get_viewport().set_input_as_handled()
	if c in Keys.FIXED and c != KEY_ESCAPE:
		return
	if c != KEY_ESCAPE:
		Keys.bind(waiting[0], waiting[1], 0 if c in [KEY_BACKSPACE, KEY_DELETE] else c)
		keys_changed.emit()
	waiting = []
	name_keys()


func show_pause() -> void:
	var v := _new_screen(0.47)
	_heading(v, "On hold", 84, look.text)
	_gap(v, 8)
	_button(v, "Resume", func() -> void: resume_pressed.emit(), true).grab_focus()
	_button(v, "Options", func() -> void: show_options(show_pause))
	_button(v, "How to play", func() -> void: show_controls(show_pause))
	_button(v, "Lighting  (F1)", func() -> void: lighting_pressed.emit())
	_button(v, "Restart floor", func() -> void: retry_pressed.emit())
	_button(v, "Abandon contract", func() -> void: title_pressed.emit())


func show_dead(n: int) -> void:
	var v := _new_screen(look.share)
	_heading(v, "Contract\nterminated", 92, look.danger)
	_label(v, "Floor %d. You put down %d of them first." % [n, sim.stats.kills] if sim.stats.kills > 0 else "Floor %d. They didn't even have to stand up." % n, 21, look.text)
	if sim.score + sim.chain_points > 0:
		_label(v, "You had made %s points up here. Clear the floor to keep them." % Look.commas(sim.score + sim.chain_points * sim.chain), 18, look.accent)
	_gap(v, 18)
	_button(v, "Try this floor again  (%s)" % Keys.label("reload"), func() -> void: retry_pressed.emit(), true, 380.0).grab_focus()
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
	_gap(head, 6)
	var won := HBoxContainer.new()
	won.add_theme_constant_override("separation", 34)
	head.add_child(won)
	var made := [["+%s" % Look.commas(sim.score), "Score, floor %d" % n, look.accent], [Look.commas(earned + sim.score), "Score so far", look.text]]
	if s.best >= 2:
		made.append(["%s x%d" % [look.heading(LookNeon.streak_name(s.best).capitalize()), s.best], "Best combo", look.accent2])
	for q: Array in made:
		var c := VBoxContainer.new()
		c.add_theme_constant_override("separation", -2)
		won.add_child(c)
		_label(c, q[0], 40, q[2], look.bold)
		_label(c, q[1], 15, look.dim)
	_gap(head, 4)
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
	_gap(head, 10)
	_going_up(head)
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


## The guns coming up to the next floor.
func _going_up(parent: Node) -> void:
	var held: Array = sim.baggage().slots.filter(func(k: String) -> bool: return k != "")
	_label(parent, look.heading("Going up with you"), 18, look.accent, look.bold)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	parent.add_child(h)
	for k: String in held:
		var t := TextureRect.new()
		t.texture = Icons.picture(k)
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		t.custom_minimum_size = Vector2(96, 34)
		t.modulate = look.text
		h.add_child(t)
		_label(h, Sim.WEAPONS[k].name, 18, look.text).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if not sim.own in held:
		_label(parent, "Your %s will be waiting in the lift." % (Sim.WEAPONS[sim.own].name if sim.own != "bat" else "bat"), 16, look.dim)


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
