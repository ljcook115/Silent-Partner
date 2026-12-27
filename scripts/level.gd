class_name Level
extends RefCounted
## A randomly generated office floor on a half-metre grid, plus the grid queries
## (line of sight, pathfinding, collision, light level) the simulation runs on.
## World positions are Vector2(x, z) in metres.

const CELL := 0.5
enum { FLOOR, WALL, GLASS, LOW, TALL, DRY, WINDOW, CAB }
## Height of each cell type, for ragdolls.
const TOP := [0.0, 2.4, 2.4, 0.78, 2.0, 2.4, 0.4, 2.4]

# Bit masks of cell types that stop a ray.
const SEE_OVER := (1 << WALL) | (1 << TALL) | (1 << DRY) | (1 << CAB)
const SEE_CROUCHED := SEE_OVER | (1 << LOW)
const STOP_BULLET := SEE_OVER | (1 << GLASS)
const HARD := (1 << WALL) | (1 << TALL) | (1 << CAB)      # what a bullet cannot punch through
## Half the thickness of each kind of wall: none, drywall, concrete, brick.
const HALF := [0.25, 0.14, 0.25, 0.25]
## The chance that a wall between rooms, and one along a hallway, is drywall.
const DRY_ODDS := Vector2(0.92, 0.80)
## How much of a hit on drywall the pieces either side of it feel.
const SPREAD := 0.4

var W := 0
var H := 0
var type := PackedByteArray()
var area_at := PackedInt32Array()
var door_at := PackedInt32Array()
var reserved := PackedByteArray()
## What the wall lying along x, and the one lying along z, is made of at each cell: an index into HALF, 0 for none.
## A wall keeps one material from end to end, so its thickness never changes part of the way along.
var line: Array[PackedByteArray] = [PackedByteArray(), PackedByteArray()]
var ways := {}                       # doorway cells, with or without a door in them
var bays: Array[Dictionary] = []     # outer window panes: {axis, across, from, to, cells}, in metres
var bay_at := {}                     # shell cell -> index into bays
var nav := PackedByteArray()
var reach := PackedInt32Array()      # walking distance in cells from the start
var areas: Array[Dictionary] = []    # {id, rect, kind, corridor, lit}
var doors: Array[Dictionary] = []    # {pos, cell, axis, open, hold, side}
var furniture: Array[Dictionary] = []# {kind, rect, tall, face}
var lamps: Array[Dictionary] = []    # {pos, color, energy, range}
var start := Vector2.ZERO
var exit := Vector2.ZERO
var start_area := -1
var exit_area := -1
var boss_area := -1
var terminal := Vector2.ZERO
var broken := {}                  # outer window cells that have been smashed
var wear := PackedFloat32Array()  # how far gone each cell of drywall is. At 1 it comes down
var gaps := {}                    # cells where a wall has come down
var lifts: Array[Dictionary] = [] # the one you arrive in and the one you leave by, see _place_lift
var cab := {}                     # every cell of both: shaft, doorway and floor -> which lift
var rng := RandomNumberGenerator.new()
var astar := AStarGrid2D.new()


static func generate(seed_value: int, floor_no: int) -> Level:
	for i in 80:
		var level := Level.new()
		if level._build(seed_value + i * 7919, floor_no):
			return level
	push_error("Level generation failed for seed %d" % seed_value)
	return null


# ---------------------------------------------------------------- generation

func _build(s: int, n: int) -> bool:
	rng.seed = s
	W = mini(70 + (n - 1) * 5, 116)
	H = mini(52 + (n - 1) * 4, 84)
	type.resize(W * H); type.fill(WALL)
	area_at.resize(W * H); area_at.fill(-1)
	door_at.resize(W * H); door_at.fill(-1)
	reserved.resize(W * H); reserved.fill(0)
	wear.resize(W * H); wear.fill(0.0)
	for a in 2:
		line[a].resize(W * H)
		line[a].fill(0)
	nav.resize(W * H); nav.fill(0)
	_split_corridor(Rect2i(1, 1, W - 2, H - 2), 0, -1)
	var edges := _find_edges()
	_make_doors(edges)
	_update_nav(Rect2i(0, 0, W, H))
	if not _pick_rooms():
		return false
	_make_glass(edges)
	_make_materials()
	_make_bays()
	for a in areas:
		_furnish(a)
	_place_lamps()
	reach = flood(cell_of(start))
	for a in areas:
		var ok := false
		for k in _keys(a):
			if reach[k] >= 0:
				ok = true
		if not ok:
			return false
	if reach[idx(exit)] < 0:
		return false
	_place_terminal()
	if center(nearest_nav(terminal)).distance_to(terminal) > 1.8:
		return false
	_setup_astar()
	return true


func _carve(r: Rect2i, corridor: bool) -> int:
	var id := areas.size()
	areas.append({"id": id, "rect": r, "kind": "corridor" if corridor else "", "corridor": corridor, "lit": true})
	for z in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			type[z * W + x] = FLOOR
			area_at[z * W + x] = id
	return id


