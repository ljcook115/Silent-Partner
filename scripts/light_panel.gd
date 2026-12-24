class_name LightPanel
extends CanvasLayer
## The lighting window (F1). Rows are drawn from Lighting.SECTIONS and change the picture as you drag.

signal opened(on: bool)

const INK := Color(0.045, 0.05, 0.062, 0.94)
const IVORY := Color("f4efe4")
const DIM := Color(0.957, 0.937, 0.894, 0.55)
const BRASS := Color("c8a35a")
const WIDE := 452.0
const VIEWS := [["Normal", Viewport.DEBUG_DRAW_DISABLED], ["Light only", Viewport.DEBUG_DRAW_LIGHTING], ["Contact shading", Viewport.DEBUG_DRAW_SSAO],
	["Nearby bounce", Viewport.DEBUG_DRAW_SSIL], ["Lamp shadow maps", Viewport.DEBUG_DRAW_SHADOW_ATLAS], ["Surface angles", Viewport.DEBUG_DRAW_NORMAL_BUFFER]]

var lit: Lighting
var may_save := Callable()        # tests must not write the player's settings
var frozen := true
var frame := PanelContainer.new()
var stats: Label
var holder: ScrollContainer
var rows: Array[Row] = []
var tabs := {}                    # preset -> Button
var sans := SystemFont.new()
var bold := SystemFont.new()
var serif := SystemFont.new()
var grab := Vector2.INF
var dirty := 0.0
var tick := 0.0
var shown := 0                    # index into VIEWS


## One control. The whole row is drawn here so sliders, switches and choices line up.
class Row extends Control:
	const X0 := 186.0
	const X1 := 362.0
	var spec: Array
	var panel: LightPanel
	var holding := false
	var fine := 0.0

	func _init(p: LightPanel, s: Array) -> void:
		panel = p
		spec = s
		custom_minimum_size = Vector2(WIDE - 34, 29)
		mouse_filter = Control.MOUSE_FILTER_PASS
		tooltip_text = s[-1] + ".\nRight-click to reset."
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)

	func value() -> Variant:
		return panel.lit.v[spec[0]]

	func change(x: Variant) -> void:
		if x != value():
			panel.lit.put(spec[0], x)
			panel.touched()

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton:
			if e.button_index == MOUSE_BUTTON_RIGHT and e.pressed:
				change(panel.lit.base[spec[0]])
				accept_event()
			elif e.button_index == MOUSE_BUTTON_LEFT:
				holding = false
				if e.pressed:
					if spec[2] is bool:
						change(not value())
					elif spec[2] is Array:
						var n: int = spec[2].size()
						change(clampi(int(value()) + (-1 if e.position.x < (X0 + size.x) * 0.5 else 1), 0, n - 1) if e.position.x > X0 - 12 else value())
					elif e.position.x > X0 - 12:
						holding = true
						_drag(e.position.x)
				queue_redraw()
				accept_event()
		elif e is InputEventMouseMotion and holding:
			if e.shift_pressed:
				fine += e.relative.x * 0.15
				_drag(fine)
			else:
				_drag(e.position.x)
			accept_event()

	func _drag(x: float) -> void:
		fine = x
		var k := clampf((x - X0) / (X1 - X0), 0.0, 1.0)
		change(clampf(snappedf(lerpf(spec[2], spec[3], k), spec[4]), spec[2], spec[3]))

	func _draw() -> void:
		var x: Variant = value()
		var moved: bool = x != panel.lit.base[spec[0]]
		var hot := holding or get_global_rect().has_point(get_global_mouse_position())
		var f := panel.sans
		var mid := size.y * 0.5
		if hot:
			draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.045))
		if moved:
			draw_circle(Vector2(6, mid), 2.6, BRASS)
		draw_string(f, Vector2(16, mid + 5), spec[1], HORIZONTAL_ALIGNMENT_LEFT, X0 - 26, 15, IVORY if hot or moved else Color(IVORY, 0.8))
		if spec[2] is bool:
			var r := Rect2(X0, mid - 8, 34, 16)
			var s := StyleBoxFlat.new()
			s.set_corner_radius_all(8)
			s.bg_color = BRASS if x else Color(1, 1, 1, 0.14)
			draw_style_box(s, r)
			draw_circle(Vector2(X0 + (26 if x else 8), mid), 5.5, Color("14110d") if x else IVORY)
			draw_string(f, Vector2(X0 + 44, mid + 5), "On" if x else "Off", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, DIM)
			return
		if spec[2] is Array:
			var c := (X0 + size.x - 6) * 0.5
			draw_string(f, Vector2(X0, mid + 5), "<", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, BRASS if int(x) > 0 else Color(BRASS, 0.25))
			draw_string(f, Vector2(size.x - 18, mid + 5), ">", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, BRASS if int(x) < spec[2].size() - 1 else Color(BRASS, 0.25))
			draw_string(f, Vector2(c - 80, mid + 5), spec[2][int(x)], HORIZONTAL_ALIGNMENT_CENTER, 160, 15, IVORY)
			return
		var at := lerpf(X0, X1, inverse_lerp(spec[2], spec[3], x))
		var def := lerpf(X0, X1, inverse_lerp(spec[2], spec[3], spec[5]))
		draw_rect(Rect2(X0, mid - 1.5, X1 - X0, 3), Color(1, 1, 1, 0.16))
		draw_rect(Rect2(minf(def, at), mid - 1.5, absf(at - def), 3), BRASS)
		draw_rect(Rect2(def - 0.75, mid - 6, 1.5, 12), Color(1, 1, 1, 0.45))
		draw_circle(Vector2(at, mid), 7.0 if hot else 6.0, IVORY if hot else BRASS)
		var places := 0 if spec[4] >= 1.0 else 1 if spec[4] >= 0.1 else 2 if spec[4] >= 0.01 else 3
		draw_string(f, Vector2(X1 + 8, mid + 5), String.num(x, places).pad_decimals(places), HORIZONTAL_ALIGNMENT_RIGHT, size.x - X1 - 14, 14, IVORY if moved else DIM)


