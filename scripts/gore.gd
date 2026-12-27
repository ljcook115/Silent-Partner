class_name Gore
extends Node3D
## Blood. Everything in the air is simulated on the graphics card by shaders/blood_sim.glsl: thousands of drops with
## weight and drag, squirts that hold together as strings until they stretch and snap, splashes, and runs down walls.
## Here is what each kind of hit throws (a "jet"), wounds that keep pumping, and the marks that aren't from a drop:
## pools, footprints, smears, slaps, bullet holes and glass. shaders/stain.gdshader draws them all, and makes wet blood
## throb with the music.

const MAX_MARKS := 1200           # laid down from here
const MAX_STAINS := 24000         # laid down by drops
const SLOTS := 8192               # drops thrown by jets
const SPLASHES := 4096            # drops thrown up by other drops landing
const MAX_JETS := 64              # in one frame. The rest wait for the next
const JET_SIZE := 96              # bytes
const LINGER := 9.0               # seconds until the last drop has surely landed and stopped running
enum { DROP, POOL, RUN, PRINT, SMEAR, HOLE, SHARDS, SPLAT }

static var sim_shader := RID()
static var sim_pipe := RID()

var level: Level
var now := 0.0
var rng := RandomNumberGenerator.new()
var marks := MultiMesh.new()
var stains := MultiMesh.new()
var drops := MultiMesh.new()
var stain_mat := ShaderMaterial.new()
var drop_mat := ShaderMaterial.new()
var used := 0
var cursor := 0
var pools: Array[Dictionary] = []     # {pos, r, born}
var wet := {}                         # walker id -> bloody steps left
var left_foot := {}
var spurts: Array[Dictionary] = []    # wounds still pumping, see spurt()
var drips: Array[Dictionary] = []     # wounds that only drip now
var beat := 0.0                       # the music, from main.gd
var heart := 0.0                      # keeps time when there is no music
var bat := 0.0                        # how bloody the bat is, 0 to 1
var bat_was := Vector3.INF            # where its tip was last frame

var jets: Array[PackedByteArray] = []
var slot := 0
var jet_id := 0
var tick := 0
var busy := 0.0                       # when everything thrown so far will have come to rest
var shut := {}                        # door -> closed tight, so blood lands on it
var swung := PackedFloat32Array()     # how far each door was open last frame
var hinges: Image                     # two leaves a door: where it hangs and how far it has turned
var hinge_tex: ImageTexture
# Simulation resources, owned by the render thread
var rd: RenderingDevice
var bufs: Array[RID] = []             # drops, births, grid, jets, tally
var params := RID()
var group := RID()


func setup(l: Level, wreck: Wreckage = null) -> void:
	level = l
	var size := Vector3(l.W * Level.CELL, 6, l.H * Level.CELL)
	stain_mat.shader = load("res://shaders/stain.gdshader")
	drop_mat.shader = load("res://shaders/blood_drop.gdshader")
	var quad := PlaneMesh.new()
	quad.size = Vector2.ONE
	_node(stains, quad, MAX_STAINS, true, stain_mat, size)
	_node(marks, quad, MAX_MARKS, true, stain_mat, size)
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	ball.radial_segments = 8
	ball.rings = 4
	_node(drops, ball, SLOTS + SPLASHES, false, drop_mat, size)
	hinges = Image.create(maxi(1, l.doors.size() * 2), 1, false, Image.FORMAT_RGBAF)
	hinge_tex = ImageTexture.create_from_image(hinges)
	stain_mat.set_shader_parameter("hinges", hinge_tex)
	if wreck:
		wreck.wire(stain_mat)
	swung.resize(l.doors.size())
	swung.fill(-1.0)
	_doors()
	rd = RenderingServer.get_rendering_device()
	if rd:
		RenderingServer.call_on_render_thread(_make.bind(_grid().to_byte_array(), stains.get_rid(), drops.get_rid()))


func _node(mm: MultiMesh, mesh: Mesh, count: int, custom: bool, m: Material, size: Vector3) -> void:
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = custom
	mm.mesh = mesh
	mm.instance_count = count
	mm.visible_instance_count = 0
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.material_override = m
	n.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.custom_aabb = AABB(Vector3(-20, -60, -20), size + Vector3(40, 70, 40))
	add_child(n)


