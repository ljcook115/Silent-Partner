class_name LightMeter
extends Control
## How much light is on you, drawn as an office blind. Hidden, the slats are shut. As you step into the light
## they open from the middle out and beams fall through. The two red bars close in as somebody notices you.

const N := 25
const PITCH := 19.0
const W := N * PITCH
const TALL := 44.0
const SIZE := Vector2(W + 60.0, 140.0)
const IVORY := Color("f4efe4")
const TEAL := Color("5fc7bd")
const AMBER := Color("ffb63d")
const RED := Color("ff3148")

var sim: Sim
var font: Font
var bold: Font
var expose := 0.0
var heat := 0.0                  # how close the most suspicious guard is to spotting you
var slats := PackedFloat32Array()
var time := 0.0


func _init() -> void:
	custom_minimum_size = SIZE
	size = SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	slats.resize(N)


## What guards actually go by: the light where you stand, less for crouching and cover.
static func exposure(p: Sim.Player) -> float:
	return p.light * (0.6 if p.crouch else 1.0) * (0.75 if p.cover != Vector2.ZERO else 1.0)


static func state(x: float) -> int:
	return 0 if x < 0.3 else 1 if x < 0.62 else 2


static func tint(x: float) -> Color:
	return TEAL.lerp(AMBER, smoothstep(0.18, 0.50, x)).lerp(RED, smoothstep(0.55, 0.85, x))


func _process(dt: float) -> void:
	if not sim or not is_visible_in_tree():
		return
	time += dt
	expose = lerpf(expose, exposure(sim.player), 1.0 - exp(-9.0 * dt))
	var worst := 0.0
	for g in sim.guards:
		if g.alive and not g.held and g.sees:
			worst = maxf(worst, 1.0 if g.state == Sim.COMBAT else g.detect)
	heat = lerpf(heat, worst, 1.0 - exp(-12.0 * dt))
	for i in N:
		var d := absf(i - (N - 1) * 0.5) / ((N - 1) * 0.5)
		var want := smoothstep(d * 0.92 - 0.10, d * 0.92 + 0.08, expose)
		slats[i] = lerpf(slats[i], want, 1.0 - exp(-(16.0 - 9.0 * d) * dt))
	queue_redraw()


func _draw() -> void:
	if not sim:
		return
	var col := tint(expose)
	var left := (SIZE.x - W) * 0.5
	var top := 40.0
	# The word, set wide, with an eye that opens as you're lit.
	var word: String = ["HIDDEN", "DIM", "EXPOSED"][state(expose)]
	var track := 7.0
	var wide := 0.0
	for c in word:
		wide += bold.get_string_size(c, HORIZONTAL_ALIGNMENT_LEFT, -1, 25).x + track
	var x := SIZE.x * 0.5 - wide * 0.5 + 21.0
	_eye(Vector2(x - 27.0, 19.0), 15.0, col)
	for c in word:
		draw_string_outline(bold, Vector2(x, 28.0), c, HORIZONTAL_ALIGNMENT_LEFT, -1, 25, 8, Color(0, 0, 0, 0.7))
		draw_string(bold, Vector2(x, 28.0), c, HORIZONTAL_ALIGNMENT_LEFT, -1, 25, col)
		x += bold.get_string_size(c, HORIZONTAL_ALIGNMENT_LEFT, -1, 25).x + track
	# Headrail and backing.
	draw_rect(Rect2(left - 12, top - 5, W + 24, 5), Color(0.75, 0.70, 0.60, 0.9))
	draw_rect(Rect2(left - 6, top, W + 12, TALL), Color(0.018, 0.022, 0.032, 0.88))
	for i in N:
		var a := left + i * PITCH
		var o := slats[i]
		var gap := o * (PITCH - 5.0)
		var mid := a + PITCH * 0.5
		if gap > 0.4:
			# A beam through the gap, spilling on to the floor below.
			var hot := Color(col.lerp(Color.WHITE, 0.45 * o), 0.95)
			draw_rect(Rect2(mid - gap * 0.5 - 2.0, top, gap + 4.0, TALL), Color(col, 0.28))
			draw_rect(Rect2(mid - gap * 0.5, top, gap, TALL), hot)
			var lean := (mid - SIZE.x * 0.5) * 0.10
			var foot := top + TALL
			draw_polygon(PackedVector2Array([Vector2(mid - gap * 0.5, foot), Vector2(mid + gap * 0.5, foot), Vector2(mid + gap * 0.9 + lean, foot + 34), Vector2(mid - gap * 0.9 + lean, foot + 34)]),
				PackedColorArray([Color(col, 0.42 * o), Color(col, 0.42 * o), Color(col, 0.0), Color(col, 0.0)]))
		# The slats either side, catching a little of it.
		var slat := (PITCH - gap) * 0.5
		var face := Color(0.115, 0.125, 0.150).lerp(col * 0.55, 0.35 * o)
		draw_rect(Rect2(a, top, slat - 0.5, TALL), face)
		draw_rect(Rect2(a + PITCH - slat + 0.5, top, slat - 0.5, TALL), face)
		draw_line(Vector2(a + slat, top), Vector2(a + slat, top + TALL), Color(1, 1, 1, 0.07 + 0.35 * o), 1.0)
	draw_rect(Rect2(left - 6, top + TALL, W + 12, 3), Color(0.75, 0.70, 0.60, 0.75))
	# Somebody noticing you: bars close in from both ends and meet when they've got you.
	if heat > 0.02:
		var reach := (W * 0.5 + 6.0) * clampf(heat, 0.0, 1.0)
		var pulse := 0.75 + 0.25 * sin(time * 16.0) if heat > 0.95 else 1.0
		var c := Color(AMBER.lerp(RED, heat), pulse)
		draw_rect(Rect2(left - 6, top + TALL + 6, reach, 6), c)
		draw_rect(Rect2(left + W + 6 - reach, top + TALL + 6, reach, 6), c)
	var p := sim.player
	var pose := "In cover" if p.cover != Vector2.ZERO else "Sneaking" if p.crouch else ""
	if pose != "":
		var s := font.get_string_size(pose, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
		draw_string_outline(font, Vector2(SIZE.x * 0.5 - s * 0.5, top + TALL + 32), pose, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, 6, Color(0, 0, 0, 0.7))
		draw_string(font, Vector2(SIZE.x * 0.5 - s * 0.5, top + TALL + 32), pose, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, IVORY)


func _eye(at: Vector2, r: float, col: Color) -> void:
	var open := lerpf(0.10, 0.62, expose)
	var up := PackedVector2Array()
	var down := PackedVector2Array()
	for i in 17:
		var k := i / 16.0
		var y := sin(k * PI) * r * open
		up.append(at + Vector2((k - 0.5) * 2.0 * r, -y))
		down.append(at + Vector2((k - 0.5) * 2.0 * r, y))
	draw_polyline(up, Color(0, 0, 0, 0.6), 5.0, true)
	draw_polyline(down, Color(0, 0, 0, 0.6), 5.0, true)
	draw_polyline(up, col, 2.4, true)
	draw_polyline(down, col, 2.4, true)
	draw_circle(at, minf(r * 0.34, r * open * 0.85), col, true, -1.0, true)
