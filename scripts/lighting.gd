class_name Lighting
extends RefCounted
## Every lighting control in one place: its range, its default, and how it reaches the renderer.
## The F1 window (light_panel.gd) is drawn from SECTIONS, so adding a row here adds a control there.

const FILE := "user://lighting.cfg"

# Sliders: key, name, lowest, highest, step, default, tip
# Switches: key, name, default (bool), tip
# Choices: key, name, options, default index, tip
const SECTIONS := [
	["Room lamps", [
		["lamp_energy", "Brightness", 0.0, 4.0, 0.05, 1.0, "Strength of every ceiling lamp"],
		["lamp_range", "Reach", 0.4, 2.5, 0.05, 1.0, "How far each lamp carries"],
		["lamp_falloff", "Falloff", 0.2, 3.0, 0.05, 0.8, "Low spreads light evenly. High pools it under the lamp and leaves dark corners"],
		["lamp_warmth", "Warmth", -1.0, 1.0, 0.05, 0.0, "Left is cold and clinical, right is warm"],
		["lamp_height", "Height", 1.2, 2.35, 0.05, 2.15, "Lower lamps throw longer shadows"],
		["lamp_spec", "Shine on surfaces", 0.0, 1.0, 0.01, 0.02, "Bright reflections of the lamps on glossy floors"],
	]],
	["Lamp shadows", [
		["lamp_shadow", "Shadows", true, "Turns lamp shadows off to see what they add"],
		["lamp_size", "Softness", 0.0, 1.0, 0.01, 0.12, "Size of the lamp. Shadows stay sharp where things touch and soften further away, as in real life"],
		["lamp_blur", "Edge blur", 0.0, 4.0, 0.1, 1.4, "Blurs every shadow edge equally. Too much looks grainy"],
		["lamp_dark", "Darkness", 0.0, 1.0, 0.05, 1.0, "How black shadows are"],
		["lamp_bias", "Contact gap", 0.0, 0.3, 0.005, 0.1, "Lower joins shadows to feet and furniture. Too low causes stripes"],
		["shadow_filter", "Smoothness", ["Hard", "Very low", "Low", "Medium", "High", "Ultra"], 3, "Samples per shadow edge. Higher removes grain from soft shadows"],
		["shadow_res", "Resolution", ["2048", "4096", "8192", "16384"], 2, "Sharpness of all shadows together"],
	]],
	["Moonlight", [
		["moon_on", "Moonlight", true, "Light coming in from the city side"],
		["moon_energy", "Brightness", 0.0, 3.0, 0.02, 0.16, "Strength of the moonlight"],
		["moon_height", "Height in the sky", 10.0, 88.0, 1.0, 58.0, "Low gives long shadows across the floor"],
		["moon_turn", "Direction", 0.0, 360.0, 5.0, 35.0, "Which way the shadows fall"],
		["moon_soft", "Shadow softness", 0.0, 5.0, 0.1, 0.0, "Width of the moon. The real one is about half a degree"],
		["moon_dark", "Shadow darkness", 0.0, 1.0, 0.05, 1.0, "How black its shadows are"],
	]],
	["Fill light", [
		["fill_energy", "Fill brightness", 0.0, 4.0, 0.05, 1.35, "Light with no source. Low gives stronger contrast, high makes everything easy to see but flat"],
		["fill_warmth", "Fill warmth", -1.0, 1.0, 0.05, 0.0, "Colour of the shadows"],
		["halo_energy", "Light on the player", 0.0, 4.0, 0.05, 0.9, "A small lamp that follows you so you never vanish in dark rooms"],
		["halo_range", "Its reach", 1.0, 12.0, 0.25, 4.5, "How much floor around you it lights"],
		["unseen", "Darkness out of sight", 0.0, 1.0, 0.01, 0.86, "How dark places your character can't see are"],
	]],
	["Contact shading", [
		["ao_on", "Ambient occlusion", true, "Soft darkening in corners and where things touch"],
		["ao_intensity", "Strength", 0.0, 8.0, 0.1, 2.4, "How dark it gets"],
		["ao_radius", "Size", 0.1, 4.0, 0.05, 1.2, "Small hugs edges, large shades whole corners"],
		["ao_power", "Tightness", 0.3, 5.0, 0.1, 1.5, "Higher keeps it close to the contact point"],
		["ao_light", "In lamplight", 0.0, 1.0, 0.05, 0.0, "How much it also darkens surfaces lit by lamps"],
		["ao_quality", "Quality", ["Very low", "Low", "Medium", "High", "Ultra"], 2, "Also sets the quality of nearby bounce light"],
	]],
	["Bounced light", [
		["ssil_on", "Nearby bounce", false, "Lit surfaces tint what is next to them. Moderate cost"],
		["ssil_intensity", "Strength", 0.0, 6.0, 0.1, 1.0, "How much light bounces"],
		["ssil_radius", "Distance", 0.5, 16.0, 0.5, 5.0, "How far it travels"],
		["gi_on", "Full global illumination", false, "Light bounces around whole rooms and replaces the fill light. Heavy, and takes a second to settle"],
		["gi_energy", "Strength", 0.0, 4.0, 0.05, 1.0, "How bright the bounced light is"],
		["gi_bounce", "Extra bounces", 0.0, 1.0, 0.05, 0.5, "Higher fills rooms further from the lamp"],
	]],
	["Haze and beams", [
		["fog_on", "Haze", true, "Fine mist that catches the light"],
		["fog_density", "Thickness", 0.0, 0.1, 0.001, 0.006, "How much mist is in the air"],
		["fog_beams", "Lamp beams", 0.0, 6.0, 0.1, 0.6, "How strongly lamps light the haze"],
		["fog_forward", "Glow direction", -0.8, 0.9, 0.05, 0.2, "Right brightens haze between you and the lamp"],
		["fog_fill", "Haze in shadow", 0.0, 2.0, 0.05, 0.0, "How much fill light the haze picks up"],
	]],
	["Reflections", [
		["ssr_on", "Floor reflections", true, "Mirrors the room in glossy floors"],
		["ssr_steps", "Reach", 8.0, 256.0, 8.0, 48.0, "Longer reflections cost more"],
		["ssr_fade", "Fade", 0.1, 8.0, 0.1, 2.0, "How soon reflections fade with distance"],
		["ssr_depth", "Thickness", 0.02, 2.0, 0.02, 0.5, "Raise if reflections have holes, lower if they smear"],
	]],
	["Glow", [
		["glow_on", "Glow", true, "Bright things bleed light"],
		["glow_amount", "Strength", 0.0, 3.0, 0.05, 0.7, "How strong the glow is"],
		["glow_bloom", "Haze over everything", 0.0, 1.0, 0.01, 0.04, "Lets darker areas glow too"],
		["glow_cut", "Starts at", 0.2, 4.0, 0.05, 1.0, "How bright something must be to glow"],
		["led_glow", "Floor strips", 0.0, 4.0, 0.05, 1.0, "Brightness of the light strips"],
		["led_pulse", "Strips follow the beat", 0.0, 2.0, 0.05, 1.0, "How hard the strips pulse with the music"],
		["flash_energy", "Gun flash", 0.0, 5.0, 0.1, 1.0, "How much a shot lights the room"],
	]],
	["Blood", [
		["blood_shine", "Wetness", 0.0, 2.0, 0.05, 1.0, "How glossy fresh blood is"],
		["blood_pulse", "Follows the beat", 0.0, 2.0, 0.05, 1.0, "How hard reflections in blood throb with the music"],
	]],
	["Exposure and colour", [
		["tone", "Film look", ["Linear", "Reinhard", "Filmic", "ACES", "AgX"], 3, "How bright light is squeezed onto the screen. ACES is punchy, AgX keeps colour in highlights"],
		["exposure", "Exposure", 0.2, 4.0, 0.05, 1.15, "Overall brightness, like a camera"],
		["white", "White point", 1.0, 16.0, 0.25, 5.0, "How bright something must be to turn white. Has no effect in Linear"],
		["contrast", "Contrast", 0.5, 2.0, 0.01, 1.08, "Gap between dark and bright"],
		["saturation", "Saturation", 0.0, 2.0, 0.01, 1.08, "Strength of colour. 0 is black and white"],
		["eye_on", "Eye adaptation", false, "Exposure adjusts itself as you move between dark and bright rooms"],
		["eye_target", "Adapts toward", 0.02, 0.6, 0.01, 0.12, "How bright it tries to make the picture"],
	]],
]

