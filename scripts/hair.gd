class_name Hair
extends Node3D
## A head of hair and a beard, drawn strand by strand. Long styles are simulated on the graphics card
## (shaders/hair_sim.glsl); short ones just trail the head a little. Grown by tools/Groom.cs.

const STEP := 1.0 / 120.0
const KIDS := [8, 3]              # strands drawn round each guide: hair, beard

static var cache := {}
static var sim_shader := RID()
static var sim_pipe := RID()

var data: Dictionary
var mats: Array[ShaderMaterial] = []
var sets: Array[MultiMesh] = []
var live := false
var stiff := 1.0
var fresh := true
var time := 0.0
var last := Vector3.ZERO
var tip := Vector3.ZERO           # short-hair lag
var tip_v := Vector3.ZERO
var idle := 0                     # frames left to simulate once the head stops moving
# Simulation resources, owned by the render thread
var rd: RenderingDevice
var bufs: Array[RID] = []
var tex := RID()
var params := RID()
var group := RID()
var shown := Texture2DRD.new()


static func fetch(model: String) -> Dictionary:
	if cache.has(model):
		return cache[model]
	var f := FileAccess.open("res://models/%s.hair" % model, FileAccess.READ)
	if not f:
		cache[model] = {}
		return cache[model]
	var v := func() -> Vector3: return Vector3(f.get_float(), f.get_float(), f.get_float())
	var d := {"centre": v.call(), "radii": v.call(), "mouth": v.call(), "eye": v.call(), "parts": []}
	for i in 2:
		var count := f.get_32()
		var nodes := f.get_32()
		if count == 0:
			d.parts.append({})
			continue
		var bytes := f.get_buffer(count * nodes * 16)
		var img := Image.create_from_data(nodes, count, false, Image.FORMAT_RGBAF, bytes)
		d.parts.append({"count": count, "nodes": nodes, "bytes": bytes, "tex": ImageTexture.create_from_image(img)})
	cache[model] = d
	return d


## A strip of quads, one per gap between nodes.
static func _strip(nodes: int) -> ArrayMesh:
	var key := "strip%d" % nodes
	if not cache.has(key):
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		var p := PackedVector3Array()
		var ix := PackedInt32Array()
		for i in nodes:
			p.append(Vector3(i, -1, 0))
			p.append(Vector3(i, 1, 0))
			if i > 0:
				var b := i * 2
				ix.append_array([b - 2, b, b - 1, b - 1, b, b + 1])
		a[Mesh.ARRAY_VERTEX] = p
		a[Mesh.ARRAY_INDEX] = ix
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		cache[key] = m
	return cache[key]


func _init(model: String, look: Dictionary) -> void:
	data = fetch(model)
	if data.is_empty():
		return
	if look.get("style", "") != "":
		# The beard and brows belong to the person, the rest to the haircut.
		data = data.duplicate()
		data.parts = [fetch("%s@%s" % [model, look.style]).parts[0], data.parts[1]]
	live = look.get("live", false)
	stiff = look.get("stiff", 1.0)
	for i in 2:
		var part: Dictionary = data.parts[i]
		if part.is_empty():
			mats.append(null)
			sets.append(null)
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _strip(part.nodes)
		mm.instance_count = part.count * KIDS[i]
		var id := PackedFloat32Array([1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0])
		var all := PackedFloat32Array()
		while all.size() < mm.instance_count * 12:
			all.append_array(id if all.is_empty() else all)
		mm.buffer = all.slice(0, mm.instance_count * 12)
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/hair.gdshader")
		m.set_shader_parameter("strands", part.tex)
		m.set_shader_parameter("nodes", part.nodes)
		m.set_shader_parameter("guides", part.count)
		m.set_shader_parameter("spread", look.get("spread", 0.0024) if i == 0 else 0.0013)
		m.set_shader_parameter("frizz", look.get("frizz", 0.0011) if i == 0 else 0.0005)
		m.set_shader_parameter("centre", data.centre)
		m.set_shader_parameter("root_color", look.root if i == 0 else look.get("beard_root", look.root))
		m.set_shader_parameter("tip_color", look.tip if i == 0 else look.get("beard_tip", look.tip))
		m.set_shader_parameter("gloss", look.get("gloss", 1.0) * (1.0 if i == 0 else 0.5))
		var n := MultiMeshInstance3D.new()
		n.multimesh = mm
		n.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		n.material_override = m
		n.custom_aabb = AABB(Vector3(-1.2, -1.2, -1.2), Vector3(2.4, 3.6, 2.4))
		# The skull casts the shadow. How strands shade each other is baked in, softer than a shadow map.
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(n)
		mats.append(m)
		sets.append(mm)
	detail(1.0)
	if live and not data.parts[0].is_empty():
		rd = RenderingServer.get_rendering_device()
		if rd:
			RenderingServer.call_on_render_thread(_make)
		else:
			live = false