## What a drop needs to know about a cell: how high it reaches, how far each face is from the middle (looking along x,
## then along z, negative for a window standing on a sill) and which door leaf fills it.
func _cell(i: int) -> Array:
	var t := level.type[i]
	var c := Vector2i(i % level.W, i / level.W)
	var d := level.door_at[i]
	if d >= 0 and shut.get(d, false):
		var door: Dictionary = level.doors[d]
		var k: int = c[door.axis] - door.cell[door.axis]
		return [2.1, 0.045, 0.045, 1 + d * 4 + (2 + door.axis if k == 0 else 1 if k > 0 else 0)]
	if t in [Level.WALL, Level.DRY]:
		return [Level.TOP[t], level.face(c, 0), level.face(c, 1), 0]
	if t == Level.GLASS:
		return [Level.TOP[t], 0.03, 0.03, 0]
	if t == Level.WINDOW and not level.broken.has(i):
		return [2.4, -0.03, -0.03, 0]
	return [Level.TOP[t], 0.25, 0.25, 0]


func _grid() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for i in level.W * level.H:
		out.append_array(_cell(i))
	return out


## Glass or a window has gone, and the blood on it goes too.
func broke(cells: Array) -> void:
	for c: Vector2i in cells:
		_update(c.y * level.W + c.x)
	if rd:
		RenderingServer.call_on_render_thread(_wipe)


## Doors that slide rather than swing have opened or closed.
func moved(cells: Array) -> void:
	for c: Vector2i in cells:
		_update(c.y * level.W + c.x)


func _update(i: int) -> void:
	if rd:
		RenderingServer.call_on_render_thread(_patch.bind(i * 16, PackedFloat32Array(_cell(i)).to_byte_array()))


## Doors carry the blood on them round as they open, and only catch more once they have closed.
func _doors() -> void:
	var moved := false
	for i in level.doors.size():
		var d: Dictionary = level.doors[i]
		if not d.hinged or swung[i] == d.open:
			continue
		swung[i] = d.open
		moved = true
		var a: float = ease(d.open, 0.5) * 1.75 * d.side * (-1.0 if d.axis == 0 else 1.0)
		for k in 2:
			var s := -0.75 if k == 0 else 0.75
			hinges.set_pixel(i * 2 + k, 0, Color(d.pos.x + (s if d.axis == 0 else 0.0), d.pos.y + (0.0 if d.axis == 0 else s), a if k == 0 else -a))
		var closed: bool = d.open < 0.04
		if shut.get(i, false) != closed:
			shut[i] = closed
			for k in range(-1, 2):
				var c: Vector2i = d.cell + (Vector2i(k, 0) if d.axis == 0 else Vector2i(0, k))
				_update(c.y * level.W + c.x)
	if moved:
		hinge_tex.update(hinges)


# ------------------------------------------------------------------ marks

## `along` is the +x of the stain, `length` its size that way and `width` across.
func stain(kind: int, at: Vector3, normal: Vector3, along: Vector3, length: float, width: float, param := 0.0) -> void:
	along = (along - normal * along.dot(normal)).normalized()
	if along == Vector3.ZERO:
		along = Vector3.RIGHT if absf(normal.x) < 0.5 else Vector3.BACK
	var b := Basis(along * length, normal, along.cross(normal) * width)
	marks.set_instance_transform(cursor, Transform3D(b, at + normal * 0.0062))
	marks.set_instance_custom_data(cursor, Color(rng.randf(), now, kind + _leaf(at, normal) * 16, param))
	cursor = (cursor + 1) % MAX_MARKS
	used = mini(used + 1, MAX_MARKS)
	marks.visible_instance_count = used


