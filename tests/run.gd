extends SceneTree
## Headless checks, run in parallel by tests/run.ps1
## Generates many floors, verifies they are winnable, and has a bot play them.

var fails := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("FAIL  ", what)


## Runs on the first frame, once nodes can enter the tree.
func _process(_dt: float) -> bool:
	var args := OS.get_cmdline_user_args()
	var part := args[0] if args.size() > 0 else "gen"
	var shard := int(args[1]) if args.size() > 1 else 0
	match part:
		"gen": _gen(shard)
		"walls": _walls(shard)
		"idle": _idle(shard)
		"bot": _bots(shard)
		"rules": _rules()
		"guns": _arsenal()
		"wreck": _wreck()
	print(part, shard, " RESULT: ", "ALL PASS" if fails == 0 else "%d FAILED" % fails)
	quit(1 if fails else 0)
	return true


const IDLE := {"move": Vector2.ZERO, "aim": Vector2.ZERO, "fire": false, "melee": false, "sneak": false,
	"roll": false, "ads": false, "use": false, "use_held": false, "reload": false, "coin": false}


func _gen(shard: int) -> void:
	var t0 := Time.get_ticks_msec()
	var rooms := 0
	for i in range(shard * 60, shard * 60 + 60):
		var n := 1 + i % 10
		var lv := Level.generate(1000 + i * 31, n)
		check(lv != null, "floor %d generates" % i)
		if not lv:
			continue
		rooms += lv.areas.size()
		check(lv.find_path(lv.start, lv.exit).size() > 0, "path start->exit %d" % i)
		check(lv.find_path(lv.start, lv.terminal).size() > 0, "path start->terminal %d" % i)
		check(lv.center(lv.nearest_nav(lv.terminal)).distance_to(lv.terminal) < 2.0, "terminal in reach %d" % i)
		check(lv.reach[lv.idx(lv.exit)] * 0.5 > 15.0, "exit is far %d" % i)
		_rooms(lv, i)
		var s := Sim.new(lv, n, {}, i)
		for g in s.guards:
			check(lv.reach[lv.idx(g.pos)] >= 0, "guard reachable %d" % i)
			check(not s.need_kill or Story.floor_info(n, i).has("name"), "floor %d names its target" % n)
			check(not s.need_intel or Story.floor_info(n, i).has("file"), "floor %d names its file" % n)
			check(g.pos.distance_to(lv.start) > 5.0, "guard not on spawn %d (%.1f)" % [i, g.pos.distance_to(lv.start)])
	print("60 floors, avg %.1f areas, %.0f ms each" % [rooms / 60.0, (Time.get_ticks_msec() - t0) / 60.0])


## Lifts stand clear, and plants stand where somebody would put one.
func _rooms(lv: Level, i: int) -> void:
	check(lv.lifts.size() == 2, "floor %d has two lifts" % i)
	for l in lv.lifts:
		check(l.doorway.size() == 3, "lift doorway is three cells wide %d" % i)
		var front: Vector2i = l.cell + l.out * 4
		check(lv.nav[lv._ci(front)] == 1 and lv.reach[lv._ci(front)] >= 0, "you can walk out of the lift %d" % i)
		for c: Vector2i in lv.cab:
			check(not lv.ways.has(c) and lv.type[lv._ci(c)] in [Level.CAB, Level.FLOOR], "nothing else stands in a lift %d" % i)
	for f in lv.furniture:
		if f.kind != "plant":
			continue
		var c: Vector2i = f.rect.position
		var a: Dictionary = lv.areas[f.area]
		var walls := 0
		var free := 99
		for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
			var run := 0
			for s: int in [-1, 1]:
				var q := c + d * s
				walls += int(lv.shell(q) or lv.type[lv._ci(q)] in [Level.WALL, Level.DRY, Level.GLASS])
				while lv.type[lv._ci(q)] == Level.FLOOR:
					run += 1
					q += d * s
			if walls > 0:
				free = mini(free, maxi(run, 0)) if a.corridor else free
		check(walls > 0, "floor %d: a plant stands against a wall, not in the open at %s" % [i, c])
		check(not a.corridor or free >= 4, "floor %d: a plant leaves 2 m of hallway clear at %s (%d)" % [i, c, free])
		for w: Vector2i in lv.ways:
			check(Vector2(w - c).length() >= 3.0, "floor %d: a plant keeps out of a doorway at %s" % [i, c])


