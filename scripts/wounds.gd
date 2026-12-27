class_name Wounds
extends RefCounted
## Bullet holes in people. The shot is traced through the pose they were in to the exact spot on their clothes or skin,
## and a small patch of that surface is copied, painted with a hole, and moved by the same bones as the rest of them.

const PATCH := 0.10               # metres round the hole
const MOST := 14                  # on one person
## Which bones each part of the body hangs from. The first of each is the one a shot at it is traced through.
const PARTS := {
	"head": [[Figure.HEAD, Figure.NECK]],
	"chest": [[Figure.CHEST, Figure.SPINE, Figure.R_CLAV, Figure.L_CLAV, Figure.HALF + 4, Figure.HALF + 5, Figure.TIE, Figure.TIE + 1, Figure.TIE + 2, Figure.TIE + 3]],
	"arm": [[Figure.R_ARM, Figure.HALF, Figure.HALF + 4], [Figure.R_FORE, Figure.R_TWIST, Figure.HALF], [Figure.L_ARM, Figure.HALF + 1, Figure.HALF + 5], [Figure.L_FORE, Figure.L_TWIST, Figure.HALF + 1]],
	"leg": [[Figure.R_THIGH, Figure.HALF + 2, Figure.HALF + 6], [Figure.R_SHIN, Figure.HALF + 2], [Figure.L_THIGH, Figure.HALF + 3, Figure.HALF + 7], [Figure.L_SHIN, Figure.HALF + 3]],
}
## Bones whose surface a hole at that part can lap over on to.
const NEAR := {
	"head": [Figure.HEAD, Figure.NECK], "chest": [Figure.CHEST, Figure.SPINE, Figure.HIPS, Figure.R_CLAV, Figure.L_CLAV, Figure.R_ARM, Figure.L_ARM, Figure.HALF + 4, Figure.HALF + 5, Figure.TIE, Figure.TIE + 1, Figure.TIE + 2, Figure.TIE + 3],
	"arm": [Figure.R_ARM, Figure.R_FORE, Figure.R_TWIST, Figure.L_ARM, Figure.L_FORE, Figure.L_TWIST, Figure.HALF, Figure.HALF + 1, Figure.HALF + 4, Figure.HALF + 5, Figure.R_CLAV, Figure.L_CLAV],
	"leg": [Figure.R_THIGH, Figure.R_SHIN, Figure.L_THIGH, Figure.L_SHIN, Figure.HIPS, Figure.HALF + 2, Figure.HALF + 3, Figure.HALF + 6, Figure.HALF + 7, Figure.TAIL],
}
const NEXT := {Figure.R_ARM: Figure.R_FORE, Figure.R_FORE: Figure.R_HAND, Figure.L_ARM: Figure.L_FORE, Figure.L_FORE: Figure.L_HAND,
	Figure.R_THIGH: Figure.R_SHIN, Figure.R_SHIN: Figure.R_FOOT, Figure.L_THIGH: Figure.L_SHIN, Figure.L_SHIN: Figure.L_FOOT}
static var cache := {}
static var waiting := {}
static var mat: ShaderMaterial


## A body's triangles sorted by the bone that moves them most, worked out once for each model.
static func sorted(mesh: ArrayMesh) -> Dictionary:
	var key := mesh.get_instance_id()
	if not cache.has(key):
		cache[key] = _sort(_read(mesh))
	return cache[key]


## Does that ahead of time, off to one side, so the first shot at somebody doesn't stutter.
static func prepare(mesh: ArrayMesh) -> void:
	var key := mesh.get_instance_id()
	if cache.has(key) or waiting.has(key):
		return
	var parts := _read(mesh)
	waiting[key] = WorkerThreadPool.add_task(func() -> void:
		var d := _sort(parts)
		(func() -> void:
			cache[key] = d
			WorkerThreadPool.wait_for_task_completion(waiting[key])
			waiting.erase(key)).call_deferred())


static func _read(mesh: ArrayMesh) -> Array:
	var parts := []
	for s in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(s)
		parts.append({"v": arr[Mesh.ARRAY_VERTEX], "n": arr[Mesh.ARRAY_NORMAL], "b": arr[Mesh.ARRAY_BONES], "w": arr[Mesh.ARRAY_WEIGHTS], "ix": arr[Mesh.ARRAY_INDEX]})
	return parts


static func _sort(parts: Array) -> Dictionary:
	var by := {}
	for s in parts.size():
		var b: PackedInt32Array = parts[s].b
		var w: PackedFloat32Array = parts[s].w
		var ix: PackedInt32Array = parts[s].ix
		var main := PackedInt32Array()
		main.resize(b.size() / 4)
		for i in main.size():
			var k := i * 4
			var top := k
			for n in range(k + 1, k + 4):
				if w[n] > w[top]:
					top = n
			main[i] = b[top]
		for t in range(0, ix.size(), 3):
			var bone := main[ix[t]]
			if not by.has(bone):
				by[bone] = {}
			if not by[bone].has(s):
				by[bone][s] = PackedInt32Array()
			by[bone][s].append(t)
	return {"parts": parts, "by": by}


