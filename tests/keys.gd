extends SceneTree
## Plays a few seconds using real key and mouse events, to prove the controls are wired up.
var main: Node
var f := 0
var t := 0.0
var fails := 0
var from := Vector2.ZERO


func check(ok: bool, what: String) -> void:
	print("ok    " if ok else "FAIL  ", what)
	fails += int(not ok)


func key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	Input.parse_input_event(e)


func hold(button: MouseButton, at: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.pressed = down
	e.position = at
	e.global_position = at
	Input.parse_input_event(e)


## Move the pointer without pressing anything.
func point(at: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = root.get_final_transform() * at
	e.global_position = e.position
	Input.parse_input_event(e)


func click(button: MouseButton, at: Vector2) -> void:
	hold(button, at, true)
	hold(button, at, false)


func _initialize() -> void:
	AudioServer.set_bus_mute(0, true)
	main = load("res://main.tscn").instantiate()
	main.keep = false
	main.calls = false
	root.focus_exited.connect(func() -> void: print("note: the window lost focus"))
	root.add_child(main)


func _process(dt: float) -> bool:
	t += dt
	if t < 0.5:
		return false
	t = 0.0
	f += 1
	var s: Sim = main.sim
	match f:
		1:
			main.partner = 0           # not whoever was last saved
			main._choose(0)
			main.hud.show_title(0, 0)
			key(KEY_ENTER, true); key(KEY_ENTER, false)
		2:
			check(main.state == 1, "Enter starts the game")
			s = main.sim
			s.guards.clear()
			from = s.player.pos
			# Straight out of the lift, without waiting for its doors.
			s.level.lifts[0].open = 1.0
			s.level.slide(0, 0.0)
			s.time = 1.0
			var c := Vector2(s.level.lifts[0].out)
			set_meta("k", (KEY_D if c.x > 0 else KEY_A) if absf(c.x) > absf(c.y) else (KEY_S if c.y > 0 else KEY_W))
			key(get_meta("k"), true)
		3:
			key(get_meta("k"), false)
			check(s.player.pos.distance_to(from) > 0.8, "WASD moves")
			click(MOUSE_BUTTON_LEFT, Vector2(900, 300))
		4:
			check(s.stats.shots == 1, "left click fires")
			s.player.reserve = 10
			key(KEY_SHIFT, true); key(KEY_R, true); key(KEY_R, false)
		5:
			check(s.player.crouch, "Shift sneaks")
			check(s.player.reload > 0.0, "R reloads")
			key(KEY_SHIFT, false); key(KEY_Q, true); key(KEY_Q, false)
		6:
			check(s.player.coins == 2, "Q tosses a coin")
			hold(MOUSE_BUTTON_RIGHT, Vector2(900, 300), true)
		7:
			check(s.player.ads > 0.9, "holding right click aims")

			hold(MOUSE_BUTTON_RIGHT, Vector2(900, 300), false)
			key(KEY_C, true); key(KEY_C, false)
			key(KEY_ESCAPE, true); key(KEY_ESCAPE, false)
		8:
			check(main.state == 2, "Esc pauses")

			key(KEY_ESCAPE, true); key(KEY_ESCAPE, false)
		9:
			check(main.state == 1, "Esc resumes")
			check(s.player.crouch, "C toggles sneaking")
			s.player.slots[1] = Sim.Arm.make("guard", 5, 10)
			key(KEY_X, true); key(KEY_X, false)
		10:
			check(s.player.kind() == "guard" and main.hero.weapon == "guard", "X switches to the second weapon")
			key(KEY_F, true); key(KEY_F, false)
		11:
			check(s.player.combo == 0, "F throws a strike")
			key(KEY_G, true); key(KEY_G, false)
		12:
			check(s.items.size() == 1 and s.player.slots[1] == null and main.item_nodes.size() == 1, "G throws the weapon")
			s.player.pos = s.items[0].pos
			key(KEY_E, true); key(KEY_E, false)
		13:
			check(s.player.kind() == "guard" and s.items.is_empty(), "E picks it up")
			s.player.safe = 0.0
			s.hurt(9, Vector2.RIGHT)
		14: check(main.state == 4, "death is handled")
		16:
			key(KEY_R, true); key(KEY_R, false)
		17:
			check(main.state == 1 and main.sim.player.alive, "R retries the floor")
			main.sim.player.slots[1] = Sim.Arm.make("ak", 2, 30)
			main.sim.player.hand = 1
			main.sim.over = true
			main.sim.events.append({"t": "win"})
		18:
			check(main.state == 3, "win shows the perk screen")
			main.hud.perk_chosen.emit("mag")
		19:
			check(main.floor_no == 2 and main.sim.player.slots[0].size > 12, "perk applies on the next floor")
			check(main.sim.player.kind() == "ak" and main.sim.player.mag == 30 and main.hero.weapon == "ak" and main.hero.stowed_kind == "beretta", "the gun you left with comes too, reloaded")
			main.sim.player.hand = 0
			# A finisher with the mouse in the far corner: the camera has to stay with the fight.
			s = main.sim
			while s.guards.size() > 1:
				var g: Sim.Guard = s.guards.pop_back()
				main.figures[g.id].visible = false
			s.need_kill = false
			s.player.pos = s.level.center(s.level.nearest_nav(s.level.center(s.level.areas[s.level.start_area].rect.get_center())))
		20:
			# Stood wherever the player already faces, so the real pointer doesn't matter.
			var g := s.guards[0]
			for a: float in [0.0, 0.5, -0.5, 1.0, -1.0]:
				g.pos = s.player.pos + Vector2.from_angle(s.player.ang + a) * 1.0
				if s.level.type[s.level.idx(g.pos)] == Level.FLOOR and s.level.los(s.player.pos, g.pos, Level.STOP_BULLET):
					break
			s._reel(g, "daze", Vector2.ZERO, 9.0, 0.0)
			key(KEY_F, true); key(KEY_F, false)
			set_meta("height", main.height_now)
		21:
			check(s.stats.finishers == 1 or s.player.lock > 0.0, "F on somebody reeling is a finisher")
			var m: Vector2 = main.get_viewport().get_visible_rect().size
			point(m - Vector2(10, 10))
			main.hush_t = 9.0          # hold the shot, to measure where it settles
			s.player.lock = 0.0
			s.player.move = ""
		22:
			var m: Vector2 = main.get_viewport().get_visible_rect().size
			var at: Vector2 = main.cam.unproject_position(Vector3(s.player.pos.x, 0.9, s.player.pos.y)) / m
			check(at.distance_to(Vector2(0.5, 0.5)) < 0.16, "the camera centres on a finisher (%s, pointer at %s)" % [at, main.get_viewport().get_mouse_position() / m])
			check(main.height_now < float(get_meta("height")) * 0.75, "and closes in")
			main.hush_t = 0.0
			set_meta("hero", main.hero.get_instance_id())
			key(KEY_F3, true); key(KEY_F3, false)
		23:
			check(not NewLook.wanted and main.hero.get_instance_id() != int(get_meta("hero")), "F3 swaps to the old character models")
			check(main.figures.values().all(func(f: Figure) -> bool: return not f.hair is StripHair), "F3 gives the guards their old hair")
			key(KEY_F3, true); key(KEY_F3, false)
			main.calls = true
			main.heard = 0
			main._start_floor()
			check(main.state == 5, "the lift phone rings before a floor")
			key(KEY_SPACE, true); key(KEY_SPACE, false)
		24:
			check(NewLook.wanted, "and back to the new ones")
			check(main.figures.values().all(func(f: Figure) -> bool: return f.hair is StripHair or f.model == "heavy"), "guards wear the new hair")
			check(main.state == 5 and main.hud.line_at == 0, "Space finishes the line")
			key(KEY_SPACE, true); key(KEY_SPACE, false)
		25:
			check(main.hud.line_at >= 1, "Space again goes to the next")
			key(KEY_ESCAPE, true); key(KEY_ESCAPE, false)
		26:
			check(main.state == 1, "Esc hangs up and the doors open")
			main._start_floor()
			check(main.state == 1, "a retry skips the call")
			print("keys RESULT: ", "ALL PASS" if fails == 0 else "FAILED")
			return true
	return false