## Which door leaf this spot is on, counting from 1, or 0.
func _leaf(at: Vector3, normal: Vector3) -> int:
	var q := Vector2(at.x - normal.x * 0.04, at.z - normal.z * 0.04)
	if absf(normal.y) > 0.5 or not level.contains(q):
		return 0
	var d := level.door_at[level.idx(q)]
	if d < 0:
		return 0
	var door: Dictionary = level.doors[d]
	return d * 2 + (1 if q[door.axis] < door.pos[door.axis] else 2)


func _spin() -> Vector3:
	return Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU)


func _open(at: Vector2) -> bool:
	return level.contains(at) and level.type[level.idx(at)] == Level.FLOOR


func pool(at: Vector2, size: float) -> void:
	if _open(at):
		stain(POOL, Vector3(at.x, 0, at.y), Vector3.UP, _spin(), size * 2.2, size * rng.randf_range(1.7, 2.2), 1.0)
		pools.append({"pos": at, "r": size * 0.68, "born": now})


func smear(from: Vector2, to: Vector2, strength: float) -> void:
	var d := to - from
	stain(SMEAR, Vector3((from.x + to.x) * 0.5, 0, (from.y + to.y) * 0.5), Vector3.UP, Vector3(d.x, 0, d.y), d.length() + 0.35, 0.42, strength)


## Someone put a foot down. Shoes that have been in a pool leave prints until they wear clean, and kick some of it up.
func step(id: int, at: Vector2, ang: float, speed := 0.0) -> void:
	var f := Vector2.from_angle(ang)
	for p in pools:
		if p.pos.distance_to(at) < p.r * (1.0 - exp(-(now - p.born) * 0.42)):
			wet[id] = 9
			if speed > 2.0:
				jet(Vector3(at.x, 0.03, at.y), Vector3(f.x * 0.6, 0.8, f.y * 0.6).normalized(), 14, 50.0, Vector2(0.8, 2.6), Vector2(0.006, 0.020), 2.0, Vector3(f.x, 0, f.y) * speed * 0.35)
			break
	if wet.get(id, 0) <= 0:
		return
	var s := 1.0 if left_foot.get(id, false) else -1.0
	left_foot[id] = s < 0.0
	var q := at + Vector2(-f.y, f.x) * 0.10 * s
	stain(PRINT, Vector3(q.x, 0, q.y), Vector3.UP, Vector3(f.x, 0, f.y), 0.30, 0.11, wet[id] / 9.0)
	wet[id] -= 1


func hole(at: Vector3, normal: Vector3, kind: String) -> void:
	stain(HOLE, at, normal, Vector3.UP, rng.randf_range(0.10, 0.15), 0.12, {"dry": 1.0, "door": 2.0, "wood": 2.0}.get(kind, 0.0))


func shards(at: Vector2, size: float) -> void:
	stain(SHARDS, Vector3(at.x, 0, at.y), Vector3.UP, _spin(), size, size)


# ------------------------------------------------------------------ what leaves a wound

## Throws `n` drops in a cone. `rare` is how unusual the big ones are. `strung` makes it a squirt, one drop strung to the
## next, with `span` seconds between the first and the last. Returns the slot of the last one.
func jet(at: Vector3, dir: Vector3, n: int, cone: float, speed: Vector2, size: Vector2, rare := 3.0, carry := Vector3.ZERO, strung := false, span := 0.0, clock := 0.0, follow := -1, seed_ := -1.0, id := -1) -> int:
	if n <= 0 or not rd:
		return -1
	n = mini(n, 1024)
	if id < 0:
		jet_id += 1
		id = jet_id
	var b := PackedFloat32Array([at.x, at.y, at.z, clock, dir.x, dir.y, dir.z, deg_to_rad(cone), carry.x, carry.y, carry.z, span,
		speed.x, speed.y, size.x, size.y, rare, rng.randf() if seed_ < 0.0 else seed_, 1.0 if strung else 0.0, 0.0]).to_byte_array()
	b.append_array(PackedInt32Array([slot, n, follow, id]).to_byte_array())
	jets.append(b)
	slot = (slot + n) % SLOTS
	busy = now + LINGER
	return (slot - 1 + SLOTS) % SLOTS


