class_name NewLook
extends RefCounted
## The new look. Hair is made of strips with fine hairs over them (scripts/strip_hair.gd, grown by tools/Strips.cs) for
## everyone. The partners' new bodies, skin and clothes are still being tried out, and are built in lab/. F3 switches
## between all this and the old look, and anything whose files are missing keeps its old one.

const BODIES := "res://lab/out/models/"
## How each haircut is drawn. card: width of a strip in metres. slim: how much it narrows toward its tip. paint: which
## picture it wears. kids: how many fine hairs are drawn round each one that was grown, spread and frizz: how loosely.
## width: of a fine hair. stiff: how closely long hair keeps its style as it swings.
const CUTS := {
	"long": {"card": 0.021, "kids": 2, "width": 0.00016, "spread": 0.0021, "frizz": 0.0009},
	"slick": {"card": 0.014, "slim": 0.30, "kids": 2, "width": 0.00016, "spread": 0.0014, "frizz": 0.0003, "stray": 0.01, "gloss": 1.5},
	"curtain": {"card": 0.018, "kids": 2, "width": 0.00017, "spread": 0.0020, "frizz": 0.0008, "stiff": 1.3},
	"knot": {"card": 0.013, "slim": 0.25, "bow": 0.20, "kids": 2, "width": 0.00016, "spread": 0.0015, "frizz": 0.0005},
	"pony": {"card": 0.015, "slim": 0.25, "bow": 0.20, "kids": 2, "width": 0.00016, "spread": 0.0016, "frizz": 0.0006, "stiff": 0.8},
	"side": {"card": 0.016, "kids": 2, "width": 0.00017, "spread": 0.0018, "frizz": 0.0006},
	"quiff": {"card": 0.015, "kids": 2, "width": 0.00020, "spread": 0.0019, "frizz": 0.0008, "gloss": 0.8},
	"tousle": {"card": 0.015, "kids": 2, "width": 0.00019, "spread": 0.0020, "frizz": 0.0010, "gloss": 0.8},
	"mohawk": {"card": 0.015, "kids": 2, "width": 0.00020, "spread": 0.0019, "frizz": 0.0008, "gloss": 0.8},
	"mullet": {"card": 0.015, "kids": 2, "width": 0.00019, "spread": 0.0020, "frizz": 0.0009, "gloss": 0.8, "stiff": 1.4},
	"buzz": {"kids": 2, "width": 0.00020, "spread": 0.0014, "frizz": 0.0002, "stray": 0.0, "gloss": 0.6},
	"crop": {"card": 0.011, "kids": 2, "width": 0.00019, "spread": 0.0016, "frizz": 0.0006, "gloss": 0.8},
	"pomp": {"card": 0.018, "kids": 2, "width": 0.00018, "spread": 0.0019, "frizz": 0.0007},
	"coil": {"paint": "curl", "card": 0.012, "slim": 0.10, "kids": 2, "width": 0.00024, "spread": 0.0012, "frizz": 0.0005, "gloss": 0.35},
	"afro": {"paint": "curl", "card": 0.017, "slim": 0.0, "kids": 3, "width": 0.00022, "spread": 0.0022, "frizz": 0.0014, "gloss": 0.35},
	"fade": {"paint": "curl", "card": 0.011, "slim": 0.10, "kids": 2, "width": 0.00024, "spread": 0.0012, "frizz": 0.0005, "gloss": 0.35},
	"locs": {"paint": "rope", "rope": true, "card": 0.0092, "slim": 0.28, "kids": 1, "width": 0.00022, "spread": 0.0004, "frizz": 0.0006, "gloss": 0.35, "stiff": 1.2},
	"fur": {"fur": true, "kids": 2, "width": 0.00046, "spread": 0.0019, "frizz": 0.0005, "stray": 0.01, "gloss": 0.7},
}
const WORN := {"guard_a": "crop", "guard_b": "coil", "guard_c": "side", "guard_d": "pony", "guard_e": "tousle", "elite_a": "slick", "elite_b": "slick", "target_a": "pomp", "target_b": "side"}
## [at the roots, at the tips] where the old hair's colours don't suit the new.
const TINTS := {"player_suit": ["0a0705", "180e08"], "player_red": ["3a2208", "a06a22"], "player_coat": ["060504", "110d0a"]}
static var wanted := not OS.get_cmdline_user_args().has("old-looks")


## Whether this person has a new body.
static func on(model: String) -> bool:
	return wanted and model.begins_with("player_") and FileAccess.file_exists(BODIES + model + ".bin")


## Whether this person's haircut has a new version.
static func styled(model: String) -> bool:
	return wanted and FileAccess.file_exists("%s%s@%s.strips" % [StripHair.DIR, model, cut(model)])


static func cut(model: String) -> String:
	if model == "player_bull":
		return Wardrobe.mask().coat
	return Wardrobe.CUT.get(model, WORN.get(model, "none"))


static func body(model: String) -> Dictionary:
	if not on(model):
		return Models.fetch(model)
	var d := Models.fetch("../lab/out/models/" + model)
	if not d.has("mouth"):
		var h := Hair.fetch(model)
		d.mouth = h.mouth
		d.eye = h.eye
	return d


static func dress(f: Figure) -> void:
	load("res://lab/lab_body.gd").new().dress(f, f.model)


## Hide and muzzle to go under the bull's coat.
static func cover(f: Figure) -> void:
	load("res://lab/lab_body.gd").new().furry(f, f.model)


static func hair(model: String) -> Hair:
	var l: Dictionary = CUTS[cut(model)].duplicate()
	l.style = cut(model)
	var born: Dictionary = Wardrobe.LOOKS[model].hair
	l.root = Color(TINTS[model][0] if TINTS.has(model) else born.root)
	l.tip = Color(TINTS[model][1] if TINTS.has(model) else born.tip)
	l.beard_width = 0.00020 if model == "player_red" else 0.00026
	if l.has("fur"):
		var h: Array = Wardrobe.hide_now()
		l.root = Color(h[1]).darkened(0.25)
		l.tip = Color(h[1]).lerp(Color(h[2]), 0.45)
	elif Wardrobe.CUT.has(model):
		var dye: Array = Wardrobe.DYES[Wardrobe.DYE[model]]
		if not dye.is_empty():
			l.root = Color(dye[0])
			l.tip = Color(dye[1])
	return StripHair.new(model, l)


## The tinted scalp under a haircut: a mesh and its material. Nothing under the bull's mask.
static func scalp(model: String, h: StripHair) -> Array:
	if h.fur:
		return []
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/hair_scalp.gdshader")
	for k: String in ["root_color", "tip_color"]:
		m.set_shader_parameter(k, h.layers[0].mat.get_shader_parameter(k))
	m.set_shader_parameter("full", 0.0 if cut(model) in ["buzz", "mohawk", "fade", "crop", "quiff", "locs"] else 1.0)
	return [Models.fetch("hair/%s@%s" % [model, cut(model)]).mesh, m]


## For a surface that shouldn't be drawn.
static func nothing() -> ShaderMaterial:
	if not Models.mat_cache.has("nothing"):
		var m := ShaderMaterial.new()
		m.shader = Shader.new()
		m.shader.code = "shader_type spatial;\nvoid vertex() { VERTEX = vec3(0.0); }"
		Models.mat_cache.nothing = m
	return Models.mat_cache.nothing