func _init(l: Lighting) -> void:
	lit = l
	layer = 20
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	serif.font_names = PackedStringArray(["Bodoni MT", "Didot", "Playfair Display", "Georgia", "serif"])
	sans.font_names = PackedStringArray(["Bahnschrift", "DIN Alternate", "Segoe UI", "sans-serif"])
	bold.font_names = sans.font_names
	bold.font_weight = 700


func _ready() -> void:
	var th := Theme.new()
	th.default_font = sans
	th.default_font_size = 15
	var tip := _box(Color(0.02, 0.022, 0.03, 0.97), 10)
	tip.set_border_width_all(1)
	tip.border_color = Color(BRASS, 0.5)
	th.set_stylebox("panel", "TooltipPanel", tip)
	th.set_color("font_color", "TooltipLabel", IVORY)
	th.set_font_size("font_size", "TooltipLabel", 14)
	frame.theme = th
	var bg := _box(INK, 0)
	bg.border_width_top = 3
	bg.border_color = BRASS
	frame.add_theme_stylebox_override("panel", bg)
	frame.custom_minimum_size.x = WIDE
	frame.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(frame)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	frame.add_child(v)

	var head := MarginContainer.new()
	_pad(head, 16, 10, 10, 6)
	head.mouse_default_cursor_shape = Control.CURSOR_MOVE
	head.gui_input.connect(_move)
	v.add_child(head)
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(h)
	var title := _label(h, "Lighting", 26, IVORY, serif)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stats = _label(h, "", 13, DIM)
	stats.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	stats.size_flags_vertical = Control.SIZE_FILL
	_button(h, "X", toggle, 30)

	var top := MarginContainer.new()
	_pad(top, 14, 2, 14, 10)
	v.add_child(top)
	var t := VBoxContainer.new()
	t.add_theme_constant_override("separation", 7)
	top.add_child(t)
	var p := HBoxContainer.new()
	p.add_theme_constant_override("separation", 5)
	t.add_child(p)
	for name_: String in Lighting.PRESETS:
		tabs[name_] = _button(p, name_, _preset.bind(name_))
	var q := HBoxContainer.new()
	q.add_theme_constant_override("separation", 5)
	t.add_child(q)
	var look := _button(q, "", Callable(), 214)
	look.tooltip_text = "Shows one part of the lighting on its own"
	var name_view := func() -> void: look.text = "Show: " + VIEWS[shown][0]
	name_view.call()
	look.pressed.connect(func() -> void:
		show_view((shown + 1) % VIEWS.size())
		name_view.call())
	var ice := _button(q, "Game: frozen", Callable(), 0)
	ice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ice.tooltip_text = "Frozen: nothing moves, and WASD slides the camera.\nRunning: play while you adjust."
	ice.pressed.connect(func() -> void:
		frozen = not frozen
		ice.text = "Game: frozen" if frozen else "Game: running")

	holder = ScrollContainer.new()
	holder.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(holder)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 0)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	holder.add_child(list)
	for i in Lighting.SECTIONS.size():
		_section(list, Lighting.SECTIONS[i], i < 2)

	var foot := MarginContainer.new()
	_pad(foot, 14, 9, 14, 11)
	v.add_child(foot)
	var b := HBoxContainer.new()
	b.add_theme_constant_override("separation", 5)
	foot.add_child(b)
	var cmp := _button(b, "Hold to see original", Callable(), 0)
	cmp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cmp.tooltip_text = "Shows the default lighting while you hold it"
	cmp.button_down.connect(lit.compare.bind(true))
	cmp.button_up.connect(lit.compare.bind(false))
	var copy := _button(b, "Copy settings", Callable(), 0)
	copy.tooltip_text = "Copies your changes as text"
	copy.pressed.connect(func() -> void:
		DisplayServer.clipboard_set(lit.as_text())
		copy.text = "Copied"
		get_tree().create_timer(1.2).timeout.connect(func() -> void: copy.text = "Copy settings"))
	_button(b, "Reset all", _preset.bind("Original"))
	_fit()
	get_viewport().size_changed.connect(_fit)
	touched(false)