func _split_corridor(r: Rect2i, depth: int, parent_axis: int) -> void:
	var axis := 0 if r.size.x >= r.size.y else 1
	if depth == 1:
		axis = 1 - parent_axis
	var length: int = r.size[axis]
	var want := depth == 0 or (depth == 1 and rng.randf() < 0.85) or (depth == 2 and length >= 42)
	if not want or length < 29:
		_split_rooms(r)
		return
	var cw := 6 if depth == 0 else 5
	var c := clampi(rng.randi_range(int(length * 0.34), int(length * 0.66)) - 3, 11, length - cw - 11)
	var cor := r
	cor.position[axis] += c
	cor.size[axis] = cw
	var id := _carve(cor, true)
	# Break through the end walls where this hallway meets an existing one.
	if depth > 0:
		var along := 1 - axis
		for side: int in [-1, 1]:
			var edge: int = cor.position[along] - 1 if side < 0 else cor.end[along]
			for i in range(cor.position[axis], cor.end[axis]):
				var cell := Vector2i.ZERO
				cell[axis] = i
				cell[along] = edge + side
				if not _inside(cell):
					continue
				var beyond := area_at[cell.y * W + cell.x]
				if beyond >= 0 and areas[beyond].corridor:
					cell[along] = edge
					type[cell.y * W + cell.x] = FLOOR
					area_at[cell.y * W + cell.x] = id
	var a := r
	a.size[axis] = c - 1
	var b := r
	b.position[axis] += c + cw + 1
	b.size[axis] = length - c - cw - 1
	_split_corridor(a, depth + 1, axis)
	_split_corridor(b, depth + 1, axis)


func _split_rooms(r: Rect2i) -> void:
	var axis := 0 if r.size.x >= r.size.y else 1
	var length: int = r.size[axis]
	var c := _split_at(r, axis, length) if length > 26 or (length >= 19 and rng.randf() < 0.6) else -1
	if c >= 0:
		var a := r
		a.size[axis] = c
		var b := r
		b.position[axis] += c + 1
		b.size[axis] = length - c - 1
		_split_rooms(a)
		_split_rooms(b)
	else:
		_carve(r, false)


## Where to put a partition across a block of rooms. A partition that lands a step or two away from one on the far
## side of the same wall looks like a mistake, so those places are passed over. A block with nowhere good to divide it
## stays one room, and gets -1.
func _split_at(r: Rect2i, axis: int, length: int) -> int:
	var best: Array[int] = []
	var least := 1e9
	for c in range(9, length - 9):
		var bad := 0.0
		for beyond: int in [r.position[1 - axis] - 2, r.end[1 - axis] + 1]:
			for k in range(-3, 4):
				if _partition(axis, r.position[axis] + c + k, beyond):
					bad += 1.0 if k == 0 else 10.0 - absi(k)
		if bad < least:
			least = bad
			best.clear()
		if bad == least:
			best.append(c)
	if least > 5.0 and length <= 26:
		return -1
	return best[rng.randi_range(0, best.size() - 1)]


## True if a wall between two finished rooms crosses this row.
func _partition(axis: int, along: int, across: int) -> bool:
	var at := func(i: int) -> int:
		var q := Vector2i(i, across) if axis == 0 else Vector2i(across, i)
		return area_at[_ci(q)] if _inside(q) else -1
	return at.call(along) < 0 and at.call(along - 1) >= 0 and at.call(along + 1) >= 0


## Wall cells that separate two areas, grouped by the pair they separate.
func _find_edges() -> Dictionary:
	var edges := {}
	for z in range(1, H - 1):
		for x in range(1, W - 1):
			var i := z * W + x
			if type[i] != WALL:
				continue
			for axis in 2:
				var o := 1 if axis == 0 else W
				var a := area_at[i - o]
				var b := area_at[i + o]
				if a >= 0 and b >= 0 and a != b:
					var key := Vector3i(mini(a, b), maxi(a, b), axis)
					if not edges.has(key):
						edges[key] = []
					edges[key].append(Vector2i(x, z))
	return edges


func _make_doors(edges: Dictionary) -> void:
	var parent := range(areas.size())
	var find := func(v: int) -> int:
		while parent[v] != v:
			v = parent[v]
		return v
	for z in range(1, H - 1):
		for x in range(1, W - 1):
			var a := area_at[z * W + x]
			for o: int in [1, W]:
				var b := area_at[z * W + x + o]
				if a >= 0 and b >= 0 and a != b:
					parent[find.call(a)] = find.call(b)
	var hall: Array = []
	var other: Array = []
	for key: Vector3i in edges:
		if areas[key.x].corridor != areas[key.y].corridor:
			hall.append(key)
		elif not areas[key.x].corridor:
			other.append(key)
	_shuffle(hall)
	_shuffle(other)
	for key: Vector3i in hall + other:
		var ra: int = find.call(key.x)
		var rb: int = find.call(key.y)
		if ra == rb and rng.randf() > 0.32:
			continue
		if _try_door(key, edges[key]):
			parent[ra] = rb


func _try_door(key: Vector3i, cells: Array) -> bool:
	var spots: Array = []
	var step := Vector2i(0, 1) if key.z == 0 else Vector2i(1, 0)
	for i in range(2, cells.size() - 2):
		if cells[i + 2] - cells[i - 2] == step * 4:
			spots.append(cells[i])
	if spots.is_empty():
		return false
	var c: Vector2i = spots[rng.randi_range(0, spots.size() - 1)]
	var hinged := rng.randf() < 0.85
	for k in range(-1, 2):
		var d: Vector2i = c + step * k
		type[d.y * W + d.x] = FLOOR
		ways[d] = true
		if hinged:
			door_at[d.y * W + d.x] = doors.size()
	# Keep the space in front of doorways clear of furniture.
	var across := Vector2i(step.y, step.x)
	for k in range(-2, 3):
		for j in range(-4, 5):
			var q: Vector2i = c + step * k + across * j
			if _inside(q):
				reserved[q.y * W + q.x] = 1
	doors.append({"pos": center(c), "cell": c, "axis": 1 - key.z, "hinged": hinged,
		"open": 0.0 if hinged else 1.0, "hold": 0.0, "side": 1.0, "a": key.x, "b": key.y})
	return true


