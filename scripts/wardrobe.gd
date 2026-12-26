class_name Wardrobe
extends RefCounted
## Colours and fabrics for every character model. Shapes, faces and hairstyles are in tools/Cast.cs.

const WOOL := 0
const LEATHER := 1
const COTTON := 2
const SILK := 3
const DENIM := 4
const PRINT := 5
const ARMOUR := 6
const VARSITY := 7

## The player's three looks, in the order the title screen offers them.
const PARTNERS := [
	{"model": "player_suit", "name": "The Widower", "line": "Black suit, black tie. Came back for one more.", "gun": "beretta", "arm": "Silenced Beretta 92"},
	{"model": "player_red", "name": "The Salesman", "line": "Red leather and a loud shirt. Never once discreet.", "gun": "1911", "arm": "Silenced nickel 1911"},
	{"model": "player_coat", "name": "The Collector", "line": "Armoured coat, chrome throat. Collects what is owed.", "gun": "tec9", "arm": "Silenced TEC-9"},
	{"model": "player_bull", "name": "The Broker", "line": "Rubber bull mask, varsity jacket. The market only goes up.", "gun": "bat", "arm": "Baseball bat"},
]

## The haircuts each of them can choose between (grown by tools/Groom.cs). The first is the usual one.
const CUTS := {
	"player_suit": ["long", "slick", "curtain", "knot", "pony", "side"],
	"player_red": ["quiff", "tousle", "mohawk", "mullet", "curtain", "buzz"],
	"player_coat": ["coil", "afro", "locs", "fade", "mohawk", "buzz"],
}
## live: simulated strand by strand. spread and frizz: how loosely strands stand round each guide hair.
const STYLES := {
	"long": {"name": "Swept back", "live": true, "stiff": 1.0, "gloss": 1.4},
	"slick": {"name": "Slicked", "gloss": 1.8, "frizz": 0.0005},
	"curtain": {"name": "Curtains", "live": true, "stiff": 1.3, "gloss": 1.3},
	"knot": {"name": "Top knot", "gloss": 1.4, "frizz": 0.0008},
	"pony": {"name": "Ponytail", "live": true, "stiff": 0.8, "gloss": 1.4},
	"side": {"name": "Side parting", "gloss": 1.2},
	"quiff": {"name": "Quiff", "gloss": 1.1, "spread": 0.0021, "frizz": 0.0008},
	"tousle": {"name": "Slept in it", "gloss": 0.9, "frizz": 0.0013},
	"mohawk": {"name": "Mohawk", "gloss": 0.9, "spread": 0.0020, "frizz": 0.0008},
	"mullet": {"name": "Mullet", "live": true, "stiff": 1.4, "gloss": 1.0},
	"buzz": {"name": "Buzz cut", "gloss": 0.6, "spread": 0.0016, "frizz": 0.0003},
	"coil": {"name": "Coils", "gloss": 0.8, "spread": 0.0030, "frizz": 0.0022},
	"afro": {"name": "Afro", "gloss": 0.7, "spread": 0.0036, "frizz": 0.0034},
	"locs": {"name": "Locs", "live": true, "stiff": 0.9, "gloss": 0.7, "spread": 0.0012, "frizz": 0.0006},
	"fade": {"name": "Skin fade", "gloss": 0.8, "spread": 0.0024, "frizz": 0.0016},
}
## [name, at the roots, at the tips, whether the beard matches]. The first keeps the colour they were born with.
const DYES := [["Natural", "", "", true], ["Ink", "060505", "120f10", true], ["Chestnut", "241208", "4a2812", true], ["Copper", "3c1407", "8a3812", true],
	["Straw", "5a3f1c", "a88347", true], ["Silver", "5c5b5a", "a3a29f", true], ["Bleach", "4a3a22", "e3d6b4", false], ["Oxblood", "24040a", "7a0f20", false], ["Cobalt", "06102c", "1a47a8", false]]
## The Broker's hair is under a mask, so he picks the mask's hide instead: [name, hide, where worn, forelock, muzzle].
const HIDES := [["Chestnut", "4a2b1b", "7a4a30", "3b2116", "8f6a58"], ["Black Angus", "141315", "3a383c", "0a0a0b", "4a4244"], ["Charolais", "cfc3ac", "efe6d2", "b8a888", "c89a88"],
	["Red Poll", "6e1c10", "a03a24", "52120a", "a87060"], ["Gilt", "a87c2c", "e8c670", "8a6220", "c9a24e"]]

## What the player has picked: model -> [haircut or 0, dye or hide]. Saved with the game.
static var picked := {}


