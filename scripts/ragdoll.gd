class_name Ragdoll
extends RefCounted
## Verlet ragdoll: fourteen points, distance constraints, and direct collision with the level grid.
## Bullets push the points nearest the wound, so where you hit decides how the body goes down.

enum { HEAD, NECK, SH_R, SH_L, EL_R, EL_L, HA_R, HA_L, HIP_R, HIP_L, KN_R, KN_L, FT_R, FT_L, COUNT }

const RADIUS := [0.10, 0.08, 0.10, 0.10, 0.06, 0.06, 0.05, 0.05, 0.11, 0.11, 0.07, 0.07, 0.06, 0.06]
const MASS := [0.9, 1.4, 1.6, 1.6, 0.6, 0.6, 0.4, 0.4, 2.2, 2.2, 1.1, 1.1, 0.6, 0.6]
# a, b, stiffness
const LINKS := [[HEAD, NECK, 1.0], [HEAD, SH_R, 0.35], [HEAD, SH_L, 0.35], [NECK, SH_R, 1.0], [NECK, SH_L, 1.0], [SH_R, SH_L, 1.0],
	[HIP_R, HIP_L, 1.0], [SH_R, HIP_R, 0.7], [SH_L, HIP_L, 0.7], [SH_R, HIP_L, 0.6], [SH_L, HIP_R, 0.6], [NECK, HIP_R, 0.5], [NECK, HIP_L, 0.5],
	[SH_R, EL_R, 1.0], [SH_L, EL_L, 1.0], [EL_R, HA_R, 1.0], [EL_L, HA_L, 1.0],
	[HIP_R, KN_R, 1.0], [HIP_L, KN_L, 1.0], [KN_R, FT_R, 1.0], [KN_L, FT_L, 1.0]]
# a, b, minimum distance: stops limbs folding through the body
const APART := [[SH_R, KN_R, 0.42], [SH_L, KN_L, 0.42], [HIP_R, FT_R, 0.34], [HIP_L, FT_L, 0.34], [SH_R, HA_R, 0.2], [SH_L, HA_L, 0.2],
	[KN_R, KN_L, 0.15], [FT_R, FT_L, 0.14], [HEAD, HIP_R, 0.6], [HEAD, HIP_L, 0.6], [EL_R, HIP_R, 0.2], [EL_L, HIP_L, 0.2], [HA_R, HA_L, 0.12]]

var level: Level
var girth := Vector2(0.17, 0.22)   # half depth and width of the trunk plus an arm's thickness
var p: Array[Vector3] = []
var old: Array[Vector3] = []
var rest := PackedFloat32Array()
var still := 0.0
var asleep := false
var age := 0.0
var outside := false              # left the building
var breaks: Array[Dictionary] = []# glass smashed this frame: {cell, pos, dir}
var thumps: Array[Vector3] = []
var thumped := 0.0
var leash := Vector3.INF          # where the dragging hand is
const H := 1.0 / 90.0
var bank := 0.0


func _init(l: Level, points: Array[Vector3], vel: Vector3) -> void:
	level = l
	p = points
	for q in p:
		old.append(q - vel * H)
	for k: Array in LINKS:
		rest.append(p[k[0]].distance_to(p[k[1]]))


## A bullet or blow at a world point. `power` is the speed given to the struck part.
## `carry` is the share that reaches the rest of the body, `lift` an extra upward throw in m/s.
func strike(at: Vector3, dir: Vector3, power: float, carry := 0.33, lift := 0.0) -> void:
	asleep = false
	still = 0.0
	for i in COUNT:
		var near := exp(-p[i].distance_squared_to(at) / 0.055)
		var push := dir * power * (near + carry * (1.0 - near))
		push.y += power * 0.12 * near + lift
		old[i] -= push * H


func center() -> Vector3:
	return (p[HIP_R] + p[HIP_L] + p[SH_R] + p[SH_L]) * 0.25


func forward() -> Vector3:
	var up := (p[SH_R] + p[SH_L] - p[HIP_R] - p[HIP_L]).normalized()
	return up.cross((p[SH_R] - p[SH_L]).normalized()).normalized()


func step(dt: float) -> void:
	breaks.clear()
	thumps.clear()
	if asleep and leash == Vector3.INF:
		return
	age += dt
	thumped -= dt
	bank = minf(bank + dt, H * 4.0)
	while bank >= H:
		bank -= H
		_tick()


func _tick() -> void:
	var fastest := 0.0
	for i in COUNT:
		var v := (p[i] - old[i]) * 0.996
		var speed := v.length() / H
		fastest = maxf(fastest, speed)
		if speed > 26.0:
			v *= 26.0 / speed
		old[i] = p[i]
		p[i] = p[i] + v + Vector3(0, -9.8 * H * H, 0)
	if leash != Vector3.INF:
		asleep = false
		for i: int in [HA_R, HA_L]:
			p[i] = p[i].lerp(leash, 0.6)
	for it in 7:
		for k in LINKS.size():
			var l: Array = LINKS[k]
			_solve(l[0], l[1], rest[k], l[2])
		for a: Array in APART:
			if p[a[0]].distance_to(p[a[1]]) < a[2]:
				_solve(a[0], a[1], a[2], 0.8)
		if it % 3 == 0:
			var f := forward()
			_bend(HIP_R, KN_R, FT_R, f)
			_bend(HIP_L, KN_L, FT_L, f)
			_bend(SH_R, EL_R, HA_R, -f)
			_bend(SH_L, EL_L, HA_L, -f)
			_rest_on(f)
	for i in COUNT:
		_collide(i)
	if center().y < -1.0:
		outside = true
	still = still + H if fastest < 0.22 else 0.0
	if (still > 0.4 or age > 9.0) and leash == Vector3.INF and not outside:
		asleep = true
	if p[HIP_R].y < -75.0:
		asleep = true