func _pick_rooms() -> bool:
	var rooms := areas.filter(func(a: Dictionary) -> bool: return not a.corridor)
	if rooms.size() < 6:
		return false
	var edge_rooms := rooms.filter(func(a: Dictionary) -> bool:
		var r: Rect2i = a.rect
		return r.position.x == 1 or r.position.y == 1 or r.end.x == W - 1 or r.end.y == H - 1)
	var first: Dictionary = edge_rooms[rng.randi_range(0, edge_rooms.size() - 1)]
	var from_start := flood(first.rect.get_center())
	var last: Dictionary = first
	for a: Dictionary in rooms:
		var d := from_start[_ci(a.rect.get_center())]
		if d < 0:
			return false
		if d > from_start[_ci(last.rect.get_center())]:
			last = a
	var from_exit := flood(last.rect.get_center())
	var ranked := rooms.filter(func(a: Dictionary) -> bool: return a != first and a != last)
	var score := func(a: Dictionary) -> int:
		var k := _ci(a.rect.get_center())
		return mini(from_start[k], from_exit[k] * 2)
	ranked.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return score.call(a) > score.call(b))
	var boss: Dictionary = ranked[rng.randi_range(0, mini(2, ranked.size() - 1))]
	first.kind = "lift"
	last.kind = "lift"
	boss.kind = "boss"
	start_area = first.id
	exit_area = last.id
	boss_area = boss.id
	for a: Dictionary in [first, last]:
		if not _place_lift(a):
			return false
	start = lifts[0].pos
	exit = lifts[1].pos
	for a: Dictionary in rooms:
		if a.kind != "":
			continue
		var size: int = a.rect.size.x * a.rect.size.y
		var options := ["office", "office", "storage", "server"]
		if size >= 400:
			options = ["bullpen", "bullpen", "bullpen", "conference", "lounge"]
		elif size >= 190:
			options = ["bullpen", "conference", "break", "lounge", "server", "office"]
		a.kind = options[rng.randi_range(0, options.size() - 1)]
		a.lit = rng.randf() < 0.68
	return true


## Builds a lift against an inside wall of the room, somewhere its doors have a clear way out, as far from the room's
## own doors as possible. Seen from the wall it is five cells wide inside and four deep, with the shaft round three
## sides of it and a doorway three cells wide in the fifth row. Returns false if it fits nowhere.
func _place_lift(a: Dictionary) -> bool:
	var r: Rect2i = a.rect
	var best := {}
	var best_d := -1.0
	for side in 4:
		var out: Vector2i = [Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, 0)][side]
		var along := Vector2i(absi(out.y), absi(out.x))
		var axis := 0 if along.x else 1
		var row: int = r.position[1 - axis] if out[1 - axis] > 0 else r.end[1 - axis] - 1
		if row <= 1 or row >= (H if axis == 0 else W) - 2:
			continue                         # that side is the outer glass
		for i in range(r.position[axis] + 3, r.end[axis] - 3):
			var back := along * i + Vector2i(absi(out.x), absi(out.y)) * row
			var ok := true
			for d in 9:
				for k in range(-3, 4) if d < 5 else range(-1, 2):
					var c: Vector2i = back + out * d + along * k
					ok = ok and (d > 6 and not r.has_point(c) or r.has_point(c) and type[_ci(c)] == FLOOR and (d >= 5 or not reserved[_ci(c)]))
			if not ok:
				continue
			var mid := back + out * 2
			var d := 1e9
			for door in _doors_of(a.id):
				d = minf(d, Vector2(mid - door.cell).length())
			# Doors that face the camera show best, and the middle of a wall looks most at home.
			d += (5.0 if side == 0 else 0.0) - absf(i - r.get_center()[axis]) * 0.35
			if d > best_d:
				best_d = d
				best = {"cell": mid, "pos": center(mid), "out": out, "along": along, "back": back}
	if best.is_empty():
		return false
	var id := lifts.size()
	best.merge({"open": 1.0, "want": 1.0, "shut": false, "doorway": [], "area": a.id})
	for d in 9:
		for k in range(-3, 4) if d < 5 else range(-2, 3):
			var c: Vector2i = best.back + best.out * d + best.along * k
			if not r.has_point(c):
				continue
			reserved[_ci(c)] = 1
			if d >= 5:
				continue
			cab[c] = id
			if absi(k) == 3 or d == 4 and absi(k) > 1:
				type[_ci(c)] = CAB
			elif d == 4:
				best.doorway.append(c)
	lifts.append(best)
	_update_nav(r)
	return true


## Moves a lift's doors toward open or shut. Returns true on the step where the way in is blocked or cleared.
func slide(i: int, dt: float) -> bool:
	var l := lifts[i]
	l.open = move_toward(l.open, l.want, dt / 0.6)
	var now: bool = l.open < 0.45
	if now == l.shut:
		return false
	l.shut = now
	for c: Vector2i in l.doorway:
		type[_ci(c)] = CAB if now else FLOOR
	_reopen(l.doorway)
	return true


## True for somebody standing right inside a lift, clear of its doors.
func aboard(i: int, p: Vector2) -> bool:
	var l := lifts[i]
	var d: Vector2 = p - l.pos
	return absf(d.dot(Vector2(l.along))) < 1.2 and d.dot(Vector2(l.out)) < 0.55 and d.dot(Vector2(l.out)) > -1.3


