extends SceneTree
## Opens every screen and every upgrade card, and checks that no text leaves its box:
##   godot --path . --script tests/ui.gd -- <out dir>
var out := ""
var main: Node
var f := 0
var step := 0
var fails := 0
var shots := []
var keys: Array = []
var stood := []                  # where the title screen's buttons were for the first character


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


## The title screen for one character. Only the Broker has anything to choose, and nothing moves when he is picked.
func _title(who: int) -> void:
	var name_: String = Wardrobe.PARTNERS[who].name
	var hud: Hud = main.hud
	check(hud.l_partner.text == hud.look.heading(name_), "the title screen names %s" % name_)
	check(hud.mask_box.is_visible_in_tree() == (Wardrobe.PARTNERS[who].model == "player_bull"), "%s has the right choices" % name_)
	var at := hud.screen.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return not hud.mask_box.is_ancestor_of(b)).map(func(b: Button) -> Rect2: return b.get_global_rect())
	if who == 0:
		stood = at
	check(at == stood, "the buttons stay put for %s" % name_)
	_shoot("title%d" % who)


## Steps through every mask in every colour, and checks the names on screen keep up.
func _masks() -> void:
	var hud: Hud = main.hud
	var arrows := hud.mask_box.find_children("*", "Button", true, false)
	for m in Wardrobe.MASKS.size():
		for h in Wardrobe.mask().hides.size():
			check((not hud.l_mask or hud.l_mask.text == hud.look.heading(Wardrobe.mask().name)) and hud.l_hide.text == hud.look.heading(Wardrobe.hide_now()[0]), "the menu names the %s in %s" % [Wardrobe.mask().name, Wardrobe.hide_now()[0]])
			arrows[-1].pressed.emit()
		arrows[-1].pressed.emit()     # so the next mask has to go back to its first colour
		if not hud.l_mask:
			check(Wardrobe.picked == [0, 1], "the arrows step through the colours")
			break
		arrows[1].pressed.emit()
		check(Wardrobe.picked == [(m + 1) % Wardrobe.MASKS.size(), 0], "the arrows step through the masks")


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
	check(n > 0 or what in ["play", "cashed", "call", "start"], "%s shows text" % what)
	# What the look draws itself reports its own boxes.
	for t: Array in Look.trace:
		check((t[2] as Rect2).grow(3.0).encloses(t[1]), "%s: \"%s\" leaves its box %s %s" % [what, (t[0] as String).left(40), t[1], t[2]])
	Look.trace = []


func _process(_dt: float) -> bool:
	f += 1
	if f == 2:
		# After the saved settings have loaded.
		Wardrobe.picked = [0, 0]
		main._choose(-main.partner)
		main.hud.show_title(7, 0)
	if f % 14 != 0:
		return false
	match step:
		0, 1, 2, 3:
			_title(step)
			if step == 3:
				_masks()
			main._choose(1)
		4: main.hud.show_controls(func() -> void: pass)
		5:
			_shoot("controls")
			main.hud.show_options(func() -> void: pass)
			main.hud.waiting = ["reload", 1]
			Keys.binds.coin = [0, 0]
			Keys.binds.toss = [-MOUSE_BUTTON_MIDDLE, KEY_BRACKETLEFT]
			main.hud.name_keys()
		6:
			_shoot("options")
			Keys.binds = Keys.fresh()
			main._new_run()
			main.sim.perks = {"sight": 1, "mag": 1, "soles": 2, "belt": 1, "vest": 1}
			main.sim.player.vest = true
			main.sim.player.slots[1] = Sim.Arm.make("heavy", 3, 5)
			main.sim.player.crouch = true
			main.hud.earned = 128450
			main.hud.score_shown = 128450.0
			main.sim.chain = 5
			main.sim.chain_points = 1650
			main.sim.chain_t = 3.0
			main.hud.overlay.pop(main.sim.player.pos + Vector2(1, 0), 400)
			main.hud.toast("The top of a wall shows what's inside. Thin ones with studs are drywall: you can shoot through them, and so can they.", Hud.BRASS, 4.0)
		7:
			_shoot("play")
			main.sim._cash_in()
		8:
			check(main.sim.score == 1650 * 5 and main.hud.cashed == 1650 * 5, "a combo's points count for everybody in it")
			_shoot("cashed")
			main._pause(true)
		9: _shoot("pause")
		10:
			main._pause(false)
			main.sim.stats.best = 5
			main.hud.show_dead(3)
		11: _shoot("dead")
		12:
			main.hud.clear_screen()
			main.hud.brief(11, Story.floor_info(11, 3))
			main.hud.show_call(Story.call_for(11, "player_red").slice(3), "The Salesman")
			main.hud.line_t = 2.4
		13:
			_shoot("call")
			main.hud.press_on(true)
			check(main.hud.standby, "skipping the call still waits for you to start")
		14: _shoot("start")
		_:
			# All the cards, three at a time, for a gun and then for the bat.
			var i := (step - 15) / 2
			var batch := keys.slice(i * 3, i * 3 + 3)
			if batch.is_empty():
				print("ui RESULT: ", "ALL PASS" if fails == 0 else "%d FAILED" % fails)
				return true
			if step % 2 == 1:
				main.sim.own = "bat" if Sim.PERKS[batch[0]].kind == "bat" else "beretta"
				if i == 1:                   # the longest names, and your own gun left behind
					main.sim.player.slots.assign([Sim.Arm.make("elite", 24, 24), Sim.Arm.make("heavy", 5, 5)])
				elif i == 2:
					main.sim.player.slots.assign([Sim.Arm.make("beretta", 12, 12), null])
				main.hud.show_clear(12, batch)
			else:
				_shoot("cards%d" % i)
	step += 1
	return false


func _shoot(name_: String) -> void:
	_inside(name_)
	root.get_texture().get_image().save_png("%s/ui_%s.png" % [out, name_])
