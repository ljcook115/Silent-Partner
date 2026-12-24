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
		"idle": _idle(shard)
		"bot": _bots(shard)
		"rules": _rules()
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
		var s := Sim.new(lv, n, {}, i)
		for g in s.guards:
			check(lv.reach[lv.idx(g.pos)] >= 0, "guard reachable %d" % i)
			check(not s.need_kill or Story.floor_info(n, i).has("name"), "floor %d names its target" % n)
			check(not s.need_intel or Story.floor_info(n, i).has("file"), "floor %d names its file" % n)
			check(g.pos.distance_to(lv.start) > 5.0, "guard not on spawn %d (%.1f)" % [i, g.pos.distance_to(lv.start)])
	print("60 floors, avg %.1f areas, %.0f ms each" % [rooms / 60.0, (Time.get_ticks_msec() - t0) / 60.0])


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


func _rules() -> void:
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
	ev = _run(s, 0.8, {"aim": Vector2(30, 10)}, {"fire": true})
	check("window" in ev and s.level.broken.size() == 4, "bullets smash outer windows")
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
