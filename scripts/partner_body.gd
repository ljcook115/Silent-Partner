class_name PartnerBody
extends RefCounted
## Skin, eyes and fabric for the four partners, whose clothes were draped by a cloth simulation (tools/drape.py). Their
## colours are in wardrobe.gd with everybody else's.

## The painted grain of each fabric: [picture, metres one repeat covers, how strong].
const GRAIN := {Wardrobe.WOOL: ["wool", 0.020, 0.35], Wardrobe.COTTON: ["wool", 0.012, 0.25], Wardrobe.LEATHER: ["leather", 0.055, 0.60], Wardrobe.DENIM: ["wool", 0.024, 0.6]}
## Colours that suit these fabrics better than the ones in the wardrobe: slot -> tint.
const RETINT := {"player_red": {4: "7a1013"}, "player_suit": {4: "23242a", 5: "202127"}}


static func has(model: String) -> bool:
	return model.begins_with("player_")


static func dress(f: Figure) -> void:
	var d := Models.fetch(f.model)
	var look: Dictionary = Wardrobe.LOOKS[f.model]
	for i in d.slots.size():
		var m := _fabric(f.model, look, d, i)
		if m:
			f.body.set_surface_override_material(i, m)


static func _fabric(model: String, look: Dictionary, d: Dictionary, i: int) -> Material:
	var s: int = d.slots[i]
	if s == Models.SKIN:
		return _shade("skin", {"diff": Wardrobe.tex(look.skin), "norm": Wardrobe.tex("skin_n"), "pores": Wardrobe.tex("skin_pores"), "blotch": Wardrobe.tex("skin_blotch"),
			"tint": Color(look.tint), "hair": Color(look.hair.root), "shadow": look.get("shadow", 0.0), "mouth": d.mouth, "eye": d.eye})
	if s == Models.EYE:
		return _shade("eye", {"diff": Wardrobe.tex(look.eye), "eye": d.eye})
	if s == Models.LENS:
		var n := StandardMaterial3D.new()
		n.albedo_color = Color(Color(look.get("lens", "15171b")).darkened(0.35), 0.62)
		n.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		n.roughness = 0.35
		n.metallic_specular = 0.12
		n.cull_mode = BaseMaterial3D.CULL_DISABLED
		return n
	if not look.wear.has(s) or not GRAIN.has(look.wear[s][2]):
		return null
	var w: Array = look.wear[s]
	var g: Array = GRAIN[w[2]]
	var m := _shade("cloth", {"tint": Color(RETINT.get(model, {}).get(s, w[1])), "mean": d.means[i], "leather": w[2] == Wardrobe.LEATHER,
		"grain": Wardrobe.tex("grain_" + g[0]), "size": g[1], "grit": g[2], "blotch": Wardrobe.tex("skin_blotch"), "textured": w[0] != ""})
	if w[0] != "":
		m.set_shader_parameter("diff", Wardrobe.tex(w[0]))
		m.set_shader_parameter("depth", w[3])
		if w[3] > 0.0:
			m.set_shader_parameter("norm", Wardrobe.tex(w[0] + "_n"))
	return m


static func _shade(what: String, look: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/partner_%s.gdshader" % what)
	for k: String in look:
		m.set_shader_parameter(k, look[k])
	return m


## Hide and a bare, damp muzzle to go under the coat on the Broker's mask.
static func under_fur(f: Figure) -> void:
	var h := Wardrobe.hide_now()
	var parts: PackedInt32Array = Models.fetch("mask_" + Wardrobe.mask().key).slots
	for i in parts.size():
		if parts[i] in [1, 4]:
			f.mask.set_surface_override_material(i, Models.plain(Color(h[1]).darkened(0.3), 0.95))
		elif parts[i] == 2:
			var m := StandardMaterial3D.new()
			m.albedo_color = Color(h[4]).darkened(0.35)
			m.metallic_specular = 0.45
			m.normal_enabled = true
			m.normal_texture = Wardrobe.tex("grain_leather")
			m.normal_scale = 0.55
			m.uv1_triplanar = true
			m.uv1_scale = Vector3.ONE * 9.0
			m.roughness_texture = Wardrobe.tex("skin_blotch")
			m.roughness = 0.75
			f.mask.set_surface_override_material(i, m)