## Shoots somebody. `at` is where the bullet crossed them on the floor plan, `dir` which way it was going, and `size` 1
## for a pistol round. Returns where it went in, in the world, or the middle of that part of them if it only grazed.
static func shoot(f: Figure, part: String, at: Vector2, dir: Vector2, size := 1.0, out := false, stray := 0.0) -> Vector3:
	var here := f.global_position
	var way := Vector3(dir.x, 0, dir.y).normalized()
	var across := Vector3(-way.z, 0, way.x)
	var groups: Array = PARTS.get(part, PARTS.chest)
	var bones: Array = groups[0]
	var mid := Vector3.ZERO
	var least := 1e9
	for g: Array in groups:
		var b: int = g[0]
		var c: Vector3 = f.pos[b].lerp(f.pos[NEXT[b]], randf_range(0.35, 0.75)) if NEXT.has(b) else f.pos[b] + f.rot[b] * Vector3(0.0, randf_range(0.05, 0.13) if b == Figure.HEAD else randf_range(-0.08, 0.14), 0)
		var d := Vector2(here.x + c.x, here.z + c.z).distance_to(at) + (randf() * 0.05 if groups.size() > 1 else 0.0)
		if d < least:
			least = d
			mid = c
			bones = g
	if groups.size() == 1:
		var wide := 0.055 if part == "head" else 0.12
		mid += across * clampf((Vector3(at.x, 0, at.y) - here).dot(across), -wide, wide)
	mid += across * randf_range(-stray, stray) + Vector3.UP * randf_range(-stray, stray)
	var hit := _trace(f, bones, mid - way * 0.7, way)
	if hit.is_empty():
		return here + mid
	var lap: Array = NEAR.get(part, NEAR.chest)
	if part == "head":
		size *= 0.8
	_patch(f, lap, hit.first, size, false)
	if out:
		_patch(f, lap, hit.last, size * 1.7, true)
	return here + hit.first.world


## The first and last surfaces a line crosses: {tri, at (as modelled), world}.
static func _trace(f: Figure, bones: Array, from: Vector3, way: Vector3) -> Dictionary:
	var b: int = bones[0]
	var turn := f.rot[b].transposed()
	var o: Vector3 = f.joints[b] + turn * (from - f.pos[b])
	var d: Vector3 = (turn * way).normalized()
	var body := sorted(f.body.mesh as ArrayMesh)
	var near := 9.0
	var far := -9.0
	var first := {}
	var last := {}
	for bone: int in bones:
		var by: Dictionary = body.by.get(bone, {})
		for s: int in by:
			var v: PackedVector3Array = body.parts[s].v
			var ix: PackedInt32Array = body.parts[s].ix
			var tris: PackedInt32Array = by[s]
			for t in tris:
				var q := v[ix[t]] - o
				if (q - d * q.dot(d)).length_squared() > 0.0036:
					continue                     # nowhere near the line
				var p: Variant = Geometry3D.ray_intersects_triangle(o, d, v[ix[t]], v[ix[t + 1]], v[ix[t + 2]])
				if p == null:
					continue
				var k: float = (p - o).dot(d)
				if k < near:
					near = k
					first = {"s": s, "t": t, "at": p}
				if k > far:
					far = k
					last = {"s": s, "t": t, "at": p}
	if first.is_empty():
		return {}
	for h: Dictionary in [first, last]:
		h.world = f.pos[b] + f.rot[b] * (h.at - f.joints[b])
	return {"first": first, "last": last}


static func _patch(f: Figure, bones: Array, hit: Dictionary, size: float, out: bool) -> void:
	var body := sorted(f.body.mesh as ArrayMesh)
	var s: int = hit.s
	var part: Dictionary = body.parts[s]
	var b: PackedInt32Array = part.b
	var w: PackedFloat32Array = part.w
	var v: PackedVector3Array = part.v
	var ns: PackedVector3Array = part.n
	var ix: PackedInt32Array = part.ix
	var t0: int = hit.t
	var mid: Vector3 = hit.at
	var n: Vector3 = (ns[ix[t0]] + ns[ix[t0 + 1]] + ns[ix[t0 + 2]]).normalized()
	var up := (Vector3.UP - n * n.y).normalized() if absf(n.y) < 0.95 else Vector3.RIGHT
	var side := up.cross(n)
	var at := PackedVector3Array()
	var nor := PackedVector3Array()
	var uv := PackedVector2Array()
	var bs := PackedInt32Array()
	var ws := PackedFloat32Array()
	var reach := PATCH * PATCH
	for bone: int in bones:
		var tris: PackedInt32Array = body.by.get(bone, {}).get(s, PackedInt32Array())
		for t in tris:
			var i0 := ix[t]
			if v[i0].distance_squared_to(mid) > reach or ns[i0].dot(n) < 0.0:
				continue
			for k in 3:
				var i := ix[t + k]
				var o := v[i] - mid
				at.append(v[i])
				nor.append(ns[i])
				uv.append(Vector2(o.dot(side), o.dot(up)))
				for q in range(i * 4, i * 4 + 4):
					bs.append(b[q])
					ws.append(w[q])
	if at.is_empty():
		return
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = at
	arr[Mesh.ARRAY_NORMAL] = nor
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_BONES] = bs
	arr[Mesh.ARRAY_WEIGHTS] = ws
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	if not mat:
		mat = ShaderMaterial.new()
		mat.shader = load("res://shaders/wound.gdshader")
	var node := MeshInstance3D.new()
	node.mesh = m
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	node.custom_aabb = f.body.custom_aabb
	f.skel.add_child(node)
	node.skin = f.body.skin
	node.skeleton = NodePath("..")
	node.set_instance_shader_parameter("seed", randf())
	node.set_instance_shader_parameter("bore", 0.0085 * size)
	node.set_instance_shader_parameter("spread", randf_range(0.034, 0.052) * minf(size, 1.5) * (1.2 if out else 1.0))
	node.set_instance_shader_parameter("soak", 0.0)
	node.set_instance_shader_parameter("cloth", 0.0 if f.skinned(s) else 1.0)
	node.create_tween().tween_method(func(k: float) -> void: node.set_instance_shader_parameter("soak", k), 0.0, 1.0, randf_range(3.0, 6.0)).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	f.holes.append(node)
	while f.holes.size() > MOST:
		f.holes.pop_front().queue_free()
