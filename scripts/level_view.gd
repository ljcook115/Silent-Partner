class_name LevelView
extends Node3D
## Turns a Level into geometry and lights, then keeps doors, glass and light strips in sync.

const HT := 2.4
var level: Level
var masonry: Masonry              # the exact shape of every inside wall
var tops := {}                    # what a wall is made of -> Array of [Transform3D, how it opens on each side]
var batches := {}                 # material key -> Array[Transform3D]
var door_nodes: Array[Array] = []
var panes := {}                   # Vector2i -> Array[Node3D]
var windows := {}                 # outer window cell -> pane node
var plants := {}                  # "kind:variant" -> Array[Transform3D]
var pieces := {}                  # "prop|room" -> Array of [Transform3D, colour id], see props.gd
var room := 0                     # the room being furnished
var led: StandardMaterial3D
var pad_mat: StandardMaterial3D
var screen_mat: StandardMaterial3D
var led_color := Color("2f8f9d")
var lamps: Array[Dictionary] = []  # {light, energy, range, color} as built, for lighting.gd to scale
var glow := 1.0                   # light strip brightness
var pulse := 1.0                  # how hard the strips follow the beat
var rng := RandomNumberGenerator.new()
var skins := {}                   # wall finish key -> Material, added by decor.gd
var sets := {}                    # material key -> the MultiMesh its batch became, for pieces that change later
var art_mat: ShaderMaterial       # what pictures are painted with
var wreck: Wreckage               # walls coming apart
var cars: Array[Elevator] = []    # the lift you came in, and the one you leave by
const LED_SPARE := 64

# base colour, roughness, metal, glow, surface mode (see shaders/surface.gdshader; -1 = plain)
static var MATS := {
	# The faces of walls are finished by decor.gd; "core" is what shows at door edges.
	"core": [Color("c4c0b6"), 0.7, 0.0, 0.0, 0], "ledge": [Color("8b8780"), 0.35, 0.0, 0.0, 0], "brass": [Color("c49a50"), 0.32, 0.55, 0.0, -1],
	"frame": [Color("16181c"), 0.35, 0.7, 0.0, -1], "channel": [Color("aebcc4"), 0.25, 0.7, 0.0, -1],
	"wood": [Color("5a3420"), 0.35, 0.0, 0.0, 4], "pale": [Color("a08c72"), 0.45, 0.0, 0.0, 4], "white": [Color("b9bcc0"), 0.4, 0.0, 0.0, 0],
	"dark": [Color("17191d"), 0.5, 0.2, 0.0, 0], "leather": [Color("451a15"), 0.38, 0.0, 0.0, 5], "grey": [Color("4b5058"), 0.9, 0.0, 0.0, 8],
	"steel": [Color("8a9098"), 0.22, 0.9, 0.0, 6], "pot": [Color("2b2825"), 0.5, 0.0, 0.0, 2], "soil": [Color("1c130c"), 1.0, 0.0, 0.0, 0],
	"book1": [Color("7a2323"), 0.7, 0.0, 0.0, -1], "book2": [Color("2a4050"), 0.7, 0.0, 0.0, -1], "book3": [Color("a08748"), 0.7, 0.0, 0.0, -1],
	"box": [Color("8a6a44"), 0.9, 0.0, 0.0, 7], "paper": [Color("d8d4c8"), 0.9, 0.0, 0.0, -1],
	"screen": [Color("5fb8c9"), 0.4, 0.0, 1.5, -1], "ledg": [Color("35e08a"), 0.4, 0.0, 3.0, -1], "ledb": [Color("3a7dff"), 0.4, 0.0, 3.0, -1],
	"vend": [Color("ff5a3c"), 0.4, 0.0, 1.6, -1], "amber": [Color("ffb45e"), 0.4, 0.0, 2.2, -1], "stud": [Color("9aa3a8"), 0.34, 0.6, 0.0, 6],
	"shaft": [Color("5c5954"), 0.85, 0.0, 0.0, 2], "lift_skin": [Color("8f8a80"), 0.26, 0.75, 0.0, 6], "lift_floor": [Color("1d1b1f"), 0.42, 0.0, 0.0, 0],
	"mirror": [Color("34373c"), 0.40, 0.45, 0.0, -1],
}


## Wall tops are cut through to show what is inside: [colour, mode in shaders/wall_top.gdshader]
const TOPS := {"dry": [Color("d8d2c2"), 9], "brick": [Color("8a402c"), 1], "conc": [Color("8a867e"), 10]}