static func pick(model: String) -> Array:
	return picked.get(model, [0, 0])


## How many choices there are of each: [haircuts, colours].
static func range_of(model: String) -> Array:
	return [CUTS[model].size(), DYES.size()] if CUTS.has(model) else [1, HIDES.size()]


static func names_of(model: String) -> Array:
	var p := pick(model)
	return [STYLES[CUTS[model][p[0]]].name, DYES[p[1]][0]] if CUTS.has(model) else ["", HIDES[p[1]][0]]


## Everything Hair needs to draw this person's hair.
static func haircut(model: String) -> Dictionary:
	var l: Dictionary = LOOKS[model].hair.duplicate()
	if CUTS.has(model):
		var p := pick(model)
		l.style = CUTS[model][p[0]]
		l.merge(STYLES[l.style], true)
		var dye: Array = DYES[p[1]]
		if dye[1] != "":
			if not dye[3]:
				l.beard_root = Color(l.root)
				l.beard_tip = Color(l.tip)
			l.root = dye[1]
			l.tip = dye[2]
	l.root = Color(l.root)
	l.tip = Color(l.tip)
	return l


## Parts of the bull mask to paint, for Models.gun.
static func hide(model: String) -> Dictionary:
	var h: Array = HIDES[pick(model)[1]]
	return {1: [1, h[1], 0.62 if h[0] != "Gilt" else 0.3, 0.0 if h[0] != "Gilt" else 0.6, h[2], 0.8], 4: [1, h[3], 0.70, 0.0, h[2], 0.6], 2: [1, h[4], 0.44, 0.0, h[2], 0.7]}


## Which gun a player model carries.
static func gun(model: String) -> String:
	for p in PARTNERS:
		if p.model == model:
			return p.gun
	return PARTNERS[0].gun


