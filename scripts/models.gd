class_name Models
extends RefCounted
## Loads the people built by tools/Human.cs and the guns from tools/Sculpt.cs.

const SKIN := 0
const HAIR := 1                   # the solid layer under the strands
const SHIRT := 2
const TIE := 3
const JACKET := 4
const TROUSER := 5
const SHOE := 6
const GEAR := 7
const METAL := 8
const EYE := 9
const BROW := 10
const LENS := 11
const FRAME := 12
const PLATE := 13
const LASH := 14
const BUTTON := 15

# gun -> part -> [kind, colour, roughness, metal, colour where worn, wear]. Kinds are in shaders/gun.gdshader.
# Parts: 0 steel, 1 polymer, 2 wood, 3 bright metal, 4 frame or magazine, 5 sight dots, 6 suppressor, 7 slide flats, 8 levers, 9 red mark
const FINISH := {
	"beretta": {0: [0, "1d1e22", 0.24, 0.72, "8d9097", 0.5], 1: [1, "151517", 0.52, 0.0, "3e3e42", 0.5], 3: [0, "85888e", 0.30, 0.85, "c0c4ca", 0.4],
		7: [0, "4a4c51", 0.34, 0.78, "a8abb1", 0.5], 8: [0, "6c6f75", 0.32, 0.80, "b4b7bd", 0.5], 9: [3, "c01818", 0.4, 0.0, "c01818", 0.0],
		4: [0, "3a3c41", 0.46, 0.62, "94979d", 0.45], 5: [3, "e8e8e0", 0.5, 0.0, "e8e8e0", 0.0], 6: [0, "121316", 0.52, 0.5, "5d6068", 0.35]},
	"1911": {0: [0, "c3c7cd", 0.22, 0.50, "eef0f2", 0.5], 2: [2, "6a2f14", 0.34, 0.0, "a8683a", 0.5], 3: [0, "d8b56a", 0.22, 0.85, "f2dda4", 0.4],
		4: [0, "aab0b7", 0.30, 0.50, "e6e9ec", 0.5], 5: [3, "d23020", 0.4, 0.0, "d23020", 0.0], 6: [0, "a4a9b0", 0.27, 0.50, "d5d9de", 0.45]},
	"tec9": {0: [0, "202227", 0.44, 0.7, "8a8e96", 0.8], 1: [1, "17181a", 0.66, 0.0, "4a4a4c", 0.7], 3: [0, "8b9098", 0.28, 0.9, "c8ccd2", 0.5],
		4: [0, "2a2c31", 0.40, 0.75, "9a9ea6", 0.8], 6: [0, "24262b", 0.48, 0.6, "8a8e96", 0.6]},
	"bat": {1: [1, "17181b", 0.72, 0.0, "3a3a3e", 0.4], 2: [4, "b98a52", 0.34, 0.0, "e2bd86", 0.5], 4: [3, "8a1420", 0.4, 0.0, "8a1420", 0.0]},
	"att": {0: [0, "1a1b1f", 0.42, 0.6, "80848c", 0.5], 3: [0, "9aa0a8", 0.28, 0.75, "d8dce2", 0.5], 4: [0, "222428", 0.45, 0.6, "8d9097", 0.6], 9: [3, "e01828", 0.25, 0.0, "e01828", 0.0]},
	"bull": {0: [3, "050505", 0.08, 0.0, "050505", 0.0], 1: [1, "4a2b1b", 0.62, 0.0, "7a4a30", 0.8], 2: [1, "8f6a58", 0.44, 0.0, "b8917c", 0.7], 3: [5, "cfc2a4", 0.34, 0.0, "f0e6cc", 0.7], 4: [1, "3b2116", 0.70, 0.0, "6a4029", 0.6], 8: [0, "c9a24e", 0.22, 0.7, "f0d890", 0.5]},
	"guard": {0: [0, "2a2d33", 0.36, 0.7, "80848c", 0.5], 1: [1, "17181b", 0.6, 0.0, "3a3a3e", 0.5], 2: [2, "5a3218", 0.42, 0.0, "94603a", 0.5], 3: [0, "9aa0a8", 0.25, 0.9, "d0d4da", 0.4],
		4: [0, "b98d3e", 0.28, 0.60, "f2d694", 0.5], 5: [1, "4a2a1a", 0.55, 0.0, "80543a", 0.6], 9: [3, "9c1c1c", 0.5, 0.0, "9c1c1c", 0.0],
		6: [1, "3a4a32", 0.58, 0.0, "66785a", 0.6], 7: [3, "6a3c14", 0.12, 0.0, "6a3c14", 0.0], 8: [0, "8d939b", 0.30, 0.65, "d0d5db", 0.5],
		10: [1, "8a3f16", 0.30, 0.0, "c47a3c", 0.6], 11: [1, "a08443", 0.62, 0.0, "cdb478", 0.5], 12: [3, "d8d6cc", 0.6, 0.0, "d8d6cc", 0.0], 13: [3, "1f6a70", 0.45, 0.0, "1f6a70", 0.0]},
}
## What the guards' guns have of their own: the finish of some parts, in place of FINISH.guard.
const COAT := {
	"mp5": {0: [0, "24262b", 0.42, 0.55, "767a82", 0.5]},
	"uzi": {0: [0, "3b3f3e", 0.55, 0.45, "8f9592", 0.8], 2: [2, "6b3517", 0.36, 0.0, "a8683a", 0.5]},
	"p90": {0: [0, "1f2125", 0.50, 0.40, "6c7078", 0.4], 1: [1, "202326", 0.62, 0.0, "474b50", 0.5], 7: [3, "8a4a12", 0.10, 0.0, "8a4a12", 0.0]},
	"m4": {0: [0, "2b2d30", 0.52, 0.45, "8b8f96", 0.6]},
	"ak": {0: [0, "33353a", 0.34, 0.70, "a9aeb6", 1.0], 2: [2, "7a3a16", 0.30, 0.0, "b9743c", 0.7]},
	"aug": {0: [0, "26282b", 0.45, 0.50, "7c8088", 0.5]},
	"sawn": {0: [0, "3a3128", 0.32, 0.70, "a08c74", 0.8], 2: [2, "5c2a12", 0.24, 0.0, "a5622f", 0.6], 8: [0, "a3a39c", 0.28, 0.65, "e2e0d6", 0.6]},
	"spas": {0: [0, "26282c", 0.60, 0.40, "85898f", 0.7], 8: [0, "6f747b", 0.38, 0.65, "b8bdc4", 0.6]},
	"striker": {0: [0, "2d2f33", 0.48, 0.50, "888c93", 0.7]},
}

