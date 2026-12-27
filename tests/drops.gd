extends SceneTree
## Everybody drops what they were holding when they die, and guards' guns can be picked up:
##   godot --path . --script tests/drops.gd
var main: Node
var f := 0
var who := 0
var fails := 0


func check(ok: bool, what: String) -> void:
	print("PASS  " if ok else "FAIL  ", what)
	fails += int(not ok)


func _initialize() -> void:
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(960, 540)
	AudioServer.set_bus_mute(0, true)
	main = load("res://main.tscn").instantiate()
	main.pilot = func(s: Sim) -> Dictionary: return {"move": Vector2.ZERO, "aim": s.player.pos + Vector2.RIGHT, "fire": false, "melee": false, "sneak": false, "roll": false, "use": false, "use_held": false, "reload": false, "coin": false, "ads": false}
	root.add_child(main)


func _process(_dt: float) -> bool:
	f += 1
	var k := f % 24
	if k == 4:
		main.partner = who
		main._title()
		main._choose(0)
		main._new_run()
		main.floor_no = 8
		main._start_floor()
	if k == 14:
		var held: Mesh = main.hero.gun.mesh
		var before: int = main.debris.size()
		main._death({"dir": Vector2.RIGHT, "pos": main.sim.player.pos}, main.sim.player.pos)
		var gun: Dictionary = main.debris[before] if main.debris.size() > before else {}
		check(not gun.is_empty() and gun.node.mesh == held, "%s drops their %s" % [Wardrobe.PARTNERS[who].name, Wardrobe.PARTNERS[who].arm])
		if who == 0:
			var seen := {}
			for g in main.sim.guards:
				var fig: Figure = main.figures[g.id]
				if seen.has(g.gun) or fig.gun == null:
					continue
				seen[g.gun] = true
				check(fig.weapon == g.gun, "a %s is seen holding the %s they were given" % [g.type, Sim.WEAPONS[g.gun].name])
				main.seen[g.id] = 0.0
				var had: int = main.sim.items.size()
				main.sim._kill(g, "shot", Vector2.RIGHT, "chest", g.pos)
				main._events()
				main._weapons(0.016)
				var it: Sim.Item = main.sim.items[-1] if main.sim.items.size() > had else null
				check(it != null and it.arm.kind == g.gun and it.arm.mag > 0 and main.item_nodes.has(it.id), "a %s leaves a loaded %s you can pick up" % [g.type, Sim.WEAPONS[g.gun].name])
	if k == 23:
		who += 1
		if who == 3:
			print("drops RESULT: ", "ALL PASS" if fails == 0 else "%d FAILED" % fails)
			return true
	return false