# wear: slot -> [texture, colour, fabric, normal strength, second colour]
const LOOKS := {
	"player_suit": {
		"skin": "skin_mid", "tint": "f0dccd", "eye": "eye_brown", "shadow": 0.85, "scalp": 0.95, "tie": true,
		"hair": {"root": "0e0906", "tip": "21150e"},
		"wear": {4: ["suit", "1f2025", WOOL, 1.0], 5: ["suit", "1a1b20", WOOL, 1.0], 2: ["suit", "131316", COTTON, 1.0], 3: ["", "191a21", SILK, 0.0], 6: ["shoes4", "1a100b", LEATHER, 0.0]},
	},
	"player_red": {
		"skin": "skin_light", "tint": "f0d8c6", "eye": "eye_blue", "shadow": 0.5, "scalp": 0.8,
		"hair": {"root": "3a240f", "tip": "8a5f2c"}, "lens": "c22a3a",
		"wear": {4: ["field", "8e0f12", LEATHER, 1.0], 5: ["field", "23272a", COTTON, 1.0], 2: ["field", "8d2a5e", PRINT, 1.0, "4a4f6a"], 6: ["shoes1", "20130c", LEATHER, 1.0]},
	},
	"player_coat": {
		"skin": "skin_mid", "tint": "a07c62", "eye": "eye_brown", "shadow": 0.75, "scalp": 0.9, "chrome": 1.0,
		"hair": {"root": "080706", "tip": "171210"},
		"wear": {4: ["field", "0e0f11", LEATHER, 1.0], 5: ["field", "101113", COTTON, 1.0], 2: ["", "77736b", COTTON, 0.0], 6: ["shoes3", "0c0c0e", LEATHER, 0.0], 13: ["", "111316", ARMOUR, 0.0]},
	},
	"player_bull": {
		"skin": "skin_light", "tint": "ecd2c0", "eye": "eye_brown", "shadow": 0.4, "scalp": 0.9, "mask": "bull",
		"hair": {"root": "120c08", "tip": "241810"},
		"wear": {4: ["field", "7d1420", VARSITY, 1.0, "c9bd9f"], 5: ["field", "25324a", DENIM, 1.0], 2: ["field", "d8d4ca", COTTON, 1.0], 6: ["shoes3", "d9d4c8", LEATHER, 0.0]},
	},
	"guard_a": {
		"skin": "skin_mid", "tint": "f2ddd0", "eye": "eye_grey", "shadow": 0.6, "scalp": 0.8, "hair": {"root": "21160d", "tip": "3a2919"},
		"wear": {4: ["suit", "4a525c", WOOL, 1.0], 5: ["suit", "434a53", WOOL, 1.0], 2: ["suit", "dcdcd8", COTTON, 1.0], 3: ["suit", "1a2130", SILK, 0.4], 6: ["shoes4", "120d0a", LEATHER, 0.0]},
	},
	"guard_b": {
		"skin": "skin_dark", "tint": "f4e6dc", "eye": "eye_brown", "shadow": 0.6, "scalp": 0.9, "hair": {"root": "070606", "tip": "141010", "gloss": 0.8, "spread": 0.0030, "frizz": 0.0022},
		"wear": {4: ["", "4f4a45", WOOL, 0.0], 5: ["", "48433f", WOOL, 0.0], 2: ["double", "d8d9d2", COTTON, 1.0], 3: ["double", "3a1218", SILK, 0.4], 6: ["shoes4", "120d0a", LEATHER, 0.0]},
	},
	"guard_c": {
		"skin": "skin_asian", "tint": "f0dccc", "eye": "eye_brown", "scalp": 0.8, "hair": {"root": "0a0807", "tip": "1c1512", "gloss": 1.3},
		"wear": {4: ["suit", "3f4a48", WOOL, 1.0], 5: ["suit", "394341", WOOL, 1.0], 2: ["suit", "dcdcd8", COTTON, 1.0], 3: ["suit", "12201c", SILK, 0.4], 6: ["shoes4", "120d0a", LEATHER, 0.0]},
	},
	"guard_d": {
		"skin": "skin_woman", "tint": "f4e2d8", "eye": "eye_green", "scalp": 0.8, "hair": {"root": "24120a", "tip": "3f2013", "live": true, "stiff": 0.8, "gloss": 1.3},
		"wear": {4: ["fem", "474c57", WOOL, 1.0], 5: ["fem", "40454f", WOOL, 1.0], 2: ["fem", "dcdcd8", COTTON, 1.0], 3: ["fem", "1a2130", SILK, 0.4], 6: ["shoes4", "120d0a", LEATHER, 0.0]},
	},
	"guard_e": {
		"skin": "skin_old", "tint": "f0dccf", "eye": "eye_blue", "shadow": 0.6, "scalp": 0.6, "hair": {"root": "4a443e", "tip": "7d766d"},
		"wear": {4: ["", "545a62", WOOL, 0.0], 5: ["", "4c5159", WOOL, 0.0], 2: ["double", "d8d9d2", COTTON, 1.0], 3: ["double", "1a2130", SILK, 0.4], 6: ["shoes4", "120d0a", LEATHER, 0.0]},
	},
	"heavy": {
		"skin": "skin_mid", "tint": "e0cbbd", "eye": "eye_grey", "hair": {"root": "000000", "tip": "000000"}, "lens": "07090c", "gear": "0e0f11",
		"wear": {4: ["field", "3d3a30", COTTON, 1.0], 5: ["field", "34322a", COTTON, 1.0], 2: ["field", "1c1c1a", COTTON, 0.0], 6: ["shoes3", "0e0d0c", LEATHER, 0.0], 7: ["", "1d2023", ARMOUR, 0.0], 13: ["", "2a2d30", ARMOUR, 0.0]},
	},
	"elite_a": {
		"skin": "skin_mid", "tint": "f4e0d4", "eye": "eye_grey", "shadow": 0.4, "scalp": 0.5, "hair": {"root": "5c5852", "tip": "7f7a71", "gloss": 1.1}, "gear": "0b0b0c",
		"wear": {4: ["suit", "5c0f1c", WOOL, 1.0], 5: ["suit", "14100f", WOOL, 1.0], 2: ["suit", "0f0f11", COTTON, 1.0], 3: ["suit", "b8924c", SILK, 0.4], 6: ["shoes4", "0a0808", LEATHER, 0.0], 7: ["", "0b0b0c", LEATHER, 0.0]},
	},
	"elite_b": {
		"skin": "skin_woman", "tint": "eed6c4", "eye": "eye_brown", "scalp": 0.9, "hair": {"root": "080606", "tip": "17100d", "gloss": 1.6}, "gear": "0b0b0c",
		"wear": {4: ["fem", "5c0f1c", WOOL, 1.0], 5: ["fem", "14100f", WOOL, 1.0], 2: ["fem", "0f0f11", COTTON, 1.0], 3: ["fem", "b8924c", SILK, 0.4], 6: ["shoes4", "0a0808", LEATHER, 0.0], 7: ["", "0b0b0c", LEATHER, 0.0]},
	},
	"target_a": {
		"skin": "skin_old", "tint": "f4dccf", "eye": "eye_blue", "shadow": 0.0, "scalp": 0.5, "hair": {"root": "8a857c", "tip": "b5afa5"}, "lens": "2a2f33",
		"wear": {4: ["", "7f7458", WOOL, 0.0], 5: ["", "786d52", WOOL, 0.0], 2: ["double", "33405a", COTTON, 1.0], 3: ["double", "b8924c", SILK, 0.4], 6: ["shoes1", "3a2012", LEATHER, 1.0]},
	},
	"target_b": {
		"skin": "skin_old", "tint": "efd8c8", "eye": "eye_brown", "shadow": 0.6, "scalp": 0.6, "hair": {"root": "49453f", "tip": "686259", "gloss": 1.0},
		"wear": {4: ["suit", "8c8066", WOOL, 1.0], 5: ["suit", "82765d", WOOL, 1.0], 2: ["suit", "2a3040", COTTON, 1.0], 3: ["suit", "b8924c", SILK, 0.4], 6: ["shoes1", "3a2012", LEATHER, 1.0]},
	},
}


