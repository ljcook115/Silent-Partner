extends SceneTree
## Plays a few seconds using real key and mouse events, to prove the controls are wired up.
var main: Node
var f := 0
var t := 0.0
var fails := 0
var from := Vector2.ZERO
const SAVE := "user://keys_test.cfg"     # never the real one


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
		23:
			main.calls = true
			main.heard = 0
			main._start_floor()
			check(main.state == 5, "the lift phone rings before a floor")
			key(KEY_SPACE, true); key(KEY_SPACE, false)
		24:
			check(main.figures.values().all(func(f: Figure) -> bool: return f.hair is StripHair or f.model == "heavy"), "everybody has their hair")
			check(main.state == 5 and main.hud.line_at == 0, "Space finishes the line")
			main.hud.line_t = 60.0         # far longer than anybody needs to read it
			key(KEY_SPACE, true); key(KEY_SPACE, false)
		25:
			check(main.hud.line_at == 1, "Space again goes to the next, and only that far")
			key(KEY_ESCAPE, true); key(KEY_ESCAPE, false)
		26:
			check(main.state == 5 and main.hud.standby, "Esc skips the call, and the doors stay shut")
			key(KEY_ESCAPE, true); key(KEY_ESCAPE, false)
		27:
			check(main.state == 5, "they wait as long as you like")
			hold(MOUSE_BUTTON_LEFT, Vector2(900, 300), true)
		28:
			check(main.state == 1, "a click starts the floor")
			check(main.sim.stats.shots == 0, "without firing a shot, even held down")
			hold(MOUSE_BUTTON_LEFT, Vector2(900, 300), false)
			main._start_floor()
			check(main.state == 1, "a retry skips the call")
			# Another key for reloading, one that was taken already.
			main._pause(true)
			main.hud.show_options(main.hud.show_pause)
			main.hud.slots.reload.buttons[0].pressed.emit()
			key(KEY_Q, true); key(KEY_Q, false)
		29:
			check(Keys.binds.reload == [KEY_Q, 0] and Keys.binds.coin == [0, 0], "a new key is taken from whatever had it")
			check(main.state == 2, "and does nothing else while it is being chosen")
			main.hud.slots.coin.buttons[1].pressed.emit()
			key(KEY_ESCAPE, true); key(KEY_ESCAPE, false)
		30:
			check(Keys.binds.coin == [0, 0] and main.hud.waiting.is_empty() and main.hud.back.is_valid(), "Esc changes nothing")
			main.hud.slots.coin.buttons[1].pressed.emit()
			var b: Button = main.hud.slots.coin.buttons[1]
			click(MOUSE_BUTTON_XBUTTON1, root.get_final_transform() * b.get_global_rect().get_center())
		31:
			check(Keys.binds.coin == [0, -MOUSE_BUTTON_XBUTTON1], "a mouse button will do")
			key(KEY_F11, true); key(KEY_F11, false)
			key(KEY_ESCAPE, true); key(KEY_ESCAPE, false)
		32:
			check(main.hud.full, "F11 asks for full screen")
			check(main.state == 2 and not main.hud.back.is_valid(), "Esc goes back a page")
			key(KEY_ESCAPE, true); key(KEY_ESCAPE, false)
			s.player.mag = 3
			s.player.reserve = 10
		33:
			check(main.state == 1, "and then back to the game")
			key(KEY_Q, true); key(KEY_Q, false)
		34:
			check(s.player.reload > 0.0 and s.player.coins == 3, "the new key reloads, and no longer tosses a coin")
			check(Keys.label("reload") == "Q", "prompts name the new key")
			# Save it all, forget it all, and read it back.
			main.save_file = SAVE
			main.hud.volumes.Voice = 0.35
			main.best_score = 4321
			main.keep = true
			main._save()
			main.keep = false
			Keys.binds = Keys.fresh()
			var cfg := ConfigFile.new()
			cfg.load(SAVE)
			var saved := {}
			for a in cfg.get_section_keys("keys"):
				saved[a] = cfg.get_value("keys", a)
			Keys.restore(saved)
			check(Keys.binds.reload == [KEY_Q, 0] and Keys.binds.coin == [0, -MOUSE_BUTTON_XBUTTON1] and Keys.binds.up == [KEY_W, KEY_UP], "keys are remembered")
			check(cfg.get_value("volume", "Voice") == 0.35 and cfg.get_value("run", "score") == 4321 and cfg.get_value("screen", "full"), "so are volumes, the best score and full screen")
			DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
			Keys.restore({"up": "nonsense", "gone": [1, 2], "down": [KEY_W, 0]})
			check(Keys.binds.up == [0, KEY_UP] and Keys.binds.down == [KEY_W, 0] and not Keys.binds.has("gone"), "a spoilt save is survived")
			Keys.binds = Keys.fresh()
			main._title()
		35:
			# Turn them by hand.
			var at := main.get_viewport().get_visible_rect().size as Vector2 * Vector2(0.8, 0.5)
			hold(MOUSE_BUTTON_LEFT, root.get_final_transform() * at, true)
			var e := InputEventMouseMotion.new()
			e.position = root.get_final_transform() * (at + Vector2(200, 0))
			e.global_position = e.position
			e.relative = root.get_final_transform().basis_xform(Vector2(200, 0))
			e.button_mask = MOUSE_BUTTON_MASK_LEFT
			Input.parse_input_event(e)
			hold(MOUSE_BUTTON_LEFT, e.position, false)
			set_meta("facing", main.hero.facing)
		36:
			var by := angle_difference(get_meta("facing"), main.hero.facing)
			check(absf(by) > 1.0, "dragging turns the character (%.2f)" % by)
			check(absf(main.hero.feet[0].distance_to(main.hero.global_position) - main.hero.feet[1].distance_to(main.hero.global_position)) < 0.2, "feet and all")
			print("keys RESULT: ", "ALL PASS" if fails == 0 else "FAILED")
			return true
	return false