static var cache := {}
static var mat_cache := {}

## {mesh: ArrayMesh, slots: PackedInt32Array, means: PackedFloat32Array, joints: PackedVector3Array}
static func fetch(name: String) -> Dictionary:
	if cache.has(name):
		return cache[name]
	var f := FileAccess.open("res://models/%s.bin" % name, FileAccess.READ)
	var surfaces := f.get_32()
	var person := surfaces == 0xFFFFFFFE     # people carry tangents and texture brightness
	if person:
		surfaces = f.get_32()
	var joint_count := f.get_32()
	var joints := PackedVector3Array()
	for i in joint_count:
		joints.append(Vector3(f.get_float(), f.get_float(), f.get_float()))
	var mesh := ArrayMesh.new()
	var slots := PackedInt32Array()
	var means := PackedFloat32Array()
	for s in surfaces:
		slots.append(f.get_32())
		if person:
			means.append(f.get_float())
		var vc := f.get_32()
		var ic := f.get_32()
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = f.get_buffer(vc * 12).to_vector3_array()
		arr[Mesh.ARRAY_NORMAL] = f.get_buffer(vc * 12).to_vector3_array()
		if person:
			arr[Mesh.ARRAY_TANGENT] = f.get_buffer(vc * 16).to_float32_array()
		arr[Mesh.ARRAY_TEX_UV] = f.get_buffer(vc * 8).to_vector2_array()
		arr[Mesh.ARRAY_TEX_UV2] = f.get_buffer(vc * 8).to_vector2_array()
		if person:
			arr[Mesh.ARRAY_COLOR] = f.get_buffer(vc * 16).to_color_array()
		if joint_count:
			arr[Mesh.ARRAY_BONES] = f.get_buffer(vc * 16).to_int32_array()
			arr[Mesh.ARRAY_WEIGHTS] = f.get_buffer(vc * 16).to_float32_array()
		arr[Mesh.ARRAY_INDEX] = f.get_buffer(ic * 4).to_int32_array()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	cache[name] = {"mesh": mesh, "slots": slots, "means": means, "joints": joints}
	if person:
		var h := Hair.fetch(name)
		if h.has("mouth"):
			cache[name].mouth = h.mouth
			cache[name].eye = h.eye
	return cache[name]