# What each preset changes from the defaults.
const PRESETS := {
	"Original": {},
	"High fidelity": {
		"lamp_energy": 1.25, "lamp_falloff": 1.0, "lamp_size": 0.24, "lamp_blur": 1.0, "lamp_bias": 0.05, "lamp_spec": 0.04, "shadow_filter": 4,
		"moon_energy": 0.3, "moon_soft": 0.6, "fill_energy": 0.85, "ao_intensity": 2.8, "ao_radius": 0.9, "ao_light": 0.2,
		"ssil_on": true, "ssil_intensity": 1.8, "ssil_radius": 6.0, "ssr_steps": 96.0, "fog_density": 0.012, "fog_beams": 1.2,
	},
	"Noir": {
		"lamp_energy": 1.7, "lamp_falloff": 1.7, "lamp_size": 0.05, "lamp_blur": 0.8, "lamp_bias": 0.05, "shadow_filter": 4, "moon_energy": 0.7, "moon_height": 34.0,
		"fill_energy": 0.35, "ao_intensity": 3.4, "ao_light": 0.3, "fog_density": 0.02, "fog_beams": 1.8, "contrast": 1.22, "saturation": 0.22, "led_glow": 0.6,
	},
	"Neon": {
		"lamp_energy": 0.75, "lamp_warmth": -0.35, "lamp_size": 0.2, "shadow_filter": 4, "fill_energy": 0.7, "fill_warmth": -0.4, "moon_energy": 0.4, "ssil_on": true, "ssil_intensity": 3.0,
		"fog_density": 0.02, "fog_beams": 1.6, "glow_amount": 1.3, "glow_bloom": 0.08, "led_glow": 2.4, "led_pulse": 1.3, "blood_pulse": 1.4, "ssr_steps": 96.0, "saturation": 1.38,
	},
	"Fast": {
		"lamp_size": 0.0, "lamp_blur": 1.0, "shadow_filter": 2, "shadow_res": 1, "ao_quality": 1, "ssr_on": false, "fog_on": false,
	},
}