## Measures every place where walls meet: nothing may overlap, stick out, leave a gap or go unfinished.
func _walls(shard: int) -> void:
	var tally := {"floors": 0, "joints": 0, "corners": 0, "near misses": 0, "dry": 0.0, "all": 0.0}
	for i in range(shard * 60, shard * 60 + 60):
		var n := 1 + i % 10
		var l := Level.generate(1000 + i * 31, n)
		var m := Masonry.new(l)
		var where := "seed %d floor %d" % [1000 + i * 31, n]
		tally.floors += 1
		# Every piece of wall as a rectangle seen from above.
		var bits: Array[Rect2] = []
		for w in m.strips:
			var a := Vector2(w.from, w.mid - w.half)
			var b := Vector2(w.to, w.mid + w.half)
			bits.append(Rect2(a, b - a) if w.axis == 0 else Rect2(a.y, a.x, b.y - a.y, b.x - a.x))
			tally.all += w.to - w.from
			tally.dry += w.to - w.from if w.kind == "dry" else 0.0
		for q in m.joints:
			bits.append(Rect2(q.at - q.half, q.half * 2.0))
		# Looked up by the half-metre square they touch, or this would take minutes.
		var map := {}
		for k in bits.size():
			var r := bits[k].grow(0.05)
			for z in range(int(r.position.y / 0.5), int(r.end.y / 0.5) + 1):
				for x in range(int(r.position.x / 0.5), int(r.end.x / 0.5) + 1):
					var c := Vector2i(x, z)
					if not map.has(c):
						map[c] = []
					map[c].append(k)
		var covered := func(p: Vector2) -> bool:
			return map.get(Vector2i(int(p.x / 0.5), int(p.y / 0.5)), []).any(func(k: int) -> bool: return bits[k].has_point(p))
		var over := 0
		for c: Vector2i in map:
			var here: Array = map[c]
			for x in here.size():
				for y in range(x + 1, here.size()):
					var both := bits[here[x]].intersection(bits[here[y]])
					over += int(both.size.x > 0.002 and both.size.y > 0.002)
		check(over == 0, "%s: %d pieces of wall overlap" % [where, over])
		var out := 0
		var gaps := 0
		for q in m.joints:
			tally.joints += 1
			tally.corners += int(q.arms.count(0.0) == 2)
			for d in 4:
				var way := Vector2(Masonry.WAYS[d])
				var reach: float = q.half[d % 2]
				for t: float in [-0.9, -0.5, 0.0, 0.5, 0.9]:
					var side := way.orthogonal() * float(q.half[1 - d % 2]) * t
					if q.arms[d] == 0.0:
						out += int(covered.call(q.at + way * (reach + 0.015) + side))
				if q.arms[d] > 0.0:
					# Glass and doorways may start right here, but a solid wall must carry on without a break.
					var next: Vector2i = l.cell_of(q.at) + Masonry.WAYS[d]
					if m.solid(next):
						gaps += int(not covered.call(q.at + way * (reach + 0.004)))
		check(out == 0, "%s: a wall sticks out past a corner in %d places" % [where, out])
		check(gaps == 0, "%s: %d gaps between a joint and its walls" % [where, gaps])
		var holes := 0
		for z in range(1, l.H - 1):
			for x in range(1, l.W - 1):
				holes += int(m.solid(Vector2i(x, z)) and not covered.call(l.center(Vector2i(x, z))))
		check(holes == 0, "%s: %d wall cells with no wall drawn" % [where, holes])
		# A straight wall keeps its thickness, except across another wall.
		var steps := 0
		for q in m.joints:
			for axis in 2:
				var a: float = q.arms[axis]
				var b: float = q.arms[axis + 2]
				if a > 0.0 and b > 0.0 and a != b:
					steps += int(q.arms[1 - axis] == 0.0 or q.arms[3 - axis] == 0.0)
		check(steps == 0, "%s: a wall changes thickness %d times part of the way along" % [where, steps])
		# Every face that shows is finished, right up to where the wall ends.
		var faces := []
		for a in l.areas:
			faces += m.faces(a.rect)
		var bare := 0
		for w in m.strips:
			for s: float in [-1.0, 1.0]:
				var at: float = w.mid + s * w.half
				for t: float in [w.from + 0.004, (w.from + w.to) * 0.5, w.to - 0.004]:
					bare += int(not faces.any(func(g: Dictionary) -> bool: return g.axis == w.axis and g.out == s and absf(g.face - at) < 0.002 and t > g.a - 0.006 and t < g.b + 0.006))
		for q in m.joints:
			for d in 4:
				if q.arms[d] > 0.0 or q.arms.count(0.0) == 4:
					continue
				var axis := 1 - d % 2
				var s := 1.0 if d < 2 else -1.0
				var at: float = q.at[1 - axis] + s * q.half[1 - axis]
				for t: float in [q.at[axis] - q.half[axis] + 0.004, q.at[axis] + q.half[axis] - 0.004]:
					bare += int(not faces.any(func(g: Dictionary) -> bool: return g.axis == axis and g.out == s and absf(g.face - at) < 0.002 and t > g.a - 0.006 and t < g.b + 0.006))
		check(bare == 0, "%s: %d places where a wall has no finish on it" % [where, bare])
		# Bullet holes and blood go where Level.face says the surface is, so it has to be the surface that is drawn.
		var adrift := 0
		for g: Dictionary in faces:
			for k in range(g.from, g.to):
				var c := Masonry.cell(g.axis, k, g.row - int(g.out))
				adrift += int(absf(l.center(c)[1 - g.axis] + g.out * l.face(c, 1 - g.axis) - g.face) > 0.002)
		check(adrift == 0, "%s: bullet holes would float off the wall in %d cells" % [where, adrift])
		_panes(l, m, where)
		tally["near misses"] += _near_misses(l)
	var dry: float = tally.dry / tally.all
	print("%d floors, %d joints of which %d corners, %d near misses, %d%% drywall" % [tally.floors, tally.joints, tally.corners, tally["near misses"], roundi(dry * 100.0)])
	check(tally["near misses"] == 0, "partitions line up or keep their distance (%d don't)" % tally["near misses"])
	check(dry > 0.25 and dry < 0.55, "a fair share of walls can be shot through (%.2f)" % dry)


## The outer glass runs unbroken round all four sides, with a post wherever an inside wall arrives.
func _panes(l: Level, m: Masonry, where: String) -> void:
	var size := Vector2(l.W, l.H) * Level.CELL
	for axis in 2:
		for across: float in [0.25, size[1 - axis] - 0.25]:
			var at := 0.25
			var posts := []
			for b in l.bays:
				if b.axis == axis and is_equal_approx(b.across, across):
					check(is_equal_approx(b.from, at), "%s: a window starts where the last one stopped" % where)
					check(b.to - b.from > 0.95 and b.to - b.from < 3.05, "%s: windows are a sensible width (%.2f m)" % [where, b.to - b.from])
					posts.append(b.from)
					at = b.to
			check(is_equal_approx(at, size[axis] - 0.25), "%s: the windows meet at the corner of the building" % where)
			for w in m.strips:
				if w.axis != axis and (absf(w.from - (across + 0.03)) < 0.01 or absf(w.to - (across - 0.03)) < 0.01):
					check(posts.any(func(p: float) -> bool: return is_equal_approx(p, w.mid)), "%s: an inside wall meets the glass at a post" % where)
	for z in l.H:
		for x in l.W:
			if l.type[z * l.W + x] == Level.WINDOW:
				check(l.bay_at.has(Vector2i(x, z)), "%s: every window cell belongs to a pane" % where)


## Partitions either side of a wall that miss each other by a step or two.
func _near_misses(l: Level) -> int:
	var count := 0
	var on := func(x: int, z: int) -> bool: return l.part_of_wall(Vector2i(x, z))
	for z in range(2, l.H - 2):
		for x in range(2, l.W - 5):
			if on.call(x, z):
				for k in range(1, 4):
					for s: int in [-1, 1]:
						count += int(on.call(x, z + s) and not on.call(x, z - s) and on.call(x + k, z) and on.call(x + k, z - s) and not on.call(x + k, z + s))
	for x in range(2, l.W - 2):
		for z in range(2, l.H - 5):
			if on.call(x, z):
				for k in range(1, 4):
					for s: int in [-1, 1]:
						count += int(on.call(x + s, z) and not on.call(x - s, z) and on.call(x, z + k) and on.call(x - s, z + k) and not on.call(x + s, z + k))
	return count


func _idle(shard: int) -> void:
	# Guards left alone should patrol, not freeze or see through walls.
	var moved := 0
	var total := 0
	var alarms := 0
	var us := 0
	var ticks := 0
	for i in range(shard * 4, shard * 4 + 4):
		var n := 1 + i
		var s := Sim.new(Level.generate(50 + i, n), n, {}, i)
		var from := s.guards.map(func(g: Sim.Guard) -> Vector2: return g.pos)
		var far := {}
		var t := Time.get_ticks_usec()
		for f in 60 * 40:
			s.update(1.0 / 60.0, IDLE)
			ticks += 1
			for g in s.guards:
				if g.pos.distance_to(from[g.id]) > 2.0:
					far[g.id] = true
		us += Time.get_ticks_usec() - t
		moved += far.size()
		total += s.guards.size()
		alarms += s.stats.spotted
	print("idle: %d/%d guards patrolled, spawn-camped %d/4, %.2f ms per tick" % [moved, total, alarms, us / 1000.0 / ticks])
	check(moved > total * 0.8, "most guards patrol")


## A bot hunts the target and leaves.
func _bots(shard: int) -> void:
	var wins := 0
	var kills := 0
	var quiet := 0
	for i in range(shard * 6, shard * 6 + 6):
		var n := 1 + i % 6
		var s := Sim.new(Level.generate(900 + i, n), n, {}, i)
		_bot(s, IDLE.duplicate())
		check(s.over or s.time >= 119.0, "bot sim runs %d" % i)
		wins += int(s.won)
		quiet += int(s.won and s.stats.spotted == 0)
		kills += s.stats.kills
		var line := "  floor %d  %s  %3ds  %s" % [n, "WIN " if s.won else ("DEAD" if s.over else "TIME"), int(s.time), s.stats]
		print(line)
	print("bot: %d/6 wins, %d unseen, %d kills" % [wins, quiet, kills])


