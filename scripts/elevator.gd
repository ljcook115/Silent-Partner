class_name Elevator
extends Node3D
## A lift: concrete shaft, a panelled car with a handrail and a strip of light round the top, sliding steel doors, and
## a floor number outside. Where it stands and when its doors move are rules, in Level and Sim.

const DOOR := 0.75                # width of one leaf
const TALL := 2.16
var view: LevelView
var lift: Dictionary
var number := 1
var leaves: Array[Node3D] = []
var glow: StandardMaterial3D       # the light round the car and along the sill
var sign_mat: StandardMaterial3D
var way: Vector2
var side: Vector2


func setup(v: LevelView, l: Dictionary, floor_no: int, m: StandardMaterial3D) -> void:
	view = v
	lift = l
	number = floor_no
	glow = m
	way = Vector2(l.out)
	side = Vector2(l.along)
	_shaft()
	_car()
	_doors()
	_sign()


## A point given across the lift, up, and out from the wall behind it.
func at(across: float, y: float, out: float) -> Vector3:
	var p: Vector2 = lift.pos + side * across + way * (out - 1.25)
	return Vector3(p.x, y, p.y)


func size(across: float, y: float, out: float) -> Vector3:
	return Vector3(across, y, out) if side.x != 0.0 else Vector3(out, y, across)


func _put(key: String, across: float, y: float, out: float, w: float, h: float, d: float) -> void:
	view._box(key, at(across, y, out), size(w, h, d))


## Something lit, which can't share the batches.
func _lit(across: float, y: float, out: float, w: float, h: float, d: float, m: Material) -> void:
	var n := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size(w, h, d)
	n.mesh = b
	n.material_override = m
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.position = at(across, y, out)
	add_child(n)


## Which edges of a piece of wall top carry on into the next piece: toward the room, the wall, and either side.
func _open(room: float, wall: float, plus: float, minus: float) -> Color:
	var by := {}
	by[Vector2i(way)] = room
	by[-Vector2i(way)] = wall
	by[Vector2i(side)] = plus
	by[-Vector2i(side)] = minus
	return Color(by[Vector2i(1, 0)], by[Vector2i(0, 1)], by[Vector2i(-1, 0)], by[Vector2i(0, -1)])


func _shaft() -> void:
	var ht := LevelView.HT
	for s: float in [-1.0, 1.0]:
		_put("shaft", s * 1.5, ht * 0.5, 1.23, 0.48, ht, 2.44)
		_put("shaft", s * 1.0, ht * 0.5, 2.25, 0.5, ht, 0.40)
		view._top("conc", at(s * 1.5, ht + 0.015, 1.0), size(0.5, 0.03, 2.0), _open(9.0, 9.0, 0.0, 0.0))
		view._top("conc", at(s * 1.5, ht + 0.015, 2.25), size(0.5, 0.03, 0.5), _open(0.0, 0.25, 0.25 if s < 0.0 else 0.0, 0.25 if s > 0.0 else 0.0))
		view._top("conc", at(s * 1.0, ht + 0.015, 2.25), size(0.5, 0.03, 0.5), _open(0.0, 0.0, 9.0 if s > 0.0 else 0.0, 9.0 if s < 0.0 else 0.0))
		# Outside: tall steel panels with dark joints and a brass edge to the doorway.
		for k in 2:
			_put("lift_skin", s * (1.005 + k * 0.5), 1.26, 2.475, 0.476, 2.26, 0.03)
		_put("dark", s * 1.25, 0.06, 2.47, 1.0, 0.12, 0.05)
		_put("lift_skin", s * 0.762, ht * 0.5, 2.25, 0.024, ht, 0.48)
		for d: float in [2.01, 2.49]:
			_put("brass", s * 0.758, ht * 0.5, d, 0.03, ht, 0.03)
		for k in 3:
			_put("lift_skin", s * 1.745, 1.26, 0.42 + k * 0.82, 0.016, 2.26, 0.79)
		_put("dark", s * 1.742, 0.06, 1.25, 0.03, 0.12, 2.5)