## One burst that holds together: a rope of blood that whips about, then snaps into beads.
func squirt(at: Vector3, dir: Vector3, n: int, speed: Vector2, size: Vector2, carry := Vector3.ZERO, sway := 13.0) -> void:
	jet(at, dir, n, sway, speed, size, 1.0, carry, true, n * 0.0028)


## A direction somewhere inside a cone.
func _near(axis: Vector3, degrees: float) -> Vector3:
	var side := axis.cross(Vector3.UP if absf(axis.y) < 0.9 else Vector3.RIGHT).normalized()
	return axis.rotated(side, deg_to_rad(degrees) * sqrt(rng.randf())).rotated(axis, rng.randf() * TAU)


## A bullet or something heavy going through someone. Most of it leaves with the blow: mist, drops, clots and a few ropes.
## Some comes back the way it came.
func shot(at: Vector3, dir: Vector3, part: String) -> void:
	var heavy := 1.5 if part == "head" else 0.6 if part in ["arm", "leg"] else 1.0
	var out := (dir + Vector3.UP * 0.10).normalized()
	var from := at + dir * 0.12
	jet(from, out, int(210 * heavy), 29.0, Vector2(4.0, 20.0), Vector2(0.005, 0.013), 2.0)
	jet(from, out, int(95 * heavy), 23.0, Vector2(3.0, 14.0), Vector2(0.011, 0.036), 3.0)
	jet(from, out, int(11 * heavy), 17.0, Vector2(3.0, 8.5), Vector2(0.036, 0.066), 1.5)
	for i in roundi(4 * heavy):
		squirt(from, _near(out, 24.0), rng.randi_range(18, 34), Vector2(4.0, 11.0), Vector2(0.012, 0.028))
	jet(at - dir * 0.12, -dir, int(50 * heavy), 55.0, Vector2(1.5, 6.5), Vector2(0.006, 0.019), 3.0)
	for i in roundi(1.4 * heavy):
		squirt(at - dir * 0.12, _near(-dir, 40.0), 14, Vector2(2.0, 4.5), Vector2(0.010, 0.020))


## A fist, boot or bat across the face: spit and a thin rope of blood the way the head turns.
func spit(at: Vector3, dir: Vector3, hard: float) -> void:
	var out := (dir + Vector3.UP * 0.25).normalized()
	jet(at, out, int(34 * hard), 32.0, Vector2(1.5, 7.0), Vector2(0.005, 0.017), 3.0)
	for i in ceili(hard):
		squirt(at, _near(out, 26.0), 16, Vector2(2.5, 5.5), Vector2(0.008, 0.016))


## Blood falling off a moving body, `rate` drops a second.
func bleed(at: Vector3, vel: Vector3, rate: float, dt: float) -> void:
	var n := rate * dt
	jet(at, Vector3.UP, int(n) + int(rng.randf() < fposmod(n, 1.0)), 80.0, Vector2(0.1, 1.2), Vector2(0.010, 0.034), 2.0, vel * 0.5, false, dt)


## An open wound that pumps in time with the music. `where` returns [position, direction, velocity], or nothing once
## whoever it was has gone.
func spurt(where: Callable, seconds: float, power: float) -> void:
	jet_id += 1
	spurts.append({"where": where, "left": seconds, "len": seconds, "power": power, "clock": 0.0, "last": -1, "seed": rng.randf(), "id": jet_id, "owed": 0.0})


## A wound that drips for `seconds`, leaving a trail.
func drip(where: Callable, seconds: float) -> void:
	drips.append({"where": where, "left": seconds, "len": seconds})