var v := {}                      # values in use
var base := {}                   # defaults
var comparing := false           # show defaults without losing changes
var env: Environment
var moon: DirectionalLight3D
var halo: OmniLight3D
var room: LevelView
var vision: Vision
var gore: Gore
var screen: Viewport
var lens := CameraAttributesPractical.new()
var set_quality := {}            # quality settings already sent, which are slow to change


func _init() -> void:
	for s: Array in SECTIONS:
		for r: Array in s[1]:
			base[r[0]] = r[3] if r[2] is Array else r[2] if r[2] is bool else r[5]
	v = base.duplicate()


func now(k: String) -> Variant:
	return base[k] if comparing else v[k]


func put(k: String, x: Variant) -> void:
	v[k] = x
	apply(k)


func use(preset: String) -> void:
	v = base.duplicate()
	v.merge(PRESETS[preset], true)
	apply()


func compare(on: bool) -> void:
	comparing = on
	apply()


## The preset currently in use, or "" once something has been changed by hand.
func preset() -> String:
	for p: String in PRESETS:
		var want := base.duplicate()
		want.merge(PRESETS[p], true)
		if want.hash() == v.hash():
			return p
	return ""


# ----------------------------------------------------------------- applying

## Colour temperature: -1 cold, 1 warm.
static func tint(c: Color, w: float) -> Color:
	var to := Color(1.22, 0.98, 0.66) if w > 0.0 else Color(0.70, 0.94, 1.32)
	return c * Color.WHITE.lerp(to, absf(w))


## New floor: lamps, the out-of-sight darkness and the blood are rebuilt with it.
func enter(r: LevelView, seen: Vision, blood: Gore) -> void:
	room = r
	vision = seen
	gore = blood
	_lamps()
	_small()


func apply(k := "") -> void:
	match k.get_slice("_", 0):
		"":
			_lamps()
			_moon()
			_small()
			_environment()
			_quality()
		"lamp": _lamps()
		"moon": _moon()
		"halo", "unseen", "led", "flash", "blood": _small()
		"shadow": _quality()
		"fog":
			_lamps()
			_environment()
		"ao":
			_environment()
			_quality()
		_: _environment()


func _lamps() -> void:
	if not room:
		return
	for l: Dictionary in room.lamps:
		var o: OmniLight3D = l.light
		o.light_energy = l.energy * now("lamp_energy")
		o.omni_range = l.range * now("lamp_range")
		o.omni_attenuation = now("lamp_falloff")
		o.light_color = tint(l.color, now("lamp_warmth"))
		o.position.y = now("lamp_height")
		o.light_specular = now("lamp_spec")
		o.shadow_enabled = now("lamp_shadow")
		o.light_size = now("lamp_size")
		o.shadow_blur = now("lamp_blur")
		o.shadow_opacity = now("lamp_dark")
		o.shadow_bias = now("lamp_bias")
		o.light_volumetric_fog_energy = now("fog_beams")


func _moon() -> void:
	moon.visible = now("moon_on")
	moon.light_energy = now("moon_energy")
	moon.rotation_degrees = Vector3(-now("moon_height"), now("moon_turn"), 0)
	moon.light_angular_distance = now("moon_soft")
	moon.shadow_opacity = now("moon_dark")


