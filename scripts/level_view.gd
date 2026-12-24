class_name LevelView
extends Node3D
## Turns a Level into geometry and lights, then keeps doors, glass and light strips in sync.

const HT := 2.4
var level: Level
var batches := {}                 # material key -> Array[Transform3D]
var door_nodes: Array[Array] = []
var panes := {}                   # Vector2i -> Array[Node3D]
var windows := {}                 # outer window cell -> pane node
var plants := {}                  # "kind:variant" -> Array[Transform3D]
const THIN := 0.28                # drywall thickness
var led: StandardMaterial3D
var pad_mat: StandardMaterial3D
var screen_mat: StandardMaterial3D
var led_color := Color("2f8f9d")
var lamps: Array[Dictionary] = []  # {light, energy, range, color} as built, for lighting.gd to scale
var glow := 1.0                   # light strip brightness
var pulse := 1.0                  # how hard the strips follow the beat
var rng := RandomNumberGenerator.new()
var skins := {}                   # wall finish key -> Material, added by decor.gd

# base colour, roughness, metal, glow, surface mode (see shaders/surface.gdshader; -1 = plain)
static var MATS := {
	# Wall tops are cut through to show what is inside. Their faces are finished by decor.gd; "core" is what shows at door edges.
	"dryc": [Color("d8d2c2"), 0.9, 0.0, 0.0, 9], "brickc": [Color("8a402c"), 0.93, 0.0, 0.0, 1], "concc": [Color("8a867e"), 0.9, 0.0, 0.0, 10],
	"core": [Color("c4c0b6"), 0.7, 0.0, 0.0, 0], "ledge": [Color("8b8780"), 0.35, 0.0, 0.0, 0], "brass": [Color("c49a50"), 0.32, 0.55, 0.0, -1],
	"frame": [Color("16181c"), 0.35, 0.7, 0.0, -1],
	"wood": [Color("5a3420"), 0.35, 0.0, 0.0, 4], "pale": [Color("a08c72"), 0.45, 0.0, 0.0, 4], "white": [Color("b9bcc0"), 0.4, 0.0, 0.0, 0],
	"dark": [Color("17191d"), 0.5, 0.2, 0.0, 0], "leather": [Color("451a15"), 0.38, 0.0, 0.0, 5], "grey": [Color("4b5058"), 0.9, 0.0, 0.0, 8],
	"steel": [Color("8a9098"), 0.22, 0.9, 0.0, 6], "pot": [Color("2b2825"), 0.5, 0.0, 0.0, 2], "soil": [Color("1c130c"), 1.0, 0.0, 0.0, 0],
	"book1": [Color("7a2323"), 0.7, 0.0, 0.0, -1], "book2": [Color("2a4050"), 0.7, 0.0, 0.0, -1], "book3": [Color("a08748"), 0.7, 0.0, 0.0, -1],
	"box": [Color("8a6a44"), 0.9, 0.0, 0.0, 7], "paper": [Color("d8d4c8"), 0.9, 0.0, 0.0, -1],
	"screen": [Color("5fb8c9"), 0.4, 0.0, 1.5, -1], "ledg": [Color("35e08a"), 0.4, 0.0, 3.0, -1], "ledb": [Color("3a7dff"), 0.4, 0.0, 3.0, -1],
	"vend": [Color("ff5a3c"), 0.4, 0.0, 1.6, -1], "amber": [Color("ffb45e"), 0.4, 0.0, 2.2, -1],
}


func build(l: Level) -> void:
	level = l
	rng.seed = l.W * 31 + l.areas.size() * 7
	led = StandardMaterial3D.new()
	led.emission_enabled = true
	led.albedo_color = Color.BLACK
	_floors()
	_walls()
	_doors()
	for f in l.furniture:
		_furniture(f)
	Decor.new(self, l.W * 97 + l.H * 13 + l.areas.size()).build()
	_pads()
	_lights()
	_city()
	_flush()


# ------------------------------------------------------------ mesh batching

func _box(key: String, at: Vector3, size: Vector3, ry := 0.0) -> void:
	if not batches.has(key):
		batches[key] = []
	batches[key].append(Transform3D(Basis(Vector3.UP, ry) * Basis.from_scale(size), at))


