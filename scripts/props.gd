class_name Props
extends RefCounted
## Furniture and clutter modelled in Blender (tools/blender/furniture.py), loaded from models/props.bin.
## Every piece shares one material, so a whole room of it stays cheap to draw.

# finish: [colour, roughness, metal, glow, pattern]. Patterns are listed in shaders/prop.gdshader.
# Colours can be changed freely. After adding, removing or reordering names, run tools/make_props.ps1.
const FINISH := {
	"wood": ["5a3420", 0.34, 0.0, 0.0, 1],
	"walnut": ["3c2216", 0.30, 0.0, 0.0, 1],
	"pale": ["a08c72", 0.45, 0.0, 0.0, 1],
	"leather": ["4f1b16", 0.36, 0.0, 0.0, 2],
	"hide": ["1d1815", 0.34, 0.0, 0.0, 2],
	"velvet": ["5c1a33", 0.80, 0.0, 0.0, 3],
	"fabric": ["4b5058", 0.92, 0.0, 0.0, 3],
	"felt": ["3b5058", 0.95, 0.0, 0.0, 3],
	"mesh": ["202226", 0.80, 0.0, 0.0, 4],
	"dark": ["17191d", 0.50, 0.0, 0.0, 0],
	"rubber": ["0d0d0f", 0.85, 0.0, 0.0, 0],
	"graphite": ["30343a", 0.42, 0.2, 0.0, 0],
	"white": ["b9bcc0", 0.40, 0.0, 0.0, 0],
	"cream": ["b9ae98", 0.48, 0.0, 0.0, 0],
	"grey": ["7a7f86", 0.50, 0.1, 0.0, 0],
	"steel": ["8a9098", 0.28, 0.55, 0.0, 5],
	"chrome": ["c2c8cf", 0.12, 0.55, 0.0, 0],
	"brass": ["c49a50", 0.28, 0.55, 0.0, 0],
	"gold": ["e0ac38", 0.20, 0.60, 0.0, 0],
	"marble": ["131418", 0.10, 0.0, 0.0, 6],
	"stone": ["cbc6bc", 0.16, 0.0, 0.0, 6],
	"concrete": ["6d6a64", 0.85, 0.0, 0.0, 7],
	"card": ["8a6a44", 0.90, 0.0, 0.0, 8],
	"tape": ["b89a63", 0.30, 0.0, 0.0, 0],
	"paper": ["d8d4c8", 0.90, 0.0, 0.0, 9],
	"note": ["e6cd4a", 0.90, 0.0, 0.0, 0],
	"pink": ["d86a8c", 0.90, 0.0, 0.0, 0],
	"red": ["9c1f22", 0.42, 0.0, 0.0, 0],
	"orange": ["c8641e", 0.45, 0.0, 0.0, 0],
	"mustard": ["b98a2c", 0.45, 0.0, 0.0, 0],
	"green": ["1f5136", 0.42, 0.0, 0.0, 0],
	"teal": ["1f6468", 0.42, 0.0, 0.0, 0],
	"navy": ["22304e", 0.45, 0.0, 0.0, 0],
	"plum": ["4a2348", 0.45, 0.0, 0.0, 0],
	"glass": ["6c8288", 0.05, 0.1, 0.0, 0],
	"amberglass": ["8a4212", 0.06, 0.1, 0.0, 0],
	"greenglass": ["173c22", 0.06, 0.1, 0.0, 0],
	"coffee": ["24120a", 0.15, 0.0, 0.0, 0],
	"soil": ["1c130c", 1.0, 0.0, 0.0, 7],
	"leaf": ["2f6b34", 0.60, 0.0, 0.0, 0],
	"banana": ["d9b43a", 0.55, 0.0, 0.0, 0],
	"skin": ["b98d6e", 0.60, 0.0, 0.0, 0],
	"any": ["1f6468", 0.42, 0.0, 0.0, 0],
	"screen": ["5fb8c9", 0.30, 0.0, 1.5, 10],
	"ledg": ["35e08a", 0.40, 0.0, 3.0, 0],
	"ledb": ["3a7dff", 0.40, 0.0, 3.0, 0],
	"ledr": ["ff3a2c", 0.40, 0.0, 2.4, 0],
	"vend": ["ff6a48", 0.40, 0.0, 1.5, 0],
	"cold": ["9fd8ff", 0.40, 0.0, 1.3, 0],
	"amber": ["ffb45e", 0.40, 0.0, 2.2, 0],
	"shade": ["2c8a58", 0.25, 0.0, 0.5, 0],
	"ledc": ["00c2dc", 0.40, 0.0, 1.4, 0],
	"ledp": ["ff1f74", 0.40, 0.0, 1.7, 0],
}

static var meshes := {}
static var worn_ := {}
static var mat: ShaderMaterial


static func mesh(name: String) -> ArrayMesh:
	if meshes.is_empty():
		meshes = _read("res://models/props.bin", false)
	return meshes[name]


## What a character wears over their clothes, skinned to the same skeleton, or null. See tools/blender/trinkets.py.
static func worn(model: String) -> ArrayMesh:
	if worn_.is_empty():
		worn_ = _read("res://models/worn.bin", true)
	return worn_.get(model)


## A finish's place in the table, for pieces whose main colour is chosen when they are placed.
static func id(finish: String) -> int:
	return FINISH.keys().find(finish)


static func material() -> ShaderMaterial:
	if not mat:
		mat = ShaderMaterial.new()
		mat.shader = load("res://shaders/prop.gdshader")
		var tint := PackedColorArray()
		var look := PackedVector4Array()
		for f: Array in FINISH.values():
			tint.append(Color(f[0]))
			look.append(Vector4(f[1], f[2], f[3], f[4]))
		mat.set_shader_parameter("tint", tint)
		mat.set_shader_parameter("look", look)
		mat.set_shader_parameter("any_id", id("any"))
	return mat


static func _read(path: String, skinned: bool) -> Dictionary:
	var out := {}
	var f := FileAccess.open(path, FileAccess.READ)
	var head := f.get_32()
	var count := f.get_32()
	if f.get_buffer(head).get_string_from_utf8() != ",".join(FINISH.keys()):
		push_error("%s was built with different finishes. Run tools/make_props.ps1." % path)
	for i in count:
		var name := f.get_buffer(f.get_32()).get_string_from_utf8()
		var vc := f.get_32()
		var ic := f.get_32()
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = f.get_buffer(vc * 12).to_vector3_array()
		a[Mesh.ARRAY_NORMAL] = f.get_buffer(vc * 12).to_vector3_array()
		a[Mesh.ARRAY_TEX_UV] = f.get_buffer(vc * 8).to_vector2_array()
		a[Mesh.ARRAY_TEX_UV2] = f.get_buffer(vc * 8).to_vector2_array()
		a[Mesh.ARRAY_CUSTOM0] = f.get_buffer(vc * 4)
		a[Mesh.ARRAY_INDEX] = f.get_buffer(ic * 4).to_int32_array()
		if skinned:
			a[Mesh.ARRAY_BONES] = f.get_buffer(vc * 16).to_int32_array()
			a[Mesh.ARRAY_WEIGHTS] = f.get_buffer(vc * 16).to_float32_array()
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		m.surface_set_material(0, material())
		out[name] = m
	return out