func _bot(s: Sim, inp: Dictionary) -> void:
	var path := PackedVector2Array()
	var pi := 0
	var re := 0.0
	var dt := 1.0 / 60.0
	while not s.over and s.time < 120.0:
		var p := s.player
		var goal := s.level.exit
		if s.need_kill and s.target.alive:
			goal = s.target.pos
		elif s.need_intel and s.intel < 1.0:
			goal = s.level.terminal
		re -= dt
		if re <= 0.0:
			re = 0.4
			path = s.level.find_path(p.pos, goal)
			pi = 0
		while pi < path.size() and p.pos.distance_to(path[pi]) < 0.3:
			pi += 1
		inp.move = (path[pi] - p.pos).normalized() if pi < path.size() else Vector2.ZERO
		inp.aim = p.pos + inp.move
		inp.sneak = true
		inp.use_held = s.need_intel and p.pos.distance_to(s.level.terminal) < 2.0
		if inp.use_held and s.intel < 1.0 and not (s.need_kill and s.target.alive):
			inp.move = Vector2.ZERO
		inp.fire = false
		inp.melee = false
		inp.reload = p.mag <= 2
		var best: Sim.Guard = null
		var bd := 9.0
		for g in s.guards:
			var d := g.pos.distance_to(p.pos)
			if g.alive and not g.held and d < bd and s.level.los(p.pos, g.pos, Level.STOP_BULLET):
				bd = d
				best = g
		var loaded := p.armed() and p.mag + p.reserve > 0
		inp.use = false
		inp.slot = -1
		if not loaded:
			var it := s.item_near()
			var other: Sim.Arm = p.slots[1 - p.hand]
			if other and other.mag > 0:
				inp.slot = 1 - p.hand
			elif it and it.arm.mag > 0:
				inp.use = true
			elif not best:
				for q in s.items:
					if q.arm.mag > 0 and q.pos.distance_to(p.pos) < 6.0 and s.level.los(p.pos, q.pos, Level.SEE_OVER):
						inp.move = (q.pos - p.pos).normalized()
						break
		if best:
			inp.aim = best.pos
			inp.fire = loaded
			inp.melee = bd < (1.5 if loaded else 2.2) and (not loaded or s.melee_kind(best) != "strike")
			inp.sneak = false
			if not loaded:
				inp.move = (best.pos - p.pos).normalized()
		s.update(dt, inp)
		s.events.clear()


## An empty 20 m room with whatever the test puts in it.
func _arena(kind := "guard", at := Vector2(12, 10), ang := 0.0) -> Sim:
	var l := Level.new()
	l.W = 40
	l.H = 40
	for a: PackedByteArray in [l.type, l.reserved, l.nav]:
		pass
	l.type.resize(1600); l.type.fill(Level.WALL)
	l.reserved.resize(1600); l.nav.resize(1600)
	l.area_at.resize(1600); l.area_at.fill(-1)
	l.door_at.resize(1600); l.door_at.fill(-1)
	l._carve(Rect2i(1, 1, 38, 38), false)
	l._update_nav(Rect2i(0, 0, 40, 40))
	l.start_area = 0; l.exit_area = 0; l.boss_area = 0
	l.start = Vector2(8, 10)
	l.exit = Vector2(2, 2)
	l.reach = l.flood(l.cell_of(l.start))
	l.lamps.append({"pos": Vector2(10, 10), "range": 40.0, "energy": 3.0})
	l._setup_astar()
	var s := Sim.new(l, 1, {}, 1)
	s.guards.clear()
	s.target = null
	s.need_kill = false
	s.need_intel = false
	var g := s._spawn(kind, 0)
	g.pos = at
	g.ang = ang
	g.route = [at]
	g.wait = 99.0
	g.look = ang
	return s


func _with(over: Dictionary) -> Dictionary:
	var i := IDLE.duplicate()
	i.merge(over, true)
	return i


## An alert guard a step away who can't shoot yet.
func _close(kind := "guard", gap := 1.2) -> Sim:
	var s := _arena(kind, Vector2(8.0 + gap, 10), PI)
	s.guards[0].state = Sim.COMBAT
	s.guards[0].react = 9.0
	return s