func _pump(dt: float) -> void:
	heart += dt
	var push := beat if beat > 0.0 else exp(-fposmod(heart * 2.1, 1.0) * 4.5)
	for s in spurts:
		var w: Array = s.where.call()
		s.left -= dt
		if w.is_empty() or s.left <= 0.0:
			s.left = 0.0
			continue
		var fade: float = sqrt(s.left / s.len) * s.power
		var force: float = fade * (0.22 + 0.78 * push)
		s.owed += dt * (60.0 + 330.0 * force)
		var n := int(s.owed)
		s.owed -= n
		if n > 0:
			s.last = jet(w[0], w[1], n, 9.0, Vector2(0.9, 1.3) + Vector2(4.0, 5.0) * force, Vector2(0.008, 0.013) + Vector2(0.006, 0.016) * force,
				1.0, w[2] * 0.6, true, dt, s.clock, s.last, s.seed, s.id)
		s.clock += dt
	spurts = spurts.filter(func(s: Dictionary) -> bool: return s.left > 0.0)
	for s in drips:
		var w: Array = s.where.call()
		s.left = s.left - dt if not w.is_empty() else 0.0
		if s.left > 0.0:
			bleed(w[0], w[2], 9.0 * s.left / s.len, dt)
	drips = drips.filter(func(s: Dictionary) -> bool: return s.left > 0.0)


## Something bloody hits a wall or the floor hard enough to leave its shape there.
func slap(at: Vector3, force: float) -> void:
	var p := Vector2(at.x, at.z)
	var size := rng.randf_range(0.42, 0.62) * (0.6 + 0.6 * force)
	if at.y < 0.35:
		if _open(p):
			stain(SPLAT, Vector3(at.x, 0, at.z), Vector3.UP, _spin(), size * 1.25, size * 1.25, force)
			jet(Vector3(at.x, 0.05, at.z), Vector3.UP, int(70 * force), 74.0, Vector2(0.8, 4.2), Vector2(0.006, 0.026), 2.5)
			for i in roundi(3 * force):
				squirt(Vector3(at.x, 0.05, at.z), _near(Vector3.UP, 75.0), 16, Vector2(2.0, 4.0), Vector2(0.010, 0.020))
		return
	for n: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		var c := level.cell_of(p - n * 0.34)
		var i := c.y * level.W + c.x
		if not level.contains(p - n * 0.34) or not level.type[i] in [Level.WALL, Level.DRY, Level.TALL, Level.CAB]:
			continue
		var axis := 0 if n.x != 0.0 else 1
		var q := p
		q[axis] = level.center(c)[axis] + n[axis] * float(_cell(i)[1 + axis])
		var normal := Vector3(n.x, 0, n.y)
		var face := Vector3(q.x, clampf(at.y, 0.3, 2.0), q.y)
		stain(SPLAT, face, normal, Vector3.DOWN, size * 1.3, size, force)
		jet(face + normal * 0.03, normal, int(60 * force), 70.0, Vector2(0.8, 3.6), Vector2(0.006, 0.024), 2.5)
		# Back at the wall, so some of it runs.
		jet(face + normal * 0.10, -normal, int(16 * force), 45.0, Vector2(1.0, 2.0), Vector2(0.016, 0.034), 1.5)
		return


## The bat's tip this frame. While it is bloody, a swing throws an arc off the end.
func swing(tip: Vector3, dt: float, swinging: bool) -> void:
	var v := (tip - bat_was) / dt if bat_was != Vector3.INF and dt > 0.0 else Vector3.ZERO
	bat_was = tip
	if not swinging or bat <= 0.02 or v.length() < 5.0 or v.length() > 60.0:
		return
	jet(tip, v.normalized(), ceili(bat * dt * 420.0), 9.0, Vector2(0.0, 0.5), Vector2(0.007, 0.022), 2.0, v * 0.45, false, dt)
	bat = maxf(0.0, bat - dt * 0.9)


# ------------------------------------------------------------------ each frame

## How the music sounds right now, and the colour of the light strips it drives. Called even while the game is paused.
func pulse(beat_: float, glow: Color) -> void:
	beat = beat_
	for m: ShaderMaterial in [stain_mat, drop_mat]:
		m.set_shader_parameter("beat", beat_)
		m.set_shader_parameter("glow", glow)


func step_drops(dt: float) -> void:
	now += dt
	stain_mat.set_shader_parameter("now", now)
	_doors()
	_pump(dt)
	var awake := now < busy and rd != null
	drops.visible_instance_count = -1 if awake else 0
	if not awake:
		return
	stains.visible_instance_count = -1
	var batch := PackedByteArray()
	var n := mini(jets.size(), MAX_JETS)
	for i in n:
		batch.append_array(jets[i])
	jets = jets.slice(n)
	tick += 1
	var p := PackedFloat32Array([dt, now, tick, n, level.W, level.H, Level.CELL, 0.0]).to_byte_array()
	p.append_array(PackedInt32Array([SLOTS, SPLASHES, MAX_STAINS, 0]).to_byte_array())
	RenderingServer.call_on_render_thread(_run.bind(p, batch))