func _ball(key: String, at: Vector3, size: Vector3) -> void:
	key = "o" + key
	if not batches.has(key):
		batches[key] = []
	batches[key].append(Transform3D(Basis.from_scale(size), at))


func _cyl(key: String, at: Vector3, r: float, h: float) -> void:
	key = "c" + key
	if not batches.has(key):
		batches[key] = []
	batches[key].append(Transform3D(Basis.from_scale(Vector3(r * 2, h, r * 2)), at))


func _flush() -> void:
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.5
	cyl.bottom_radius = 0.5
	cyl.height = 1.0
	cyl.radial_segments = 24
	var ball := SphereMesh.new()
	ball.radial_segments = 10
	ball.rings = 5
	for key: String in batches:
		var name_key := key
		var mesh: Mesh = BoxMesh.new()
		if not MATS.has(key) and key != "led" and not skins.has(key):
			mesh = cyl if key[0] == "c" else ball
			name_key = key.substr(1)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = batches[key].size()
		for i in mm.instance_count:
			mm.set_instance_transform(i, batches[key][i])
		var n := MultiMeshInstance3D.new()
		n.multimesh = mm
		if name_key == "led":
			n.material_override = led
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif skins.has(name_key):
			n.material_override = skins[name_key]
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # the wall behind it already does
		else:
			var m: Array = MATS[name_key]
			n.material_override = Models.plain(m[0], m[1], m[2], m[3]) if m[4] < 0 else Models.surface(m[4], m[0], m[1], m[2])
		add_child(n)
	batches.clear()
	for key: String in plants:
		var bits := key.split(":")
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = Flora.mesh(bits[0], int(bits[1]))
		mm.instance_count = plants[key].size()
		for i in mm.instance_count:
			mm.set_instance_transform(i, plants[key][i])
		var n := MultiMeshInstance3D.new()
		n.multimesh = mm
		add_child(n)
	plants.clear()


# --------------------------------------------------------------- structure

func _floors() -> void:
	var looks := {
		"corridor": [1, Color("23262b")], "lift": [1, Color("2c2a28")], "bullpen": [0, Color("2b3a44")], "conference": [0, Color("3a2430")],
		"office": [2, Color("5a3a24")], "boss": [2, Color("4a2417")], "break": [3, Color("5b5f60")], "lounge": [0, Color("431a1f")],
		"server": [3, Color("2a3038")], "storage": [3, Color("45433e")],
	}
	var shader: Shader = load("res://shaders/floor.gdshader")
	var add := func(r: Rect2, y: float, mode: int, c: Color) -> void:
		var m := ShaderMaterial.new()
		m.shader = shader
		m.set_shader_parameter("mode", mode)
		m.set_shader_parameter("tint", c)
		var p := PlaneMesh.new()
		p.size = r.size
		var n := MeshInstance3D.new()
		n.mesh = p
		n.material_override = m
		n.position = Vector3(r.get_center().x, y, r.get_center().y)
		add_child(n)
	add.call(Rect2(0, 0, level.W * Level.CELL, level.H * Level.CELL), -0.01, 1, Color("1b1d21"))
	for a in level.areas:
		var k: Array = looks[a.kind]
		add.call(Rect2(Vector2(a.rect.position) * Level.CELL, Vector2(a.rect.size) * Level.CELL), 0.0, k[0], k[1])


func _slab(r: Rect2i, h: float, key := "conc") -> void:
	var a := Vector2(r.position) * Level.CELL
	var b := Vector2(r.end) * Level.CELL
	# Carry walls through the sill so they meet the outer glass.
	if h > 1.0:
		for axis in 2:
			var c := r.position
			c[axis] -= 1
			if level.type[c.y * level.W + c.x] == Level.WINDOW:
				a[axis] -= 0.22
			c = r.end - Vector2i.ONE
			c[axis] += 1
			if level.type[c.y * level.W + c.x] == Level.WINDOW:
				b[axis] += 0.22
	_wall_box(a, b, h, key)