func _fighting() -> void:
	# Limbs
	var hits := {"arm": 0, "leg": 0}
	for i in 20:
		var s := _arena("guard", Vector2(12, 10), 0.0)
		s.rng.seed = i
		s.player.pos = Vector2(8, 10.27)
		_run(s, 0.6, {"ads": true, "aim": Vector2(12, 10.27)})
		_run(s, 0.12, {"ads": true, "aim": Vector2(12, 10.27)}, {"fire": true})
		var g := s.guards[0]
		if g.alive and g.reel > 0.0:
			hits[g.limb] += 1
			if g.limb == "arm":
				check(not g.armed and s.items.size() == 1, "a hit in the arm makes them drop their gun")
	check(hits.arm + hits.leg == 20 and hits.arm > 2 and hits.leg > 2, "edge hits leave them reeling, not dead %s" % hits)
	var s := _arena("guard", Vector2(12, 10), 0.0)
	_run(s, 0.8, {"ads": true, "aim": Vector2(11.0, 10)})
	check(s.aiming_low(), "aiming at the floor in front of somebody goes for the legs")
	_run(s, 0.15, {"ads": true, "aim": Vector2(11.0, 10)}, {"fire": true})
	check(s.guards[0].alive and s.guards[0].limb == "leg", "and that is where it hits")
	_run(s, 0.15, {"ads": true}, {})
	_run(s, 0.2, {"ads": true}, {"fire": true})
	check(not s.guards[0].alive, "a second shot kills them")
	# Finishers
	for k: Array in [["leg", 0.0, "roundhouse"], ["arm", 0.0, "osoto"], ["daze", 0.0, "seoi"], ["leg", PI, "suplex"]]:
		s = _close("guard", 1.6)
		s._reel(s.guards[0], k[0], Vector2.RIGHT, 3.0, 0.0)
		s.guards[0].ang = PI + k[1]
		check(s.melee_kind(s.melee_target()) == k[2], "%s from %s is a %s" % [k[0], "behind" if k[1] else "the front", k[2]])
		var other := s._spawn("guard", 0)
		other.pos = Vector2(4, 4)
		_run(s, 1.5, {}, {"melee": true})
		check(not s.guards[0].alive and s.stats.finishers == 1 and s.player.lock <= 0.0, "the %s kills" % k[2])
	s = _close("guard", 1.4)
	s._reel(s.guards[0], "leg", Vector2.RIGHT, 3.0, 0.0)
	var by := s._spawn("guard", 0)
	by.pos = s.guards[0].pos + Vector2.from_angle(-0.55) * 1.4
	by.ang = PI
	by.react = 9.0
	_run(s, 0.8, {}, {"melee": true})
	check(by.alive and by.reel > 0.0, "the body bowls over whoever is behind")
	s = _close("guard", 2.2)
	s._reel(s.guards[0], "leg", Vector2.RIGHT, 0.4, 0.0)
	_run(s, 1.0)
	check(s.guards[0].reel <= 0.0 and s.guards[0].alive and s.guards[0].state == Sim.COMBAT, "left alone, they recover")
	# Strikes
	s = _close()
	var ev := _run(s, 0.35, {}, {"melee": true})
	check("blow" in ev and s.guards[0].reel > 0.0 and s.guards[0].alive, "a punch leaves an alert guard reeling")
	_run(s, 0.1)
	_run(s, 1.4, {}, {"melee": true})
	check(not s.guards[0].alive and s.stats.finishers == 1, "and the next one finishes it")
	s = _close("heavy")
	for i in 3:
		_run(s, 0.52, {}, {"melee": true})
	check(s.guards[0].reel > 0.0, "a heavy takes the whole combo")
	# Bat
	s = _close()
	s.player.slots[0] = Sim.Arm.make("bat", 0, 0)
	var two := s._spawn("guard", 0)
	two.pos = Vector2(9.0, 9.2)
	two.react = 9.0
	_run(s, 0.6, {}, {"fire": true})
	check(not s.guards[0].alive and not two.alive, "one bat swing takes everyone in reach")
	s = _close("heavy")
	s.player.slots[0] = Sim.Arm.make("bat", 0, 0)
	_run(s, 0.6, {}, {"fire": true})
	check(s.guards[0].alive and s.guards[0].reel > 0.0, "a heavy survives the first swing")
	_run(s, 0.6, {}, {"fire": true})
	check(not s.guards[0].alive, "but not the second")
	# Throwing and picking up
	s = _arena("guard", Vector2(12, 10), 0.0)
	s.player.slots[0] = Sim.Arm.make("bat", 0, 0)
	ev = _run(s, 0.9, {}, {"toss": true})
	check("smack" in ev and s.guards[0].reel > 0.0 and s.player.slots[0] == null, "a thrown bat floors them")
	check(s.items.size() == 1 and s.items[0].t >= 1.0, "and lands on the floor")
	s.player.pos = s.items[0].pos
	_run(s, 0.1, {}, {"use": true})
	check(s.player.kind() == "bat" and s.items.is_empty(), "E picks it up again")
	s = _arena("guard", Vector2(12, 10), 0.0)
	_run(s, 0.8, {"ads": true})
	_run(s, 1.0, {"ads": true}, {"fire": true})
	check(s.items.size() == 1 and s.items[0].arm.kind == "guard", "dead guards drop their gun")
	s.player.pos = s.items[0].pos
	s.guards[0].pos = Vector2(3, 3)
	_run(s, 0.4, {}, {"use": true})
	check(s.player.slots[1] != null and s.player.kind() == "guard", "you can carry it as a second weapon")
	s._lay(Sim.Arm.make("heavy", 3, 5), s.player.pos, s.player.pos + Vector2(0.4, 0), 0.1)
	_run(s, 0.3)
	_run(s, 0.4, {}, {"use": true})
	check(s.player.kind() == "heavy" and s.items.size() == 1 and s.items[0].arm.kind == "guard", "with two carried, a third replaces the one in hand")
	_run(s, 0.4, {}, {"swap": true})
	check(s.player.kind() == "beretta", "and you can switch back")
	s = _close("guard", 3.0)
	s._disarm(s.guards[0], Vector2.DOWN)
	s.guards[0].ang = PI
	_run(s, 2.0, {"aim": Vector2(2, 2)})
	check(s.guards[0].armed and s.items.is_empty(), "a guard who lost their gun goes back for it")
	# Upgrades
	s = _arena("guard", Vector2(12, 10), PI)
	s.player.vest = true
	s.hurt(1, Vector2.LEFT)
	check(s.player.alive and not s.player.vest, "a vest stops one bullet")
	s.player.safe = 0.0
	s.hurt(1, Vector2.LEFT)
	check(not s.player.alive, "and only one")
	var lv := s.level
	s = Sim.new(lv, 1, {"mag": 1, "spare": 1, "sight": 1}, 3, "1911")
	check(s.player.mag == 12 and s.player.reserve == 12 and s.player.kind() == "1911", "attachments fit the gun you walk in with")
	s.player.slots[1] = Sim.Arm.make("guard", 5, 10)
	s.player.ads = 1.0
	var fine := s.aim_spread(6.0)
	s.perks = {}
	check(fine < s.aim_spread(6.0) * 0.6, "a sight tightens aimed shots")
	s.perks = {"sight": 1}
	s.player.hand = 1
	check(s.fitted("sight") == 0, "but does nothing for a gun you picked up")
	s = _arena("guard", Vector2(11, 10), 0.0)
	var back := s._spawn("guard", 0)
	back.pos = Vector2(13, 10)
	s.perks = {"barrel": 1}
	_run(s, 0.8, {"ads": true})
	_run(s, 0.4, {"ads": true}, {"fire": true})
	check(not s.guards[0].alive and (not back.alive or back.reel > 0.0), "a heavy barrel shoots through the first body")


