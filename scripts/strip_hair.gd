class_name StripHair
extends Node3D
## A haircut made of strips: ribbons painted with a lock of hair each, fine hairs lying over them, and a few lead hairs
## that carry the movement (shaders/hair_leads.glsl). Grown by tools/Strips.cs. Also draws beards, and the bull's coat.

const DIR := "res://models/hair/"
const FEEL := [0.72, 0.940, 0.8, 0.30]     # how the leads move: see `feel` in hair_leads.glsl
const FAR := 0.42                          # share of the strips drawn on distant guards, and how much wider they are
const WIDER := 1.5
const STEP := 1.0 / 120.0

static var cache := {}
static var lead_shader := RID()
static var lead_pipe := RID()
static var crowds := {}                    # so-and-so many copies of a ribbon, shared by everyone who needs that many

class Layer:
	var mat: ShaderMaterial
	var node: MultiMeshInstance3D
	var nodes := 0
	var count := 0
	var fine := false
	var card := 0.0

var layers: Array[Layer] = []        # the haircut
var beards: Array[Layer] = []
var info: Dictionary
var fur := false                     # grows on the mask rather than the head
var held := Transform3D.IDENTITY
var live := false                    # long enough to swing, on the graphics card
var stiff := 1.0
var fresh := true
var time := 0.0
var last := Vector3.ZERO
var tip := Vector3.ZERO              # how far short hair lags behind
var tip_v := Vector3.ZERO
# Simulation resources, owned by the render thread
var rd: RenderingDevice
var bufs: Array[RID] = []
var tex := RID()
var params := RID()
var group := RID()
var shown := Texture2DRD.new()


## Everything in one file: {centre, radii, knot, nodes, fine, strips, leads, fine_map, strips_map}.
static func read(file: String) -> Dictionary:
	if cache.has(file):
		return cache[file]
	var f := FileAccess.open(DIR + file, FileAccess.READ)
	if not f:
		push_error("No hair at " + DIR + file)
		return {}
	var v := func() -> Vector3: return Vector3(f.get_float(), f.get_float(), f.get_float())
	var d := {"centre": v.call(), "radii": v.call(), "mouth": v.call(), "eye": v.call()}
	d.knot = Vector4(f.get_float(), f.get_float(), f.get_float(), f.get_float())
	d.nodes = f.get_32()
	for part: String in ["fine", "strips", "leads"]:
		var n := f.get_32()
		var bytes := f.get_buffer(n * d.nodes * 16)
		d[part] = {"count": n, "tex": _table(d.nodes, n, bytes)}
		if part == "leads":
			d.leads.bytes = bytes
	if d.leads.count:
		for part: String in ["fine", "strips"]:
			d[part].map = _table(2, d[part].count, f.get_buffer(d[part].count * 32))
	cache[file] = d
	return d


static func _table(w: int, h: int, bytes: PackedByteArray) -> Texture2D:
	return ImageTexture.create_from_image(Image.create_from_data(w, h, false, Image.FORMAT_RGBAF, bytes)) if h else null


## Quads along the hair, `across` points wide, with a point at every `step`th node.
static func ribbon(n: int, across: int, step := 1) -> ArrayMesh:
	var key := "ribbon %d %d %d" % [n, across, step]
	if not cache.has(key):
		var p := PackedVector3Array()
		var ix := PackedInt32Array()
		for i in ceili((n - 1.0) / step) + 1:
			for j in across:
				p.append(Vector3(mini(i * step, n - 1), -1.0 + 2.0 * j / (across - 1), 0))
			if i > 0:
				for j in across - 1:
					var b := i * across + j
					ix.append_array([b - across, b, b - across + 1, b - across + 1, b, b + 1])
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = p
		a[Mesh.ARRAY_INDEX] = ix
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		cache[key] = m
	return cache[key]


static func crowd(mesh: ArrayMesh, n: int) -> MultiMesh:
	var key := "%d %d" % [mesh.get_instance_id(), n]
	if not crowds.has(key):
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = n
		var all := PackedFloat32Array([1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0])
		while all.size() < n * 12:
			all.append_array(all)
		mm.buffer = all.slice(0, n * 12)
		crowds[key] = mm
	return crowds[key]