## Share of strands drawn. Fewer are drawn thicker, so the hair keeps its fullness from far away.
func detail(k: float) -> void:
	for i in 2:
		if sets.size() > i and sets[i]:
			sets[i].visible_instance_count = maxi(200, int(sets[i].instance_count * k))
			mats[i].set_shader_parameter("width", (0.00020 if i == 0 else 0.00016) / sqrt(maxf(k, 0.03)))


# ------------------------------------------------------- runs on the render thread

func _make() -> void:
	if not sim_pipe.is_valid():
		var file: RDShaderFile = load("res://shaders/hair_sim.glsl")
		sim_shader = rd.shader_create_from_spirv(file.get_spirv())
		sim_pipe = rd.compute_pipeline_create(sim_shader)
	var part: Dictionary = data.parts[0]
	var bytes: PackedByteArray = part.bytes
	for i in 3:
		bufs.append(rd.storage_buffer_create(bytes.size(), bytes))
	var f := RDTextureFormat.new()
	f.format = RenderingDevice.DATA_FORMAT_R32G32B32A32_SFLOAT
	f.width = part.nodes
	f.height = part.count
	f.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_CAN_UPDATE_BIT
	tex = rd.texture_create(f, RDTextureView.new(), [bytes])
	var zero := PackedByteArray()
	zero.resize(240)
	params = rd.uniform_buffer_create(240, zero)
	var us: Array[RDUniform] = []
	for i in 3:
		us.append(_uniform(RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER, i, bufs[i]))
	us.append(_uniform(RenderingDevice.UNIFORM_TYPE_IMAGE, 3, tex))
	us.append(_uniform(RenderingDevice.UNIFORM_TYPE_UNIFORM_BUFFER, 4, params))
	group = rd.uniform_set_create(us, sim_shader, 0)
	shown.texture_rd_rid = tex


func _uniform(kind: RenderingDevice.UniformType, slot: int, id: RID) -> RDUniform:
	var u := RDUniform.new()
	u.uniform_type = kind
	u.binding = slot
	u.add_id(id)
	return u


func _run(bytes: PackedByteArray, count: int) -> void:
	if not group.is_valid():
		return
	rd.buffer_update(params, 0, bytes.size(), bytes)
	var l := rd.compute_list_begin()
	rd.compute_list_bind_compute_pipeline(l, sim_pipe)
	rd.compute_list_bind_uniform_set(l, group, 0)
	rd.compute_list_dispatch(l, ceili(count / 64.0), 1, 1)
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
	if data.is_empty():
		return
	time += dt
	var at := global_position
	var moved := at - last if not fresh else Vector3.ZERO
	last = at
	if moved.length() > 1.5:
		fresh = true
	for m in mats:
		if m:
			m.set_shader_parameter("head", head)
	if not live:
		_trail(dt, head, moved)
		return
	if not shown.texture_rd_rid.is_valid():
		return
	mats[0].set_shader_parameter("strands", shown)
	mats[0].set_shader_parameter("live", true)
	var n := clampi(roundi(dt / STEP), 1, 5)
	var f := PackedFloat32Array()
	for c in 3:
		var a := head.basis[c]
		f.append_array([a.x, a.y, a.z, 0.0])
	f.append_array([head.origin.x, head.origin.y, head.origin.z, 1.0])
	f.append_array([moved.x, moved.y, moved.z, STEP])
	f.append_array([wind.x, wind.y, wind.z, time])
	var c: Vector3 = data.centre
	var r: Vector3 = data.radii
	f.append_array([c.x, c.y, c.z, 1.0 if fresh else 0.0])
	f.append_array([r.x, r.y, r.z, floor_y])
	for k: Array in caps:
		f.append_array([k[0].x, k[0].y, k[0].z, k[2]])
	for k: Array in caps:
		f.append_array([k[1].x, k[1].y, k[1].z, 0.0])
	f.append_array([data.parts[0].count, data.parts[0].nodes, n, stiff])
	fresh = false
	RenderingServer.call_on_render_thread(_run.bind(f.to_byte_array(), data.parts[0].count))


## Short hair: the tips swing on a stiff spring.
func _trail(dt: float, head: Transform3D, moved: Vector3) -> void:
	if fresh or dt <= 0.0:
		tip = Vector3.ZERO
		tip_v = Vector3.ZERO
		fresh = false
	elif sets[0]:
		var n := maxi(1, ceili(dt / 0.008))
		for i in n:
			tip -= moved / n * 0.05
			tip_v += (-tip * 900.0 - tip_v * 26.0) * dt / n
			tip = (tip + tip_v * dt / n).limit_length(0.012)
		mats[0].set_shader_parameter("lag", tip * stiff)
