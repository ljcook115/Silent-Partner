class_name Decor
extends RefCounted
## Dresses the room side of every wall the way large corporate offices do: paint in working areas, stone
## and timber feature walls in lobbies, fabric in meeting rooms, walnut for executives, and things to hang.
## What a wall is made of is shown by its top edge, not its face.

enum { PAINT, TWO_TONE, VENEER, SLATS, STONE, FABRIC, WAINSCOT, TILE }
enum { FIELD, SHAPES, SKYLINE, HILLS, BRUSH, BOARD, DIPLOMA, SCREEN, CLOCK, POSTER, WARNING }

const DEEP := 0.02               # thickness of a finish
const THIN_IN := 0.11            # a drywall face sits this far inside its grid cell
const DARK := "1b1c1f"
const WHITE := "d6d3ca"

# finish: [mode, colour, second colour, skirting]
# room: walls to choose from, feature walls to choose from, what hangs there, metres of wall per piece
const ROOMS := {
	"corridor": [[[PAINT, "c9c5bb", WHITE, DARK], [TWO_TONE, "cdc9bf", "8f9698", DARK]], [[VENEER, "8f6238", "", DARK], [STONE, "b4afa5", "6d675e", DARK]], [FIELD, SKYLINE, HILLS, BRUSH, SHAPES], 3.4],
	"lift": [[[STONE, "bdb8ae", "777067", DARK], [STONE, "8d8f92", "d0ccc2", DARK]], [[SLATS, "7c4f2c", "", DARK], [VENEER, "5e3520", "", DARK]], [BRUSH, FIELD], 4.5],
	"bullpen": [[[PAINT, "c6c9c8", "", WHITE], [PAINT, "cbc6ba", "", WHITE]], [[PAINT, "2c4a63", "", WHITE], [PAINT, "2f5f5b", "", WHITE], [PAINT, "a35a38", "", WHITE]], [BOARD, POSTER, CLOCK, SHAPES, POSTER], 2.8],
	"conference": [[[FABRIC, "76818c", "b9783c", DARK], [FABRIC, "8a867c", "3d5566", DARK]], [[SLATS, "a87a4c", "", DARK], [VENEER, "8f6238", "", DARK]], [SCREEN, BOARD, FIELD, SKYLINE], 3.0],
	"office": [[[PAINT, "c4baa8", "", WHITE], [PAINT, "a9b3b5", "", WHITE]], [[PAINT, "3f5446", "", WHITE], [PAINT, "5a4638", "", WHITE], [WAINSCOT, "8a5c38", "b9b2a2", DARK]], [DIPLOMA, HILLS, BRUSH, FIELD, DIPLOMA], 2.4],
	"boss": [[[WAINSCOT, "5b3219", "3a4a42", DARK], [VENEER, "56301a", "", DARK]], [[STONE, "2f2f34", "8d7f66", DARK], [SLATS, "4f2c18", "", DARK]], [BRUSH, FIELD, SKYLINE, HILLS], 2.6],
	"break": [[[PAINT, "cfcab6", "", WHITE]], [[TILE, "5f8f88", "", DARK], [TILE, "b9b6a8", "", DARK]], [POSTER, SHAPES, CLOCK], 2.6],
	"lounge": [[[PAINT, "5a3f48", "", DARK], [PAINT, "38424e", "", DARK]], [[SLATS, "5a341f", "", DARK], [FABRIC, "6e2f36", "8f6a3a", DARK]], [FIELD, SHAPES, BRUSH], 2.8],
	"server": [[[PAINT, "a3a9ae", "", DARK]], [], [WARNING], 6.0],
	"storage": [[[TWO_TONE, "b7b3a6", "71786f", DARK]], [], [WARNING, CLOCK], 6.0],
}
# Size in metres of each kind of piece.
const SIZES := {
	FIELD: Vector2(0.95, 1.2), SHAPES: Vector2(1.0, 1.0), SKYLINE: Vector2(1.5, 0.9), HILLS: Vector2(1.35, 0.85), BRUSH: Vector2(1.25, 1.05),
	BOARD: Vector2(1.8, 1.05), DIPLOMA: Vector2(0.52, 0.4), SCREEN: Vector2(1.75, 1.0), CLOCK: Vector2(0.44, 0.44), POSTER: Vector2(0.72, 1.02), WARNING: Vector2(0.42, 0.5),
}
const FIRMS := ["Halloway Voss", "Meridian & Pryce", "Castellan Group", "Whitlock Adeyemi", "Northgate Capital", "Rourke Sato LLP"]

var view: LevelView
var level: Level
var rng := RandomNumberGenerator.new()
var art: Array = []              # [Transform3D, Color]


func _init(v: LevelView, seed_value: int) -> void:
	view = v
	level = v.level
	rng.seed = seed_value


func build() -> void:
	for a in level.areas:
		if ROOMS.has(a.kind):
			_room(a)
	for d in level.doors:
		if d.hinged:
			_plaque(d)
	_hang_all()