static func plain(c: Color, rough := 0.7, metal := 0.0, glow := 0.0) -> StandardMaterial3D:
	var key := "%s %s %s %s" % [c.to_html(), rough, metal, glow]
	if not mat_cache.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = rough
		m.metallic = metal
		if glow > 0.0:
			m.emission_enabled = true
			m.emission = c
			m.emission_energy_multiplier = glow
		mat_cache[key] = m
	return mat_cache[key]


static func cloth(c: Color, stripe := 0.0, rough := 0.78, sheen := 0.35) -> ShaderMaterial:
	var key := "cloth %s %s %s" % [c.to_html(), stripe, rough]
	if not mat_cache.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/cloth.gdshader")
		m.set_shader_parameter("color", c)
		m.set_shader_parameter("stripe", stripe)
		m.set_shader_parameter("rough", rough)
		m.set_shader_parameter("sheen", sheen)
		mat_cache[key] = m
	return mat_cache[key]


## Procedural building material. See shaders/surface.gdshader for the modes.
static func surface(mode: int, c: Color, rough := 0.6, metal := 0.0, local := false) -> ShaderMaterial:
	var key := "surface %d %s %s %s %s" % [mode, c.to_html(), rough, metal, local]
	if not mat_cache.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/surface.gdshader")
		m.set_shader_parameter("mode", mode)
		m.set_shader_parameter("tint", c)
		m.set_shader_parameter("rough", rough)
		m.set_shader_parameter("metal", metal)
		m.set_shader_parameter("local", local)
		mat_cache[key] = m
	return mat_cache[key]


static func skin(c: Color, hair: Color, stubble := 0.35, eye := false) -> ShaderMaterial:
	var key := "skin %s %s %s %s" % [c.to_html(), hair.to_html(), stubble, eye]
	if not mat_cache.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/skin.gdshader")
		m.set_shader_parameter("color", c)
		m.set_shader_parameter("hair", hair)
		m.set_shader_parameter("stubble", stubble)
		m.set_shader_parameter("eye", eye)
		mat_cache[key] = m
	return mat_cache[key]


## The light version of a model for when the camera is overhead, if there is one.
static func far(name: String) -> ArrayMesh:
	return fetch(name + "_far" if FileAccess.file_exists("res://models/%s_far.bin" % name) else name).mesh


## `paint` replaces the finish of some parts, as in FINISH.
static func gun(kind: String, set_ := "gun_", paint := {}) -> MeshInstance3D:
	var d := fetch(set_ + kind)
	var n := MeshInstance3D.new()
	n.mesh = d.mesh
	var parts: Dictionary = FINISH.get(kind if set_ != "att_" else "att", FINISH.guard)
	var coat: Dictionary = COAT.get(kind, {}) if set_ == "gun_" else {}
	for i in d.slots.size():
		var f: Array = paint.get(d.slots[i], coat.get(d.slots[i], parts[d.slots[i]]))
		var key := "gun %s" % [f]
		if not mat_cache.has(key):
			var m := ShaderMaterial.new()
			m.shader = load("res://shaders/gun.gdshader")
			m.set_shader_parameter("kind", f[0])
			m.set_shader_parameter("tint", Color(f[1]))
			m.set_shader_parameter("rough", f[2])
			m.set_shader_parameter("metal", f[3])
			m.set_shader_parameter("worn", Color(f[4]))
			m.set_shader_parameter("wear", f[5])
			mat_cache[key] = m
		n.set_surface_override_material(i, mat_cache[key])
	return n