## Plain body, set back by the thickness of the finish that covers it, with a cap showing the structure.
func _wall_box(a: Vector2, b: Vector2, h: float, key: String) -> void:
	var s := b - a
	var c := (a + b) * 0.5
	if h < 1.0:
		_box("core", Vector3(c.x, h * 0.5, c.y), Vector3(s.x, h, s.y))
		_box("ledge", Vector3(c.x, h + 0.015, c.y), Vector3(s.x + 0.05, 0.03, s.y + 0.05))
		return
	var in_ := Decor.DEEP * 2.0
	_box("core", Vector3(c.x, h * 0.5, c.y), Vector3(s.x - in_, h, s.y - in_))
	# Crossing walls sit at slightly different heights so their tops don't flicker.
	var lift := 0.015 + (0.0015 if s.y > s.x else 0.0)
	_box(key + "c", Vector3(c.x, h + lift, c.y), Vector3(s.x + 0.02, 0.03, s.y + 0.02))


func _struct(c: Vector2i) -> bool:
	return level._inside(c) and level.type[c.y * level.W + c.x] in [Level.WALL, Level.GLASS, Level.DRY, Level.WINDOW]


## How far a drywall cell's panel reaches from its centre toward `d`.
func _panel_reach(c: Vector2i, d: Vector2i) -> float:
	var side := Vector2i(d.y, d.x)
	var q := c + d
	if level.type[q.y * level.W + q.x] == Level.WINDOW:
		return 0.47
	if _struct(q) or level.door_at[q.y * level.W + q.x] >= 0:
		return 0.25
	if _struct(c - d) and not _struct(c + side) and not _struct(c - side):
		return 0.25
	return THIN * 0.5


## Thin partitions: one panel per straight run, joined at corners.
func _drywall() -> void:
	for axis in 2:
		var d := Vector2i(1, 0) if axis == 0 else Vector2i(0, 1)
		for j in (level.H if axis == 0 else level.W):
			var from := -1.0
			var to := -1.0
			for i in (level.W if axis == 0 else level.H):
				var c := Vector2i(i, j) if axis == 0 else Vector2i(j, i)
				if level.type[c.y * level.W + c.x] != Level.DRY:
					continue
				var lo := _panel_reach(c, -d)
				var hi := _panel_reach(c, d)
				if lo < 0.2 and hi < 0.2:
					continue
				var mid := (i + 0.5) * Level.CELL
				if from >= 0.0 and mid - lo > to + 0.01:
					_panel(axis, j, from, to)
					from = -1.0
				if from < 0.0:
					from = mid - lo
				to = mid + hi
			if from >= 0.0:
				_panel(axis, j, from, to)


func _panel(axis: int, j: int, from: float, to: float) -> void:
	var z := (j + 0.5) * Level.CELL
	var a := Vector2(from, z - THIN * 0.5)
	var b := Vector2(to, z + THIN * 0.5)
	if axis == 1:
		a = Vector2(a.y, a.x)
		b = Vector2(b.y, b.x)
	_wall_box(a, b, HT, "dry")


