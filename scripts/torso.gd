class_name Torso
extends RefCounted
## The outline of a character's clothed body, measured from the model itself, so arms, hands and the gun
## rest against a coat or armour instead of sinking into it.

const ROWS := 28
const COLS := 36
const UPPER := 0
const FORE := 1
const HAND := 2
## Points along each arm that are kept out of the body: [part, how far along it].
const SPOTS := [[UPPER, 0.72], [UPPER, 1.0], [FORE, 0.22], [FORE, 0.44], [FORE, 0.66], [FORE, 0.88], [HAND, 0.35], [HAND, 1.0]]
const FIST := 0.085               # wrist to knuckles of a closed hand
const THIGH := 0.088

static var cache := {}

var low := 0.0
var high := 0.0
var radius := PackedFloat32Array()    # ROWS x COLS, metres from the spine
var thick := PackedFloat32Array()     # half thickness of the arm at each of SPOTS
var half := Vector2(0.13, 0.18)       # depth and width at the waist, for ragdolls
var way := Vector3.ZERO               # which way is out, from the last depth()


static func of(model: String, d: Dictionary) -> Torso:
	if not cache.has(model):
		cache[model] = Torso.new(d)
	return cache[model]


func _init(d: Dictionary) -> void:
	var joints: PackedVector3Array = d.joints
	low = joints[Figure.HIPS].y - 0.34
	high = joints[Figure.NECK].y + 0.02
	radius.resize(ROWS * COLS)
	var near: Array[PackedFloat32Array] = []
	for s in SPOTS:
		near.append(PackedFloat32Array())
	var sh := joints[Figure.R_ARM]
	var el := joints[Figure.R_FORE]
	var wr := joints[Figure.R_HAND]
	var along := (wr - el).normalized()
	var l1 := sh.distance_to(el)
	var l2 := el.distance_to(wr)
	var mesh: ArrayMesh = d.mesh
	for s in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(s)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var b: PackedInt32Array = arr[Mesh.ARRAY_BONES]
		var w: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
		for i in range(0, v.size(), 2):
			var k := i * 4
			var top := k
			for n in range(k + 1, k + 4):
				if w[n] > w[top]:
					top = n
			var bone := b[top]
			var p := v[i]
			if bone <= Figure.CHEST or bone >= Figure.TAIL and bone < Figure.R_GRIP:
				var y := (p.y - low) / (high - low) * ROWS
				if y < 0.0 or y >= ROWS:
					continue
				var c := int(y) * COLS + int(fposmod(atan2(p.z, p.x) / TAU, 1.0) * COLS) % COLS
				radius[c] = maxf(radius[c], sqrt(p.x * p.x + p.z * p.z))
			elif bone in [Figure.R_ARM, Figure.R_FORE, Figure.R_TWIST, Figure.R_HAND, Figure.HALF] or bone >= Figure.FING and bone < Figure.FING + 15:
				var t := (p - sh).dot(along)
				var off := (p - sh - along * t).length()
				var best := 0
				var bd := 9.0
				for n in SPOTS.size():
					var at := _along(n, l1, l2)
					if absf(at - t) < bd:
						bd = absf(at - t)
						best = n
				if bd < 0.03:
					near[best].append(off)
	_fill()
	for n in SPOTS.size():
		var a := near[n]
		a.sort()
		thick.append(clampf(a[int(a.size() * 0.8)], 0.03, 0.08) if a.size() > 8 else 0.045)
	half = Vector2(maxf(_at(0.5, 0.0), 0.09), maxf(_at(0.5, 0.25), 0.12))


static func _along(n: int, l1: float, l2: float) -> float:
	var f: float = SPOTS[n][1]
	match SPOTS[n][0]:
		UPPER: return l1 * f
		FORE: return l1 + l2 * f
	return l1 + l2 + FIST * f


## Bins no vertex fell in take the larger of their neighbours.
func _fill() -> void:
	for pass_ in 6:
		var old := radius.duplicate()
		var gaps := false
		for r in ROWS:
			for c in COLS:
				var i := r * COLS + c
				if old[i] > 0.0:
					continue
				gaps = true
				radius[i] = maxf(maxf(old[r * COLS + (c + 1) % COLS], old[r * COLS + (c + COLS - 1) % COLS]), maxf(old[maxi(r - 1, 0) * COLS + c], old[mini(r + 1, ROWS - 1) * COLS + c]))
		if not gaps:
			break


## Radius at a height (0 to 1) and a turn (0 = front, 0.25 = right).
func _at(h: float, turn: float) -> float:
	var y := clampf(h * ROWS - 0.5, 0.0, ROWS - 1.001)
	var x := fposmod(turn, 1.0) * COLS - 0.5
	var r := int(y)
	var c := posmod(floori(x), COLS)
	var c2 := (c + 1) % COLS
	var fy := y - r
	var fx := x - floorf(x)
	return lerpf(lerpf(radius[r * COLS + c], radius[r * COLS + c2], fx), lerpf(radius[(r + 1) * COLS + c], radius[(r + 1) * COLS + c2], fx), fy)


## How far a ball at `q` (relative to the figure) is inside the body. `way` is then the way out.
func depth(f: Figure, q: Vector3, r: float) -> float:
	var j := f.joints
	# Undo the pose: each height belongs to the hips, spine or chest, blended where they meet.
	var pc := j[Figure.CHEST] + f.rot[Figure.CHEST].transposed() * (q - f.pos[Figure.CHEST])
	var kc := smoothstep(j[Figure.CHEST].y - 0.07, j[Figure.CHEST].y + 0.07, pc.y)
	var p := pc
	if kc < 1.0:
		var ps := j[Figure.SPINE] + f.rot[Figure.SPINE].transposed() * (q - f.pos[Figure.SPINE])
		var ph := j[Figure.HIPS] + f.rot[Figure.HIPS].transposed() * (q - f.pos[Figure.HIPS])
		p = pc * kc + ph.lerp(ps, smoothstep(j[Figure.SPINE].y - 0.07, j[Figure.SPINE].y + 0.07, ps.y)) * (1.0 - kc)
	var worst := -1.0
	var h := (p.y - low) / (high - low)
	if h > 0.0 and h < 1.0:
		var l := sqrt(p.x * p.x + p.z * p.z)
		if l < 0.45:
			worst = _at(h, atan2(p.z, p.x) / TAU) + r - l
			way = f.rot[Figure.CHEST if kc > 0.5 else Figure.HIPS] * (Vector3(p.x, 0, p.z) / maxf(l, 0.001))
	for b: int in [Figure.R_THIGH, Figure.L_THIGH]:
		var a := f.pos[b]
		var d := f.pos[b + 1] - a
		var c := a + d * clampf((q - a).dot(d) / maxf(d.length_squared(), 0.001), 0.12, 1.0)
		var off := q - c
		var deep := THIGH + r - off.length()
		if deep > worst:
			worst = deep
			way = off.normalized()
	return worst