static var dressed := {}


static func tex(name: String) -> Texture2D:
	return load("res://models/tex/%s.png" % name)


## Materials for each surface of a model, given what `Models.fetch` returned.
static func dress(model: String, d: Dictionary) -> Array:
	var key := "%s %s" % [model, pick(model)]
	if dressed.has(key):
		return dressed[key]
	var look: Dictionary = LOOKS[model]
	var cut := haircut(model)
	var hair := (cut.get("beard_tip", cut.tip) as Color).lerp(cut.get("beard_root", cut.root), 0.5)
	var out := []
	for i in d.slots.size():
		var s: int = d.slots[i]
		if look.wear.has(s):
			var w: Array = look.wear[s]
			out.append(garment(w[0], Color(w[1]), w[2], d.means[i], w[3], Color(w[4]) if w.size() > 4 else Color.GRAY))
			continue
		match s:
			Models.SKIN: out.append(_skin(look, hair, d))
			Models.HAIR: out.append(cap(cut))
			Models.EYE: out.append(_eye(look.eye))
			Models.BROW: out.append(_card(look.get("brow", "eyebrow001"), hair.darkened(0.25)))
			Models.LASH: out.append(_card("lash", Color("0a0706")))
			Models.LENS: out.append(_lens(Color(look.get("lens", "15171b"))))
			Models.FRAME: out.append(Models.plain(Color(look.get("frame", "c9a86a")), 0.25, 0.9))
			Models.BUTTON: out.append(Models.plain(Color("0b0b0c"), 0.35))
			Models.METAL: out.append(Models.plain(Color("8b8f96"), 0.28, 0.95))
			_: out.append(Models.plain(Color(look.get("gear", "16181b")), 0.6))
	dressed[key] = out
	return out


static func garment(t: String, tint: Color, fabric: int, mean: float, depth: float, tint2 := Color.GRAY) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/garment.gdshader")
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("tint2", tint2)
	m.set_shader_parameter("fabric", fabric)
	m.set_shader_parameter("mean", mean)
	m.set_shader_parameter("depth", depth)
	m.set_shader_parameter("textured", t != "")
	if t != "":
		m.set_shader_parameter("diff", tex(t))
		if depth > 0.0:
			m.set_shader_parameter("norm", tex(t + "_n"))
	return m


static func _skin(look: Dictionary, hair: Color, d: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/flesh.gdshader")
	m.set_shader_parameter("diff", tex(look.skin))
	m.set_shader_parameter("norm", tex("skin_n"))
	m.set_shader_parameter("tint", Color(look.tint))
	m.set_shader_parameter("hair", hair)
	m.set_shader_parameter("shadow", look.get("shadow", 0.0))
	m.set_shader_parameter("scalp", look.get("scalp", 0.0))
	m.set_shader_parameter("chrome", look.get("chrome", 0.0))
	if d.has("mouth"):
		m.set_shader_parameter("mouth", d.mouth)
		m.set_shader_parameter("crown", d.eye.y + 0.070)
	return m


static func cap(h: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/hair_cap.gdshader")
	m.set_shader_parameter("root_color", h.root)
	m.set_shader_parameter("tip_color", h.tip)
	return m


static func _eye(name: String) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex(name)
	m.albedo_color = Color(0.86, 0.84, 0.82)
	m.roughness = 0.06
	m.clearcoat_enabled = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.5
	return m


static func _card(name: String, c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex(name)
	m.albedo_color = c * 3.0
	m.albedo_color.a = 1.0
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.7
	return m


static func _lens(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(c, 0.78)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.04
	m.metallic = 0.25
	m.metallic_specular = 0.9
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m