func _walls() -> void:
	var W := level.W
	var H := level.H
	var used := PackedByteArray()
	used.resize(W * H)
	# Outer shell: low sill and two-metre panes that can be smashed. The city is beyond.
	var glass := _glass_material(0.10)
	for side: Array in [[Rect2i(0, 0, W, 1), 0], [Rect2i(0, H - 1, W, 1), 0], [Rect2i(0, 1, 1, H - 2), 1], [Rect2i(W - 1, 1, 1, H - 2), 1]]:
		var r: Rect2i = side[0]
		var axis: int = side[1]
		_slab(r, 0.4)
		var c := (Vector2(r.position) + Vector2(r.size) * 0.5) * Level.CELL
		var length: float = r.size[axis] * Level.CELL
		_box("frame", Vector3(c.x, HT, c.y), Vector3(length, 0.08, 0.12) if axis == 0 else Vector3(0.12, 0.08, length))
		var cells: int = W if axis == 0 else H
		for k in range(0, cells, 4):
			var q := r.position
			q[axis] = k
			var a := k * Level.CELL
			var b := minf((k + 4) * Level.CELL, cells * Level.CELL)
			var post := Vector2(c.x, c.y)
			post[axis] = a
			_box("frame", Vector3(post.x, HT * 0.5, post.y), Vector3(0.09, HT, 0.09))
			var mid := Vector2(c.x, c.y)
			mid[axis] = (a + b) * 0.5
			var m := BoxMesh.new()
			m.size = Vector3(b - a, HT - 0.4, 0.05) if axis == 0 else Vector3(0.05, HT - 0.4, b - a)
			var n := MeshInstance3D.new()
			n.mesh = m
			n.material_override = glass
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			n.position = Vector3(mid.x, 0.4 + (HT - 0.4) * 0.5, mid.y)
			add_child(n)
			for i in 4:
				var cell := q
				cell[axis] = k + i
				windows[cell] = n
		for z in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				used[z * W + x] = 1
	# Load-bearing walls, merged into long runs of the same material.
	for z in H:
		for x in W:
			if used[z * W + x] or level.type[z * W + x] != Level.WALL:
				continue
			var kind := level.brick[z * W + x]
			var nx := 1
			while x + nx < W and not used[z * W + x + nx] and level.type[z * W + x + nx] == Level.WALL and level.brick[z * W + x + nx] == kind:
				nx += 1
			var nz := 1
			while z + nz < H and not used[(z + nz) * W + x] and level.type[(z + nz) * W + x] == Level.WALL and level.brick[(z + nz) * W + x] == kind:
				nz += 1
			var r := Rect2i(x, z, nx, 1) if nx >= nz else Rect2i(x, z, 1, nz)
			for j in range(r.position.y, r.end.y):
				for i in range(r.position.x, r.end.x):
					used[j * W + i] = 1
			_slab(r, HT, "brick" if kind else "conc")
	_drywall()
	# Interior glass, one pane per cell so each can shatter.
	var pane_mat := _glass_material(0.16)
	for z in H:
		for x in W:
			if level.type[z * W + x] != Level.GLASS:
				continue
			var along_x: bool = _struct(Vector2i(x - 1, z)) and _struct(Vector2i(x + 1, z))
			var c := level.center(Vector2i(x, z))
			var m := BoxMesh.new()
			m.size = Vector3(0.5, HT - 0.1, 0.05) if along_x else Vector3(0.05, HT - 0.1, 0.5)
			var n := MeshInstance3D.new()
			n.mesh = m
			n.material_override = pane_mat
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			n.position = Vector3(c.x, HT * 0.5, c.y)
			add_child(n)
			var rail := MeshInstance3D.new()
			var rm := BoxMesh.new()
			rm.size = Vector3(0.5, 0.06, 0.1) if along_x else Vector3(0.1, 0.06, 0.5)
			rail.mesh = rm
			rail.material_override = Models.plain(Color("aebcc4"), 0.2, 0.9, 0.12)
			rail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			rail.position = Vector3(c.x, HT - 0.03, c.y)
			add_child(rail)
			panes[Vector2i(x, z)] = [n, rail]
	_led_strips()


func _glass_material(alpha: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.5, 0.72, 0.8, alpha)
	m.roughness = 0.04
	m.metallic = 0.4
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


## Light strips along hallway skirting. They pulse with the kick and turn red in a fight.
func _led_strips() -> void:
	for a in level.areas:
		if not (a.corridor or a.kind == "lounge"):
			continue
		var r: Rect2i = a.rect
		for axis in 2:
			for side in 2:
				var edge: int = r.position[1 - axis] - 1 if side == 0 else r.end[1 - axis]
				var run := 0
				var thin := false
				for i in range(r.position[axis], r.end[axis] + 1):
					var c := Vector2i.ZERO
					c[axis] = i
					c[1 - axis] = edge
					var solid: bool = i < r.end[axis] and level._inside(c) and level.type[c.y * level.W + c.x] in [Level.WALL, Level.GLASS, Level.DRY]
					var slim: bool = solid and level.type[c.y * level.W + c.x] == Level.DRY
					if solid and (run == 0 or slim == thin):
						thin = slim
						run += 1
						continue
					if run > 0:
						var length := run * Level.CELL
						var mid := (i - run * 0.5) * Level.CELL
						var gap := 0.02 - (0.11 if thin else 0.0)
						var off: float = (edge + 1) * Level.CELL + gap if side == 0 else edge * Level.CELL - gap
						if axis == 0:
							_box("led", Vector3(mid, 0.05, off), Vector3(length, 0.05, 0.035))
						else:
							_box("led", Vector3(off, 0.05, mid), Vector3(0.035, 0.05, length))
					run = 1 if solid else 0
					thin = slim