## Without a look there is no hair to draw.
func _init(model: String, look: Dictionary) -> void:
	if look.is_empty():
		return
	info = read("%s@%s.strips" % [model, look.style])
	if info.is_empty():
		return
	fur = look.get("fur", false)
	_layer(info.fine, false, look, layers)
	if info.strips.count:
		_layer(info.strips, true, look, layers)
	if not fur:
		var b := read(model + ".beard")
		if not b.is_empty() and b.fine.count:
			var l := {"root": look.root, "tip": look.tip, "spread": 0.0011, "frizz": 0.0004, "stray": 0.0, "gloss": 0.6, "kids": 2, "width": look.beard_width}
			_layer(b.fine, false, l, beards, 4)
	stiff = look.get("stiff", 1.0)
	detail(1.0)
	if info.leads.count:
		rd = RenderingServer.get_rendering_device()
		if rd:
			live = true
			RenderingServer.call_on_render_thread(_start)


func _layer(part: Dictionary, strips: bool, look: Dictionary, into: Array[Layer], nodes: int = info.nodes) -> void:
	var l := Layer.new()
	l.fine = not strips
	l.count = part.count * (1 if strips else look.get("kids", 2))
	l.nodes = nodes
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/hair_strip.gdshader" if strips else "res://shaders/hair_fine.gdshader")
	m.set_shader_parameter("strands", part.tex)
	m.set_shader_parameter("nodes", nodes)
	m.set_shader_parameter("guides", part.count)
	m.set_shader_parameter("centre", info.centre)
	m.set_shader_parameter("knot", info.knot)
	m.set_shader_parameter("root_color", look.root)
	m.set_shader_parameter("tip_color", look.tip)
	for k: String in ["gloss", "card", "bow", "slim"] if strips else ["gloss", "spread", "frizz", "stray", "width"]:
		if look.has(k):
			m.set_shader_parameter(k, look[k])
	if strips:
		l.card = look.card
		m.set_shader_parameter("atlas", load("res://models/tex/strip_%s.png" % look.get("paint", "straight")))
	if part.has("map"):
		m.set_shader_parameter("leads", part.map)
	l.mat = m
	l.node = MultiMeshInstance3D.new()
	l.node.material_override = m
	l.node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	l.node.custom_aabb = AABB(Vector3(-1.2, -1.2, -1.2), Vector3(2.4, 3.6, 2.4))
	# The skull casts the shadow. How strands shade each other is baked in, softer than a shadow map.
	l.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(l.node)
	into.append(l)


## How much of the hair is worth drawing: 1 close up, falling with distance. From overhead there are fewer fine hairs,
## and guards make do with under half of the strips, each wider and plainer.
func detail(k: float) -> void:
	var far := k < 0.1
	for l in layers + beards:
		var step := 2 if far and l.nodes > 6 else 1
		var n := l.count
		if l.fine:
			n = int(l.count * (0.12 if far else ceilf(clampf(k * 3.0, 0.2, 1.0) * 10.0) / 10.0))
		elif far:
			n = ceili(l.count * FAR)
		l.node.multimesh = crowd(ribbon(l.nodes, 2 if l.fine else 3 if far else 5, step), maxi(1, n))
		if not l.fine:
			l.mat.set_shader_parameter("card", l.card * (WIDER if far else 1.0))


# ------------------------------------------------------- runs on the render thread

func _start() -> void:
	if not lead_pipe.is_valid():
		lead_shader = rd.shader_create_from_spirv((load("res://shaders/hair_leads.glsl") as RDShaderFile).get_spirv())
		lead_pipe = rd.compute_pipeline_create(lead_shader)
	var bytes: PackedByteArray = info.leads.bytes
	for i in 3:
		bufs.append(rd.storage_buffer_create(bytes.size(), bytes))
	var f := RDTextureFormat.new()
	f.format = RenderingDevice.DATA_FORMAT_R32G32B32A32_SFLOAT
	f.width = info.nodes
	f.height = info.leads.count
	f.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_CAN_UPDATE_BIT
	var still := PackedByteArray()
	still.resize(bytes.size())
	tex = rd.texture_create(f, RDTextureView.new(), [still])
	var zero := PackedByteArray()
	zero.resize(320)
	params = rd.uniform_buffer_create(320, zero)
	var us: Array[RDUniform] = []
	for i in 3:
		us.append(_uniform(RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER, i, bufs[i]))
	us.append(_uniform(RenderingDevice.UNIFORM_TYPE_IMAGE, 3, tex))
	us.append(_uniform(RenderingDevice.UNIFORM_TYPE_UNIFORM_BUFFER, 4, params))
	group = rd.uniform_set_create(us, lead_shader, 0)
	shown.texture_rd_rid = tex


