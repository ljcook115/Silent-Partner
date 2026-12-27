class_name Wreckage
extends Node3D
## What bullets, bats and bodies do to the walls. How hurt each spot is lives in one picture of the whole floor, which
## every wall shader reads (shaders/damage.gdshaderinc), so finishes, boards and tops all crack and fall away along the
## same line. Also here: the studs inside, plaster coming down, light strips cut short and pictures falling.
## Whether a wall has come down is a rule, in Level.batter.

const RES := 10                   # damage map pixels per grid cell
const MAX_BITS := 1600            # pieces of plaster lying about
const PLASTER := [Color("cfcabd"), Color("bdb7a8"), Color("dcd8cc"), Color("8f7a5c"), Color("a8915c")]

var view: LevelView
var level: Level
var img: Image
var map: ImageTexture
var dirty := false
var inside := ShaderMaterial.new()
var studs := {}                   # cell -> which studs in the "stud" batch stand in it
var strips: Array[Dictionary] = []# light strips: {axis, at, a, b, i}
var spare := 0                    # light strips held back for the far halves of ones that get cut
var hung: Array[Dictionary] = []  # pictures: {axis, along, face, out, y, size, parts, art, look}
var bits := MultiMesh.new()
var next := 0
var used := 0
var flying: Array[Dictionary] = []
var rng := RandomNumberGenerator.new()
var chalk: StandardMaterial3D


func setup(v: LevelView) -> void:
	view = v
	level = v.level
	rng.seed = level.W * 91 + level.H
	img = Image.create(level.W * RES, level.H * RES, false, Image.FORMAT_RG8)
	for z in level.H:
		for x in level.W:
			var i := z * level.W + x
			if level.type[i] == Level.WALL:
				var kind := maxi(level.line[0][i], level.line[1][i])
				img.fill_rect(Rect2i(x * RES, z * RES, RES, RES), Color(0, 1.0 if kind == 3 else 0.5, 0))
	map = ImageTexture.create_from_image(img)
	inside.shader = load("res://shaders/drywall.gdshader")
	wire(inside)
	bits.transform_format = MultiMesh.TRANSFORM_3D
	bits.use_colors = true
	bits.mesh = _shard()
	bits.instance_count = MAX_BITS
	bits.visible_instance_count = 0
	var n := MultiMeshInstance3D.new()
	n.multimesh = bits
	n.custom_aabb = AABB(Vector3.ZERO, Vector3(level.W * Level.CELL, 3.0, level.H * Level.CELL))
	n.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(n)


## Lets a material see the damage.
func wire(m: ShaderMaterial) -> void:
	m.set_shader_parameter("damage", map)
	m.set_shader_parameter("extent", Vector2(level.W, level.H) * Level.CELL)


## A jagged flake of plasterboard, one metre across before it is scaled.
static func _shard() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var rim: Array[Vector3] = []
	for q: Vector2 in [Vector2(0.0, 0.52), Vector2(0.9, 0.34), Vector2(1.7, 0.50), Vector2(2.9, 0.42), Vector2(3.7, 0.55), Vector2(5.1, 0.36)]:
		rim.append(Vector3(cos(q.x) * q.y, 0.5, sin(q.x) * q.y))
	for i in rim.size():
		var a := rim[i]
		var b := rim[(i + 1) % rim.size()]
		var low := Vector3(0, -1, 0)
		for v: Vector3 in [Vector3(0, 0.5, 0), a, b, Vector3(0, -0.5, 0), b + low, a + low, a, a + low, b, b, a + low, b + low]:
			st.add_vertex(v)
	st.generate_normals()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.95
	m.metallic_specular = 0.15
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	st.set_material(m)
	return st.commit()


# ----------------------------------------------------- what the walls are made of

## Steel studs inside a stretch of drywall, where the cut top shows them.
func frame(w: Dictionary) -> void:
	var k := ceili((w.from + 0.05) / 0.6 - 0.5)
	while (k + 0.5) * 0.6 < w.to - 0.05:
		var along: float = (k + 0.5) * 0.6
		var at: Vector3 = view._at(w.axis, along, LevelView.HT * 0.5, w.mid)
		view._box("stud", at, view._size(w.axis, 0.042, LevelView.HT, 0.20))
		var c := level.cell_of(Vector2(at.x, at.z))
		if not studs.has(c):
			studs[c] = []
		studs[c].append(view.batches["stud"].size() - 1)
		k += 1


