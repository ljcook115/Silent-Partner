class_name Masonry
extends RefCounted
## Works out the exact shape of every inside wall, so that tops, faces, light strips and bullet holes all agree.
##
## A wall is a line of grid cells with one thickness from end to end. Where lines meet there is a joint: a block as
## wide as each wall crossing it, flush with the outer face of both, so a corner is a clean right angle whatever the
## two walls are made of. Between joints run strips. Nothing overlaps, and nothing sticks out.

const EAST := 0
const SOUTH := 1
const WEST := 2
const NORTH := 3
const WAYS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]
const HALF_CELL := Level.CELL * 0.5
const SILL := 0.22               # how far a wall carries on over the window sill to meet the outer glass
const NAMES := ["dry", "dry", "conc", "brick"]

var level: Level
var strips: Array[Dictionary] = []    # {axis, from, to, mid, half, kind, shut: [start is an end, finish is an end]}
var joints: Array[Dictionary] = []    # {at, half: Vector2, kind, arms: how wide the wall leaving each way is, 0 for none}


func _init(l: Level) -> void:
	level = l
	for axis in 2:
		for j in range(1, (l.H if axis == 0 else l.W) - 1):
			_line(axis, j)
	for z in range(1, l.H - 1):
		for x in range(1, l.W - 1):
			var c := Vector2i(x, z)
			if solid(c):
				_joint(c)


static func cell(axis: int, along: int, across: int) -> Vector2i:
	return Vector2i(along, across) if axis == 0 else Vector2i(across, along)


## A cell with a solid wall in it, not glass and not the outer shell.
func solid(c: Vector2i) -> bool:
	return level._inside(c) and not level.shell(c) and level.type[c.y * level.W + c.x] in [Level.WALL, Level.DRY]


## Half the thickness of the wall that leaves cell `c` toward `d`, or 0 if none does.
func arm(c: Vector2i, d: int) -> float:
	var q := c + WAYS[d]
	if not level._inside(q):
		return 0.0
	var line: PackedByteArray = level.line[d % 2]
	if level.shell(q):
		return Level.HALF[line[c.y * level.W + c.x]]
	if not level.part_of_wall(q):
		return 0.0
	return Level.HALF[line[q.y * level.W + q.x]]


func _joined(c: Vector2i, axis: int) -> bool:
	return arm(c, axis) > 0.0 or arm(c, axis + 2) > 0.0


## Half the thickness, across `axis`, of the wall lying along it at this cell.
func half(c: Vector2i, axis: int) -> float:
	return Level.HALF[level.line[axis][c.y * level.W + c.x]]


## The strips of one straight line of cells.
func _line(axis: int, j: int) -> void:
	var n := level.W if axis == 0 else level.H
	var from := NAN
	var shut := true
	var last := Vector2i.ZERO
	for i in range(1, n):
		var c := cell(axis, i, j)
		var on: bool = i < n - 1 and solid(c) and _joined(c, axis)
		if not on:
			if not is_nan(from):
				_strip(axis, j, from, i * Level.CELL + (SILL if level.shell(c) else 0.0), last, [shut, true])
			from = NAN
			continue
		last = c
		var before := arm(c, axis + 2) > 0.0
		var after := arm(c, axis) > 0.0
		if is_nan(from) and before:
			from = i * Level.CELL - (SILL if level.shell(cell(axis, i - 1, j)) else 0.0)
			shut = true
		if _joined(c, 1 - axis):
			# The strip stops at the near face of the wall crossing here, and another starts from the far one.
			var mid := (i + 0.5) * Level.CELL
			var wide := half(c, 1 - axis)
			if before:
				_strip(axis, j, from, mid - wide, c - WAYS[axis], [shut, false])
			from = mid + wide if after else NAN
			shut = false
		elif is_nan(from):
			from = i * Level.CELL
			shut = true