## The guns guards are given, what each does in either pair of hands, and bringing them up in the lift.
func _arsenal() -> void:
	# Every gun can be modelled, held, heard and drawn
	for k: String in Sim.WEAPONS:
		check(FileAccess.file_exists("res://models/gun_%s.bin" % k) and Figure.HOLD.has(k) and ResourceLoader.exists("res://ui/gun_%s.png" % k), "%s has a model, a way to hold it and a picture" % k)
		if k == "bat":
			continue
		check(Sound.REPORTS.has(k) or k in ["beretta", "1911", "tec9"], "%s has a sound" % k)
		if Figure.HOLD[k].support > 0.0:
			check(Figure.HOLD[k].has("well"), "%s can be reloaded by hand" % k)
	# Who gets what
	var seen := {}
	var kinds := {"pistol": 0, "shell": 0, "rifle": 0}
	for n in range(1, 11):
		var least := 9
		for i in 6:
			var s := Sim.new(Level.generate(300 + n * 10 + i, n), n, {}, i)
			var here := {}
			for g in s.guards:
				if g.type == "target":
					check(g.gun == "" and not g.armed, "the target is unarmed")
					continue
				check(Sim.ISSUE[g.type].has(g.gun) and n >= Sim.ISSUE[g.type][g.gun][0], "a %s on floor %d is given a %s" % [g.type, n, g.gun])
				check(g.ammo > 0 and g.pocket == Sim.WEAPONS[g.gun].ammo, "and rounds that fit it")
				here[g.gun] = here.get(g.gun, 0) + 1
				seen[g.gun] = seen.get(g.gun, 0) + 1
				kinds[Sim.WEAPONS[g.gun].ammo] += 1
			least = mini(least, here.size())
			var again := Sim.new(Level.generate(300 + n * 10 + i, n), n, {}, i)
			check(again.guards.map(func(g: Sim.Guard) -> String: return g.gun) == s.guards.map(func(g: Sim.Guard) -> String: return g.gun), "retrying a floor finds the same guns on it")
		check(least >= (2 if n == 1 else 3), "floor %d always has a mix of guns (%d kinds at least)" % [n, least])
	for k: String in Sim.WEAPONS:
		check(seen.has(k) or k in ["beretta", "1911", "tec9", "bat"], "somebody carries the %s" % k)
	print("guns on 60 floors: ", seen)
	# In a guard's hands
	for k: String in seen:
		var s := _arena("guard", Vector2(13, 10), PI)
		s._give(s.guards[0], k, s.rng)
		s._enter_combat(s.guards[0], false)
		s.player.safe = 99.0
		var shots := 0
		var fired := 0
		for i in 180:
			s.update(1.0 / 60.0, _with({"aim": Vector2(2, 2)}))
			for e in s.events:
				if e.t == "shot":
					shots += 1
					check(e.kind == k, "a shot says which gun it came from")
			s.events.clear()
			fired = maxi(fired, s.bullets.size())
		check(shots >= 1 and fired >= int(Sim.foe(k, "pellets")), "a guard with a %s fires it (%d shots in 3 s)" % [k, shots])
		s._disarm(s.guards[0], Vector2.RIGHT)
		check(s.items[-1].arm.kind == k and s.items[-1].arm.mag > 0 and s.items[-1].arm.size == Sim.WEAPONS[k].mag, "and drops it loaded")
	var near := []
	for k: String in ["aug", "sawn"]:
		var s := _arena("guard", Vector2(17, 10), PI)
		s._give(s.guards[0], k, s.rng)
		s._enter_combat(s.guards[0], false)
		s.player.safe = 99.0
		_run(s, 4.0, {"aim": Vector2(2, 2)})
		near.append(s.guards[0].pos.distance_to(s.player.pos))
	check(near[0] > near[1] + 2.0, "rifles keep their distance and shotguns close in (%.1f and %.1f m)" % near)
	# In yours
	for k: String in seen:
		var w: Dictionary = Sim.WEAPONS[k]
		var s := _arena("guard", Vector2(17, 17), 0.0)
		s.player.slots[0] = Sim.Arm.make(k, w.mag, w.mag)
		s.player.spare[w.ammo] = 100
		_run(s, 0.05, {"aim": Vector2(18, 10)}, {"fire": true})
		check(s.player.mag == w.mag - 1 and s.bullets.size() == w.get("pellets", 1), "%s fires one round" % k)
		_run(s, 0.8, {"aim": Vector2(18, 10), "fire_held": true})
		check((s.player.mag < w.mag - 2) == w.get("auto", false), "%s is %s" % [k, "automatic" if w.get("auto", false) else "one shot a click"])
		_run(s, float(w.reload) + 0.1, {"aim": Vector2(18, 10)}, {"reload": true})
		check(s.player.mag == w.mag and s.player.spare[w.ammo] < 100, "%s reloads" % k)
	var s := _arena("guard", Vector2(11, 10), 0.0)
	var back := s._spawn("guard", 0)
	back.pos = Vector2(13, 10)
	s.player.slots[0] = Sim.Arm.make("ak", 30, 30)
	_run(s, 0.8, {"ads": true})
	_run(s, 0.4, {"ads": true}, {"fire": true})
	check(not s.guards[0].alive and (not back.alive or back.reel > 0.0), "a rifle shoots through the first body")
	s = _close("guard", 3.0)
	s.guards[0].armed = false
	s.guards[0].ang = PI
	s._lay(Sim.Arm.make("striker", 0, 12), Vector2(12, 11), Vector2(12, 11.2), 0.1)
	_run(s, 2.5, {"aim": Vector2(2, 2)})
	check(s.guards[0].gun == "striker" and s.guards[0].armed, "a guard uses whatever gun they pick up")
	# Up in the lift
	var lv := s.level
	s = Sim.new(lv, 1, {"mag": 1}, 3)
	check(s.baggage() == {"slots": ["beretta", ""], "hand": 0}, "a run starts with your own gun and a free hand")
	s.player.slots[1] = Sim.Arm.make("ak", 3, 30)
	s.player.hand = 1
	s.player.mag = 1
	s = Sim.new(lv, 2, {"mag": 1}, 4, "beretta", s.baggage())
	check(s.player.kind() == "ak" and s.player.mag == 30 and s.player.slots[0].kind == "beretta" and s.player.slots[0].mag == 18, "both guns come up to the next floor with a full magazine each")
	check(s.items.is_empty() and s.player.spare == {"pistol": 0, "shell": 0, "rifle": 0}, "loose rounds don't")
	s.player.slots[0] = Sim.Arm.make("spas", 8, 8)
	s = Sim.new(lv, 3, {"mag": 1, "spare": 1}, 5, "beretta", s.baggage())
	check(s.player.slots[0].kind == "spas" and s.player.slots[1].kind == "ak" and s.items.size() == 1 and s.items[0].arm.kind == "beretta" and s.items[0].arm.mag == 18, "with two others in hand, your own is waiting in the lift")
	check(s.item_near() == s.items[0] and s.player.spare.pistol == 18, "within reach, with its spare magazine")
	_run(s, 0.4, {}, {"use": true})
	check(s.player.kind() == "beretta" and s.items.size() == 1 and s.items[0].arm.kind == "ak", "and can be swapped for one of them")
	s = Sim.new(lv, 3, {}, 5, "bat", {"slots": ["", "mp5"], "hand": 0})
	check(s.player.slots[0].kind == "bat" and s.player.slots[1].kind == "mp5" and s.items.is_empty(), "a free hand gets your own weapon back")


func _wall(s: Sim, x: int, t: int) -> void:
	for z in range(1, 39):
		s.level.type[z * 40 + x] = t


func _run(s: Sim, sec: float, over := {}, once := {}) -> Array:
	var kinds := []
	var inp := IDLE.duplicate()
	inp.aim = s.guards[0].pos
	inp.merge(over, true)
	var first := inp.duplicate()
	first.merge(once, true)
	for i in int(sec * 60.0):
		s.update(1.0 / 60.0, first if i == 0 else inp)
		for e in s.events:
			kinds.append(e.t)
		s.events.clear()
	return kinds


## Points, combos, and who slow motion slows down.
func _scoring() -> void:
	var s := _arena("guard", Vector2(12, 10), 0.0)
	var two := s._spawn("guard", 0)
	two.pos = Vector2(15, 14)
	s.player.safe = 99.0
	s._kill(s.guards[0], "shot", Vector2.RIGHT)
	check(s.chain == 1 and s.score == 0, "points wait for the combo to end")
	_run(s, 2.0)
	s._kill(two, "finisher", Vector2.RIGHT)
	check(s.chain == 2 and s.chain_points == 500, "a second one in time makes a combo")
	var ev := _run(s, Sim.COMBO_TIME + 0.2)
	check("combo" in ev and s.chain == 0 and s.score == 1000 and s.stats.best == 2, "which pays its points for each of them (%d)" % s.score)
	s = _arena("guard", Vector2(12, 10), 0.0)
	two = s._spawn("guard", 0)
	two.pos = Vector2(15, 14)
	s.player.safe = 99.0
	s._kill(s.guards[0], "shot", Vector2.RIGHT)
	_run(s, Sim.COMBO_TIME + 0.2)
	s._kill(two, "shot", Vector2.RIGHT)
	check(s.chain == 1 and s.score == 100, "too slow and it starts again")
	s._leave()
	check(s.score == 200 and s.chain == 0, "the lift pays out whatever is under way")
	s = _arena("guard", Vector2(12, 10), 0.0)
	s._reel(s.guards[0], "daze", Vector2.RIGHT, 2.0)
	check(s.chain_points == 0, "hurting somebody is worth nothing on its own")
	# While time is slowed for them, a quarter of a second passes for every second of yours.
	for cold in [false, true]:
		s = _arena("guard", Vector2(17, 17), 0.0)
		s.guards[0].route = [Vector2(17, 17), Vector2(17, 4)]
		s.player.slots[1] = Sim.Arm.make("ak", 30, 30)
		s.player.mag = 1
		s.player.reserve = 12
		var from := s.player.pos
		s.hands = 4.0
		s.body = 4.0 if cold else 1.0
		var act := func(sec: float, over: Dictionary, once: Dictionary) -> void:
			for i in int(sec * 60.0):
				var inp := _with(over)
				if i == 0:
					inp.merge(once, true)
				s.update(1.0 / 240.0, inp)
		act.call(1.3, {"aim": Vector2(18, 10)}, {"reload": true})
		check(s.player.mag == 12, "you reload at your own speed in slow motion")
		act.call(0.32, {"aim": Vector2(18, 10)}, {"swap": true})
		check(s.player.kind() == "ak" and s.player.swap <= 0.0, "and switch weapons")
		act.call(0.35, {"aim": Vector2(18, 10), "ads": true}, {})
		check(s.player.ads >= 1.0, "and aim")
		act.call(0.5, {"aim": Vector2(18, 10), "fire_held": true}, {})
		check(s.stats.shots >= 5, "and shoot (%d rounds)" % s.stats.shots)
		from = s.player.pos
		act.call(1.0, {"aim": Vector2(18, 10), "move": Vector2.RIGHT}, {})
		var went := s.player.pos.distance_to(from)
		check(went > 3.5 if cold else went < 1.4, "%s (%.1f m)" % ["Cold Blood lets you run through it" if cold else "but your feet stay slow", went])
	s = _close()
	s.hands = 4.0
	for i in 24:
		s.update(1.0 / 240.0, _with({"aim": s.guards[0].pos, "melee": i == 0}))
	check(s.player.combo == 0 and s.events.any(func(e: Dictionary) -> bool: return e.t == "blow"), "a punch lands at your own speed")