func strip(axis: int, at: float, a: float, b: float) -> void:
	strips.append({"axis": axis, "at": at, "a": a, "b": b, "i": view.batches["led"].size() - 1})


## Which way the wall at a cell runs.
func _axis(c: Vector2i) -> int:
	return 0 if level.line[0][c.y * level.W + c.x] > 0 else 1


# ---------------------------------------------------------------- getting hurt

## A blow or bullet on drywall.
func chip(c: Vector2i, at: Vector2, force: float) -> void:
	var axis := _axis(c)
	var worn: float = level.wear[c.y * level.W + c.x]
	_paint(c, axis, at[axis], clampf(force * 1.8, 0.12, 0.75), 0.07 + 0.10 * minf(force, 1.0), Vector2i(0, RES))
	_paint(c, axis, level.center(c)[axis], worn * 0.10, 0.22, Vector2i(0, RES))
	for h: Dictionary in hung.duplicate():
		if h.axis == axis and absf(h.face - level.center(c)[1 - axis]) < 0.3 and absf(h.along - at[axis]) < h.size.x * 0.5 and worn > 0.35:
			_fall(h)


## A bullet on brick or concrete knocks off the finish and shows what is under it, on the side it hit.
func scar(at: Vector2, normal: Vector2, force: float) -> void:
	var c := level.cell_of(at - normal * 0.12)
	if not level._inside(c) or level.type[c.y * level.W + c.x] != Level.WALL:
		return
	var axis := 1 if normal.x != 0.0 else 0
	var far := normal[1 - axis] > 0.0
	_paint(c, axis, at[axis], clampf(force * 2.6, 0.30, 0.9), 0.06 + 0.12 * force, Vector2i(RES / 2 if far else 0, RES if far else RES / 2))


## Adds a soft-edged bruise to the map along one wall. `across` is which of the cell's rows of pixels it covers.
func _paint(c: Vector2i, axis: int, along: float, much: float, wide: float, across: Vector2i) -> void:
	if much <= 0.0:
		return
	var px := Level.CELL / RES
	var row: int = c[1 - axis] * RES
	for i in range(floori((along - wide * 2.2) / px), ceili((along + wide * 2.2) / px) + 1):
		var q := Vector2i.ZERO
		q[axis] = floori(float(i) / RES)
		q[1 - axis] = c[1 - axis]
		if not level._inside(q) or not level.type[q.y * level.W + q.x] in [Level.WALL, Level.DRY]:
			continue
		var add := much * exp(-pow(((i + 0.5) * px - along) / wide, 2.0))
		if add < 0.01:
			continue
		for j in range(across.x, across.y):
			var p := Vector2i.ZERO
			p[axis] = i
			p[1 - axis] = row + j
			var was := img.get_pixelv(p)
			img.set_pixelv(p, Color(minf(0.88, was.r + add * (1.0 - was.r * 0.6)), was.g, 0))
	dirty = true


## A stretch of wall comes down.
func breach(cells: Array, dir: Vector2) -> void:
	var axis := 0 if cells.size() > 1 and cells[0].y == cells[1].y else 1 if cells.size() > 1 else _axis(cells[0])
	for c: Vector2i in cells:
		img.fill_rect(Rect2i(c * RES, Vector2i(RES, RES)), Color(1, 0, 0))
		# The edge is bitten back past where the rules put it, so nobody ever seems to walk through plaster.
		for side: int in [-1, 1]:
			var q := c
			q[axis] += side
			if not level._inside(q) or level.type[q.y * level.W + q.x] != Level.DRY:
				continue
			for k in 4:
				for j in RES:
					var p := q * RES
					p[axis] += k if side > 0 else RES - 1 - k
					p[1 - axis] += j
					var was := img.get_pixelv(p)
					img.set_pixelv(p, Color(maxf(was.r, [0.92, 0.80, 0.66, 0.50][k]), was.g, 0))
		for i: int in studs.get(c, []):
			_snap(i, dir)
		studs.erase(c)
		_cut(c, axis)
		_rubble(c, axis, dir)
		for h: Dictionary in hung.duplicate():
			if h.axis == axis and absf(h.face - level.center(c)[1 - axis]) < 0.3 and absf(h.along - level.center(c)[axis]) < h.size.x * 0.5 + 0.3:
				_fall(h)
	dirty = true
	# Shadows of things that never move are only drawn once, so tell the lamps nearby to look again.
	var mid := level.center(cells[0])
	for l in view.lamps:
		var at: Vector3 = l.light.position
		if Vector2(at.x, at.z).distance_to(mid) < 9.5:
			l.light.position.y += 0.0005 if rng.randf() < 0.5 else -0.0005