func _doors() -> void:
	for d in level.doors:
		var leaves: Array = []
		if d.hinged:
			for s: float in [-1.0, 1.0]:
				var hinge := Node3D.new()
				hinge.position = Vector3(d.pos.x, 0, d.pos.y) + (Vector3(s * 0.75, 0, 0) if d.axis == 0 else Vector3(0, 0, s * 0.75))
				var m := BoxMesh.new()
				m.size = Vector3(0.74, 2.1, 0.07) if d.axis == 0 else Vector3(0.07, 2.1, 0.74)
				var n := MeshInstance3D.new()
				n.mesh = m
				n.material_override = Models.surface(4, Color("7a4526"), 0.35, 0.0, true)
				n.position = Vector3(-s * 0.37, 1.05, 0) if d.axis == 0 else Vector3(0, 1.05, -s * 0.37)
				n.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
				hinge.add_child(n)
				var knob := MeshInstance3D.new()
				knob.mesh = BoxMesh.new()
				knob.mesh.size = Vector3(0.12, 0.03, 0.17) if d.axis == 0 else Vector3(0.17, 0.03, 0.12)
				knob.material_override = Models.plain(Color("b9a06a"), 0.25, 0.9)
				knob.position = Vector3(-s * 0.64, 1.02, 0) if d.axis == 0 else Vector3(0, 1.02, -s * 0.64)
				hinge.add_child(knob)
				add_child(hinge)
				leaves.append(hinge)
		door_nodes.append(leaves)


func _pads() -> void:
	pad_mat = StandardMaterial3D.new()
	pad_mat.emission_enabled = true
	pad_mat.albedo_color = Color.BLACK
	for p: Vector2 in [level.start, level.exit]:
		_box("steel", Vector3(p.x, 0.01, p.y), Vector3(2.0, 0.03, 2.0))
		var m: Material = pad_mat if p == level.exit else Models.plain(Color("8fa3ad"), 0.4, 0.0, 0.5)
		for k in 4:
			var n := MeshInstance3D.new()
			var b := BoxMesh.new()
			b.size = Vector3(2.0, 0.05, 0.06) if k < 2 else Vector3(0.06, 0.05, 2.0)
			n.mesh = b
			n.material_override = m
			n.position = Vector3(p.x, 0.03, p.y) + [Vector3(0, 0, 1), Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(-1, 0, 0)][k]
			add_child(n)


## Only placed here. Brightness, shadows and the rest are set by lighting.gd.
func _lights() -> void:
	for l in level.lamps:
		var o := OmniLight3D.new()
		o.position = Vector3(l.pos.x, 2.15, l.pos.y)
		o.distance_fade_enabled = true
		o.distance_fade_begin = 32.0
		o.distance_fade_shadow = 30.0
		o.distance_fade_length = 6.0
		add_child(o)
		lamps.append({"light": o, "energy": l.energy * 2.9, "range": l.range + 0.8, "color": l.color})


func _city() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = BoxMesh.new()
	var size := Vector2(level.W, level.H) * Level.CELL
	var spots: Array[Transform3D] = []
	for i in range(-6, 13):
		for j in range(-6, 13):
			var p := Vector2(i, j) * 13.0 + Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1))
			var top := rng.randf_range(-48.0, -13.0)
			var w := rng.randf_range(7.0, 10.0)
			spots.append(Transform3D(Basis.from_scale(Vector3(w, 60, rng.randf_range(7.0, 10.0))), Vector3(p.x, top - 30.0, p.y)))
	# The tower we are standing in.
	spots.append(Transform3D(Basis.from_scale(Vector3(size.x - 0.2, 70, size.y - 0.2)), Vector3(size.x * 0.5, -35.1, size.y * 0.5)))
	mm.instance_count = spots.size()
	for i in spots.size():
		mm.set_instance_transform(i, spots[i])
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/city.gdshader")
	n.material_override = m
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)


# --------------------------------------------------------------- furniture

func _chair(p: Vector3, ry: float, key := "dark") -> void:
	var b := Basis(Vector3.UP, ry)
	_box(key, p + Vector3(0, 0.46, 0), Vector3(0.46, 0.08, 0.46), ry)
	_box(key, p + b * Vector3(-0.23, 0.76, 0), Vector3(0.07, 0.55, 0.44), ry)
	_cyl("steel", p + Vector3(0, 0.22, 0), 0.035, 0.42)
	_box("frame", p + Vector3(0, 0.04, 0), Vector3(0.5, 0.04, 0.07), ry)
	_box("frame", p + Vector3(0, 0.04, 0), Vector3(0.07, 0.04, 0.5), ry)