## The stretches of solid wall round a room: {axis, side, from, to, thin, face, out}, in cells and metres.
func _runs(r: Rect2i) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for axis in 2:
		for side in 2:
			var edge: int = r.position[1 - axis] - 1 if side == 0 else r.end[1 - axis]
			var from := -1
			var kind := -1
			for i in range(r.position[axis], r.end[axis] + 1):
				var c := Vector2i.ZERO
				c[axis] = i
				c[1 - axis] = edge
				var t: int = level.type[c.y * level.W + c.x] if i < r.end[axis] and level._inside(c) else -1
				if t != Level.WALL and t != Level.DRY:
					t = -1
				if t == kind:
					continue
				if kind >= 0:
					out.append(_run(r, axis, side, edge, from, i, kind == Level.DRY))
				from = i
				kind = t
	return out


func _run(r: Rect2i, axis: int, side: int, edge: int, from: int, to: int, thin: bool) -> Dictionary:
	var a := from * Level.CELL
	var b := to * Level.CELL
	# Where the wall round the corner is thin, this face carries on to meet it.
	var row: int = r.position[1 - axis] if side == 0 else r.end[1 - axis] - 1
	for last in 2:
		var c := Vector2i.ZERO
		c[axis] = to if last else from - 1
		c[1 - axis] = row
		var corner := to == r.end[axis] if last else from == r.position[axis]
		if corner and level._inside(c) and level.type[c.y * level.W + c.x] == Level.DRY:
			if last:
				b += THIN_IN
			else:
				a -= THIN_IN
	var inward := 1.0 if side == 0 else -1.0
	var face: float = (edge + 1 if side == 0 else edge) * Level.CELL - inward * (THIN_IN if thin else 0.0)
	return {"axis": axis, "side": side, "row": row, "from": from, "to": to, "a": a, "b": b, "face": face, "out": inward}


static func _at(axis: int, along: float, y: float, across: float) -> Vector3:
	return Vector3(along, y, across) if axis == 0 else Vector3(across, y, along)


static func _size(axis: int, along: float, y: float, across: float) -> Vector3:
	return Vector3(along, y, across) if axis == 0 else Vector3(across, y, along)


func _room(a: Dictionary) -> void:
	var look: Array = ROOMS[a.kind]
	var runs := _runs(a.rect)
	var main: Array = look[0][rng.randi() % look[0].size()]
	# One feature wall, usually the one facing the camera.
	var feature: Array = look[1][rng.randi() % look[1].size()] if not look[1].is_empty() else main
	var length := {}
	for r in runs:
		var k := Vector2i(r.axis, r.side)
		length[k] = length.get(k, 0.0) + r.b - r.a
	var pick := Vector2i(0, 0)
	if length.get(pick, 0.0) < 2.0 or rng.randf() < 0.25:
		for k: Vector2i in length:
			if k != Vector2i(0, 1) and length[k] > length.get(pick, 0.0):
				pick = k
	var signed := false
	for r in runs:
		var on := Vector2i(r.axis, r.side) == pick
		_finish(r, feature if on else main)
		var free := _free(r)
		if a.kind == "lift" and on and not signed:
			signed = _sign(r, free)
			if signed:
				continue
		for f: Vector2 in free:
			_dress(r, f, look, a.kind)


## One slab of finish over the whole stretch, flush with the wall's face.
func _finish(r: Dictionary, s: Array) -> void:
	var key := "wall %d %s %s %s" % [s[0], s[1], s[2], s[3]]
	if not view.skins.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/wall.gdshader")
		m.set_shader_parameter("mode", s[0])
		m.set_shader_parameter("tint", Color(s[1]))
		m.set_shader_parameter("tint2", Color(s[2]) if s[2] != "" else Color(s[1]))
		m.set_shader_parameter("trim", Color(s[3]))
		view.skins[key] = m
	view._box(key, _at(r.axis, (r.a + r.b) * 0.5, LevelView.HT * 0.5, r.face - r.out * DEEP * 0.5), _size(r.axis, r.b - r.a, LevelView.HT, DEEP))


## Parts of the stretch with no tall furniture against them, as (from, to) in metres.
func _free(r: Dictionary) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var from := -1
	for i in range(r.from, r.to + 1):
		var open: bool = i < r.to
		if open:
			for k in 2:
				var c := Vector2i.ZERO
				c[r.axis] = i
				c[1 - r.axis] = r.row + k * int(r.out)
				if level.type[c.y * level.W + c.x] == Level.TALL:
					open = false
		if open and from < 0:
			from = i
		elif not open and from >= 0:
			if (i - from) * Level.CELL >= 1.0:
				out.append(Vector2(from, i) * Level.CELL)
			from = -1
	return out