## A stud is left as a bent stump.
func _snap(i: int, dir: Vector2) -> void:
	var mm: MultiMesh = view.sets["stud"]
	var t := mm.get_instance_transform(i)
	var tall := rng.randf_range(0.10, 0.46)
	var lean := Basis(Vector3(dir.y, 0, -dir.x).normalized(), -rng.randf_range(0.1, 0.75))
	var size := t.basis.get_scale()
	var up := lean * Vector3.UP * tall * 0.5
	mm.set_instance_transform(i, Transform3D(lean * Basis.from_scale(Vector3(size.x, tall, size.z)), Vector3(t.origin.x, 0, t.origin.z) + up))


## Cuts the light strips on both sides of a wall where it has gone.
func _cut(c: Vector2i, axis: int) -> void:
	var mm: MultiMesh = view.sets["led"] if view.sets.has("led") else null
	if not mm:
		return
	var lo: float = c[axis] * Level.CELL - 0.12
	var hi: float = lo + Level.CELL + 0.24
	for s: Dictionary in strips.duplicate():
		if s.axis != axis or absf(s.at - level.center(c)[1 - axis]) > 0.3 or s.a >= hi or s.b <= lo:
			continue
		var b: float = s.b
		s.b = maxf(s.a, lo)
		_lay(mm, s)
		if b > hi and mm.visible_instance_count < mm.instance_count:
			var far := {"axis": axis, "at": s.at, "a": hi, "b": b, "i": mm.visible_instance_count}
			mm.visible_instance_count += 1
			strips.append(far)
			_lay(mm, far)


func _lay(mm: MultiMesh, s: Dictionary) -> void:
	var long := maxf(0.0001, s.b - s.a)
	mm.set_instance_transform(s.i, Transform3D(Basis.from_scale(LevelView._size(s.axis, long, 0.05, 0.035)), LevelView._at(s.axis, (s.a + s.b) * 0.5, 0.05, s.at)))


# ------------------------------------------------------------------ falling

func _rubble(c: Vector2i, axis: int, dir: Vector2) -> void:
	var mid := level.center(c)
	for k in 26:
		var wool := k % 9 == 0
		var size := rng.randf_range(0.07, 0.30) if not wool else rng.randf_range(0.10, 0.18)
		if k < 3:
			size = rng.randf_range(0.34, 0.52)
		var at := LevelView._at(axis, mid[axis] + rng.randf_range(-0.26, 0.26), rng.randf_range(0.15, 2.3), mid[1 - axis] + rng.randf_range(-0.10, 0.10))
		var push := rng.randf_range(0.3, 3.4) * (1.0 if rng.randf() < 0.78 else -0.5)
		var v := Vector3(dir.x * push, rng.randf_range(-0.4, 1.8), dir.y * push) + Vector3(rng.randf_range(-0.8, 0.8), 0, rng.randf_range(-0.8, 0.8))
		_toss(at, v, Vector3(size, 0.05 if wool else 0.014, size * rng.randf_range(0.55, 1.0)), PLASTER[4] if wool else PLASTER[rng.randi() % 4])
	var d := MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = Vector2(1.0, 1.0) * rng.randf_range(1.7, 2.5)
	d.mesh = q
	d.material_override = _dust()
	d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	d.position = Vector3(mid.x + dir.x * 0.35, 0.0045 + 0.0002 * (used % 5), mid.y + dir.y * 0.35)
	add_child(d)


func _dust() -> StandardMaterial3D:
	if not chalk:
		chalk = StandardMaterial3D.new()
		chalk.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		chalk.albedo_color = Color(0.78, 0.76, 0.70, 0.42)
		chalk.roughness = 1.0
		var g := GradientTexture2D.new()
		g.fill = GradientTexture2D.FILL_RADIAL
		g.fill_from = Vector2(0.5, 0.5)
		g.fill_to = Vector2(1.0, 0.5)
		g.gradient = Gradient.new()
		g.gradient.colors = PackedColorArray([Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.45), Color(1, 1, 1, 0)])
		g.gradient.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
		chalk.albedo_texture = g
	return chalk