func build(l: Level, floor_no := 1) -> void:
	level = l
	masonry = Masonry.new(l)
	wreck = Wreckage.new()
	add_child(wreck)
	wreck.setup(self)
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
	_pads(floor_no)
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


## Place a piece of Blender furniture, facing +X before it is turned by `ry`. `colour` fills its "any" finish.
func _prop(name: String, at: Vector3, ry := 0.0, colour := "", size := Vector3.ONE) -> void:
	var key := "%s|%d" % [name, room]
	if not pieces.has(key):
		pieces[key] = []
	pieces[key].append([Transform3D(Basis(Vector3.UP, ry) * Basis.from_scale(size), at), Props.id(colour) if colour != "" else 0])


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
		if not MATS.has(key) and not key in ["led", "hollow"] and not skins.has(key):
			mesh = cyl if key[0] == "c" else ball
			name_key = key.substr(1)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = batches[key].size() + (LED_SPARE if key == "led" else 0)
		mm.visible_instance_count = batches[key].size()
		for i in batches[key].size():
			mm.set_instance_transform(i, batches[key][i])
		sets[key] = mm
		var n := MultiMeshInstance3D.new()
		n.multimesh = mm
		if name_key == "hollow":
			n.material_override = wreck.inside
		elif name_key == "led":
			n.material_override = led
			n.custom_aabb = AABB(Vector3.ZERO, Vector3(level.W * Level.CELL, 1.0, level.H * Level.CELL))
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif skins.has(name_key):
			n.material_override = skins[name_key]
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # the wall behind it already does
		else:
			var m: Array = MATS[name_key]
			n.material_override = Models.plain(m[0], m[1], m[2], m[3]) if m[4] < 0 else Models.surface(m[4], m[0], m[1], m[2])
		add_child(n)
	batches.clear()
	for kind: String in tops:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = BoxMesh.new()
		mm.instance_count = tops[kind].size()
		for i in mm.instance_count:
			mm.set_instance_transform(i, tops[kind][i][0])
			mm.set_instance_custom_data(i, tops[kind][i][1])
		var n := MultiMeshInstance3D.new()
		n.multimesh = mm
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/wall_top.gdshader")
		m.set_shader_parameter("tint", TOPS[kind][0])
		m.set_shader_parameter("mode", TOPS[kind][1])
		wreck.wire(m)
		n.material_override = m
		add_child(n)
	tops.clear()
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
	# One batch per kind of furniture per room, so rooms out of view or out of a lamp's reach are skipped.
	for key: String in pieces:
		var name := key.get_slice("|", 0)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = Props.mesh(name)
		mm.instance_count = pieces[key].size()
		for i in mm.instance_count:
			mm.set_instance_transform(i, pieces[key][i][0])
			mm.set_instance_custom_data(i, Color(pieces[key][i][1], 0, 0, 0))
		var n := MultiMeshInstance3D.new()
		n.multimesh = mm
		if name.begins_with("notes"):
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(n)
	pieces.clear()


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
		# Out to the middle of the walls round it, so no strip of another floor shows beside a thin one, and the two
		# floors either side of a doorway meet under the door.
		var r: Rect2 = Rect2(Vector2(a.rect.position) * Level.CELL, Vector2(a.rect.size) * Level.CELL).grow(Level.CELL * 0.5)
		add.call(r, 0.0, k[0], k[1])



## The outer edge of the building: a low sill with a ledge, posts, a top rail, and panes that can be smashed.
## The four sides share their corner posts, so frame and glass turn each corner without running past it.
func _windows() -> void:
	var size := Vector2(level.W, level.H) * Level.CELL
	const MID := 0.25                # from the edge of the building to the middle of the glass
	for axis in 2:
		var long := size[axis]
		for across: float in [MID, size[1 - axis] - MID]:
			# Two sides run the full length, the other two fit between them.
			var trim := 0.0 if axis == 0 else Level.CELL
			_box("core", _at(axis, long * 0.5, 0.2, across), _size(axis, long - trim * 2.0, 0.4, Level.CELL))
			_box("ledge", _at(axis, long * 0.5, 0.415, across), _size(axis, long - trim * 2.0 + (0.05 if axis == 0 else -0.05), 0.03, Level.CELL + 0.05))
			_box("frame", _at(axis, long * 0.5, HT, across), _size(axis, long - MID * 2.0 + (0.12 if axis == 0 else -0.12), 0.08, 0.12))
			_box("frame", _at(axis, long * 0.5, 0.45, across), _size(axis, long - MID * 2.0 + (0.10 if axis == 0 else -0.10), 0.05, 0.10))
	for x: float in [MID, size.x - MID]:
		for z: float in [MID, size.y - MID]:
			_box("frame", Vector3(x, HT * 0.5, z), Vector3(0.12, HT, 0.12))
	var glass := _glass_material(0.10)
	for b in level.bays:
		var first: bool = is_equal_approx(b.from, MID)
		if not first:
			_box("frame", _at(b.axis, b.from, HT * 0.5, b.across), Vector3(0.09, HT, 0.09))
		var m := BoxMesh.new()
		m.size = _size(b.axis, b.to - b.from - 0.09, HT - 0.45, 0.05)
		var n := MeshInstance3D.new()
		n.mesh = m
		n.material_override = glass
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.position = _at(b.axis, (b.from + b.to) * 0.5, 0.45 + (HT - 0.45) * 0.5, b.across)
		add_child(n)
		for c: Vector2i in b.cells:
			if level.type[c.y * level.W + c.x] == Level.WINDOW:
				windows[c] = n