func _strip(axis: int, j: int, from: float, to: float, c: Vector2i, shut: Array) -> void:
	if to - from < 0.004:
		return
	if not level.part_of_wall(c) or level.shell(c):
		c += WAYS[axis]
	var kind: int = level.line[axis][c.y * level.W + c.x]
	strips.append({"axis": axis, "from": from, "to": to, "mid": (j + 0.5) * Level.CELL, "half": Level.HALF[kind], "kind": NAMES[kind], "shut": shut})


func _joint(c: Vector2i) -> void:
	var i := c.y * level.W + c.x
	var x := _joined(c, 0)
	var z := _joined(c, 1)
	if x != z:
		return
	var a: int = level.line[0][i]
	var b: int = level.line[1][i]
	# A corner is made of whichever wall is stronger. A wall that passes straight through keeps its own top.
	var kind := maxi(a, b)
	var through_x := arm(c, EAST) > 0.0 and arm(c, WEST) > 0.0
	var through_z := arm(c, SOUTH) > 0.0 and arm(c, NORTH) > 0.0
	if through_x != through_z:
		kind = a if through_x else b
	var arms := [arm(c, EAST), arm(c, SOUTH), arm(c, WEST), arm(c, NORTH)]
	joints.append({"at": level.center(c), "half": Vector2(half(c, 1), half(c, 0)) if x else Vector2(0.25, 0.25), "kind": NAMES[kind], "arms": arms})


## The stretches of solid wall round a room or hallway: {axis, side, row, from, to, a, b, face, out}. `from` and `to`
## are cells, the rest metres. `face` is where the surface is and `out` which way it looks.
func faces(r: Rect2i) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for axis in 2:
		for side in 2:
			var edge: int = r.position[1 - axis] - 1 if side == 0 else r.end[1 - axis]
			var row := edge + 1 if side == 0 else edge - 1
			var inward := 1.0 if side == 0 else -1.0
			var from := -1
			for i in range(r.position[axis], r.end[axis] + 1):
				var on := i < r.end[axis] and solid(cell(axis, i, edge))
				if on and from < 0:
					from = i
				elif not on and from >= 0:
					var reach := span(axis, from, i, edge, row)
					# Where two faces meet round an outside corner, one gives way by a hair so they never fight for it.
					if axis == 1:
						reach += Vector2(0.0015, -0.0015)
					out.append({"axis": axis, "side": side, "row": row, "from": from, "to": i, "a": reach.x, "b": reach.y,
						"face": (edge + 0.5) * Level.CELL + inward * half(cell(axis, from, edge), axis), "out": inward})
					from = -1
	return out


## How far a face runs, for the side of a room or hallway: cells `from` to `to` along `axis`, with the wall in row
## `edge` and the floor in row `row`. Returns the exact start and end in metres.
func span(axis: int, from: int, to: int, edge: int, row: int) -> Vector2:
	return Vector2(_end(axis, from, -1, edge, row), _end(axis, to - 1, 1, edge, row))


func _end(axis: int, i: int, way: int, edge: int, row: int) -> float:
	var c := cell(axis, i, edge)
	var next := cell(axis, i + way, edge)
	var inner := cell(axis, i + way, row)
	var line := (i + 0.5 * way + 0.5) * Level.CELL            # where this cell ends
	if level.shell(inner):
		return line + way * SILL                              # over the sill, up to the glass
	if level.part_of_wall(inner):
		return line + way * (HALF_CELL - half(inner, 1 - axis))    # into an inside corner
	if not level.part_of_wall(next):
		return line - way * (HALF_CELL - _reach(c, axis))     # round an outside corner
	if level.type[next.y * level.W + next.x] != Level.GLASS and not level.ways.has(next) and _outside(next, axis, way):
		return line + way * (HALF_CELL + _reach(next, axis))  # the corner itself is the next cell along
	return line


## True where the wall turns away at this cell instead of carrying on.
func _outside(c: Vector2i, axis: int, way: int) -> bool:
	return not level.part_of_wall(c + (WAYS[axis] * way)) and not level.shell(c + WAYS[axis] * way)


func _reach(c: Vector2i, axis: int) -> float:
	return half(c, 1 - axis) if _joined(c, 1 - axis) else HALF_CELL