# ------------------------------------------------------- runs on the render thread

func _make(grid: PackedByteArray, stains_: RID, drops_: RID) -> void:
	if not sim_pipe.is_valid():
		var file: RDShaderFile = load("res://shaders/blood_sim.glsl")
		sim_shader = rd.shader_create_from_spirv(file.get_spirv())
		sim_pipe = rd.compute_pipeline_create(sim_shader)
	for bytes: int in [(SLOTS + SPLASHES) * 64, SPLASHES * 32, grid.size(), MAX_JETS * JET_SIZE, 16]:
		bufs.append(rd.storage_buffer_create(bytes))
		rd.buffer_clear(bufs[-1], 0, bytes)
	rd.buffer_update(bufs[2], 0, grid.size(), grid)
	params = rd.uniform_buffer_create(48)
	var shown := RenderingServer.multimesh_get_buffer_rd_rid(drops_)
	var laid := RenderingServer.multimesh_get_buffer_rd_rid(stains_)
	rd.buffer_clear(shown, 0, (SLOTS + SPLASHES) * 48)
	rd.buffer_clear(laid, 0, MAX_STAINS * 64)
	var us: Array[RDUniform] = []
	for id: RID in [bufs[0], bufs[1], bufs[2], bufs[3], shown, laid, bufs[4], params]:
		var u := RDUniform.new()
		u.uniform_type = RenderingDevice.UNIFORM_TYPE_UNIFORM_BUFFER if id == params else RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER
		u.binding = us.size()
		u.add_id(id)
		us.append(u)
	group = rd.uniform_set_create(us, sim_shader, 0)


func _patch(offset: int, bytes: PackedByteArray) -> void:
	if bufs.size() > 2:
		rd.buffer_update(bufs[2], offset, bytes.size(), bytes)


func _run(p: PackedByteArray, batch: PackedByteArray) -> void:
	if not group.is_valid():
		return
	rd.buffer_update(params, 0, p.size(), p)
	rd.buffer_clear(bufs[4], 8, 4)
	if batch.size() > 0:
		rd.buffer_update(bufs[3], 0, batch.size(), batch)
	var l := rd.compute_list_begin()
	_pass(l, 0, SLOTS + SPLASHES)
	rd.compute_list_add_barrier(l)
	_pass(l, 1, SLOTS + SPLASHES)
	rd.compute_list_end()


func _wipe() -> void:
	if not group.is_valid() or tick == 0:
		return
	var l := rd.compute_list_begin()
	_pass(l, 2, MAX_STAINS)
	rd.compute_list_end()


func _pass(l: int, n: int, count: int) -> void:
	rd.compute_list_bind_compute_pipeline(l, sim_pipe)
	rd.compute_list_bind_uniform_set(l, group, 0)
	rd.compute_list_set_push_constant(l, PackedInt32Array([n, 0, 0, 0]).to_byte_array(), 16)
	rd.compute_list_dispatch(l, ceili(count / 64.0), 1, 1)


## Tests: [stains laid, splashes, drops in the air], straight from the graphics card.
func tally() -> PackedInt32Array:
	return rd.buffer_get_data(bufs[4]).to_int32_array() if rd and bufs.size() > 4 else PackedInt32Array([0, 0, 0, 0])


static func _free_all(device: RenderingDevice, set_: RID, ids: Array) -> void:
	# The set goes by itself once the MultiMeshes it writes to have gone.
	if set_.is_valid() and device.uniform_set_is_valid(set_):
		device.free_rid(set_)
	for id: RID in ids:
		if id.is_valid():
			device.free_rid(id)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and rd:
		RenderingServer.call_on_render_thread(_free_all.bind(rd, group, [params] + bufs))