func _rules() -> void:
	_scoring()
	var s := _arena("guard", Vector2(12, 10), PI)
	_run(s, 2.0)
	check(s.guards[0].state == Sim.COMBAT and s.stats.spotted == 1, "guard facing you in the open attacks")
	_run(s, 6.0)
	check(not s.player.alive, "one bullet kills you")
	s = _arena("guard", Vector2(12, 10), 0.0)
	_run(s, 3.0)
	check(s.guards[0].state == Sim.PATROL, "guard facing away does not see you")
	_run(s, 1.0, {}, {"fire": true})
	check(not s.guards[0].alive and s.stats.hits == 1, "one shot drops an unaware guard")
	s = _arena("guard", Vector2(12, 10), PI)
	_wall(s, 20, Level.LOW)
	s.player.pos = Vector2(9.6, 10)
	_run(s, 1.5, {"sneak": true})
	check(s.guards[0].state == Sim.PATROL, "sneaking behind a desk hides you")
	_run(s, 2.0)
	check(s.guards[0].state != Sim.PATROL, "standing up behind the desk does not")
	s = _arena("guard", Vector2(12, 10), PI)
	_wall(s, 20, Level.WALL)
	_run(s, 2.0)
	check(s.guards[0].state == Sim.PATROL, "walls block sight")
	s = _arena("guard", Vector2(12, 10), PI)
	_wall(s, 20, Level.GLASS)
	_run(s, 0.4)
	check(s.guards[0].detect > 0.0, "guards see through glass")
	s = _arena("guard", Vector2(12, 10), 0.0)
	_wall(s, 20, Level.GLASS)
	var ev := _run(s, 0.6, {}, {"fire": true})
	check("glass" in ev and not s.guards[0].alive, "bullets shatter glass and carry on")
	check(s.level.type[20 * 40 + 20] == Level.FLOOR, "shattered glass opens a way through")
	s = _arena("guard", Vector2(9, 10), 0.0)
	ev = _run(s, 1.0, {}, {"melee": true})
	check(not s.guards[0].alive and s.stats.takedowns == 1 and s.stats.spotted == 0, "takedown from behind is silent and lethal")
	# Nobody can hurt you while you are busy with somebody, or straight afterwards.
	for how: String in ["finisher", "takedown"]:
		s = _arena("guard", Vector2(9.1, 10), 0.0)
		var foes := []
		for at: Vector2 in [Vector2(8, 5.5), Vector2(4, 10), Vector2(8, 14.5)]:
			var o := s._spawn("guard", 0)
			o.pos = at
			o.ang = (s.player.pos - at).angle()
			foes.append(o)
		if how == "finisher":
			s.guards[0].ang = PI
			s._reel(s.guards[0], "daze", Vector2.RIGHT, 3.0)
		var tried := 0
		s.update(1.0 / 60.0, _with({"aim": Vector2(18, 10), "melee": true}))
		check(s.player.lock > 0.0, "F starts a %s" % how)
		var busy := s.player.lock_len
		var clock := 0.0
		while clock < busy + Sim.GRACE - 0.05 and s.player.alive:
			for o: Sim.Guard in foes:
				if o.alive:
					o.state = Sim.COMBAT
					o.pos = o.pos if clock < 0.5 else o.pos.move_toward(s.player.pos + (o.pos - s.player.pos).normalized() * 2.5, 0.05)
			# A bullet from every side, on every tick.
			for o: Sim.Guard in foes:
				s._shoot(s.player.pos + (o.pos - s.player.pos).normalized() * 1.2, (s.player.pos - o.pos).normalized(), 21.0, true)
				tried += 1
			s.update(1.0 / 60.0, _with({"aim": Vector2(18, 10)}))
			clock += 1.0 / 60.0
		check(s.player.alive and tried > 100, "%d bullets can't touch you during a %s" % [tried, how])
		check(not s.guards[0].alive, "the %s still kills" % how)
		s.bullets.clear()
		s.player.safe = 0.0
		s.hurt(1, Vector2.RIGHT)
		check(not s.player.alive, "and you can be hurt again afterwards")
	# Talk: a body is found by somebody, who names it, and somebody else answers.
	s = _arena("guard", Vector2(12, 10), 0.0)
	var dead := s._spawn("guard", 0)
	dead.alive = false
	dead.pos = Vector2(15, 10)
	var friend := s._spawn("guard", 0)
	friend.pos = Vector2(12, 13)
	friend.ang = PI
	s.player.pos = Vector2(3, 17)
	var found := {}
	for i in 60:
		s.update(1.0 / 60.0, _with({"sneak": true}))
		for e in s.events:
			if e.t == "body":
				found = e
		s.events.clear()
	check(found.get("body", -1) == dead.id and found.get("also", -1) == friend.id, "a found body is reported with who it is and who answers")
	for type: String in ["guard", "heavy", "elite", "target"]:
		for what: String in Story.BARKS:
			var line := Story.bark(what, type, "player_bull", "Reyes", 3)
			check(not "{" in line and (line != "" or type == "target"), "%s has something to say about %s" % [type, what])
	for n in range(1, 16):
		for m in Wardrobe.PARTNERS:
			var call_ := Story.call_for(n, m.model)
			check(call_.size() >= 2 and call_.all(func(l: Array) -> bool: return l[1] is String and l[1] != ""), "floor %d has a call for %s" % [n, m.name])
		check(Story.floor_info(n, 7).has("clause"), "floor %d has a clause" % n)
	s = _arena("heavy", Vector2(9.2, 10), PI)
	s._enter_combat(s.guards[0], true)
	s.guards[0].stun = 0.5
	ev = _run(s, 0.4, {}, {"melee": true})
	check("blow" in ev and s.guards[0].alive and s.guards[0].reel <= 0.0, "one strike doesn't stop an alert heavy")
	s = _arena("guard", Vector2(12, 14), 0.0)
	ev = _run(s, 1.5, {"sneak": true, "aim": Vector2(12, 10)}, {"coin": true})
	check("coin" in ev and s.player.coins == 2 and s.guards[0].state in [Sim.SUSPECT, Sim.INVESTIGATE], "coin lures a guard")
	s = _arena("guard", Vector2(10.5, 10), 0.0)
	_run(s, 2.0, {"sneak": true, "move": Vector2.RIGHT, "aim": Vector2(18, 10)}, {})
	check(s.guards[0].state != Sim.COMBAT, "sneaking up behind is quiet")
	s = _arena("guard", Vector2(9, 10), 0.0)
	_run(s, 1.0, {}, {"melee": true})
	var from := s.guards[0].pos
	_run(s, 3.0, {"move": Vector2.LEFT, "aim": Vector2(2, 10)}, {"use": true})
	check(s.player.drag == s.guards[0] and s.guards[0].pos.distance_to(from) > 2.0, "bodies can be dragged")
	var b := Sim.Guard.new()
	s = _arena("guard", Vector2(12, 10), 0.0)
	b = s._spawn("guard", 0)
	b.alive = false
	b.pos = Vector2(15, 10)
	s.player.pos = Vector2(3, 17)
	_run(s, 1.0, {"sneak": true})
	check(s.stats.bodies == 1 and s.guards[0].state in [Sim.INVESTIGATE, Sim.SEARCH], "guards react to a body")
	s = _arena("guard", Vector2(12, 10), 0.0)
	s.guards[0].alive = false
	s.guards[0].ammo = 0
	s.need_intel = true
	s.level.terminal = Vector2(8.5, 10)
	_run(s, 3.0, {"use_held": true})
	check(s.intel >= 1.0 and s.objective_done(), "holding E copies the files")
	s.player.pos = s.level.exit
	_run(s, 1.0)
	check(s.won, "lift ends the floor once the contract is done")
	s = _arena("guard", Vector2(17, 17), 0.0)
	var p0 := s.player.pos
	_run(s, 0.4, {}, {"roll": true, "move": Vector2.UP})
	check(s.player.pos.distance_to(p0) > 2.0, "dodge roll covers ground")
	check(s.player.mag == 12 and s.player.reserve == 0 and s.player.slots[1] == null, "you start with one magazine and a free hand")
	s.player.mag = 1
	s.player.reserve = 20
	ev = _run(s, 1.5, {}, {"reload": true})
	check(s.player.mag == 12 and s.player.reserve == 9, "reload moves rounds from reserve")
	_fighting()
	# Materials
	s = _arena("guard", Vector2(12, 10), 0.0)
	_wall(s, 20, Level.DRY)
	ev = _run(s, 0.8, {"ads": true})
	ev = _run(s, 0.6, {"ads": true}, {"fire": true})
	check("pierce" in ev and not s.guards[0].alive, "bullets go through drywall")
	s = _arena("guard", Vector2(12, 10), 0.0)
	_wall(s, 20, Level.WALL)
	_run(s, 0.8, {"ads": true})
	ev = _run(s, 0.6, {"ads": true}, {"fire": true})
	check("impact" in ev and s.guards[0].alive, "bullets stop at brick and concrete")
	s = _arena("guard", Vector2(12, 10), 0.0)
	_wall(s, 20, Level.WALL)
	s.level.type[20 * 40 + 20] = Level.FLOOR
	s.level.doors.append({"pos": Vector2(10.25, 10.25), "cell": Vector2i(20, 20), "axis": 1, "hinged": true, "open": 0.0, "hold": 0.0, "side": 1.0, "a": 0, "b": 0})
	s.level.door_at[20 * 40 + 20] = 0
	s.player.pos = Vector2(8, 10.25)
	s.guards[0].pos = Vector2(12, 10.25)
	s.guards[0].route = [Vector2(12, 10.25)]
	_run(s, 0.8, {"ads": true})
	ev = _run(s, 0.5, {"ads": true}, {"fire": true})
	check("pierce" in ev and not s.guards[0].alive, "bullets go through wooden doors")
	# Accuracy
	s = _arena("guard", Vector2(17, 17), 0.0)
	_run(s, 0.1)
	var hip_near := s.aim_spread(4.0)
	var hip_far := s.aim_spread(14.0)
	_run(s, 0.6, {"ads": true})
	check(hip_far > hip_near * 1.8, "accuracy falls with distance")
	check(s.aim_spread(14.0) < hip_far * 0.35, "holding aim tightens the shot")
	# Movement
	s = _arena("guard", Vector2(17, 17), 0.0)
	_wall(s, 20, Level.LOW)
	s.player.pos = Vector2(9.6, 10)
	ev = _run(s, 1.0, {}, {"roll": true, "move": Vector2.RIGHT})
	check("vault" in ev and s.player.pos.x > 10.5, "Space vaults low furniture")
	s = _arena("guard", Vector2(17, 17), 0.0)
	_wall(s, 20, Level.WALL)
	for z in range(20, 39):
		s.level.type[z * 40 + 20] = Level.FLOOR
	s.player.pos = Vector2(9.65, 9.75)
	_run(s, 0.4, {"move": Vector2.RIGHT, "aim": Vector2(16, 12)})
	check(s.player.cover == Vector2.RIGHT, "pushing into a wall takes cover")
	_run(s, 0.5, {"ads": true, "aim": Vector2(16, 12)})
	check(s.player.peek.y > 0.25, "aiming at a corner leans you out")
	# Windows
	s = _arena("guard", Vector2(17, 17), 0.0)
	for z in range(1, 39):
		s.level.type[z * 40 + 39] = Level.WINDOW
	s.level._make_bays()
	ev = _run(s, 0.8, {"aim": Vector2(30, 10)}, {"fire": true})
	var pane := {}
	for i: int in s.level.broken:
		pane[s.level.bay_at[Vector2i(i % 40, i / 40)]] = true
	check("window" in ev and pane.size() == 1 and s.level.broken.size() == s.level.bays[pane.keys()[0]].cells.size(), "a bullet smashes one whole outer window")
	var pts: Array[Vector3] = []
	var f := Figure.new("guard")
	root.add_child(f)
	f.position = Vector3(18.4, 0, 6)
	f.animate(0.016, Vector2.ZERO, 0.0)
	var doll := f.collapse(s.level, Vector2.ZERO)
	doll.strike(Vector3(18.3, 1.3, 6), Vector3.RIGHT, 15.0)
	for i in 240:
		doll.step(1.0 / 60.0)
		for br in doll.breaks:
			s.level.break_window(br.cell)
	check(doll.outside, "a hard hit throws a body out of the window")
	f = Figure.new("guard")
	root.add_child(f)
	f.position = Vector3(8, 0, 10)
	f.animate(0.016, Vector2.ZERO, 0.0)
	doll = f.collapse(s.level, Vector2.ZERO)
	doll.strike(Vector3(8, 1.3, 10), Vector3.RIGHT, 15.0)
	var peak := 0.0
	for i in 60 * 10:
		doll.step(1.0 / 60.0)
		peak = maxf(peak, doll.center().x - 8.0)
	check(peak > 0.8, "bullets throw bodies (%.1f m)" % peak)
	check(doll.asleep and doll.center().y < 0.45, "bodies come to rest on the floor (%.2f)" % doll.center().y)
	for k in Ragdoll.LINKS.size():
		var l: Array = Ragdoll.LINKS[k]
		if l[2] == 1.0:
			var ratio: float = doll.p[l[0]].distance_to(doll.p[l[1]]) / doll.rest[k]
			check(ratio > 0.8 and ratio < 1.2, "bones keep their length %d (%.2f)" % [k, ratio])


