extends RefCounted
## Dresses a character in the trial body: simulated clothes, new skin, eyes and fabric. Used by shoot.gd.

const GRAIN := {Wardrobe.WOOL: ["wool", 0.020, 0.35], Wardrobe.COTTON: ["wool", 0.012, 0.25], Wardrobe.LEATHER: ["leather", 0.055, 0.60], Wardrobe.DENIM: ["wool", 0.024, 0.6]}
## Changes of colour that go with the new materials: slot -> tint.
const RETINT := {"player_red": {4: "7a1013"}, "player_suit": {4: "23242a", 5: "202127"}}
static var pics := {}


static func pic(name: String) -> Texture2D:
	if not pics.has(name):
		var i := Image.load_from_file("res://lab/out/%s.png" % name)
		i.generate_mipmaps()
		pics[name] = ImageTexture.create_from_image(i)
	return pics[name]


func dress(f: Figure, model: String) -> void:
	var d := NewLook.body(model)
	var look: Dictionary = Wardrobe.LOOKS[model]
	for i in d.slots.size():
		var s: int = d.slots[i]
		var m := ShaderMaterial.new()
		if s == Models.SKIN:
			m.shader = load("res://lab/flesh.gdshader")
			m.set_shader_parameter("diff", Wardrobe.tex(look.skin))
			m.set_shader_parameter("norm", Wardrobe.tex("skin_n"))
			m.set_shader_parameter("pores", pic("pores"))
			m.set_shader_parameter("blotch", pic("blotch"))
			m.set_shader_parameter("tint", Color(look.tint))
			m.set_shader_parameter("hair", Color(look.hair.root))
			m.set_shader_parameter("shadow", look.get("shadow", 0.0))
			m.set_shader_parameter("mouth", d.mouth)
			m.set_shader_parameter("eye", d.eye)
		elif s == Models.EYE:
			m.shader = load("res://lab/eye.gdshader")
			m.set_shader_parameter("diff", Wardrobe.tex(look.eye))
			m.set_shader_parameter("eye", d.eye)
		elif s == Models.LENS:
			var n := StandardMaterial3D.new()
			n.albedo_color = Color(Color(look.get("lens", "15171b")).darkened(0.35), 0.62)
			n.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			n.roughness = 0.35
			n.metallic_specular = 0.12
			n.cull_mode = BaseMaterial3D.CULL_DISABLED
			f.body.set_surface_override_material(i, n)
			continue
		elif look.wear.has(s) and GRAIN.has(look.wear[s][2]):
			var w: Array = look.wear[s]
			var g: Array = GRAIN[w[2]]
			m.shader = load("res://lab/garment.gdshader")
			m.set_shader_parameter("tint", Color(RETINT.get(model, {}).get(s, w[1])))
			m.set_shader_parameter("mean", d.means[i])
			m.set_shader_parameter("leather", w[2] == Wardrobe.LEATHER)
			m.set_shader_parameter("grain", pic(g[0]))
			m.set_shader_parameter("size", g[1])
			m.set_shader_parameter("grit", g[2])
			m.set_shader_parameter("blotch", pic("blotch"))
			m.set_shader_parameter("textured", w[0] != "")
			if w[0] != "":
				m.set_shader_parameter("diff", Wardrobe.tex(w[0]))
				m.set_shader_parameter("depth", w[3])
				if w[3] > 0.0:
					m.set_shader_parameter("norm", Wardrobe.tex(w[0] + "_n"))
		else:
			continue
		f.body.set_surface_override_material(i, m)


## Grows a coat on the mask, over a darker hide, and leaves the muzzle bare and damp.
func furry(f: Figure, model: String) -> void:
	var h: Array = Wardrobe.hide_now()
	var parts: PackedInt32Array = Models.fetch("mask_" + Wardrobe.mask().key).slots
	for i in parts.size():
		if parts[i] in [1, 4]:
			f.mask.set_surface_override_material(i, Models.plain(Color(h[1]).darkened(0.3), 0.95))
		elif parts[i] == 2:
			var m := StandardMaterial3D.new()
			m.albedo_color = Color(h[4]).darkened(0.35)
			m.roughness = 0.34
			m.metallic_specular = 0.45
			m.normal_enabled = true
			m.normal_texture = pic("leather")
			m.normal_scale = 0.55
			m.uv1_triplanar = true
			m.uv1_scale = Vector3.ONE * 9.0
			m.roughness_texture = pic("blotch")
			m.roughness = 0.75
			f.mask.set_surface_override_material(i, m)