# ---------------------------------------------------------------- small parts

static func _box(c: Color, pad: float) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_content_margin_all(pad)
	return s


static func _pad(m: MarginContainer, l: int, t: int, r: int, b: int) -> void:
	m.add_theme_constant_override("margin_left", l)
	m.add_theme_constant_override("margin_top", t)
	m.add_theme_constant_override("margin_right", r)
	m.add_theme_constant_override("margin_bottom", b)


func _label(to: Node, text: String, size: int, c: Color, f: Font = null) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", f if f else sans)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	to.add_child(l)
	return l


## Never takes keyboard focus, so the game keys keep working with the window open.
func _button(to: Node, text: String, cb: Callable, wide := 0.0) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(wide, 30)
	b.add_theme_font_size_override("font_size", 14)
	for st: String in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
		var s := _box(Color(1, 1, 1, 0.15 if st == "hover" else 0.07), 5)
		s.content_margin_left = 9
		s.content_margin_right = 9
		if "pressed" in st:
			s.bg_color = BRASS
		b.add_theme_stylebox_override(st, s)
	b.add_theme_color_override("font_color", IVORY)
	b.add_theme_color_override("font_pressed_color", Color("14110d"))
	b.add_theme_color_override("font_hover_pressed_color", Color("14110d"))
	if cb.is_valid():
		b.pressed.connect(cb)
	to.add_child(b)
	return b


func _section(to: Node, s: Array, open: bool) -> void:
	var b := _button(to, "", Callable())
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_override("font", bold)
	b.add_theme_color_override("font_color", BRASS)
	b.add_theme_color_override("font_hover_color", IVORY)
	for st: String in ["normal", "hover", "pressed"]:
		var box := _box(Color(1, 1, 1, 0.06 if st == "hover" else 0.03), 6)
		box.content_margin_left = 16
		box.border_width_top = 1
		box.border_color = Color(1, 1, 1, 0.07)
		b.add_theme_stylebox_override(st, box)
	b.add_theme_color_override("font_pressed_color", IVORY)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 0)
	var m := MarginContainer.new()
	_pad(m, 4, 4, 8, 9)
	m.add_child(body)
	to.add_child(m)
	for r: Array in s[1]:
		var row := Row.new(self, r)
		body.add_child(row)
		rows.append(row)
	var name_it := func() -> void: b.text = ("-   " if m.visible else "+   ") + s[0]
	m.visible = open
	name_it.call()
	b.pressed.connect(func() -> void:
		m.visible = not m.visible
		name_it.call())


# ------------------------------------------------------------------ behaviour

func _fit() -> void:
	var s := get_viewport().get_visible_rect().size
	frame.size = Vector2(WIDE, s.y - 48)
	frame.position = Vector2(s.x - WIDE - 24, 24) if grab == Vector2.INF else frame.position


func _move(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		grab = frame.get_global_mouse_position() - frame.position if e.pressed else Vector2.ZERO
		if e.pressed:
			set_meta("moving", true)
		else:
			remove_meta("moving")
	elif e is InputEventMouseMotion and has_meta("moving"):
		var s := get_viewport().get_visible_rect().size
		frame.position = (frame.get_global_mouse_position() - grab).clamp(Vector2(80 - WIDE, 0), s - Vector2(80, 50))


func toggle() -> void:
	visible = not visible
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), visible)
	if not visible:
		show_view(0)
		if dirty > 0.0:
			_save()
	touched(false)
	opened.emit(visible)


## True while the window should hold the game still.
func holds() -> bool:
	return visible and frozen


func show_view(i: int) -> void:
	shown = i
	get_viewport().debug_draw = VIEWS[i][1]


func _preset(p: String) -> void:
	lit.use(p)
	touched()


## Something changed: redraw, mark the matching preset, and save shortly.
func touched(changed := true) -> void:
	var on := lit.preset()
	for p: String in tabs:
		var b: Button = tabs[p]
		b.add_theme_color_override("font_color", BRASS if p == on else IVORY)
	for r in rows:
		r.queue_redraw()
	if changed:
		dirty = 0.8


func _save() -> void:
	dirty = 0.0
	if not may_save.is_valid() or may_save.call():
		lit.save_file()


func _process(dt: float) -> void:
	if dirty > 0.0:
		dirty -= dt
		if dirty <= 0.0:
			_save()
	if not visible:
		return
	tick -= dt
	if tick <= 0.0:
		tick = 0.25
		stats.text = "%d fps   GPU %.1f ms" % [Engine.get_frames_per_second(), RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())]