func _solve(a: int, b: int, want: float, stiff: float) -> void:
	var d := p[b] - p[a]
	var l := d.length()
	if l < 1e-5:
		return
	var ma: float = MASS[a]
	var mb: float = MASS[b]
	var c := d * ((l - want) / l * stiff / (ma + mb))
	p[a] += c * mb
	p[b] -= c * ma


## Knees only bend forward and elbows only bend back.
func _bend(a: int, m: int, b: int, way: Vector3) -> void:
	var off := (p[m] - (p[a] + p[b]) * 0.5).dot(way)
	if off < 0.0:
		p[m] -= way * off * 0.5
		p[a] += way * off * 0.2
		p[b] += way * off * 0.2


## Keeps elbows, forearms and hands on the outside of the trunk.
func _rest_on(f: Vector3) -> void:
	var hip := (p[HIP_R] + p[HIP_L]) * 0.5
	var up := (p[SH_R] + p[SH_L]) * 0.5 - hip
	var l := up.length()
	if l < 0.1:
		return
	up /= l
	var side := f.cross(up)
	for s in 2:
		var e := EL_R + s
		var h := HA_R + s
		for k: float in [0.0, 0.5, 1.0]:
			var q := p[e].lerp(p[h], k) - hip
			var y := q.dot(up)
			if y < -0.12 or y > l - 0.04:
				continue
			var a := q.dot(f) / girth.x
			var b := q.dot(side) / girth.y
			var r := sqrt(a * a + b * b)
			if r >= 1.0:
				continue
			if r < 0.05:
				a = 1.0
				r = 1.0
			var out := (f * a * girth.x + side * b * girth.y) * (1.0 / r - 1.0) if r < 1.0 else f * girth.x
			out = out.limit_length(0.03)
			p[e] += out * (1.0 - k) * 0.85
			p[h] += out * k * 0.85
			for t: int in [SH_R, SH_L, HIP_R, HIP_L]:
				p[t] -= out * 0.04


func _collide(i: int) -> void:
	var r: float = RADIUS[i]
	var q := p[i]
	var o := old[i]
	var v := q - o
	# Move one axis at a time so bodies slide along walls and slump over desks.
	if _solid(q.x + signf(v.x) * r, o.y, o.z, v):
		q.x = o.x
		v.x *= -0.25
		_thump(q, v)
	if _solid(q.x, o.y, q.z + signf(v.z) * r, v):
		q.z = o.z
		v.z *= -0.25
		_thump(q, v)
	var ground := _height(q.x, q.z, o.y)
	if q.y < ground + r:
		if v.y < -0.028:
			_thump(q, v)
		q.y = ground + r
		v.y *= -0.12
		v.x *= 0.80
		v.z *= 0.80
	p[i] = q
	old[i] = q - v


func _thump(at: Vector3, v: Vector3) -> void:
	if thumped <= 0.0 and v.length() / H > 2.2:
		thumped = 0.16
		thumps.append(at)


func _solid(x: float, y: float, z: float, v: Vector3) -> bool:
	var cx := floori(x / Level.CELL)
	var cz := floori(z / Level.CELL)
	if cx < 0 or cz < 0 or cx >= level.W or cz >= level.H:
		return false
	if y < -0.2:
		return cx > 0 and cz > 0 and cx < level.W - 1 and cz < level.H - 1
	var i := cz * level.W + cx
	var t := level.type[i]
	if t == Level.WINDOW:
		if y < 0.42:
			return true
		if level.broken.has(i):
			return false
		if Vector2(v.x, v.z).length() / H > 3.6:
			breaks.append({"cell": Vector2i(cx, cz), "pos": Vector3(x, y, z), "dir": v / H})
			return false
		return true
	if t == Level.GLASS and Vector2(v.x, v.z).length() / H > 3.0:
		breaks.append({"cell": Vector2i(cx, cz), "pos": Vector3(x, y, z), "dir": v / H})
		return false
	if t == Level.DRY and Vector2(v.x, v.z).length() / H > (4.5 if level.wear.size() > i and level.wear[i] > 0.3 else 7.5) and level.breakable(Vector2i(cx, cz)):
		breaks.append({"cell": Vector2i(cx, cz), "pos": Vector3(x, y, z), "dir": v / H})
		return false
	if level.door_at[i] >= 0 and level.doors[level.door_at[i]].open < 0.45:
		return y < 2.1
	return y < Level.TOP[t]


func _height(x: float, z: float, y: float) -> float:
	var cx := floori(x / Level.CELL)
	var cz := floori(z / Level.CELL)
	if cx < 0 or cz < 0 or cx >= level.W or cz >= level.H or y < -0.25:
		return -80.0
	var t := level.type[cz * level.W + cx]
	if t == Level.WINDOW:
		return 0.4
	if t == Level.FLOOR:
		return 0.0
	return Level.TOP[t] if y > Level.TOP[t] - 0.12 else 0.0