func _monitor(p: Vector3, ry: float) -> void:
	var b := Basis(Vector3.UP, ry)
	_box("dark", p + Vector3(0, 0.3, 0), Vector3(0.04, 0.34, 0.56), ry)
	_box("screen" if rng.randf() < 0.45 else "frame", p + b * Vector3(0.025, 0.3, 0), Vector3(0.01, 0.3, 0.52), ry)
	_box("frame", p + Vector3(0, 0.07, 0), Vector3(0.12, 0.14, 0.1), ry)
	_box("dark", p + b * Vector3(0.3, 0.015, 0), Vector3(0.15, 0.025, 0.42), ry)


func _furniture(f: Dictionary) -> void:
	var r: Rect2i = f.rect
	var s := Vector2(r.size) * Level.CELL
	var c2 := (Vector2(r.position) + Vector2(r.size) * 0.5) * Level.CELL
	var c := Vector3(c2.x, 0, c2.y)
	var long_x := s.x >= s.y
	# Yaw that turns "against the wall" furniture to face into the room.
	var yaw: float = [-PI / 2, PI, PI / 2, 0.0][f.face]
	match f.kind:
		"pod":
			_box("grey", c + Vector3(0, 0.6, 0), Vector3(0.05, 1.2, 2.0))
			_box("grey", c + Vector3(0, 0.6, 0), Vector3(2.0, 1.2, 0.05))
			for x: float in [-1.0, 1.0]:
				for z: float in [-1.0, 1.0]:
					_box("pale", c + Vector3(x * 0.5, 0.74, z * 0.5), Vector3(0.94, 0.05, 0.94))
					_box("dark", c + Vector3(x * 0.92, 0.36, z * 0.85), Vector3(0.1, 0.72, 0.25))
					_monitor(c + Vector3(x * 0.25, 0.765, z * 0.5), 0.0 if x > 0 else PI)
					_chair(c + Vector3(x * 1.2, 0, z * (0.5 + rng.randf_range(-0.12, 0.12))), (PI if x > 0 else 0.0) + rng.randf_range(-0.7, 0.7))
					if rng.randf() < 0.6:
						_box("paper", c + Vector3(x * 0.7, 0.775, z * 0.82), Vector3(0.21, 0.015, 0.3), rng.randf_range(-0.5, 0.5))
		"desk":
			_box("wood", c + Vector3(0, 0.75, 0), Vector3(s.x, 0.07, s.y))
			_box("wood", c + Vector3(0, 0.38, 0), Vector3(s.x - 0.5, 0.7, 0.05) if long_x else Vector3(0.05, 0.7, s.y - 0.5))
			for k: float in [-1.0, 1.0]:
				_box("dark", c + (Vector3(k * (s.x * 0.5 - 0.25), 0.36, 0) if long_x else Vector3(0, 0.36, k * (s.y * 0.5 - 0.25))), Vector3(0.45, 0.72, 0.85) if long_x else Vector3(0.85, 0.72, 0.45))
			var ry := PI / 2 if long_x else PI
			_monitor(c + Vector3(0, 0.785, 0), ry)
			_chair(c + Basis(Vector3.UP, ry) * Vector3(0.85, 0, 0), ry + PI, "leather")
			var side := Vector3(s.x * 0.36, 0.8, 0) if long_x else Vector3(0, 0.8, s.y * 0.36)
			_cyl("steel", c + side, 0.09, 0.03)
			_ball("amber", c + side + Vector3(0, 0.28, 0), Vector3(0.2, 0.14, 0.2))
			_box("paper", c - side + Vector3(0, 1.59, 0), Vector3(0.22, 0.02, 0.3), 0.3)
		"table":
			_box("wood", c + Vector3(0, 0.74, 0), Vector3(s.x, 0.07, s.y))
			_box("dark", c + Vector3(0, 0.36, 0), Vector3(s.x * 0.6, 0.7, s.y * 0.4))
			var n := int((s.x if long_x else s.y) / 0.9)
			for i in n:
				var k := (i + 0.5) / n - 0.5
				for q: float in [-1.0, 1.0]:
					if long_x:
						_chair(c + Vector3(k * s.x, 0, q * (s.y * 0.5 + 0.3)), PI / 2 * q + rng.randf_range(-0.25, 0.25), "leather")
					else:
						_chair(c + Vector3(q * (s.x * 0.5 + 0.3), 0, k * s.y), (PI if q > 0 else 0.0) + rng.randf_range(-0.25, 0.25), "leather")
				_box("paper", c + (Vector3(k * s.x, 0.785, 0.3) if long_x else Vector3(0.3, 0.785, k * s.y)), Vector3(0.21, 0.01, 0.29), rng.randf_range(-0.3, 0.3))
		"round":
			_cyl("white", c + Vector3(0, 0.74, 0), 0.5, 0.05)
			_cyl("steel", c + Vector3(0, 0.37, 0), 0.05, 0.74)
			for i in 3:
				var a := i * TAU / 3 + rng.randf()
				_chair(c + Vector3(cos(a), 0, sin(a)) * 0.78, -a + PI, "grey")
		"sofa":
			var q := yaw
			var b := Basis(Vector3.UP, q)
			_box("leather", c + Vector3(0, 0.22, 0), Vector3(0.95, 0.38, 1.95), q)
			_box("leather", c + b * Vector3(-0.38, 0.55, 0), Vector3(0.2, 0.55, 1.95), q)
			for k: float in [-1.0, 1.0]:
				_box("leather", c + b * Vector3(0.0, 0.45, k * 0.88), Vector3(0.95, 0.4, 0.18), q)
				_box("leather", c + b * Vector3(0.08, 0.45, k * 0.4), Vector3(0.7, 0.12, 0.76), q)
		"bookshelf":
			_box("wood", c + Vector3(0, 1.0, 0), Vector3(s.x, 2.0, s.y))
			var b := Basis(Vector3.UP, yaw)
			var length := maxf(s.x, s.y)
			for row in 4:
				var z := -length * 0.5 + 0.1
				while z < length * 0.5 - 0.15:
					var w := rng.randf_range(0.05, 0.16)
					var h := rng.randf_range(0.24, 0.36)
					if rng.randf() < 0.85:
						_box(["book1", "book2", "book3", "paper"][rng.randi() % 4], c + b * Vector3(0.24, 0.2 + row * 0.47 + h * 0.5, z + w * 0.5), Vector3(0.08, h, w * 0.9), yaw)
					z += w
		"cabinet":
			_box("steel", c + Vector3(0, 0.95, 0), Vector3(s.x - 0.04, 1.9, s.y - 0.04))
		"credenza", "bar", "counter":
			_box("wood" if f.kind != "counter" else "white", c + Vector3(0, 0.45, 0), Vector3(s.x, 0.9, s.y))
			_box("dark", c + Vector3(0, 0.92, 0), Vector3(s.x + 0.04, 0.05, s.y + 0.04))
			if f.kind != "credenza":
				for i in 7:
					var p := Vector3(rng.randf_range(-0.42, 0.42) * s.x, 1.05, rng.randf_range(-0.3, 0.3) * s.y)
					_cyl("amber" if f.kind == "bar" and i % 2 == 0 else "steel", c + p, 0.035, 0.24)
		"plant":
			_cyl("pot", c + Vector3(0, 0.22, 0), 0.19, 0.44)
			_cyl("soil", c + Vector3(0, 0.435, 0), 0.17, 0.02)
			var key := "%s:%d" % [Flora.KINDS[rng.randi() % 3], rng.randi() % 3]
			if not plants.has(key):
				plants[key] = []
			plants[key].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.95, 1.2)) , c - Vector3(0, 0.04, 0)))
		"copier":
			_box("white", c + Vector3(0, 0.5, 0), Vector3(0.85, 1.0, 0.8))
			_box("dark", c + Vector3(0, 1.02, 0), Vector3(0.8, 0.05, 0.7))
			_box("ledg", c + Vector3(0.3, 1.06, 0.25), Vector3(0.1, 0.02, 0.05))
		"vending":
			var b := Basis(Vector3.UP, yaw)
			_box("dark", c + Vector3(0, 0.95, 0), Vector3(0.9, 1.9, 0.9))
			_box("vend", c + b * Vector3(0.46, 1.1, -0.08), Vector3(0.02, 1.3, 0.6), yaw)
		"rack":
			_box("dark", c + Vector3(0, 1.05, 0), Vector3(s.x, 2.1, s.y - 0.04))
			for q: float in [-1.0, 1.0]:
				for i in 14:
					_box("ledb" if rng.randf() < 0.7 else "ledg", c + Vector3(q * (s.x * 0.5 + 0.01), rng.randf_range(0.2, 1.95), rng.randf_range(-0.45, 0.45) * s.y), Vector3(0.02, 0.025, 0.07))
		"shelf":
			for h: float in [0.1, 0.75, 1.4, 1.95]:
				_box("steel", c + Vector3(0, h, 0), Vector3(s.x, 0.04, s.y))
				if h < 1.9:
					for i in 3:
						_box("box", c + Vector3(rng.randf_range(-0.12, 0.12), h + 0.24, (i - 1) * 0.47), Vector3(rng.randf_range(0.5, 0.8), rng.randf_range(0.3, 0.45), 0.4), rng.randf_range(-0.1, 0.1))
			for x: float in [-1.0, 1.0]:
				for z: float in [-1.0, 1.0]:
					_box("frame", c + Vector3(x * (s.x * 0.5 - 0.03), 1.0, z * (s.y * 0.5 - 0.03)), Vector3(0.05, 2.0, 0.05))
		"crate":
			_box("box", c + Vector3(0, 0.35, 0), Vector3(0.8, 0.7, 0.8), rng.randf_range(-0.2, 0.2))
			_box("box", c + Vector3(0.05, 0.88, 0), Vector3(0.5, 0.36, 0.5), rng.randf_range(-0.6, 0.6))


