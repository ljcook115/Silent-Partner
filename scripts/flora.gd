class_name Flora
extends RefCounted
## Office plants grown by recursion, so each part repeats the shape of the whole: a fern frond is made
## of smaller fronds, and a tree branch splits into copies of itself.

const KINDS := ["fern", "tree", "palm"]
static var cache := {}
static var leaf: ShaderMaterial

var st := SurfaceTool.new()
var rng := RandomNumberGenerator.new()


static func mesh(kind: String, variant: int) -> ArrayMesh:
	var key := "%s%d" % [kind, variant]
	if not cache.has(key):
		var f := Flora.new()
		f.rng.seed = 40 + variant * 13 + kind.length()
		f.st.begin(Mesh.PRIMITIVE_TRIANGLES)
		match kind:
			"fern": f._fern()
			"tree": f._tree()
			"palm": f._palm()
		var m := f.st.commit()
		if not leaf:
			leaf = ShaderMaterial.new()
			leaf.shader = load("res://shaders/leaf.gdshader")
		m.surface_set_material(0, leaf)
		cache[key] = m
	return cache[key]


func _tri(a: Vector3, b: Vector3, c: Vector3, n: Vector3, col: Color) -> void:
	st.set_color(col)
	st.set_normal(n)
	st.add_vertex(a)
	st.set_color(col)
	st.set_normal(n)
	st.add_vertex(b)
	st.set_color(col)
	st.set_normal(n)
	st.add_vertex(c)


## A pointed leaf, folded slightly along its spine.
func _leaf(at: Vector3, dir: Vector3, up: Vector3, length: float, width: float, col: Color) -> void:
	var side := dir.cross(up).normalized() * width * 0.5
	var mid := at + dir * length * 0.42 - up * width * 0.12
	var tip := at + dir * length - up * length * 0.10
	var n1 := (up + side.normalized() * 0.35).normalized()
	var n2 := (up - side.normalized() * 0.35).normalized()
	_tri(at, mid + side + up * width * 0.10, tip, n1, col)
	_tri(at, tip, mid - side + up * width * 0.10, n2, col.darkened(0.10))


func _stem(a: Vector3, b: Vector3, ra: float, rb: float, col: Color, sides := 5) -> void:
	var d := (b - a).normalized()
	var x := d.cross(Vector3.RIGHT if absf(d.x) < 0.8 else Vector3.UP).normalized()
	var y := d.cross(x)
	for i in sides:
		var u := x * cos(TAU * i / sides) + y * sin(TAU * i / sides)
		var v := x * cos(TAU * (i + 1) / sides) + y * sin(TAU * (i + 1) / sides)
		_tri(a + u * ra, b + u * rb, b + v * rb, (u + v).normalized(), col)
		_tri(a + u * ra, b + v * rb, a + v * ra, (u + v).normalized(), col)


# -------------------------------------------------------------------- fern

## A frond is a curved spine carrying smaller fronds; at the last level those are leaflets.
func _frond(at: Vector3, dir: Vector3, up: Vector3, length: float, depth: int, sag: float, col: Color) -> void:
	if depth == 0:
		_leaf(at, dir, up, length, length * 0.40, col)
		return
	var n := 15 if depth == 2 else 8
	var p := at
	var d := dir
	var seg := length / n
	for i in n:
		var t := (i + 1.0) / n
		var side := d.cross(up).normalized()
		d = (d - Vector3.UP * sag / n * (0.4 + t)).normalized()
		up = side.cross(d).normalized()
		var q := p + d * seg
		if depth == 2:
			_stem(p, q, 0.006 * (1.1 - t), 0.006 * (1.0 - t) + 0.0008, col.darkened(0.35), 3)
		# Longest pinnae a third of the way up, tapering to the tip.
		var reach := length * (0.25 if depth == 2 else 0.30) * sin(PI * clampf(0.16 + t * 0.84, 0.0, 1.0)) + length * 0.02
		for s: float in [-1.0, 1.0]:
			var out := (side * s + d * 0.55).normalized()
			_frond(q, out, up, reach, depth - 1, sag * 0.35, col.lightened(0.10 * t + rng.randf() * 0.05))
		p = q
	_leaf(p, d, up, length * 0.08, length * 0.03, col.lightened(0.15))