static func _at(axis: int, along: float, y: float, across: float) -> Vector3:
	return Vector3(along, y, across) if axis == 0 else Vector3(across, y, along)


static func _size(axis: int, along: float, y: float, across: float) -> Vector3:
	return Vector3(along, y, across) if axis == 0 else Vector3(across, y, along)


## One piece of the top of a wall. `open` is how wide the wall carries on at +x, +z, -x and -z, or 0 where it stops.
func _top(kind: String, at: Vector3, size: Vector3, open: Color) -> void:
	if not tops.has(kind):
		tops[kind] = []
	tops[kind].append([Transform3D(Basis.from_scale(size), at), open])


func _walls() -> void:
	_windows()
	var deep := Decor.DEEP
	const LIP := 0.01                # the top hides the edge of the finish below it
	for w in masonry.strips:
		var mid: float = (w.from + w.to) * 0.5
		var long: float = w.to - w.from
		# The body is set back by the finish that covers it, and runs on into the joints at either end.
		var a: float = w.from - (0.0 if w.shut[0] else 0.06)
		var b: float = w.to + (0.0 if w.shut[1] else 0.06)
		_box("hollow" if w.kind == "dry" else "core", _at(w.axis, (a + b) * 0.5, HT * 0.5, w.mid), _size(w.axis, b - a, HT, (w.half - deep) * 2.0))
		if w.kind == "dry":
			wreck.frame(w)
		var ends := [0.0 if w.shut[1] else 9.0, 0.0 if w.shut[0] else 9.0]
		_top(w.kind, _at(w.axis, mid, HT + 0.015, w.mid), _size(w.axis, long, 0.03, (w.half + LIP) * 2.0), Color(ends[0], 0, ends[1], 0) if w.axis == 0 else Color(0, ends[0], 0, ends[1]))
	for q in masonry.joints:
		var lo := Vector2.ZERO
		var hi := Vector2.ZERO
		for axis in 2:
			hi[axis] = q.half[axis] + (LIP if q.arms[axis] == 0.0 else 0.0)
			lo[axis] = -q.half[axis] - (LIP if q.arms[axis + 2] == 0.0 else 0.0)
		var c: Vector2 = q.at + (lo + hi) * 0.5
		_box("core", Vector3(q.at.x, HT * 0.5, q.at.y), Vector3((q.half.x - deep) * 2.0, HT, (q.half.y - deep) * 2.0))
		_top(q.kind, Vector3(c.x, HT + 0.015, c.y), Vector3(hi.x - lo.x, 0.03, hi.y - lo.y), Color(q.arms[0], q.arms[1], q.arms[2], q.arms[3]))
	# Interior glass, one pane per cell so each can shatter.
	var pane_mat := _glass_material(0.16)
	for z in level.H:
		for x in level.W:
			if level.type[z * level.W + x] != Level.GLASS:
				continue
			var axis := 0 if level.line[0][z * level.W + x] > 0 else 1
			var c := level.center(Vector2i(x, z))
			var n := MeshInstance3D.new()
			var m := BoxMesh.new()
			m.size = _size(axis, 0.5, HT - 0.1, 0.05)
			n.mesh = m
			n.material_override = pane_mat
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			n.position = Vector3(c.x, HT * 0.5, c.y)
			add_child(n)
			var rail := MeshInstance3D.new()
			var rm := BoxMesh.new()
			rm.size = _size(axis, 0.5, 0.06, 0.1)
			rail.mesh = rm
			rail.material_override = Models.plain(Color("aebcc4"), 0.2, 0.9, 0.12)
			rail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			rail.position = Vector3(c.x, HT - 0.03, c.y)
			add_child(rail)
			panes[Vector2i(x, z)] = [n, rail]
			# A slim channel where the glass meets the wall it is set into.
			for way: int in [-1, 1]:
				var q := Vector2i(x, z) + Masonry.WAYS[axis] * way
				if masonry.solid(q):
					_box("channel", _at(axis, c[axis] + way * 0.235, HT * 0.5, c[1 - axis]), _size(axis, 0.03, HT, 0.09))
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
				var row: int = edge + 1 if side == 0 else edge - 1
				var from := -1
				for i in range(r.position[axis], r.end[axis] + 1):
					var c := Masonry.cell(axis, i, edge)
					var on: bool = i < r.end[axis] and level.part_of_wall(c) and not level.ways.has(c)
					if on and from < 0:
						from = i
					elif not on and from >= 0:
						var reach := masonry.span(axis, from, i, edge, row)
						var out := 1.0 if side == 0 else -1.0
						var at := (edge + 0.5) * Level.CELL + out * (masonry.half(Masonry.cell(axis, from, edge), axis) + 0.018)
						_box("led", _at(axis, (reach.x + reach.y) * 0.5, 0.05, at), _size(axis, reach.y - reach.x, 0.05, 0.035))
						wreck.strip(axis, at, reach.x, reach.y)
						from = -1