func _dress(r: Dictionary, f: Vector2, look: Array, kind: String) -> void:
	var length := f.y - f.x
	var n := clampi(int(length / float(look[3])), 1, 6)
	if length < 1.6 and rng.randf() < 0.4 or rng.randf() < 0.12:
		return
	var pool: Array = look[2]
	# Certificates and small prints hang in groups.
	if kind == "office" and length > 2.2 and rng.randf() < 0.5:
		var mid := f.x + length * rng.randf_range(0.35, 0.65)
		for i in 4:
			_piece(r, mid + (i % 2 - 0.5) * 0.64, DIPLOMA, 1.62 - (i / 2) * 0.50)
		return
	var set_kind: int = pool[rng.randi() % pool.size()]
	for i in n:
		var k: int = set_kind if kind == "corridor" else pool[rng.randi() % pool.size()]
		var s: Vector2 = SIZES[k]
		if s.x + 0.3 > length / n:
			k = [FIELD, POSTER, CLOCK][rng.randi() % 3] if length / n > 1.25 else CLOCK if kind != "server" else WARNING
		if SIZES[k].x + 0.2 > length / n:
			continue
		_piece(r, f.x + length * (i + 0.5) / n, k, 1.95 if k == CLOCK else 1.45, kind == "boss")


## Hang one thing at `along`, centred `y` metres up.
func _piece(r: Dictionary, along: float, k: int, y: float, lit := false) -> void:
	var s: Vector2 = SIZES[k]
	if k in [FIELD, BRUSH, HILLS, SKYLINE]:
		s *= rng.randf_range(0.88, 1.12)
	var out: float = r.out
	var back := {BOARD: "steel", SCREEN: "dark", CLOCK: "", WARNING: "", POSTER: "frame", DIPLOMA: "wood"}
	var border: String = back.get(k, ["frame", "wood", "brass"][rng.randi() % 3])
	var rim := 0.035 if k in [SCREEN, BOARD, POSTER] else 0.05
	if border != "":
		view._box(border, _at(r.axis, along, y, r.face + out * 0.018), _size(r.axis, s.x + rim * 2.0, s.y + rim * 2.0, 0.036))
	if k == BOARD:
		view._box("steel", _at(r.axis, along, y - s.y * 0.5 - 0.05, r.face + out * 0.05), _size(r.axis, s.x * 0.8, 0.02, 0.09))
	if lit:
		view._box("brass", _at(r.axis, along, y + s.y * 0.5 + 0.13, r.face + out * 0.10), _size(r.axis, 0.5, 0.03, 0.05))
		view._box("amber", _at(r.axis, along, y + s.y * 0.5 + 0.113, r.face + out * 0.10), _size(r.axis, 0.46, 0.006, 0.03))
	var right := Vector3(out, 0, 0) if r.axis == 0 else Vector3(0, 0, -out)
	var b := Basis(right * s.x, Vector3.UP * s.y, (Vector3(0, 0, out) if r.axis == 0 else Vector3(out, 0, 0)))
	art.append([Transform3D(b, _at(r.axis, along, y, r.face + out * (0.040 if border != "" else 0.012))), Color(rng.randf(), k, s.x / s.y, 0)])


## The firm's name in brass on the lift lobby's feature wall.
func _sign(r: Dictionary, free: Array[Vector2]) -> bool:
	for f in free:
		if f.y - f.x < 2.6:
			continue
		var t := TextMesh.new()
		var font := SystemFont.new()
		font.font_names = PackedStringArray(["Bodoni MT", "Didot", "Georgia", "serif"])
		t.font = font
		t.text = FIRMS[level.W * level.H % FIRMS.size()].to_upper()
		t.font_size = 64
		t.depth = 0.035
		t.pixel_size = 0.0052
		t.material = Models.plain(Color("d8b064"), 0.30, 0.55, 0.35)
		var n := MeshInstance3D.new()
		n.mesh = t
		var wide := t.get_aabb().size.x
		n.scale = Vector3.ONE * minf(1.0, (f.y - f.x - 0.5) / maxf(wide, 0.1))
		n.position = _at(r.axis, (f.x + f.y) * 0.5, 1.62, r.face + r.out * 0.03)
		n.rotation.y = (0.0 if r.out > 0 else PI) if r.axis == 0 else (PI / 2 if r.out > 0 else -PI / 2)
		view.add_child(n)
		view._box("brass", _at(r.axis, (f.x + f.y) * 0.5, 1.28, r.face + r.out * 0.012), _size(r.axis, minf(wide, f.y - f.x - 0.5), 0.018, 0.02))
		return true
	return false


## A small room plate beside each door, on both sides.
func _plaque(d: Dictionary) -> void:
	for out: float in [1.0, -1.0]:
		for s: float in [1.0, -1.0]:
			var c: Vector2i = d.cell
			c[d.axis] += int(s) * 2
			if not level._inside(c):
				continue
			var t: int = level.type[c.y * level.W + c.x]
			if t != Level.WALL and t != Level.DRY:
				continue
			var along: float = d.pos[d.axis] + s * 0.98
			var face: float = d.pos[1 - d.axis] + out * (0.14 if t == Level.DRY else 0.25)
			view._box("brass", _at(d.axis, along, 1.52, face + out * 0.006), _size(d.axis, 0.17, 0.12, 0.012))
			break


func _hang_all() -> void:
	if art.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = QuadMesh.new()
	mm.instance_count = art.size()
	for i in art.size():
		mm.set_instance_transform(i, art[i][0])
		mm.set_instance_custom_data(i, art[i][1])
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/art.gdshader")
	n.material_override = m
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view.add_child(n)
