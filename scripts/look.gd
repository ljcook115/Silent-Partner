class_name Look
extends RefCounted
## One direction for the interface: its fonts, colours, and how every readout, prompt and button is drawn.
## The game uses look_neon.gd. look_paper.gd and look_clean.gd are earlier directions, kept but never loaded.
## hud.gd decides what there is to say, a Look decides how it appears and where.

var title := "?"
var line := ""
# Fonts: headings, running text, emphasis and numbers
var head := SystemFont.new()
var body := SystemFont.new()
var bold := SystemFont.new()
var num := SystemFont.new()
var text := Color("f4efe4")
var dim := Color(0.957, 0.937, 0.894, 0.62)
var accent := Color("c8a35a")
var accent2 := Color("5fc7bd")
var danger := Color("d4213d")
var ground := Color("05060a")
# Menus: how much of the width they take, their margins and which end they hang from
var share := 0.50
var margin := Vector2(84, 40)
var align := BoxContainer.ALIGNMENT_CENTER
var head_size := 1.0              # headings are scaled by this
var button_gap := 10
var on_card := Color("f4efe4")    # text on upgrade cards
var on_card_dim := Color(0.957, 0.937, 0.894, 0.78)
var time := 0.0
var beat := 0.0                   # 1 on the kick drum, falling to 0
## Tests set this to a list to collect every piece of text drawn and the box it must stay in.
static var trace: Variant = null


static func font(names: Array, weight := 400, italic := false) -> SystemFont:
	var f := SystemFont.new()
	f.font_names = PackedStringArray(names)
	f.font_weight = weight
	f.font_italic = italic
	return f


# ------------------------------------------------------------------ drawing

static func wide(f: Font, s: String, size: int) -> float:
	return f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


## Writes a line. `where` 0 starts at the point, 0.5 is centred on it, 1 ends at it. Returns its width.
static func put(c: CanvasItem, f: Font, at: Vector2, s: String, size: int, col: Color, where := 0.0, edge := 0, edge_col := Color(0, 0, 0, 0.75), box := Rect2()) -> float:
	var w := wide(f, s, size)
	at.x -= w * where
	if edge > 0:
		c.draw_string_outline(f, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, edge, edge_col)
	c.draw_string(f, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
	if trace != null and box.size.x > 0.0:
		trace.append([s, Rect2(at.x, at.y - size * 0.8, w, size), box])
	return w


## 12450 as "12,450".
static func commas(n: int) -> String:
	var s := str(absi(n))
	var i := s.length() - 3
	while i > 0:
		s = s.insert(i, ",")
		i -= 3
	return s if n >= 0 else "-" + s


## The biggest size up to `size` at which a line fits the width.
static func fit(f: Font, s: String, size: int, width: float) -> int:
	while size > 9 and wide(f, s, size) > width:
		size -= 1
	return size


static func wrap(f: Font, s: String, size: int, width: float) -> PackedStringArray:
	var out := PackedStringArray()
	var now := ""
	for w in s.split(" "):
		var with := w if now == "" else now + " " + w
		if now != "" and wide(f, with, size) > width:
			out.append(now)
			now = w
		else:
			now = with
	out.append(now)
	return out


static func quad(c: CanvasItem, a: Vector2, b: Vector2, d: Vector2, e: Vector2, col: Color) -> void:
	c.draw_colored_polygon(PackedVector2Array([a, b, d, e]), col)


static func gun(c: CanvasItem, kind: String, box: Rect2, col: Color) -> void:
	var t := Icons.picture(kind)
	var k := minf(box.size.x / t.get_width(), box.size.y / t.get_height())
	var s := Vector2(t.get_width(), t.get_height()) * k
	c.draw_texture_rect(t, Rect2(box.position + (box.size - s) * 0.5, s), false, col)


## An eye that opens with the light on you. Only shown while you are sneaking and nobody is fighting.
static func eye(c: CanvasItem, at: Vector2, r: float, open: float, col: Color, w := 1.6) -> void:
	var up := PackedVector2Array()
	var down := PackedVector2Array()
	for i in 13:
		var k := i / 12.0
		var y := sin(k * PI) * r * lerpf(0.10, 0.62, open)
		up.append(at + Vector2((k - 0.5) * 2.0 * r, -y))
		down.append(at + Vector2((k - 0.5) * 2.0 * r, y))
	for p: PackedVector2Array in [up, down]:
		c.draw_polyline(p, Color(0, 0, 0, 0.5 * col.a), w * 2.2, true)
		c.draw_polyline(p, col, w, true)
	c.draw_circle(at, minf(r * 0.32, r * lerpf(0.08, 0.5, open)), col, true, -1.0, true)


# -------------------------------------------------- what each direction draws

## Everything fixed on the screen during play.
func play(_c: Control, _h: Hud) -> void:
	pass


## "F  Take down": something you could do right now.
func prompt(_c: CanvasItem, _p: Vector2, _key: String, _label: String) -> void:
	pass


## The big one: somebody is open to a finisher. `left` runs from 1 to 0.
func finisher(_c: CanvasItem, _p: Vector2, _key: String, _label: String, _left: float) -> void:
	pass


## Something said. mood: 0 calm, 1 worried, 2 shouting. `k` fades it. Unseen speakers are heard from the edge.
func speech(_c: CanvasItem, _p: Vector2, _s: String, _mood: int, _age: float, _k: float) -> void:
	pass


## Over a guard's head: "?" looking for you, "!" found you, "flee" running, "target" the one you came for.
func mark(_c: CanvasItem, _p: Vector2, _what: String, _amount: float) -> void:
	pass


## Points floating up from somebody who has just gone down.
func points(_c: CanvasItem, _p: Vector2, _s: String, _age: float, _k: float) -> void:
	pass


## Behind a menu.
func sheet(_c: Control, _share: float) -> void:
	pass


## Behind a button. state: 0 resting, 1 pointed at, 2 pressed.
func button(_c: Control, _state: int, _primary: bool) -> void:
	pass


## Behind an upgrade card. `own` means it goes on your weapon.
func card(_c: Control, _state: int, _own: bool) -> void:
	pass


## Behind a portrait on the title screen.
func portrait(_c: Control, _picked: bool, _state: int) -> void:
	pass


## The phone call in the lift.
func call_box(_c: Control, _who: String, _s: String, _shown: int, _clause: String, _name: String) -> void:
	pass


## In the lift once the call is over: what the job is, and the button that starts it.
func start_box(_c: Control, _floor_no: int, _jobs: String, _key: String, _age: float) -> void:
	pass


## A volume. `k` is how far up it is, state as for a button.
func slider(_c: Control, _k: float, _state: int) -> void:
	pass


## Behind the name of a key on the options screen. `waiting` means the next key pressed goes here.
func slot(_c: Control, _state: int, _waiting: bool) -> void:
	pass


## How the radar is coloured: background, walls, thin walls, glass, furniture, and its ring at each alarm level.
func map() -> Dictionary:
	return {}


func heading(s: String) -> String:
	return s


func button_text(primary: bool, state: int) -> Color:
	return text