func _doors() -> void:
	for d in level.doors:
		var leaves: Array = []
		if d.hinged:
			for s: float in [-1.0, 1.0]:
				var hinge := Node3D.new()
				hinge.position = Vector3(d.pos.x, 0, d.pos.y) + (Vector3(s * 0.75, 0, 0) if d.axis == 0 else Vector3(0, 0, s * 0.75))
				var n := MeshInstance3D.new()
				n.mesh = Props.mesh("door")
				n.rotation.y = (0.0 if s < 0.0 else PI) if d.axis == 0 else s * PI * 0.5
				n.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
				hinge.add_child(n)
				add_child(hinge)
				leaves.append(hinge)
		door_nodes.append(leaves)


func _pads(floor_no: int) -> void:
	pad_mat = StandardMaterial3D.new()
	pad_mat.emission_enabled = true
	pad_mat.albedo_color = Color.BLACK
	for i in level.lifts.size():
		var car := Elevator.new()
		add_child(car)
		car.setup(self, level.lifts[i], floor_no + i, pad_mat if i == 1 else Models.plain(Color("ffdca8"), 0.4, 0.0, 1.6))
		cars.append(car)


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

func _pick(odds: Dictionary) -> String:
	var k := rng.randf()
	for name: String in odds:
		k -= odds[name]
		if k < 0.0:
			return name
	return odds.keys()[0]


## Four desks, each kept by a different sort of person.
func _pod(c: Vector3) -> void:
	_prop("pod", c, 0.0 if rng.randf() < 0.5 else PI)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			var at := c + Vector3(x * 0.5, 0.746, z * 0.5)
			var ry := 0.0 if x > 0 else PI
			var who := _pick({"clutter_tidy": 0.24, "clutter_hoard": 0.24, "clutter_family": 0.24, "clutter_trader": 0.20, "clutter_fired": 0.08})
			_prop(who, at, ry)
			if who == "clutter_fired":
				_prop("chair_task", c + Vector3(x * 1.28, 0, z * 0.5), rng.randf() * TAU)
				continue
			_prop(_pick({"monitor": 0.50, "monitor_two": 0.30, "monitor_old": 0.20}) if who != "clutter_trader" else "monitor_two", at - Vector3(x * 0.25, 0, 0), ry)
			_prop(_pick({"chair_task": 0.70, "chair_taped": 0.14, "chair_jacket": 0.16}), c + Vector3(x * 1.2, 0, z * (0.5 + rng.randf_range(-0.12, 0.12))), (PI if x > 0 else 0.0) + rng.randf_range(-0.7, 0.7))


