class_name Haircuts
extends RefCounted
## Hair for everyone: strips with fine hairs over them (scripts/strip_hair.gd, grown by tools/Strips.cs), and the scalp
## that shows between them.

## How each haircut is drawn. card: width of a strip in metres. slim: how much it narrows toward its tip. paint: which
## picture it wears. kids: how many fine hairs are drawn round each one that was grown, spread and frizz: how loosely.
## width: of a fine hair. stiff: how closely long hair keeps its style as it swings.
const CUTS := {
	"slick": {"card": 0.014, "slim": 0.30, "kids": 2, "width": 0.00016, "spread": 0.0014, "frizz": 0.0003, "stray": 0.01, "gloss": 1.5},
	"knot": {"card": 0.013, "slim": 0.25, "bow": 0.20, "kids": 2, "width": 0.00016, "spread": 0.0015, "frizz": 0.0005},
	"pony": {"card": 0.015, "slim": 0.25, "bow": 0.20, "kids": 2, "width": 0.00016, "spread": 0.0016, "frizz": 0.0006, "stiff": 0.8},
	"side": {"card": 0.016, "kids": 2, "width": 0.00017, "spread": 0.0018, "frizz": 0.0006},
	"tousle": {"card": 0.015, "kids": 2, "width": 0.00019, "spread": 0.0020, "frizz": 0.0010, "gloss": 0.8},
	"mohawk": {"card": 0.015, "kids": 2, "width": 0.00020, "spread": 0.0019, "frizz": 0.0008, "gloss": 0.8},
	"crop": {"card": 0.011, "kids": 2, "width": 0.00019, "spread": 0.0016, "frizz": 0.0006, "gloss": 0.8},
	"pomp": {"card": 0.018, "kids": 2, "width": 0.00018, "spread": 0.0019, "frizz": 0.0007},
	"coil": {"paint": "curl", "card": 0.012, "slim": 0.10, "kids": 2, "width": 0.00024, "spread": 0.0012, "frizz": 0.0005, "gloss": 0.35},
	"fade": {"paint": "curl", "card": 0.011, "slim": 0.10, "kids": 2, "width": 0.00024, "spread": 0.0012, "frizz": 0.0005, "gloss": 0.35},
	"fur": {"fur": true, "kids": 2, "width": 0.00046, "spread": 0.0019, "frizz": 0.0005, "stray": 0.01, "gloss": 0.7},
}
const WORN := {"guard_a": "crop", "guard_b": "coil", "guard_c": "side", "guard_d": "pony", "guard_e": "tousle", "elite_a": "slick", "elite_b": "slick", "target_a": "pomp", "target_b": "side"}
## [at the roots, at the tips] where the colours in the wardrobe don't suit this kind of hair.
const TINTS := {"player_suit": ["0a0705", "180e08"], "player_red": ["3a2208", "a06a22"], "player_coat": ["060504", "110d0a"]}


## Whether there is hair to draw. Heavies keep their helmets on.
static func styled(model: String) -> bool:
	return FileAccess.file_exists("%s%s@%s.strips" % [StripHair.DIR, model, cut(model)])


static func cut(model: String) -> String:
	if model == "player_bull":
		return Wardrobe.mask().coat
	return Wardrobe.CUT.get(model, WORN.get(model, "none"))


static func hair(model: String) -> StripHair:
	if not styled(model):
		return StripHair.new("", {})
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


## The tinted scalp under a haircut: a mesh and its material. Nothing under a mask or a helmet.
static func scalp(model: String, h: StripHair) -> Array:
	if h.fur or h.info.is_empty():
		return []
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/hair_scalp.gdshader")
	for k: String in ["root_color", "tip_color"]:
		m.set_shader_parameter(k, h.layers[0].mat.get_shader_parameter(k))
	m.set_shader_parameter("full", 0.0 if cut(model) in ["mohawk", "fade", "crop"] else 1.0)
	return [Models.fetch("hair/%s@%s" % [model, cut(model)]).mesh, m]