func _uniform(kind: RenderingDevice.UniformType, slot: int, id: RID) -> RDUniform:
	var u := RDUniform.new()
	u.uniform_type = kind
	u.binding = slot
	u.add_id(id)
	return u


func _go(bytes: PackedByteArray, count: int) -> void:
	if not group.is_valid():
		return
	rd.buffer_update(params, 0, bytes.size(), bytes)
	var c := rd.compute_list_begin()
	rd.compute_list_bind_compute_pipeline(c, lead_pipe)
	rd.compute_list_bind_uniform_set(c, group, 0)
	rd.compute_list_dispatch(c, ceili(count / 64.0), 1, 1)
	rd.compute_list_end()


static func _free_all(device: RenderingDevice, ids: Array) -> void:
	for id: RID in ids:
		if id.is_valid():
			device.free_rid(id)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and rd:
		shown.texture_rd_rid = RID()
		RenderingServer.call_on_render_thread(_free_all.bind(rd, [group, params, tex] + bufs))


# --------------------------------------------------------------------- each frame

## `head` is the head bone relative to the figure. `caps` is three body capsules: [from, to, radius].
func pose(dt: float, head: Transform3D, caps: Array, wind: Vector3, floor_y: float) -> void:
	if not is_visible_in_tree():
		fresh = true
		return
	time += dt
	if fur:
		head = head * Transform3D(Basis(), Vector3(-0.005, -0.055, 0))
	var at := global_position
	var moved := at - last if not fresh else Vector3.ZERO
	last = at
	if moved.length() > 1.5:
		fresh = true
	for l in layers + beards:
		l.mat.set_shader_parameter("head", head)
	if not live:
		# Short hair: the tips swing on a stiff spring.
		if fresh or dt <= 0.0:
			tip = Vector3.ZERO
			tip_v = Vector3.ZERO
			fresh = false
		else:
			var n := maxi(1, ceili(dt / 0.008))
			for i in n:
				tip -= moved / n * 0.05
				tip_v += (-tip * 900.0 - tip_v * 26.0) * dt / n
				tip = (tip + tip_v * dt / n).limit_length(0.012)
		for l in layers:
			l.mat.set_shader_parameter("lag", tip * stiff)
		return
	if not shown.texture_rd_rid.is_valid():
		return
	if fresh:
		held = head
	for l in layers:
		l.mat.set_shader_parameter("moves", shown)
		l.mat.set_shader_parameter("guided", true)
	var g := PackedFloat32Array()
	for m: Transform3D in [head, held]:
		for c in 3:
			g.append_array([m.basis[c].x, m.basis[c].y, m.basis[c].z, 0.0])
		g.append_array([m.origin.x, m.origin.y, m.origin.z, 1.0])
	held = head
	g.append_array([moved.x, moved.y, moved.z, STEP, wind.x, wind.y, wind.z, time])
	g.append_array([info.centre.x, info.centre.y, info.centre.z, 1.0 if fresh else 0.0, info.radii.x, info.radii.y, info.radii.z, floor_y])
	for k: Array in caps:
		g.append_array([k[0].x, k[0].y, k[0].z, k[2]])
	for k: Array in caps:
		g.append_array([k[1].x, k[1].y, k[1].z, 0.0])
	g.append_array([info.leads.count, info.nodes, clampi(roundi(dt / STEP), 1, 5), stiff])
	g.append_array(FEEL)
	fresh = false
	RenderingServer.call_on_render_thread(_go.bind(g.to_byte_array(), info.leads.count))