## A boardroom table laid from half-metre lengths, with a place at it for every chair.
func _table(c: Vector3, s: Vector2) -> void:
	var long_x := s.x >= s.y
	var turn := Basis(Vector3.UP, 0.0 if long_x else PI / 2)
	var ry := 0.0 if long_x else PI / 2
	var length := maxf(s.x, s.y)
	var wide := Vector3(1, 1, minf(s.x, s.y) / 1.5)
	_prop("table_end", c + turn * Vector3(length * 0.5 - 0.25, 0, 0), ry, "", wide)
	_prop("table_end", c - turn * Vector3(length * 0.5 - 0.25, 0, 0), ry + PI, "", wide)
	for i in roundi(length / 0.5) - 2:
		_prop("table_mid", c + turn * Vector3(-length * 0.5 + 0.75 + i * 0.5, 0, 0), ry, "", wide)
	var legs := maxi(1, roundi(length / 1.7))
	for i in legs:
		_prop("table_leg", c + turn * Vector3(((i + 0.5) / legs - 0.5) * length, 0, 0), ry, "", wide)
	if length > 2.2:
		_prop("table_kit", c + Vector3(0, 0.779, 0), ry)
	var n := int(length / 0.9)
	for i in n:
		var k := ((i + 0.5) / n - 0.5) * length
		for q: float in [-1.0, 1.0]:
			var side := ry - PI / 2 * q
			var out := turn * Vector3(0, 0, q)
			_prop("chair_meet", c + turn * Vector3(k, 0, 0) + out * (minf(s.x, s.y) * 0.5 + 0.3), side + PI + rng.randf_range(-0.25, 0.25))
			if rng.randf() < 0.75:
				_prop(_pick({"notes_a": 0.45, "notes_b": 0.30, "notes_c": 0.25}), c + turn * Vector3(k, 0.779, 0) + out * (minf(s.x, s.y) * 0.5 - 0.24), side + rng.randf_range(-0.12, 0.12))


func _furniture(f: Dictionary) -> void:
	var r: Rect2i = f.rect
	var s := Vector2(r.size) * Level.CELL
	var c2 := (Vector2(r.position) + Vector2(r.size) * 0.5) * Level.CELL
	var c := Vector3(c2.x, 0, c2.y)
	var long_x := s.x >= s.y
	# Yaw that turns "against the wall" furniture to face into the room.
	var yaw: float = [-PI / 2, PI, PI / 2, 0.0][f.face]
	room = f.area
	var where: String = level.areas[f.area].kind
	match f.kind:
		"pod":
			_pod(c)
		"desk":
			var boss := where == "boss"
			var ry := PI / 2 if long_x else PI
			var b := Basis(Vector3.UP, ry)
			_prop("desk_boss" if boss else "desk_office", c, ry)
			_prop("laptop" if boss else "monitor", c + b * (Vector3(0.05, 0.787, 0) if boss else Vector3(-0.12, 0.783, 0)), ry)
			_prop("chair_exec", c + b * Vector3(0.85, 0, 0), ry + PI + rng.randf_range(-0.3, 0.3))
		"table":
			_table(c, s)
		"round":
			_prop("round_lunch" if rng.randf() < 0.4 else "round", c, rng.randf() * TAU)
			for i in 3:
				var a := i * TAU / 3 + rng.randf()
				_prop("chair_cafe", c + Vector3(cos(a), 0, sin(a)) * 0.78, -a + PI, ["teal", "mustard", "red", "cream", "plum"][rng.randi() % 5])
		"sofa":
			_prop({"lounge": "sofa_shell", "lift": "sofa_lobby"}.get(where, "sofa_club"), c, yaw)
		"bookshelf":
			_prop("books_law" if where == "boss" else "books_mess", c, yaw)
		"bar":
			_prop("bar_long" if maxf(s.x, s.y) > 2.5 else "bar_short", c, yaw)
		"cabinet", "credenza", "counter":
			_prop(f.kind, c, yaw)
		"plant":
			_prop(["pot_flute", "pot_legs", "pot_square"][rng.randi() % 3], c, rng.randi() % 4 * PI / 2)
			var key := "%s:%d" % [Flora.KINDS[rng.randi() % 3], rng.randi() % 3]
			if not plants.has(key):
				plants[key] = []
			plants[key].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.95, 1.2)) , c - Vector3(0, 0.04, 0)))
		"copier":
			_prop("copier_jam" if rng.randf() < 0.35 else "copier", c, yaw)
		"vending":
			_prop("vend_cola" if rng.randf() < 0.45 else "vend_snack", c, yaw)
		"rack":
			_prop("rack_b" if rng.randf() < 0.2 else "rack_a", c)
		"shelf":
			_prop(["shelf_a", "shelf_b", "shelf_c"][rng.randi() % 3], c, PI * (rng.randi() % 2))
		"crate":
			_prop("crate_trolley" if rng.randf() < 0.35 else "crate_move", c, rng.randi() % 4 * PI / 2 + rng.randf_range(-0.2, 0.2))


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
	wreck.sync(dt)
	for car in cars:
		car.slide()
	pad_mat.emission = Color("e8b85c") if exit_open else Color("5a1420")
	pad_mat.emission_energy_multiplier = (2.0 + 3.0 * beat) if exit_open else 0.8
