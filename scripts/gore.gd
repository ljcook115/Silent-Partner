class_name Gore
extends Node3D
## Blood that behaves like gunshot spatter. Each drop flies, falls and leaves a stain stretched by the
## angle it lands at (width / length = sin of the impact angle), pointing the way it was travelling.
## Forward spatter leaves with the bullet in a tight, fast cone; back spatter is wide, slow and sparse.

const MAX_STAINS := 3600
const MAX_DROPS := 700
enum { DROP, POOL, DRIP, PRINT, SMEAR, HOLE, SHARDS }

var level: Level
var now := 0.0
var rng := RandomNumberGenerator.new()
var stains := MultiMesh.new()
var stain_mat := ShaderMaterial.new()
var used := 0
var cursor := 0
var drops := MultiMesh.new()
var dp := PackedVector3Array()
var dv := PackedVector3Array()
var ds := PackedFloat32Array()
var pools: Array[Dictionary] = []     # {pos, r, born}
var wet := {}                         # walker id -> bloody steps left
var left_foot := {}


func setup(l: Level) -> void:
	level = l
	var size := Vector3(l.W * Level.CELL, 6, l.H * Level.CELL)
	var quad := PlaneMesh.new()
	quad.size = Vector2.ONE
	stains.transform_format = MultiMesh.TRANSFORM_3D
	stains.use_custom_data = true
	stains.mesh = quad
	stains.instance_count = MAX_STAINS
	stains.visible_instance_count = 0
	stain_mat.shader = load("res://shaders/stain.gdshader")
	_node(stains, stain_mat, size)
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	ball.radial_segments = 6
	ball.rings = 3
	drops.transform_format = MultiMesh.TRANSFORM_3D
	drops.mesh = ball
	drops.instance_count = MAX_DROPS
	drops.visible_instance_count = 0
	_node(drops, Models.plain(Color("5c0410"), 0.08), size)


func _node(mm: MultiMesh, m: Material, size: Vector3) -> void:
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.material_override = m
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.custom_aabb = AABB(Vector3(-20, -60, -20), size + Vector3(40, 70, 40))
	add_child(n)


## `along` is the +x of the stain, `length` its size that way and `width` across.
func stain(kind: int, at: Vector3, normal: Vector3, along: Vector3, length: float, width: float, param := 0.0) -> void:
	along = (along - normal * along.dot(normal)).normalized()
	if along == Vector3.ZERO:
		along = Vector3.RIGHT if absf(normal.x) < 0.5 else Vector3.BACK
	var b := Basis(along * length, normal, along.cross(normal) * width)
	stains.set_instance_transform(cursor, Transform3D(b, at + normal * 0.006))
	stains.set_instance_custom_data(cursor, Color(rng.randf(), now, kind, param))
	cursor = (cursor + 1) % MAX_STAINS
	used = mini(used + 1, MAX_STAINS)
	stains.visible_instance_count = used


func _throw(at: Vector3, vel: Vector3, size: float) -> void:
	if dp.size() < MAX_DROPS:
		dp.append(at)
		dv.append(vel)
		ds.append(size)


## A direction inside a cone, bunched toward the axis.
func _cone(axis: Vector3, half: float) -> Vector3:
	var side := axis.cross(Vector3.UP if absf(axis.y) < 0.9 else Vector3.RIGHT).normalized()
	return axis.rotated(side, absf(rng.randfn(0.0, half * 0.55))).rotated(axis, rng.randf() * TAU)


func shot(at: Vector3, dir: Vector3, part: String) -> void:
	var heavy := 1.5 if part == "head" else 0.65 if part in ["arm", "leg"] else 1.0
	for i in int(105 * heavy):
		var k := rng.randf()
		# Fine drops start fastest; heavy ones carry further because drag barely touches them.
		_throw(at + dir * 0.12, _cone(dir, deg_to_rad(27)) * lerpf(18.0, 3.5, k), lerpf(0.007, 0.036, pow(k, 5.0)))
	for i in int(24 * heavy):
		_throw(at - dir * 0.12, _cone(-dir, deg_to_rad(57)) * rng.randf_range(1.5, 6.5), lerpf(0.007, 0.020, pow(rng.randf(), 3.0)))


## Blood falling off a moving body.
func bleed(at: Vector3, vel: Vector3, n: int) -> void:
	for i in n:
		_throw(at, vel * 0.5 + Vector3(rng.randf_range(-0.8, 0.8), rng.randf_range(-0.2, 1.2), rng.randf_range(-0.8, 0.8)), lerpf(0.010, 0.034, pow(rng.randf(), 2.0)))


func pool(at: Vector2, size: float) -> void:
	if level.contains(at) and level.type[level.idx(at)] == Level.FLOOR:
		stain(POOL, Vector3(at.x, 0, at.y), Vector3.UP, Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU), size * 2.0, size * rng.randf_range(1.5, 2.0), 1.0)
		pools.append({"pos": at, "r": size * 0.62, "born": now})


func smear(from: Vector2, to: Vector2, strength: float) -> void:
	var d := to - from
	stain(SMEAR, Vector3((from.x + to.x) * 0.5, 0, (from.y + to.y) * 0.5), Vector3.UP, Vector3(d.x, 0, d.y), d.length() + 0.35, 0.42, strength)