## How many shots from arm's length bring down a wall with this gun, for up to `most`.
func _shots(gun: String, most := 60) -> int:
	var s := _drywall()
	s.player.slots[0] = Sim.Arm.make(gun, 99, 99)
	for i in most:
		s.player.mag = 99
		s.player.fire_cd = 0.0
		s.player.bloom = 0.0
		_run(s, 0.12, {"aim": Vector2(14, 10.25), "ads": true}, {"fire": true})
		if not s.level.gaps.is_empty():
			return i + 1
	return 999


func _drywall(kind := Level.DRY) -> Sim:
	var s := _arena("guard", Vector2(17, 17), 0.0)
	s.level.wear.resize(1600)
	_wall(s, 20, kind)
	s.level._update_nav(Rect2i(0, 0, 40, 40))
	s.level._setup_astar()
	s.player.pos = Vector2(9.2, 10.25)
	return s


func _wreck() -> void:
	var need := {}
	for gun: String in Sim.WEAPONS:
		if gun != "bat":
			need[gun] = _shots(gun)
	print("shots to bring down drywall: ", need)
	for gun: String in need:
		check(need[gun] <= Sim.WEAPONS[gun].mag, "one magazine from the %s opens a wall (%d)" % [gun, need[gun]])
	check(need.ak < need.m4 and need.m4 < need.beretta, "rifles open walls faster than pistols")
	check(need.sawn <= 2 and need.heavy <= 3, "a shotgun opens one in a couple of shells")
	# The hole can be walked through, seen through, and found by guards.
	var s := _drywall()
	check(s.level.cast(Vector2(9, 10.25), Vector2.RIGHT, 6.0, Level.SEE_OVER) < 2.0, "a whole wall blocks the view")
	check(s.level.find_path(Vector2(5, 10), Vector2(15, 10)).is_empty(), "and the way")
	var fell := s.level.batter(Vector2i(20, 20), 1.0)
	check(fell.size() == 2, "a hole is two pieces wide (%d)" % fell.size())
	check(s.level.cast(Vector2(9, 10.25), Vector2.RIGHT, 6.0, Level.SEE_OVER) >= 6.0, "you can see through the hole")
	check(s.level.find_path(Vector2(5, 10), Vector2(15, 10)).size() > 0, "guards can come through the hole")
	var mid := (s.level.center(fell[0]) + s.level.center(fell[1])) * 0.5
	s.player.pos = Vector2(9.0, mid.y)
	_run(s, 1.0, {"move": Vector2.RIGHT})
	check(s.player.pos.x > 11.0, "you can walk through the hole (%.1f)" % s.player.pos.x)
	# Brick and concrete don't come down.
	s = _drywall(Level.WALL)
	check(s.level.batter(Vector2i(20, 20), 9.0).is_empty() and s.level.type[20 * 40 + 20] == Level.WALL, "brick stands whatever you do")
	# Hands, feet, a bat, and a dive.
	s = _drywall()
	s.player.slots[0] = null
	for i in 9:
		s.player.pos = Vector2(9.55, 10.25)
		_run(s, 0.7, {"aim": Vector2(14, 10.25)}, {"fire": true})
	check(not s.level.gaps.is_empty(), "you can kick a wall in")
	s = _drywall()
	s.player.slots[0] = Sim.Arm.make("bat", 0, 0)
	var swings := 0
	while s.level.gaps.is_empty() and swings < 9:
		s.player.pos = Vector2(9.55, 10.25)
		_run(s, 0.7, {"aim": Vector2(14, 10.25)}, {"fire": true})
		swings += 1
	check(swings <= 3, "a bat goes through in %d swings" % swings)
	s = _drywall()
	s.level.batter(Vector2i(20, 20), 0.5)
	s.player.pos = Vector2(9.2, 10.25)
	_run(s, 1.0, {"move": Vector2.RIGHT}, {"roll": true, "move": Vector2.RIGHT})
	check(not s.level.gaps.is_empty() and s.player.pos.x > 10.6, "you can dive through a weakened wall (%.1f)" % s.player.pos.x)
	s = _drywall()
	_run(s, 1.0, {"move": Vector2.RIGHT}, {"roll": true, "move": Vector2.RIGHT})
	check(s.level.gaps.is_empty(), "but not a sound one")
	# Somebody kicked hard enough goes through it, and a gentle fall doesn't.
	for hard: float in [16.0, 2.0]:
		s = _drywall()
		var f := Figure.new("guard")
		root.add_child(f)
		f.position = Vector3(9.3, 0, 10.25)
		f.animate(0.016, Vector2.ZERO, 0.0)
		var doll := f.collapse(s.level, Vector2.ZERO)
		doll.strike(Vector3(9.3, 1.3, 10.25), Vector3.RIGHT, hard, 0.6, 1.0)
		for i in 120:
			doll.step(1.0 / 60.0)
			for br in doll.breaks:
				s.burst(br.cell, Vector2.RIGHT)
		check(s.level.gaps.is_empty() == (hard < 10.0), "a body thrown at %.0f m/s %s a wall" % [hard, "breaks" if hard > 10.0 else "stops at"])
	# On real floors: corners, door frames and anything solid hold, and every hole is wide enough.
	for i in 12:
		var lv := Level.generate(300 + i * 17, 1 + i % 9)
		var tried := 0
		for k in lv.type.size():
			var c := Vector2i(k % lv.W, k / lv.W)
			if lv.type[k] != Level.DRY or k % 7 != i % 7:
				continue
			var can := lv.breakable(c)
			var down := lv.batter(c, 1.0)
			tried += 1
			check(can == not down.is_empty(), "floor %d: breakable tells the truth at %s" % [i, c])
			for q in down:
				for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					check(not lv.ways.has(q + d), "floor %d: a door frame stands at %s" % [i, q])
			if not down.is_empty():
				var free := false
				var clear := true                # nothing standing in front of it, on either side
				for q in down:
					free = free or lv.nav[lv._ci(q)] == 1
					for z in range(-2, 3):
						for x in range(-2, 3):
							var o: int = lv.type[lv._ci(q + Vector2i(x, z))] if lv._inside(q + Vector2i(x, z)) else Level.WALL
							var in_line: bool = (z if down[0].x != down[1].x else x) == 0 if down.size() > 1 else false
							clear = clear and (in_line or o == Level.FLOOR)
				check(free or not clear, "floor %d: the hole at %s can be walked through" % [i, c])
		check(tried > 3, "floor %d has drywall to break" % i)
	# The lifts.
	for i in 6:
		var lv := Level.generate(900 + i * 41, 1 + i)
		s = Sim.new(lv, 1 + i, {}, i)
		for g in s.guards:
			g.held = true
			g.pos = Vector2(-50, -50)
		check(lv.lifts[0].shut and lv.lifts[1].shut, "both lifts start shut")
		var inp := IDLE.duplicate()
		inp.move = Vector2(lv.lifts[0].out)
		inp.aim = s.player.pos + inp.move * 4.0
		for k in 90:
			s.update(1.0 / 60.0, inp)
		check(s.player.pos.distance_to(lv.start) > 1.6 and not lv.lifts[0].shut, "the doors open and let you out %d" % i)
		check(lv.lifts[1].shut, "the lift out waits for the job")
		s.need_kill = false
		s.need_intel = false
		inp.move = Vector2.ZERO
		s.player.pos = lv.exit + Vector2(lv.lifts[1].out) * 2.0
		for k in 60:
			s.update(1.0 / 60.0, inp)
		check(not lv.lifts[1].shut and not s.won, "then its doors open %d" % i)
		inp.move = -Vector2(lv.lifts[1].out)
		for k in 150:
			s.update(1.0 / 60.0, inp)
		check(s.won and lv.lifts[1].shut, "they shut behind you and the floor is over %d" % i)