func _make_glass(edges: Dictionary) -> void:
	for key: Vector3i in edges:
		var a: Dictionary = areas[key.x]
		var b: Dictionary = areas[key.y]
		if a.corridor == b.corridor:
			continue
		var room: Dictionary = b if a.corridor else a
		var odds: float = {"conference": 0.95, "boss": 0.7, "office": 0.6, "bullpen": 0.6, "lounge": 0.6}.get(room.kind, 0.0)
		if rng.randf() > odds:
			continue
		var cells: Array = edges[key]
		var step := Vector2i(0, 1) if key.z == 0 else Vector2i(1, 0)
		for i in range(1, cells.size() - 1):
			var c: Vector2i = cells[i]
			if type[_ci(c)] != WALL or type[_ci(c + step)] == FLOOR or type[_ci(c - step)] == FLOOR:
				continue
			if cells[i + 1] - cells[i - 1] == step * 2:
				type[_ci(c)] = GLASS


## The outer ring of cells, which is all window.
func shell(c: Vector2i) -> bool:
	return c.x == 0 or c.y == 0 or c.x == W - 1 or c.y == H - 1


## Inside walls, with the glass and the doorways in them.
func part_of_wall(c: Vector2i) -> bool:
	return _inside(c) and not shell(c) and (type[_ci(c)] in [WALL, DRY, GLASS] or ways.has(c))


## Drywall partitions can be shot through; brick and concrete cannot. The outer shell is all window.
func _make_materials() -> void:
	for axis in 2:
		var step := Vector2i(1, 0) if axis == 0 else Vector2i(0, 1)
		var side := Vector2i(step.y, step.x)
		for j in range(1, (H if axis == 0 else W) - 1):
			var run: Array[Vector2i] = []
			for i in range(1, W if axis == 0 else H):
				var c := step * i + side * j
				if part_of_wall(c):
					run.append(c)
					# Where four walls meet, the two halves are separate walls and may differ.
					if axis == 0 and run.size() > 1 and part_of_wall(c + step) and part_of_wall(c + side) and part_of_wall(c - side):
						_make_line(axis, run)
						run = [c]
					continue
				_make_line(axis, run)
				run = []
	# A cell stops bullets if any wall through it does.
	for z in range(1, H - 1):
		for x in range(1, W - 1):
			var i := z * W + x
			if type[i] == WALL and maxi(line[0][i], line[1][i]) == 1:
				type[i] = DRY
	for x in range(1, W - 1):
		type[x] = WINDOW
		type[(H - 1) * W + x] = WINDOW
	for z in range(1, H - 1):
		type[z * W] = WINDOW
		type[z * W + W - 1] = WINDOW


## Picks what one whole wall is made of. Server rooms are always behind something solid, and a lift has a shaft of its own.
func _make_line(axis: int, cells: Array[Vector2i]) -> void:
	if cells.size() < 2:
		return
	var side := Vector2i(0, 1) if axis == 0 else Vector2i(1, 0)
	var hall := 0
	var strong := false
	for c in cells:
		for q: Vector2i in [c + side, c - side]:
			var a := area_at[_ci(q)] if _inside(q) else -1
			if a >= 0:
				hall += int(areas[a].corridor)
				strong = strong or areas[a].kind == "server"
	var odds := lerpf(DRY_ODDS.x, DRY_ODDS.y, clampf(float(hall) / cells.size(), 0.0, 1.0))
	var kind := 1 if not strong and rng.randf() < odds else 3 if rng.randf() < 0.6 else 2
	for c in cells:
		line[axis][_ci(c)] = maxi(line[axis][_ci(c)], kind)


## Splits each side of the building into even panes, with a post wherever an inside wall arrives.
func _make_bays() -> void:
	for axis in 2:
		var n := W if axis == 0 else H
		for far in 2:
			var across := (H if axis == 0 else W) - 1 if far else 0
			var row := across - 1 if far else 1
			var posts := [0.25]
			for i in range(1, n - 1):
				var c := Vector2i(i, row) if axis == 0 else Vector2i(row, i)
				if type[_ci(c)] in [WALL, DRY] and line[1 - axis][_ci(c)] > 0:
					posts.append((i + 0.5) * CELL)
			posts.append(n * CELL - 0.25)
			for k in posts.size() - 1:
				var from: float = posts[k]
				var length: float = posts[k + 1] - from
				var panes := maxi(1, roundi(length / 2.0))
				for p in panes:
					bays.append({"axis": axis, "across": (across + 0.5) * CELL, "from": from + length * p / panes, "to": from + length * (p + 1) / panes, "cells": []})
			var b := bays.size() - 1
			for i in range(n - 1, -1, -1):
				while b > 0 and bays[b].axis == axis and bays[b].from > (i + 0.5) * CELL and bays[b - 1].axis == axis and is_equal_approx(bays[b - 1].across, bays[b].across):
					b -= 1
				var c := Vector2i(i, across) if axis == 0 else Vector2i(across, i)
				bays[b].cells.append(c)
				if type[_ci(c)] == WINDOW:
					bay_at[c] = b


