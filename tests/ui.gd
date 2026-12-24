extends SceneTree
## Opens every screen and every upgrade card, and checks that no text leaves its box:
##   godot --path . --script tests/ui.gd -- <out dir> <interface: 0 Paper Trail, 1 After Hours, 2 Nothing Personal>
var out := ""
var main: Node
var f := 0
var step := 0
var fails := 0
var shots := []
var keys: Array = []


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("FAIL  ", what)


func _initialize() -> void:
	out = OS.get_cmdline_user_args()[0]
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1600, 900)
	AudioServer.set_bus_mute(0, true)
	main = load("res://main.tscn").instantiate()
	main.keep = false
	main.calls = false
	main.pilot = func(s: Sim) -> Dictionary:
		s.player.safe = 9.0
		return {"move": Vector2.ZERO, "aim": s.player.pos + Vector2(3, 1), "fire": false, "melee": false, "sneak": false, "roll": false, "use": false, "use_held": false, "reload": false, "coin": false, "ads": false}
	root.add_child(main)
	keys = Sim.PERKS.keys()
	Look.trace = []


## Every label must sit inside the window and inside whichever button or panel holds it.
func _inside(what: String) -> void:
	var n := 0
	for l: Label in main.hud.root.find_children("*", "Label", true, false):
		if not l.is_visible_in_tree() or l.text == "" or l.modulate.a < 0.05:
			continue
		n += 1
		var r := l.get_global_rect()
		var view: Rect2 = main.hud.root.get_global_rect()
		check(view.grow(1.0).encloses(r), "%s: \"%s\" runs off the screen %s" % [what, l.text.left(40), r])
		var p := l.get_parent()
		while p and not (p is Button or p is PanelContainer):
			p = p.get_parent()
		if p:
			check((p as Control).get_global_rect().grow(1.0).encloses(r), "%s: \"%s\" leaves its box" % [what, l.text.left(40)])
		var need := l.get_theme_font("font").get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, l.size.x if l.autowrap_mode != TextServer.AUTOWRAP_OFF else -1.0, l.get_theme_font_size("font_size"))
		check(need.x <= l.size.x + 2.0 and need.y <= l.size.y + 2.0, "%s: \"%s\" doesn't fit its own label" % [what, l.text.left(40)])
	check(n > 0 or what in ["play", "call", "talk"], "%s shows text" % what)
	# What the look draws itself reports its own boxes.
	for t: Array in Look.trace:
		check((t[2] as Rect2).grow(3.0).encloses(t[1]), "%s: \"%s\" leaves its box %s %s" % [what, (t[0] as String).left(40), t[1], t[2]])
	Look.trace = []


func _process(_dt: float) -> bool:
	f += 1
	if f == 2:
		# After the saved settings have loaded.
		main.hud.wear(int(OS.get_cmdline_user_args()[1]) if OS.get_cmdline_user_args().size() > 1 else 0)
	if f % 14 != 0:
		return false
	match step:
		0: _shoot("title")
		1: main.hud.show_controls(func() -> void: pass)
		2: _shoot("controls")
		3:
			main._new_run()
			main.sim.perks = {"sight": 1, "mag": 1, "soles": 2, "belt": 1, "vest": 1}
			main.sim.player.vest = true
			main.sim.player.slots[1] = Sim.Arm.make("heavy", 3, 5)
			main.sim.player.crouch = true
			main.hud.streak = 3
			main.hud.streak_age = 0.0
			main.hud.toast("The top of a wall shows what's inside. Thin ones with studs are drywall: you can shoot through them, and so can they.", Hud.BRASS, 4.0)
		4: _shoot("play")
		5: main._pause(true)
		6: _shoot("pause")
		7:
			main._pause(false)
			main.hud.show_dead(3)
		8: _shoot("dead")
		9:
			main.hud.clear_screen()
			main.hud.brief(11, Story.floor_info(11, 3))
			main.hud.show_call(Story.call_for(11, "player_red").slice(3), "The Salesman")
			main.hud.line_t = 2.4
		10: _shoot("call")
		_:
			# All the cards, three at a time, for a gun and then for the bat.
			var i := (step - 11) / 2
			var batch := keys.slice(i * 3, i * 3 + 3)
			if batch.is_empty():
				print("ui RESULT: ", "ALL PASS" if fails == 0 else "%d FAILED" % fails)
				return true
			if step % 2 == 1:
				main.sim.own = "bat" if Sim.PERKS[batch[0]].kind == "bat" else "beretta"
				main.hud.show_clear(12, batch)
			else:
				_shoot("cards%d" % i)
	step += 1
	return false


func _shoot(name_: String) -> void:
	_inside(name_)
	root.get_texture().get_image().save_png("%s/ui%d_%s.png" % [out, main.hud.skin, name_])