# ----------------------------------------------------------------- runtime

func shatter(cells: Array) -> void:
	for c: Vector2i in cells:
		if panes.has(c):
			for n: Node3D in panes[c]:
				n.queue_free()
			panes.erase(c)


## Smash an outer pane, leaving jagged teeth in the frame.
func break_window(cells: Array) -> void:
	if cells.is_empty() or not windows.has(cells[0]):
		return
	var pane: MeshInstance3D = windows[cells[0]]
	var size: Vector3 = (pane.mesh as BoxMesh).size
	var along := Vector3.RIGHT if size.x > size.z else Vector3.BACK
	var half := maxf(size.x, size.z) * 0.5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(along.cross(Vector3.UP))
	for edge in 4:
		var span := half if edge < 2 else size.y * 0.5
		var u := along if edge < 2 else Vector3.UP
		var inward := [Vector3.UP, Vector3.DOWN, along, -along][edge] as Vector3
		var base := -inward * (size.y * 0.5 if edge < 2 else half)
		var k := -span
		while k < span:
			var w := rng.randf_range(0.08, 0.26)
			if rng.randf() < 0.75:
				st.add_vertex(base + u * k)
				st.add_vertex(base + u * minf(k + w, span))
				st.add_vertex(base + u * (k + w * rng.randf()) + inward * rng.randf_range(0.05, 0.32))
			k += w
	var n := MeshInstance3D.new()
	n.mesh = st.commit()
	n.material_override = _glass_material(0.4)
	n.position = pane.position
	add_child(n)
	pane.queue_free()
	for c: Vector2i in cells:
		windows.erase(c)


func sync(dt: float, tension: int, beat: float, exit_open: bool) -> void:
	for i in level.doors.size():
		var d: Dictionary = level.doors[i]
		if door_nodes[i].is_empty():
			continue
		var a: float = ease(d.open, 0.5) * 1.75 * d.side
		door_nodes[i][0].rotation.y = -a if d.axis == 0 else a
		door_nodes[i][1].rotation.y = a if d.axis == 0 else -a
	var want: Color = [Color("1f8c9c"), Color("e09a2c"), Color("ff1c35")][tension]
	led_color = led_color.lerp(want, 1.0 - exp(-5.0 * dt))
	led.emission = led_color
	led.emission_energy_multiplier = (1.1 + 2.6 * beat * pulse) * (1.0 + tension * 0.5) * glow
	pad_mat.emission = Color("e8b85c") if exit_open else Color("5a1420")
	pad_mat.emission_energy_multiplier = (2.0 + 3.0 * beat) if exit_open else 0.8