## Smash the outer pane that contains a cell.
func break_window(c: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if type[_ci(c)] != WINDOW or broken.has(_ci(c)):
		return out
	for q: Vector2i in bays[bay_at[c]].cells if bay_at.has(c) else [c]:
		if type[_ci(q)] == WINDOW:
			broken[_ci(q)] = true
			out.append(q)
	return out


## How far a wall's face is from the middle of a cell. axis 0 is a face looking along x, 1 along z.
func face(c: Vector2i, axis: int) -> float:
	var i := _ci(c)
	var made: PackedByteArray = line[1 - axis]
	if made.size() > i and made[i] > 0:
		return HALF[made[i]]
	return HALF[1] if type[i] == DRY and made.is_empty() else HALF[0]


func _doors_of(id: int) -> Array:
	return doors.filter(func(d: Dictionary) -> bool: return d.a == id or d.b == id)


## Nav cells just inside each doorway: furniture may never cut these off from each other.
func _keys(a: Dictionary) -> PackedInt32Array:
	var out := PackedInt32Array()
	var r: Rect2i = a.rect
	for d in _doors_of(a.id):
		var across := Vector2i(0, 2) if d.axis == 0 else Vector2i(2, 0)
		for c: Vector2i in [d.cell + across, d.cell - across]:
			if r.has_point(c):
				out.append(_ci(c))
	if a.id == start_area:
		out.append(idx(start))
	if a.id == exit_area:
		out.append(idx(exit))
	return out


func _put(a: Dictionary, kind: String, r: Rect2i, tall := false, face := 0) -> bool:
	if not (a.rect as Rect2i).encloses(r):
		return false
	for z in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if type[z * W + x] != FLOOR or reserved[z * W + x]:
				return false
	_fill(r, TALL if tall else LOW)
	if not _room_connected(a):
		_fill(r, FLOOR)
		return false
	furniture.append({"kind": kind, "rect": r, "tall": tall, "face": face, "area": a.id})
	return true


func _fill(r: Rect2i, t: int) -> void:
	for z in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			type[z * W + x] = t
	_update_nav(r.grow(1))


func _room_connected(a: Dictionary) -> bool:
	var keys := _keys(a)
	if keys.is_empty():
		return true
	if a.corridor:
		return true # hallway props are 1 cell deep; the whole floor is re-checked at the end
	var r: Rect2i = a.rect
	var seen := {keys[0]: true}
	var q := [keys[0]]
	while not q.is_empty():
		var c: int = q.pop_back()
		for o: int in [1, -1, W, -W]:
			var n: int = c + o
			if nav[n] and not seen.has(n) and r.has_point(Vector2i(n % W, n / W)):
				seen[n] = true
				q.append(n)
	for k in keys:
		if not seen.has(k):
			return false
	return seen.size() > r.size.x * r.size.y / 7


func _along_wall(a: Dictionary, kind: String, length: int, depth: int, tall: bool) -> bool:
	var r: Rect2i = a.rect
	for t in 14:
		var side := rng.randi_range(0, 3)
		var q := Rect2i()
		if side % 2 == 0:
			if r.size.x <= length:
				continue
			q = Rect2i(rng.randi_range(r.position.x, r.end.x - length), r.position.y if side == 0 else r.end.y - depth, length, depth)
		else:
			if r.size.y <= length:
				continue
			q = Rect2i(r.end.x - depth if side == 1 else r.position.x, rng.randi_range(r.position.y, r.end.y - length), depth, length)
		if _backed(q, side) and _put(a, kind, q, tall, side):
			return true
	return false


## True if there is a wall all the way along behind something placed on this side of a room, rather than a doorway or
## the mouth of another hallway. Sides count round from the north.
func _backed(q: Rect2i, side: int) -> bool:
	var back: Vector2i = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)][side]
	for z in range(q.position.y, q.end.y):
		for x in range(q.position.x, q.end.x):
			var c := Vector2i(x, z) + back
			if not q.has_point(c) and (ways.has(c) or not (shell(c) or type[_ci(c)] in [WALL, DRY, GLASS])):
				return false
	return true


## Plants go where somebody would really stand one: tucked into a corner if there is one free, otherwise against a
## stretch of wall well clear of every doorway and junction, and never close to another plant.
func _plant(a: Dictionary) -> void:
	var r: Rect2i = a.rect
	var best := Vector2i(-1, -1)
	var best_side := 0
	var best_score := 2.0
	for z in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var c := Vector2i(x, z)
			if type[_ci(c)] != FLOOR or reserved[_ci(c)] or not (x in [r.position.x, r.end.x - 1] or z in [r.position.y, r.end.y - 1]):
				continue
			var walls: Array[int] = []
			for side in 4:
				if _backed(Rect2i(c, Vector2i.ONE), side):
					walls.append(side)
			var corner := walls.size() == 2 and (walls[1] - walls[0]) % 2 == 1
			if not corner and walls.size() != 1:
				continue
			var side: int = walls[0]
			# The wall has to carry on either side of it, so it never stands at the mouth of a hallway.
			var along := Vector2i(1, 0) if side % 2 == 0 else Vector2i(0, 1)
			var ok := true
			if not corner:
				for k in range(-3, 4):
					var q := c + along * k
					ok = ok and (not r.has_point(q) or _backed(Rect2i(q, Vector2i.ONE), side))
			var clear := 12.0
			for w: Vector2i in ways:
				clear = minf(clear, Vector2(w - c).length())
			var lonely := 14.0
			for f in furniture:
				if f.kind == "plant":
					lonely = minf(lonely, Vector2((f.rect as Rect2i).position - c).length())
			if not ok or clear < 3.5 or lonely < 7.0:
				continue
			var score := (6.0 if corner else 0.0) + clear * 0.35 + lonely * 0.2 + rng.randf() * 3.0
			if score > best_score:
				best_score = score
				best = c
				best_side = side
	if best.x >= 0:
		_put(a, "plant", Rect2i(best, Vector2i.ONE), false, best_side)