## Someone put a foot down. Shoes that have been in a pool leave prints until they wear clean.
func step(id: int, at: Vector2, ang: float) -> void:
	for p in pools:
		if p.pos.distance_to(at) < p.r * (1.0 - exp(-(now - p.born) * 0.42)):
			wet[id] = 9
	if wet.get(id, 0) <= 0:
		return
	var s := 1.0 if left_foot.get(id, false) else -1.0
	left_foot[id] = s < 0.0
	var f := Vector2.from_angle(ang)
	var q := at + Vector2(-f.y, f.x) * 0.10 * s
	stain(PRINT, Vector3(q.x, 0, q.y), Vector3.UP, Vector3(f.x, 0, f.y), 0.30, 0.11, wet[id] / 9.0)
	wet[id] -= 1


func hole(at: Vector3, normal: Vector3, kind: String) -> void:
	stain(HOLE, at, normal, Vector3.UP, rng.randf_range(0.10, 0.15), 0.12, {"dry": 1.0, "door": 2.0, "wood": 2.0}.get(kind, 0.0))


func shards(at: Vector2, size: float) -> void:
	stain(SHARDS, Vector3(at.x, 0, at.y), Vector3.UP, Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU), size, size)


# ------------------------------------------------------------------ flight

func step_drops(dt: float) -> void:
	now += dt
	stain_mat.set_shader_parameter("now", now)
	var i := dp.size() - 1
	while i >= 0:
		var v := dv[i]
		v *= exp(-dt * 0.030 / ds[i])
		v.y -= 9.8 * dt
		var p := dp[i]
		var q := p + v * dt
		if _land(p, q, v, ds[i]) or q.y < -30.0:
			var last := dp.size() - 1
			dp[i] = dp[last]
			dv[i] = dv[last]
			ds[i] = ds[last]
			dp.resize(last)
			dv.resize(last)
			ds.resize(last)
		else:
			dp[i] = q
			dv[i] = v
		i -= 1
	for k in dp.size():
		var v := dv[k]
		var l := v.length()
		var x := v / maxf(l, 0.001)
		var z := x.cross(Vector3.UP if absf(x.y) < 0.95 else Vector3.RIGHT).normalized()
		var s := ds[k]
		drops.set_instance_transform(k, Transform3D(Basis(x * s * (1.0 + l * 0.35), z.cross(x) * s, z * s), dp[k]))
	drops.visible_instance_count = dp.size()


## If the drop hits something between `p` and `q`, leave its stain there.
func _land(p: Vector3, q: Vector3, v: Vector3, size: float) -> bool:
	if not level.contains(Vector2(q.x, q.z)):
		return false
	var c := level.cell_of(Vector2(q.x, q.z))
	var i := c.y * level.W + c.x
	var t := level.type[i]
	var top: float = Level.TOP[t]
	var door: bool = level.door_at[i] >= 0 and level.doors[level.door_at[i]].open < 0.45
	if door:
		top = 2.1
	if t == Level.WINDOW and not level.broken.has(i):
		top = 2.4
	if q.y < top and p.y < top and q.y > 0.0 and top > 0.1:
		var was := level.cell_of(Vector2(p.x, p.z))
		var n := Vector3(-signf(v.x), 0, 0) if was.x != c.x and (was.y == c.y or absf(v.x) > absf(v.z)) else Vector3(0, 0, -signf(v.z))
		var mid := level.center(c)
		var half := 0.045 if door else level.face(c, 0 if n.x != 0.0 else 1) if t in [Level.WALL, Level.DRY] else 0.03 if t in [Level.GLASS, Level.WINDOW] and q.y > 0.4 else 0.25
		var at := q
		if n.x != 0.0:
			at.x = mid.x + n.x * half
		else:
			at.z = mid.y + n.z * half
		_mark(at, n, v, size)
		if size > 0.022 and rng.randf() < 0.35 and at.y > 0.5:
			var h := minf(at.y - 0.1, rng.randf_range(0.35, 0.9))
			var w := rng.randf_range(0.10, 0.2)
			# The drip quad's second axis points down the wall.
			var b := Basis(n.cross(Vector3.DOWN) * w, n, Vector3.DOWN * h)
			stains.set_instance_transform(cursor, Transform3D(b, at + n * 0.007 + Vector3.DOWN * h * 0.5))
			stains.set_instance_custom_data(cursor, Color(rng.randf(), now, DRIP, 1.0))
			cursor = (cursor + 1) % MAX_STAINS
			used = mini(used + 1, MAX_STAINS)
			stains.visible_instance_count = used
		return true
	if q.y <= top and p.y >= top - 0.05:
		_mark(Vector3(q.x, top, q.z), Vector3.UP, v, size)
		return true
	return false


func _mark(at: Vector3, n: Vector3, v: Vector3, size: float) -> void:
	var speed := v.length()
	var sine := clampf(absf(v.dot(n)) / maxf(speed, 0.01), 0.16, 1.0)
	var width := size * (1.9 + minf(speed, 12.0) * 0.16)
	stain(DROP, at, n, v, width / sine, width, 1.0 / sine)