func _fern() -> void:
	var n := 15
	for i in n:
		var a := i * 2.39996 + rng.randf() * 0.3
		var steep := lerpf(0.30, 2.4, float(i) / n)
		var out := Vector3(cos(a), 0, sin(a))
		var dir := (out + Vector3.UP * steep).normalized()
		var up := (Vector3.UP - dir * dir.y).normalized()
		var c := Color("1d4a26").lerp(Color("3b6e2c"), rng.randf())
		c.a = 1.0
		_frond(Vector3(0, 0.42, 0) + out * 0.04, dir, up, rng.randf_range(0.60, 0.88), 2, 1.9, c)


# -------------------------------------------------------------------- tree

func _branch(at: Vector3, dir: Vector3, length: float, radius: float, depth: int, roll: float) -> void:
	var bend := Vector3(rng.randf_range(-1, 1), rng.randf_range(0, 0.6), rng.randf_range(-1, 1)) * 0.14
	var mid := at + dir * length * 0.5
	var d2 := (dir + bend).normalized()
	var end := mid + d2 * length * 0.5
	var bark := Color("4a3a2a").lerp(Color("5f5a3c"), 1.0 - depth / 6.0)
	bark.a = 0.0
	_stem(at, mid, radius, radius * 0.86, bark, 6 if depth > 3 else 3)
	_stem(mid, end, radius * 0.86, radius * 0.7, bark, 6 if depth > 3 else 3)
	if depth <= 2:
		# Leaves spiral round the twig by the golden angle.
		for i in 5:
			var a := roll + i * 2.39996
			var x := d2.cross(Vector3.UP if absf(d2.y) < 0.9 else Vector3.RIGHT).normalized()
			var out := x.rotated(d2, a)
			var l := (out + d2 * 0.5 + Vector3.DOWN * 0.15).normalized()
			var up := (Vector3.UP - l * l.y).normalized()
			var c := Color("1b4425").lerp(Color("47702d"), rng.randf() * 0.7)
			c.a = 0.8
			_leaf(at.lerp(end, (i + 1.0) / 5.0), l, up, rng.randf_range(0.10, 0.15), 0.06, c)
	if depth == 0:
		return
	var kids := 3 if depth > 3 else 2
	for i in kids:
		var a := roll + TAU * i / kids + rng.randf_range(-0.3, 0.3)
		var x := d2.cross(Vector3.UP if absf(d2.y) < 0.9 else Vector3.RIGHT).normalized()
		var spread := rng.randf_range(0.42, 0.72)
		var nd := (d2 * cos(spread) + x.rotated(d2, a) * sin(spread)).normalized()
		_branch(end, (nd + Vector3.UP * 0.10).normalized(), length * rng.randf_range(0.66, 0.78), radius * 0.62, depth - 1, a + 1.2)


func _tree() -> void:
	_branch(Vector3(0, 0.42, 0), Vector3.UP, 0.46, 0.030, 5, rng.randf() * TAU)


# -------------------------------------------------------------------- palm

func _palm() -> void:
	for k in 3:
		var base := Vector3(rng.randf_range(-0.06, 0.06), 0.42, rng.randf_range(-0.06, 0.06))
		var top := base + Vector3(rng.randf_range(-0.12, 0.12), 0.35 + k * 0.32, rng.randf_range(-0.12, 0.12))
		var bark := Color("6b5a3a")
		bark.a = 0.0
		_stem(base, top, 0.020, 0.013, bark, 6)
		for i in 7:
			var a := i * 2.39996 + k
			var out := Vector3(cos(a), 0, sin(a))
			var d := (out + Vector3.UP * lerpf(0.4, 1.5, i / 7.0)).normalized()
			var up := (Vector3.UP - d * d.y).normalized()
			var p := top
			var length := rng.randf_range(0.5, 0.7)
			var n := 15
			for j in n:
				var t := (j + 1.0) / n
				var side := d.cross(up).normalized()
				d = (d - Vector3.UP * 0.105 * (0.3 + t)).normalized()
				up = side.cross(d).normalized()
				var q := p + d * length / n
				var c := Color("234f25").lerp(Color("5b7a33"), t * 0.5 + rng.randf() * 0.15)
				c.a = 1.0
				_stem(p, q, 0.006 * (1.1 - t), 0.006 * (1.0 - t) + 0.001, c.darkened(0.2), 3)
				for s: float in [-1.0, 1.0]:
					_leaf(q, (side * s + d * (0.5 + t)).normalized(), up, length * 0.36 * sin(PI * (0.15 + 0.8 * t)), 0.024, c)
				p = q