func _furnish(a: Dictionary) -> void:
	var r: Rect2i = a.rect
	var p := r.position
	var mid := r.get_center()
	match a.kind:
		"corridor":
			for i in maxi(1, maxi(r.size.x, r.size.y) / 16):
				_plant(a)
		"bullpen":
			var ox := (r.size.x - 4) % 7 / 2 + 2
			var oz := (r.size.y - 4) % 7 / 2 + 2
			for z in range(p.y + oz, r.end.y - 4, 7):
				for x in range(p.x + ox, r.end.x - 4, 7):
					if rng.randf() < 0.92:
						_put(a, "pod", Rect2i(x, z, 4, 4))
			_along_wall(a, "copier", 2, 2, false)
			_along_wall(a, "cabinet", 3, 1, true)
		"conference":
			var axis := 0 if r.size.x >= r.size.y else 1
			var s := Vector2i.ZERO
			s[axis] = clampi(r.size[axis] - 8, 3, 14)
			s[1 - axis] = 3 if r.size[1 - axis] < 14 else 4
			_put(a, "table", Rect2i(mid - s / 2, s))
			_along_wall(a, "credenza", 4, 1, false)
			_plant(a)
		"office", "boss":
			var big: bool = a.kind == "boss"
			var s := Vector2i(5, 2) if r.size.x >= r.size.y else Vector2i(2, 5)
			if not _put(a, "desk", Rect2i(mid - s / 2, s), false, 0 if s.x > s.y else 1):
				_put(a, "desk", Rect2i(mid - s / 2 + Vector2i(1, 1), s), false, 0 if s.x > s.y else 1)
			_along_wall(a, "bookshelf", 5, 1, true)
			_along_wall(a, "sofa", 4, 2, false)
			if big:
				_along_wall(a, "bookshelf", 5, 1, true)
				_along_wall(a, "bar", 4, 1, false)
			_plant(a)
		"break":
			_along_wall(a, "counter", 6, 2, false)
			_along_wall(a, "vending", 2, 2, true)
			_along_wall(a, "vending", 2, 2, true)
			for z in range(p.y + 4, r.end.y - 5, 6):
				for x in range(p.x + 4, r.end.x - 5, 6):
					_put(a, "round", Rect2i(x, z, 2, 2))
		"server", "storage":
			var kind := "rack" if a.kind == "server" else "shelf"
			for x in range(p.x + 3, r.end.x - 4, 5):
				var z := p.y + 3
				while z + 3 <= r.end.y - 3:
					if rng.randf() < 0.85:
						_put(a, kind, Rect2i(x, z, 2, 3), true)
					z += 3
			if a.kind == "storage":
				for i in 3:
					_along_wall(a, "crate", 2, 2, false)
		"lounge":
			for z in range(p.y + 3, r.end.y - 7, 9):
				for x in range(p.x + 3, r.end.x - 4, 8):
					_put(a, "sofa", Rect2i(x, z, 4, 2), false, 0)
					_put(a, "sofa", Rect2i(x, z + 5, 4, 2), false, 2)
			_along_wall(a, "bar", 6, 1, false)
			for i in 3:
				_plant(a)
		"lift":
			for i in 2:
				_plant(a)
			_along_wall(a, "sofa", 4, 2, false)


func _place_lamps() -> void:
	for a in areas:
		if not a.lit:
			continue
		var r: Rect2i = a.rect
		var size := Vector2(r.size) * CELL
		var nx := maxi(1, roundi(size.x / 6.5))
		var nz := maxi(1, roundi(size.y / 6.5))
		var color := Color(1.0, 0.8, 0.56)
		var energy := 1.0
		match a.kind:
			"corridor": color = Color(0.68, 0.82, 1.0); energy = 0.62
			"server": color = Color(0.25, 0.55, 1.0); energy = 0.6
			"break": color = Color(1.0, 0.9, 0.75)
			"lounge": color = Color(1.0, 0.45, 0.32); energy = 0.8
			"boss": color = Color(1.0, 0.72, 0.42); energy = 1.15
			"lift": color = Color(0.9, 0.95, 1.0); energy = 0.8
		for j in nz:
			for i in nx:
				var p := (Vector2(r.position) + Vector2(r.size) * Vector2((i + 0.5) / nx, (j + 0.5) / nz)) * CELL
				var c := cell_of(p)
				if cab.has(c):
					# Out from over the lift, which has a lamp of its own.
					p = center(c + lifts[cab[c]].out * 5)
				lamps.append({"pos": p, "color": color, "energy": energy, "range": 6.8, "corridor": a.corridor})
	for l in lifts:
		lamps.append({"pos": l.pos - Vector2(l.out) * 0.55, "color": Color(1.0, 0.86, 0.66), "energy": 0.85, "range": 4.4, "corridor": false})


func _place_terminal() -> void:
	var c := nearest_nav(center(areas[boss_area].rect.get_center()))
	for f in furniture:
		if f.area == boss_area and f.kind == "desk":
			var r: Rect2i = f.rect
			c = nearest_nav((Vector2(r.position) + Vector2(r.size) * 0.5) * CELL)
			terminal = (Vector2(r.position) + Vector2(r.size) * 0.5) * CELL
			return
	terminal = center(c)


# ------------------------------------------------------------------- queries

func _shuffle(arr: Array) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t: Variant = arr[i]
		arr[i] = arr[j]
		arr[j] = t