## A few flakes knocked off by a hit that doesn't bring the wall down.
func flakes(at: Vector3, dir: Vector2, n: int) -> void:
	for k in n:
		var v := Vector3(dir.x, 0, dir.y).rotated(Vector3.UP, rng.randf_range(-0.9, 0.9)) * rng.randf_range(0.5, 2.4) + Vector3(0, rng.randf_range(0.2, 1.8), 0)
		var s := rng.randf_range(0.03, 0.10)
		_toss(at, v, Vector3(s, 0.012, s * rng.randf_range(0.5, 1.0)), PLASTER[rng.randi() % 4])


func _toss(at: Vector3, v: Vector3, size: Vector3, col: Color) -> void:
	var i := next
	next = (next + 1) % MAX_BITS
	used = mini(used + 1, MAX_BITS)
	bits.visible_instance_count = used
	bits.set_instance_color(i, col.darkened(rng.randf() * 0.18))
	flying = flying.filter(func(f: Dictionary) -> bool: return f.i != i) if used == MAX_BITS else flying
	flying.append({"i": i, "at": at, "v": v, "size": size, "yaw": rng.randf() * TAU, "tip": rng.randf_range(-3, 3), "spin": rng.randf_range(-11, 11)})
	_place(flying[-1])


func _place(f: Dictionary) -> void:
	bits.set_instance_transform(f.i, Transform3D(Basis(Vector3.UP, f.yaw) * Basis(Vector3.RIGHT, f.tip) * Basis.from_scale(f.size), f.at))


func sync(dt: float) -> void:
	if dirty:
		dirty = false
		map.update(img)
	if flying.is_empty() or dt <= 0.0:
		return
	for f in flying:
		f.v.y -= 9.8 * dt
		var q: Vector3 = f.at + f.v * dt
		var p := Vector2(q.x, q.z)
		var t := level.type[level.idx(p)] if level.contains(p) else Level.WALL
		if t != Level.FLOOR and q.y < Level.TOP[t]:
			f.v.x *= -0.25
			f.v.z *= -0.25
			q.x = f.at.x
			q.z = f.at.z
		f.at = q
		f.tip += f.spin * dt
		var rest: float = f.size.y * 0.5 + 0.004 + (f.i % 7) * 0.0025
		if q.y <= rest:
			f.at.y = rest
			f.tip = rng.randf_range(-0.10, 0.10)
			f.done = true
		_place(f)
	flying = flying.filter(func(f: Dictionary) -> bool: return not f.has("done"))


## A picture comes off the wall and lands on its back.
func _fall(h: Dictionary) -> void:
	hung.erase(h)
	for k: Array in h.parts:
		view.sets[k[0]].set_instance_transform(k[1], Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(0, -5, 0)))
	view.sets["art"].set_instance_transform(h.art, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(0, -5, 0)))
	var n := Node3D.new()
	var back := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(h.size.x + 0.08, h.size.y + 0.08, 0.034)
	back.mesh = b
	back.material_override = Models.plain(Color("16181c"), 0.4, 0.3)
	n.add_child(back)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = QuadMesh.new()
	mm.instance_count = 1
	mm.set_instance_transform(0, Transform3D(Basis.from_scale(Vector3(h.size.x, h.size.y, 1)), Vector3(0, 0, 0.020)))
	mm.set_instance_custom_data(0, h.look)
	var face := MultiMeshInstance3D.new()
	face.multimesh = mm
	face.material_override = view.art_mat
	n.add_child(face)
	add_child(n)
	var out := LevelView._at(h.axis, 0, 0, h.out)
	n.position = LevelView._at(h.axis, h.along, h.y, h.face + h.out * 0.03)
	n.rotation.y = atan2(out.x, out.z)
	var t := create_tween().set_parallel()
	var lands: Vector3 = n.position + out * (h.size.y * 0.5 + rng.randf_range(0.05, 0.35))
	t.tween_property(n, "position", Vector3(lands.x, 0.03, lands.z), 0.46).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	t.tween_property(n, "rotation:x", -PI * 0.5, 0.46).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
	t.tween_property(n, "rotation:y", n.rotation.y + rng.randf_range(-0.5, 0.5), 0.46)