func _small() -> void:
	halo.light_energy = now("halo_energy")
	halo.omni_range = now("halo_range")
	if room:
		room.glow = now("led_glow")
		room.pulse = now("led_pulse")
	if vision:
		vision.veil.set_shader_parameter("dark", now("unseen"))
	if gore:
		for m: ShaderMaterial in [gore.stain_mat, gore.drop_mat]:
			m.set_shader_parameter("shine", now("blood_shine"))
			m.set_shader_parameter("follow", now("blood_pulse"))


func _environment() -> void:
	var e := env
	e.ambient_light_energy = now("fill_energy")
	e.ambient_light_color = tint(Color("5b7090"), now("fill_warmth"))
	e.ssao_enabled = now("ao_on")
	e.ssao_intensity = now("ao_intensity")
	e.ssao_radius = now("ao_radius")
	e.ssao_power = now("ao_power")
	e.ssao_light_affect = now("ao_light")
	e.ssao_ao_channel_affect = 1.0 if now("ao_light") > 0.0 else 0.0     # the engine ignores the line above without this
	e.ssil_enabled = now("ssil_on")
	e.ssil_intensity = now("ssil_intensity")
	e.ssil_radius = now("ssil_radius")
	e.sdfgi_enabled = now("gi_on")
	e.sdfgi_energy = now("gi_energy")
	e.sdfgi_bounce_feedback = now("gi_bounce")
	e.volumetric_fog_enabled = now("fog_on")
	e.volumetric_fog_density = now("fog_density")
	e.volumetric_fog_anisotropy = now("fog_forward")
	e.volumetric_fog_ambient_inject = now("fog_fill")
	e.ssr_enabled = now("ssr_on")
	e.ssr_max_steps = int(now("ssr_steps"))
	e.ssr_fade_out = now("ssr_fade")
	e.ssr_depth_tolerance = now("ssr_depth")
	e.glow_enabled = now("glow_on")
	e.glow_intensity = now("glow_amount")
	e.glow_bloom = now("glow_bloom")
	e.glow_hdr_threshold = now("glow_cut")
	e.tonemap_mode = int(now("tone")) as Environment.ToneMapper
	e.tonemap_exposure = now("exposure")
	e.tonemap_white = now("white")
	e.adjustment_contrast = now("contrast")
	lens.auto_exposure_enabled = now("eye_on")
	# Like a real eye it only adjusts so far, so dark rooms stay dark.
	lens.auto_exposure_min_sensitivity = 45.0
	lens.auto_exposure_max_sensitivity = 220.0
	lens.auto_exposure_speed = 1.5
	lens.auto_exposure_scale = now("eye_target")


func _quality() -> void:
	var f := int(now("shadow_filter")) as RenderingServer.ShadowQuality
	if set_quality.get("filter", -1) != f:
		set_quality.filter = f
		RenderingServer.positional_soft_shadow_filter_set_quality(f)
		RenderingServer.directional_soft_shadow_filter_set_quality(f)
	var size: int = [2048, 4096, 8192, 16384][int(now("shadow_res"))]
	if set_quality.get("size", -1) != size:
		set_quality.size = size
		screen.positional_shadow_atlas_size = size
		RenderingServer.directional_shadow_atlas_set_size(mini(size, 8192), true)
	var q := int(now("ao_quality"))
	if set_quality.get("ao", -1) != q:
		set_quality.ao = q
		RenderingServer.environment_set_ssao_quality(q as RenderingServer.EnvironmentSSAOQuality, q < 3, 0.5, 2, 50.0, 300.0)
		RenderingServer.environment_set_ssil_quality(q as RenderingServer.EnvironmentSSILQuality, q < 3, 0.5, 4, 50.0, 300.0)


# ------------------------------------------------------------------- saving

func load_file() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(FILE) != OK:
		return
	for k: String in base:
		if not cfg.has_section_key("lighting", k):
			continue
		var x: Variant = cfg.get_value("lighting", k)
		if typeof(x) == typeof(base[k]):
			v[k] = x


func save_file() -> void:
	var cfg := ConfigFile.new()
	for k: String in base:
		if v[k] != base[k]:
			cfg.set_value("lighting", k, v[k])
	cfg.save(FILE)


## The changes as text, for pasting somewhere.
func as_text() -> String:
	var out := PackedStringArray()
	for k: String in base:
		if v[k] != base[k]:
			out.append("%s = %s" % [k, v[k]])
	return "\n".join(out) if out.size() else "All lighting settings are at their defaults"