func _inside(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < W and c.y < H


func _ci(c: Vector2i) -> int:
	return c.y * W + c.x


func center(c: Vector2i) -> Vector2:
	return (Vector2(c) + Vector2(0.5, 0.5)) * CELL


func cell_of(p: Vector2) -> Vector2i:
	return Vector2i(clampi(int(p.x / CELL), 0, W - 1), clampi(int(p.y / CELL), 0, H - 1))


func idx(p: Vector2) -> int:
	return _ci(cell_of(p))


func area_of(p: Vector2) -> int:
	return area_at[idx(p)]


func _update_nav(r: Rect2i) -> void:
	r = r.intersection(Rect2i(1, 1, W - 2, H - 2))
	for z in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var i := z * W + x
			nav[i] = 0 if (type[i] | type[i - 1] | type[i + 1] | type[i - W] | type[i + W]
				| type[i - W - 1] | type[i - W + 1] | type[i + W - 1] | type[i + W + 1]) else 1
			if not nav[i] and not gaps.is_empty() and type[i] == FLOOR and _through_gap(x, z):
				nav[i] = 1


## Holes in walls are narrower than doorways. People still go through them, brushing the broken edges.
func _through_gap(x: int, z: int) -> bool:
	var near := false
	for j in range(-1, 2):
		for i in range(-1, 2):
			var c := Vector2i(x + i, z + j)
			if type[_ci(c)] == FLOOR:
				near = near or gaps.has(c)
			elif not (gaps.has(c + Vector2i(1, 0)) or gaps.has(c - Vector2i(1, 0)) or gaps.has(c + Vector2i(0, 1)) or gaps.has(c - Vector2i(0, 1))):
				return false
	return near


func flood(from: Vector2i) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(W * H)
	out.fill(-1)
	var s := _ci(from)
	if not nav[s]:
		s = _ci(nearest_nav(center(from)))
	var q := PackedInt32Array([s])
	out[s] = 0
	var h := 0
	while h < q.size():
		var c := q[h]
		h += 1
		for o: int in [1, -1, W, -W]:
			var n := c + o
			if nav[n] and out[n] < 0:
				out[n] = out[c] + 1
				q.append(n)
	return out


func _usable(i: int) -> bool:
	return nav[i] and (reach.is_empty() or reach[i] >= 0)


func nearest_nav(p: Vector2) -> Vector2i:
	var c := cell_of(p)
	if _usable(_ci(c)):
		return c
	for r in range(1, 14):
		var best := Vector2i(-1, -1)
		var bd := 1 << 30
		for j in range(-r, r + 1):
			for i in range(-r, r + 1):
				if maxi(absi(i), absi(j)) != r:
					continue
				var n := c + Vector2i(i, j)
				if _inside(n) and _usable(_ci(n)) and i * i + j * j < bd:
					bd = i * i + j * j
					best = n
		if best.x >= 0:
			return best
	return c


func _setup_astar() -> void:
	astar.region = Rect2i(0, 0, W, H)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.update()
	for z in H:
		for x in W:
			if not nav[z * W + x]:
				astar.set_point_solid(Vector2i(x, z))


func find_path(a: Vector2, b: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	var cells := astar.get_id_path(nearest_nav(a), nearest_nav(b))
	if cells.is_empty():
		return out
	var i := 0
	while i < cells.size() - 1:
		var j := mini(cells.size() - 1, i + 24)
		while j > i + 1 and not _nav_clear(cells[i], cells[j]):
			j = i + (j - i) / 2
		out.append(center(cells[j]))
		i = j
	if out.is_empty():
		out.append(center(cells[0]))
	return out


func _nav_clear(a: Vector2i, b: Vector2i) -> bool:
	var n := maxi(absi(b.x - a.x), absi(b.y - a.y)) * 2
	for i in range(1, n):
		var p := Vector2(a).lerp(Vector2(b), float(i) / n).round()
		if not nav[int(p.y) * W + int(p.x)]:
			return false
	return true


## Distance along `dir` until a cell in `mask` or a shut door is hit.
func cast(o: Vector2, dir: Vector2, max_d: float, mask: int, shut_doors := true) -> float:
	var cx := int(o.x / CELL)
	var cz := int(o.y / CELL)
	var sx := 1 if dir.x > 0.0 else -1
	var sz := 1 if dir.y > 0.0 else -1
	var ddx := absf(CELL / dir.x) if absf(dir.x) > 1e-6 else 1e9
	var ddz := absf(CELL / dir.y) if absf(dir.y) > 1e-6 else 1e9
	var tx := ddx * ((cx + 1 - o.x / CELL) if sx > 0 else (o.x / CELL - cx))
	var tz := ddz * ((cz + 1 - o.y / CELL) if sz > 0 else (o.y / CELL - cz))
	while true:
		var t: float
		if tx < tz:
			t = tx
			tx += ddx
			cx += sx
		else:
			t = tz
			tz += ddz
			cz += sz
		if t >= max_d:
			return max_d
		if cx < 0 or cz < 0 or cx >= W or cz >= H:
			return t
		var i := cz * W + cx
		if (mask >> type[i]) & 1:
			return t
		if shut_doors and door_at[i] >= 0 and doors[door_at[i]].open < 0.45:
			return t
	return max_d


func los(a: Vector2, b: Vector2, mask: int) -> bool:
	var d := a.distance_to(b)
	return d < 0.05 or cast(a, (b - a) / d, d, mask) >= d


func contains(p: Vector2) -> bool:
	return p.x >= 0.0 and p.y >= 0.0 and p.x < W * CELL and p.y < H * CELL


## 0 = pitch dark, 1 = directly under a lamp.
func light_at(p: Vector2) -> float:
	var sum := 0.0
	for l in lamps:
		var d: float = p.distance_to(l.pos)
		if d < l.range and los(l.pos, p, SEE_OVER):
			sum += l.energy * (1.0 - d / l.range) * 1.6
	return clampf(sum, 0.0, 1.0)


func move_circle(pos: Vector2, delta: Vector2, r: float) -> Vector2:
	var steps := maxi(1, ceili(delta.length() / 0.2))
	for s in steps:
		pos += delta / steps
		for it in 2:
			for z in range(int((pos.y - r) / CELL), int((pos.y + r) / CELL) + 1):
				for x in range(int((pos.x - r) / CELL), int((pos.x + r) / CELL) + 1):
					if _inside(Vector2i(x, z)) and type[z * W + x] == FLOOR:
						continue
					var near := Vector2(clampf(pos.x, x * CELL, (x + 1) * CELL), clampf(pos.y, z * CELL, (z + 1) * CELL))
					var d := pos.distance_to(near)
					if d < r and d > 1e-5:
						pos = near + (pos - near) / d * r
	return pos


## Break a run of glass around a cell. Returns the cells that shattered.
func shatter(at: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for step: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
		for s: int in [-1, 1]:
			for k in range(1, 3):
				var c := at + step * k * s
				if not _inside(c) or type[_ci(c)] != GLASS:
					break
				out.append(c)
	out.append(at)
	for c in out:
		type[_ci(c)] = FLOOR
	_reopen(out)
	return out


## Cells have been opened up or closed off: work out again where people can walk.
func _reopen(cells: Array) -> void:
	for c: Vector2i in cells:
		_update_nav(Rect2i(c, Vector2i.ONE).grow(1))
		for z in range(c.y - 1, c.y + 2):
			for x in range(c.x - 1, c.x + 2):
				if _inside(Vector2i(x, z)):
					if nav[z * W + x] and reach.size() > z * W + x and reach[z * W + x] < 0:
						reach[z * W + x] = 9999
					if astar.is_in_bounds(x, z):
						astar.set_point_solid(Vector2i(x, z), nav[z * W + x] == 0)


# ------------------------------------------------------------ breaking walls

## Drywall that can come down. The corners where walls meet are boxed in with studs and hold, and so do the frames
## either side of a doorway and the wall behind a lift.
func breakable(c: Vector2i) -> bool:
	return _flimsy(c) and (_flimsy(c + Vector2i(1, 0)) or _flimsy(c - Vector2i(1, 0)) or _flimsy(c + Vector2i(0, 1)) or _flimsy(c - Vector2i(0, 1)) or _beside_gap(c))


func _flimsy(c: Vector2i) -> bool:
	if not _inside(c) or shell(c) or type[_ci(c)] != DRY:
		return false
	var e := Vector2i(1, 0)
	var s := Vector2i(0, 1)
	for q: Vector2i in [c + e, c - e, c + s, c - s]:
		if ways.has(q) or cab.has(q):
			return false
	var x := _upright(c + e) or _upright(c - e)
	var z := _upright(c + s) or _upright(c - s)
	return not (x and z)


func _upright(c: Vector2i) -> bool:
	return _inside(c) and (type[_ci(c)] in [WALL, DRY, GLASS] or gaps.has(c)) and not shell(c)


func _beside_gap(c: Vector2i) -> bool:
	return gaps.has(c + Vector2i(1, 0)) or gaps.has(c - Vector2i(1, 0)) or gaps.has(c + Vector2i(0, 1)) or gaps.has(c - Vector2i(0, 1))


## Knock a piece of drywall about. `force` 1 is enough to bring it down on its own, and the pieces beside it feel some.
## Returns the cells that came down: always enough for somebody to walk through.
func batter(c: Vector2i, force: float) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if not _inside(c) or type[_ci(c)] != DRY or wear.size() <= _ci(c):
		return out
	var ways_on: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	for d: Vector2i in [Vector2i.ZERO] + ways_on:
		var q := c + d
		if _inside(q) and type[_ci(q)] == DRY:
			var most := 1.0 if d == Vector2i.ZERO and breakable(q) else 0.9
			wear[_ci(q)] = maxf(wear[_ci(q)], minf(most, wear[_ci(q)] + force * (1.0 if d == Vector2i.ZERO else SPREAD)))
	if wear[_ci(c)] < 0.999:
		return out
	out.append(c)
	if not _beside_gap(c):
		# On its own a piece is too narrow to get through, so the weaker one beside it comes down as well.
		var mate := Vector2i.ZERO
		for d in ways_on:
			if _flimsy(c + d) and (mate == Vector2i.ZERO or wear[_ci(c + d)] > wear[_ci(c + mate)]):
				mate = d
		out.append(c + mate)
	for q in out:
		type[_ci(q)] = FLOOR
		wear[_ci(q)] = 1.0
		gaps[q] = true
	for q in out:
		for d in ways_on:
			if _inside(q + d) and type[_ci(q + d)] == DRY:
				wear[_ci(q + d)] = maxf(wear[_ci(q + d)], 0.3)
	_reopen(out)
	return out


func random_point(area_id: int) -> Vector2:
	var r: Rect2i = areas[area_id].rect
	for i in 40:
		var c := Vector2i(rng.randi_range(r.position.x, r.end.x - 1), rng.randi_range(r.position.y, r.end.y - 1))
		if nav[_ci(c)] and reach[_ci(c)] >= 0 and not cab.has(c):
			return center(c)
	return center(nearest_nav(center(r.get_center())))