func _car() -> void:
	_put("lift_floor", 0, 0.012, 1.0, 2.5, 0.024, 2.0)
	for s: float in [-1.0, 1.0]:
		_put("brass", s * 1.05, 0.0255, 1.02, 0.018, 0.004, 1.62)
		_put("brass", 0, 0.0255, 1.02 + s * 0.80, 2.1, 0.004, 0.018)
		# Walls of the car: walnut below, brushed steel above, a rail between.
		for k in 3:
			_put("wood", s * 1.238, 0.53, 0.36 + k * 0.64, 0.02, 0.86, 0.62)
			_put("lift_skin", s * 1.238, 1.60, 0.36 + k * 0.64, 0.02, 1.16, 0.62)
		_put("brass", s * 1.232, 0.99, 1.0, 0.026, 0.03, 1.96)
		_put("steel", s * 1.17, 0.93, 1.0, 0.035, 0.035, 1.70)
		_put("dark", s * 1.236, 0.05, 1.0, 0.03, 0.10, 2.0)
		_lit(s * 1.215, 2.28, 1.0, 0.05, 0.05, 1.96, glow)
		_put("lift_skin", s * 1.0, 1.2, 1.99, 0.5, 2.3, 0.02)
	for k in 5:
		_put("wood", (k - 2) * 0.494, 0.53, 0.025, 0.48, 0.86, 0.03)
		_put("mirror" if absi(k - 2) < 2 else "lift_skin", (k - 2) * 0.494, 1.60, 0.025, 0.48, 1.16, 0.03)
	_put("dark", 0, 1.2, 0.004, 2.5, 2.4, 0.03)
	_put("brass", 0, 0.99, 0.035, 2.46, 0.03, 0.03)
	_put("steel", 0, 0.93, 0.10, 2.2, 0.035, 0.035)
	_put("dark", 0, 0.05, 0.03, 2.46, 0.10, 0.04)
	_lit(0, 2.28, 0.05, 2.46, 0.05, 0.05, glow)
	# The buttons.
	_put("steel", 1.0, 1.28, 1.970, 0.20, 0.52, 0.02)
	for k in 10:
		_put("amber" if k == number % 10 else "white", 0.96 + (k % 2) * 0.08, 1.10 + (k / 2) * 0.08, 1.956, 0.034, 0.034, 0.012)
	# The sill, with grooves for the doors, and a line of light in front of it.
	_put("steel", 0, 0.010, 2.25, 1.5, 0.020, 0.5)
	for k in 3:
		_put("dark", 0, 0.0208, 2.13 + k * 0.12, 1.5, 0.002, 0.016)
	_lit(0, 0.016, 2.545, 1.5, 0.02, 0.05, glow)


func _doors() -> void:
	for s: float in [-1.0, 1.0]:
		var leaf := Node3D.new()
		for q: Array in [[0.0, DOOR, TALL, 0.044, "lift_skin"], [-s * (DOOR * 0.5 - 0.012), 0.022, TALL, 0.052, "brass"], [s * 0.06, 0.010, TALL - 0.2, 0.050, "dark"], [s * 0.20, 0.010, TALL - 0.2, 0.050, "dark"]]:
			var n := MeshInstance3D.new()
			var b := BoxMesh.new()
			b.size = size(q[1], q[2], q[3])
			n.mesh = b
			var m: Array = LevelView.MATS[q[4]]
			n.material_override = Models.plain(m[0], m[1], m[2], m[3]) if m[4] < 0 else Models.surface(m[4], m[0], m[1], m[2])
			var off := side * float(q[0])
			n.position = Vector3(off.x, 0, off.y)
			leaf.add_child(n)
		add_child(leaf)
		leaves.append(leaf)
	slide()


## Puts the doors where the rules say they are.
func slide() -> void:
	var k: float = smoothstep(0.0, 1.0, lift.open)
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		leaves[i].position = at(s * (DOOR * 0.5 + k * (DOOR - 0.03)), TALL * 0.5 + 0.02, 2.25)


## The floor number and call button beside the doors.
func _sign() -> void:
	_put("dark", 1.0, 1.72, 2.496, 0.26, 0.20, 0.014)
	_put("steel", 1.0, 1.18, 2.496, 0.09, 0.20, 0.014)
	_lit(1.0, 1.20, 2.506, 0.032, 0.032, 0.012, glow)
	var t := TextMesh.new()
	t.font = Look.font(["Consolas", "Lucida Console", "monospace"], 700)
	t.text = "%d" % number
	t.font_size = 48
	t.pixel_size = 0.0031
	t.depth = 0.004
	sign_mat = Models.plain(Color("ff5a26"), 0.5, 0.0, 3.0)
	t.material = sign_mat
	var n := MeshInstance3D.new()
	n.mesh = t
	n.position = at(1.0, 1.72, 2.506)
	n.rotation.y = atan2(way.x, way.y)
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
