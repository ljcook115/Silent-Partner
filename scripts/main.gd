extends Node3D
## Game flow: title, floors, death, perks. Feeds input to the Sim and turns its events into
## animation, ragdolls, blood, sound and camera work.

enum { TITLE, PLAY, PAUSE, CLEAR, DEAD, CALL }

const FOV := 36.0
# Where on the body each hit lands: height, share of the force the rest of the body takes, force multiplier.
const WOUND := {
	"head": [1.66, 0.20, 1.15], "neck": [1.52, 0.30, 1.0], "shoulder": [1.42, 0.24, 1.1], "chest": [1.27, 0.40, 1.0], "arm": [1.14, 0.22, 1.0], "leg": [0.50, 0.13, 1.1],
}

var state := TITLE
var sim: Sim
var view: LevelView
var vision: Vision
var gore: Gore
var hud := Hud.new()
var sound := Sound.new()
var cam := Camera3D.new()
var env := Environment.new()
var lighting := Lighting.new()
var panel := LightPanel.new(lighting)   # F1
var world: Node3D
var hero: Figure
var figures := {}
var seen := {}                   # guard id -> seconds since last in view
var dolls: Array[Dictionary] = []# {doll, fig, guard, wound, bleed, pooled, last}
var debris: Array[Dictionary] = []
var tracers := {}
var was := {}                    # where each living figure stood last frame
var floor_no := 1
var perks := {}
var run_seed := 0
var best := 0
var slow := 1.0
var slow_t := 0.0
var reflex := 0.0                # slow motion after being spotted
var trauma := 0.0
var focus := Vector2.ZERO
var zoom := 0.0
var low_view := Transform3D.IDENTITY
var hush := 0.0                  # 1 while the camera holds on a takedown, whatever the mouse is doing
var hush_t := 0.0
var hush_at := Vector2.ZERO
var height := 18.0               # camera height, set with the mouse wheel
var height_now := 18.0
var partner := 0
var pressed := {}
var crouched := false            # C toggles
var title_t := 0.0
var flash := OmniLight3D.new()
var halo := OmniLight3D.new()    # keeps the player readable in dark rooms
var stage: Array[SpotLight3D] = [] # title screen lighting
var coin_nodes: Array[MeshInstance3D] = []
var item_nodes := {}             # item id -> {node, from, turn, spin}
var beam: MeshInstance3D         # laser sight
var told := {}                   # hints already given this run
var hushed := {}                 # guard id -> seconds until they may speak again
var heard := 0                   # last floor whose phone call has been taken this run
var rise := 1.0                  # 0 at the lift, 1 once the camera is overhead
var calls := true                # tests turn the phone off
var soft: GradientTexture2D
var pilot := Callable()          # tests can supply input instead of the player
var keep := true                 # tests turn this off so they never touch the real save


func _ready() -> void:
	var cfg := ConfigFile.new()
	if cfg.load("user://save.cfg") == OK:
		best = cfg.get_value("run", "best", 0)
		partner = clampi(cfg.get_value("run", "partner", 0), 0, Wardrobe.PARTNERS.size() - 1)
		height = clampf(cfg.get_value("run", "height", 18.0), 8.0, 24.0)
		hud.skin = cfg.get_value("run", "look", 1)
		for m in Wardrobe.PARTNERS:
			var was_: Array = cfg.get_value("wardrobe", m.model, [0, 0])
			var most := Wardrobe.range_of(m.model)
			Wardrobe.picked[m.model] = [clampi(was_[0], 0, most[0] - 1), clampi(was_[1], 0, most[1] - 1)]
		for b: String in hud.volumes:
			hud.volumes[b] = cfg.get_value("volume", b, hud.volumes[b])
	add_child(sound)
	add_child(hud)
	add_child(cam)
	add_child(flash)
	cam.fov = FOV
	cam.near = 0.5
	cam.far = 220.0
	cam.make_current()
	add_child(halo)
	halo.light_specular = 0.05
	halo.light_color = Color("cfe0ff")
	for c: String in ["ffe9d2", "9fc0ff", "ffd9b0"]:
		var l := SpotLight3D.new()
		l.light_color = Color(c)
		l.spot_range = 7.0
		l.spot_angle = 32.0
		l.light_size = 0.15
		l.shadow_enabled = true
		l.visible = false
		add_child(l)
		stage.append(l)
	flash.omni_range = 7.0
	flash.light_energy = 0.0
	flash.shadow_enabled = true
	soft = GradientTexture2D.new()
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(1.0, 0.5)
	soft.gradient = Gradient.new()
	soft.gradient.colors = PackedColorArray([Color(1, 1, 1, 0.8), Color(1, 1, 1, 0)])
	_environment()
	if keep and not pilot.is_valid():
		lighting.load_file()
	lighting.apply()
	panel.may_save = func() -> bool: return keep and not pilot.is_valid()
	panel.opened.connect(func(_on: bool) -> void: _pointer())
	add_child(panel)
	for b: String in hud.volumes:
		sound.set_volume(b, hud.volumes[b])
	hud.start_pressed.connect(_new_run)
	hud.partner_changed.connect(_choose)
	hud.hair_changed.connect(_restyle)
	hud.look_changed.connect(_relook)
	hud.call_ended.connect(_hang_up)
	hud.syllable.connect(func(who: String) -> void:
		if who == "V":
			sound.wire()
		else:
			sound.say("heavy" if partner == 2 else "guard", partner, sim.player.pos, "mm", 0))
	hud.resume_pressed.connect(func() -> void: _pause(false))
	hud.lighting_pressed.connect(func() -> void:
		_pause(false)
		if not panel.visible:
			panel.toggle())
	hud.retry_pressed.connect(func() -> void: _start_floor())
	hud.title_pressed.connect(_title)
	hud.quit_pressed.connect(func() -> void: get_tree().quit())
	hud.volume_changed.connect(func(b: String, v: float) -> void:
		sound.set_volume(b, v)
		_save())
	hud.perk_chosen.connect(func(k: String) -> void:
		sound.ui("ui")
		perks[k] = perks.get(k, 0) + 1
		floor_no += 1
		_start_floor())
	_title()


## The fixed parts of the scene's light. Everything adjustable is in lighting.gd.
func _environment() -> void:
	var e := env
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("05070c")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.volumetric_fog_albedo = Color("9fb0c4")
	e.volumetric_fog_length = 48.0
	e.adjustment_enabled = true
	var w := WorldEnvironment.new()
	w.environment = e
	w.camera_attributes = lighting.lens
	add_child(w)
	var moon := DirectionalLight3D.new()
	moon.light_color = Color("7f9fd8")
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 60.0
	add_child(moon)
	lighting.env = e
	lighting.moon = moon
	lighting.halo = halo
	lighting.screen = get_viewport()


func _save() -> void:
	if not keep or pilot.is_valid():
		return
	var cfg := ConfigFile.new()
	cfg.set_value("run", "best", best)
	cfg.set_value("run", "partner", partner)
	cfg.set_value("run", "height", height)
	cfg.set_value("run", "look", hud.skin)
	for m: String in Wardrobe.picked:
		cfg.set_value("wardrobe", m, Wardrobe.picked[m])
	for b: String in hud.volumes:
		cfg.set_value("volume", b, hud.volumes[b])
	cfg.save("user://save.cfg")


# -------------------------------------------------------------------- flow

func _title() -> void:
	state = TITLE
	perks = {}
	run_seed = randi() % 1000000
	_load_floor(3, run_seed)
	vision.cover.visible = false
	for g in sim.guards:
		figures[g.id].visible = false
	hud.show_title(best, partner)
	sound.dying = false
	sound.muffled = false
	sound.mode = "menu"
	sound.start_track(0)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Step to the next look on the title screen.
func _choose(by: int) -> void:
	sound.ui("ui")
	partner = posmod(partner + by, Wardrobe.PARTNERS.size())
	hero.queue_free()
	_dress_hero()
	hud.name_partner(partner)
	_save()


## Another haircut (0) or colour (1) for whoever is on the title screen.
func _restyle(which: int, by: int) -> void:
	sound.ui("ui")
	var model: String = Wardrobe.PARTNERS[partner].model
	var now: Array = Wardrobe.pick(model).duplicate()
	now[which] = posmod(now[which] + by, Wardrobe.range_of(model)[which])
	Wardrobe.picked[model] = now
	hero.queue_free()
	_dress_hero()
	_save()


func _relook(by: int) -> void:
	sound.ui("ui")
	hud.wear(hud.skin + by)
	_save()


func _dress_hero() -> void:
	Figure.partner = Wardrobe.PARTNERS[partner].model
	hero = Figure.new("player")
	world.add_child(hero)
	hero.wield(Wardrobe.PARTNERS[partner].gun, perks)
	hero.position = _v3(sim.player.pos)


func _new_run() -> void:
	sound.ui("ui")
	floor_no = 1
	perks = {}
	told = {}
	heard = 0
	run_seed = randi() % 1000000
	_start_floor()


func _start_floor() -> void:
	_load_floor(floor_no, run_seed + floor_no * 1013)
	hud.brief(floor_no, Story.floor_info(floor_no, run_seed + floor_no))
	rise = 1.0
	if calls and heard < floor_no and not pilot.is_valid():
		# Take the call before the doors open.
		heard = floor_no
		state = CALL
		rise = 0.0
		title_t = 0.0
		hero.close_up(true)
		for g in sim.guards:
			figures[g.id].visible = false
		vision.cover.visible = false
		sound.dying = false
		sound.mode = "menu"
		sound.muffled = false
		sound.start_track(floor_no - 1)
		sound.ui("ring", -4.0)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		hud.show_call(Story.call_for(floor_no, Wardrobe.PARTNERS[partner].model), Wardrobe.PARTNERS[partner].name)
		return
	_open_doors()


func _hang_up() -> void:
	if state == CALL:
		sound.ui("tape_on", -3.0)
		_open_doors()


## The lift doors open and play begins.
func _open_doors() -> void:
	state = PLAY
	vision.cover.visible = true
	hero.hair.detail(clampf(1.6 / height, 0.05, 1.0))
	hero.close_up(false)
	for l in stage:
		l.visible = false
	hud.clear_screen()
	hud.play_ui.visible = true
	sound.dying = false
	sound.muffled = false
	sound.mode = "calm"
	sound.start_track(floor_no - 1)
	sound.ui("lift", -6.0)
	slow_t = 0.0
	reflex = 0.0
	crouched = false
	_pointer()
	hud.card_age = 0.0
	hushed.clear()
	if floor_no == 1:
		var n := sim
		get_tree().create_timer(5.0).timeout.connect(func() -> void:
			if sim == n and state == PLAY:
				hud.toast("The top of a wall shows what's inside. Thin ones with studs are drywall: you can shoot through them, and so can they.", Hud.BRASS, 4.0))


func _pause(on: bool) -> void:
	state = PAUSE if on else PLAY
	sound.muffled = on
	if on:
		hud.show_pause()
	else:
		hud.clear_screen()
		hud.play_ui.visible = true
	_pointer()


## The mouse pointer shows in menus and while the lighting window is open.
func _pointer() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CONFINED_HIDDEN if state == PLAY and not panel.visible else Input.MOUSE_MODE_VISIBLE


func _load_floor(n: int, seed_value: int) -> void:
	if world:
		world.queue_free()
	figures.clear()
	seen.clear()
	dolls.clear()
	debris.clear()
	tracers.clear()
	was.clear()
	coin_nodes.clear()
	item_nodes.clear()
	beam = null
	world = Node3D.new()
	add_child(world)
	var lv := Level.generate(seed_value, n)
	sim = Sim.new(lv, n, perks.duplicate(), seed_value, Wardrobe.PARTNERS[partner].gun)
	view = LevelView.new()
	world.add_child(view)
	view.build(lv)
	gore = Gore.new()
	world.add_child(gore)
	gore.setup(lv)
	vision = Vision.new()
	world.add_child(vision)
	vision.setup(lv)
	lighting.enter(view, vision)
	_dress_hero()
	for g in sim.guards:
		var f := Figure.new(g.type, g.id if g.type != "target" else n)
		world.add_child(f)
		f.position = _v3(g.pos)
		f.visible = false
		f.hair.detail(0.05)
		figures[g.id] = f
		seen[g.id] = 9.0
	hud.attach(sim, cam)
	hud.overlay.seen = seen
	focus = sim.player.pos
	trauma = 0.0
	zoom = 0.0


func _choices() -> Array:
	# Always at least one thing for the weapon and one for the person.
	var mine := "bat" if Wardrobe.PARTNERS[partner].gun == "bat" else "gun"
	var kit := []
	var self_ := []
	for k: String in Sim.PERKS:
		var p: Dictionary = Sim.PERKS[k]
		if perks.get(k, 0) < p.max:
			if p.kind == "self":
				self_.append(k)
			elif p.kind == mine:
				kit.append(k)
	kit.shuffle()
	self_.shuffle()
	var out := kit.slice(0, 1) + self_.slice(0, 1)
	var rest := kit.slice(1) + self_.slice(1)
	rest.shuffle()
	out += rest.slice(0, 3 - out.size())
	return out


static func _v3(p: Vector2, y := 0.0) -> Vector3:
	return Vector3(p.x, y, p.y)


# ------------------------------------------------------------------- input

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		pressed[e.physical_keycode] = true
		if e.physical_keycode == KEY_F1:
			panel.toggle()
		if e.physical_keycode == KEY_ESCAPE:
			if panel.visible:
				panel.toggle()
			elif state == CALL:
				hud.press_on(true)
				return
			elif state == PLAY:
				_pause(true)
			elif state == PAUSE:
				_pause(false)
		if e.physical_keycode == KEY_F2:
			_relook(1)
		if state == CALL and e.physical_keycode in [KEY_SPACE, KEY_ENTER, KEY_E, KEY_F]:
			hud.press_on()
			pressed.clear()
		if e.physical_keycode == KEY_C and state == PLAY:
			crouched = not crouched
		if e.physical_keycode == KEY_R and state == DEAD:
			_start_floor()
	if e is InputEventMouseButton and e.pressed and state == CALL and e.button_index == MOUSE_BUTTON_LEFT:
		hud.press_on()
	if e is InputEventMouseButton and e.pressed and state == PLAY:
		if e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			height = clampf(height * (0.90 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1.11), 8.0, 24.0)
			hero.hair.detail(clampf(1.6 / height, 0.05, 1.0))
			return
		pressed["m%d" % e.button_index] = true


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and state == PLAY and keep and not pilot.is_valid() and not panel.holds():
		_pause(true)


func _mouse_world() -> Vector2:
	var m := get_viewport().get_mouse_position()
	var o := cam.project_ray_origin(m)
	var d := cam.project_ray_normal(m)
	var t := (1.1 - o.y) / d.y
	return Vector2(o.x + d.x * t, o.z + d.z * t)


func _input_state() -> Dictionary:
	var k := func(c: Key) -> bool: return Input.is_physical_key_pressed(c)
	var move := Vector2(int(k.call(KEY_D)) - int(k.call(KEY_A)), int(k.call(KEY_S)) - int(k.call(KEY_W)))
	var out := {
		"move": move.normalized(), "aim": _mouse_world(),
		"fire": pressed.has("m1"), "ads": Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT), "melee": pressed.has(KEY_F),
		"sneak": k.call(KEY_SHIFT) or k.call(KEY_CTRL) or crouched, "roll": pressed.has(KEY_SPACE),
		"use": pressed.has(KEY_E), "use_held": k.call(KEY_E), "reload": pressed.has(KEY_R), "coin": pressed.has(KEY_Q),
		"fire_held": Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT), "toss": pressed.has(KEY_G) or pressed.has("m3"),
		"swap": pressed.has(KEY_X) or pressed.has(KEY_TAB), "slot": 0 if pressed.has(KEY_1) else 1 if pressed.has(KEY_2) else -1,
	}
	pressed.clear()
	return out


# ------------------------------------------------------------------- frame

const IDLE := {"move": Vector2.ZERO, "aim": Vector2.ZERO, "fire": false, "ads": false, "melee": false, "sneak": false,
	"roll": false, "use": false, "use_held": false, "reload": false, "coin": false, "fire_held": false, "toss": false, "swap": false, "slot": -1}


func _process(real_dt: float) -> void:
	real_dt = minf(real_dt, 0.05)
	slow_t -= real_dt
	reflex = maxf(0.0, reflex - real_dt)
	if state != PLAY:
		reflex = 0.0
	slow = lerpf(slow, 0.24 if reflex > 0.0 else 0.28 if slow_t > 0.0 else 1.0, 1.0 - exp(-14.0 * real_dt))
	sound.hush = reflex > 0.0
	sound.hear(sim.player.pos)
	hud.overlay.reflex = reflex
	env.adjustment_saturation = lerpf(env.adjustment_saturation, 0.35 if reflex > 0.0 else float(lighting.now("saturation")), 1.0 - exp(-9.0 * real_dt))
	var dt := real_dt * slow
	hud.beat = sound.beat()
	hud.peek = state == PLAY and Input.is_physical_key_pressed(KEY_V)
	if state == PAUSE or state == CLEAR:
		dt = 0.0
	if state != TITLE and state != CALL and panel.holds():
		dt = 0.0
		pressed.clear()
	if state == TITLE or state == CALL:
		_title_pose(real_dt)
	elif dt > 0.0:
		var inp := IDLE
		if state == PLAY:
			inp = pilot.call(sim) if pilot.is_valid() else _input_state()
		# Fixed-size slices keep bullets and AI stable at any frame rate.
		var n := maxi(1, ceili(dt * 90.0))
		for i in n:
			sim.update(dt / n, inp)
			if i == 0 and n > 1:
				inp = inp.duplicate()
				for once: String in ["melee", "roll", "use", "reload", "coin", "fire", "toss", "swap"]:
					inp[once] = false
				inp["slot"] = -1
		_events()
		_actors(dt)
		_bodies(dt)
		_scraps(dt)
		_weapons(dt)
		gore.step_drops(dt)
	flash.light_energy = maxf(0.0, flash.light_energy - real_dt * 70.0)
	var t := sim.tension() if state != TITLE and state != CALL else 0
	if state == PLAY:
		sound.mode = ["calm", "tense", "combat"][t]
	view.sync(dt, t, sound.beat(), sim.objective_done() and state != TITLE)
	_camera(real_dt)
	if Flora.leaf:
		Flora.leaf.set_shader_parameter("hero", hero.global_position + Vector3(0, 0.9, 0))
		Flora.leaf.set_shader_parameter("eye", cam.global_position)


func _actors(dt: float) -> void:
	var p := sim.player
	var eye := p.eye()
	vision.sync(eye)
	halo.position = Vector3(p.pos.x, 2.6, p.pos.y + 0.5)
	halo.visible = true
	if p.alive:
		hero.position = _v3(p.pos)
		hero.crouch = p.crouch
		hero.want_ads = p.ads
		if hero.weapon != p.kind():
			hero.wield(p.kind(), perks if p.kind() == sim.own else {}, false)
		hero.stow(p.slots[1 - p.hand].kind if p.slots[1 - p.hand] else "")
		var bare := not p.armed()
		hero.want_ready = 1.0 if p.ads > 0.05 or p.hot > 0.0 or bare and (sim.tension() == 2 or p.combo_t > 0.0) else 0.35 if sim.tension() == 2 or p.crouch else 0.0
		hero.move = p.act if p.act != "" else p.move if p.lock > 0.0 else ""
		hero.move_k = 1.0 - p.act_t / p.act_len if p.act != "" else 1.0 - p.lock / p.lock_len
		hero.roll = clampf(p.roll / Sim.ROLL, 0.0, 1.0)
		hero.roll_dir = p.roll_dir
		hero.vault = clampf(1.0 - p.vault / p.vault_len, 0.01, 1.0) if p.vault > 0.0 else 0.0
		hero.reload = 1.0 - p.reload / p.reload_len if p.reload > 0.0 else 0.0
		hero.foe = figures.get(p.victim.id) if p.victim else null
		hero.dragging = p.drag != null
		hero.brace = _v3(p.cover)
		hero.peek = _v3(p.peek)
		hero.tuck = _crowded(eye, p.ang, p.crouch and p.ads < 0.3) if p.vault <= 0.0 else 0.0
		hero.animate(dt, _moved(hero, p.pos, p.vel, dt), p.ang)
	for g in sim.guards:
		if not g.alive:
			continue
		var f: Figure = figures[g.id]
		var hidden: float = seen[g.id]
		seen[g.id] = 0.0 if vision.sees(eye, g.pos) else hidden + dt
		f.position = _v3(g.pos)
		f.visible = seen[g.id] < 0.16
		if not f.visible:
			continue
		if hidden > 0.3:
			f.fresh = true
			was.erase(f)
		_pose_guard(f, g, dt)
	_projectiles()


func _pose_guard(f: Figure, g: Sim.Guard, dt: float) -> void:
	var up := 0.0
	match g.state:
		Sim.COMBAT: up = 1.0
		Sim.INVESTIGATE: up = 0.8 if g.hurry else 0.3
		Sim.SEARCH: up = 0.7
	f.want_ready = up
	f.want_ads = 0.6 if g.state == Sim.COMBAT and g.sees else 0.0
	var p := sim.player
	var thrown := p.victim == g and Sim.FINISHERS.has(p.move)
	f.held = false
	var gripped := p.victim == g and Sim.SILENT.has(p.move)
	f.move = "got_" + p.move if gripped else ""
	f.foe = hero if gripped else null
	if gripped:
		f.move_k = 1.0 - p.lock / p.lock_len
	f.disarmed = not g.armed and g.type != "target"
	f.reel_want = 1.0 if g.reel > 0.3 or thrown else 0.0
	if g.reel_kind != "":
		f.reel_kind = g.reel_kind
	f.carry = {}
	if thrown:
		var hit: float = Sim.FINISHERS[p.move].hit
		f.carry = {"move": p.move, "k": (1.0 - p.lock / p.lock_len) / hit, "by": _v3(p.pos), "dir": _v3(Vector2.from_angle(p.ang))}
	f.cower = g.type == "target" and g.state == Sim.FLEE and g.vel.length() < 0.3
	f.tuck = _crowded(g.pos, g.ang, false)
	f.animate(dt, Vector2.ZERO if sim.over or g.held else _moved(f, g.pos, g.vel, dt), g.ang)


func _projectiles() -> void:
	var live := {}
	for b in sim.bullets:
		live[b] = true
		if not tracers.has(b):
			var n := MeshInstance3D.new()
			var m := BoxMesh.new()
			m.size = Vector3(0.75 if b.foe else 1.3, 0.03, 0.03)
			n.mesh = m
			n.material_override = Models.plain(Color("ff4a30") if b.foe else Color("ffe2a8"), 0.5, 0.0, 9.0 if b.foe else 5.0)
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			world.add_child(n)
			tracers[b] = n
		tracers[b].position = _v3(b.pos, 1.30)
		tracers[b].rotation.y = -b.dir.angle()
	for b: Sim.Bullet in tracers.keys():
		if not live.has(b):
			tracers[b].queue_free()
			tracers.erase(b)
	while coin_nodes.size() < sim.coins.size():
		var n := MeshInstance3D.new()
		var m := CylinderMesh.new()
		m.top_radius = 0.07
		m.bottom_radius = 0.07
		m.height = 0.02
		n.mesh = m
		n.material_override = Models.plain(Color("e8b85c"), 0.2, 0.9, 0.8)
		world.add_child(n)
		coin_nodes.append(n)
	for i in coin_nodes.size():
		coin_nodes[i].visible = i < sim.coins.size()
		if i < sim.coins.size():
			var c: Dictionary = sim.coins[i]
			var k: float = c.t / c.len
			coin_nodes[i].position = _v3(c.from.lerp(c.to, k), 1.2 * (1.0 - k) + sin(k * PI) * 1.1)
			coin_nodes[i].rotation = Vector3(k * 20.0, 0, k * 13.0)


# ------------------------------------------------------------------ bodies

## Speed actually covered, so nobody runs on the spot against a wall.
func _moved(f: Figure, p: Vector2, claimed: Vector2, dt: float) -> Vector2:
	var v: Vector2 = (p - was.get(f, p)) / dt
	was[f] = p
	return v if v.length() < claimed.length() + 0.5 else claimed


## 1 when something solid is right in front of the muzzle.
func _crowded(from: Vector2, ang: float, low: bool) -> float:
	var d := sim.level.cast(from, Vector2.from_angle(ang), 1.0, Level.STOP_BULLET | (1 << Level.LOW if low else 0))
	return 1.0 - smoothstep(0.42, 0.88, d)


## True if a body thrown this way would reach an outer window with nothing solid in between.
func _window_ahead(from: Vector2, dir: Vector2) -> bool:
	var d := 0.3
	while d < 3.6:
		var t := sim.level.type[sim.level.idx(from + dir * d)]
		if t == Level.WINDOW:
			return true
		if t != Level.FLOOR and t != Level.GLASS:
			return false
		d += 0.2
	return false


func _collapse(f: Figure, g: Sim.Guard, e: Dictionary) -> void:
	var p := g.pos if g else sim.player.pos
	var vel := g.vel if g else sim.player.vel
	f.position = _v3(p)
	if g and seen[g.id] > 0.16:
		f.fresh = true
		_pose_guard(f, g, 0.016)
	var doll := f.collapse(sim.level, vel)
	var w: Array = WOUND[e.get("part", "chest")]
	var at := _v3(e.get("at", p), w[0])
	var dir := _v3(e.dir)
	var power: float = e.get("power", 14.0) * w[2]
	if e.get("how", "shot") in ["finisher", "blunt"]:
		var from := _v3(Vector2.from_angle(sim.player.ang))
		Moves.launch(doll, e.move if e.get("move", "") != "" else "swing", from, power * (1.35 if _window_ahead(p, e.dir) else 1.0))
	elif e.get("how", "shot") == "melee":
		# A snapped neck folds where it stands. Somebody choked is let down.
		Moves.launch(doll, e.move, dir)
		f.snapped = 1.2 if e.move == "snap" else 0.0
	elif _window_ahead(p, e.dir):
		doll.strike(at, dir, power, 0.62, 2.4)
	else:
		doll.strike(at, dir, power, w[1])
	var wound := 0
	for i in Ragdoll.COUNT:
		if doll.p[i].distance_squared_to(at) < doll.p[wound].distance_squared_to(at):
			wound = i
	dolls.append({"doll": doll, "fig": f, "guard": g, "wound": wound, "bleed": 0.0 if e.get("how", "") in ["melee", "finisher"] else 1.6,
		"pooled": e.get("how", "") in ["melee", "finisher"], "last": p, "smear": 1.0, "known": g == null or seen[g.id] < 0.16})
	if g:
		g.physical = true
		g.push = Vector2.ZERO
	if g and f.gun:
		f.gun.visible = false        # what they held is on its way to the floor, see _weapons
	elif f.gun and f.gun.visible and not sim.won:
		var t := f.gun.global_transform
		f.gun.visible = false
		var n := f.gun.duplicate() as MeshInstance3D
		n.visible = true
		world.add_child(n)
		n.global_transform = t
		debris.append({"node": n, "vel": dir * randf_range(1.5, 3.5) + Vector3(randf_range(-1, 1), randf_range(1.5, 3.0), randf_range(-1, 1)),
			"spin": Vector3(randf_range(-9, 9), randf_range(-12, 12), randf_range(-9, 9)), "flat": true, "lift": 0.02})


func _bodies(dt: float) -> void:
	var p := sim.player
	for d in dolls:
		var doll: Ragdoll = d.doll
		var g: Sim.Guard = d.guard
		var f: Figure = d.fig
		doll.leash = Vector3.INF
		if g and p.drag == g and p.alive:
			doll.leash = hero.hand()
		if not d.known and vision.sees(p.eye(), g.pos):
			d.known = true
		f.visible = (d.known or doll.outside) and doll.center().y > -70.0
		if doll.asleep and doll.leash == Vector3.INF:
			if not d.pooled and not doll.outside:
				d.pooled = true
				var w: Vector3 = doll.p[d.wound]
				gore.pool(Vector2(w.x, w.z), randf_range(0.5, 0.75) * (1.2 if d.wound == Ragdoll.HEAD else 1.0))
			continue
		doll.step(dt)
		for b in doll.breaks:
			_smash(b.cell, Vector2(b.dir.x, b.dir.z).normalized())
		for t in doll.thumps:
			sound.at("body", Vector2(t.x, t.z), -4.0)
		f.follow_doll(dt)
		var c := doll.center()
		var flat := Vector2(c.x, c.z)
		if d.bleed > 0.0 and dt > 0.0:
			d.bleed -= dt
			var w: int = d.wound
			var v: Vector3 = (doll.p[w] - doll.old[w]) / Ragdoll.H
			if randf() < dt * 55.0 * d.bleed:
				gore.bleed(doll.p[w], v, 2)
		if g:
			if doll.outside:
				g.gone = true
			else:
				g.pos = flat
			if p.drag == g and d.smear > 0.05 and d.bleed != 0.0 and flat.distance_to(d.last) > 0.3:
				gore.smear(d.last, flat, d.smear)
				d.smear -= 0.035
				d.last = flat
			elif p.drag != g:
				d.last = flat


## A body went through glass.
func _smash(cell: Vector2i, dir: Vector2) -> void:
	var t := sim.level.type[cell.y * sim.level.W + cell.x]
	var at := sim.level.center(cell)
	if t == Level.WINDOW:
		var cells := sim.level.break_window(cell)
		if cells.is_empty():
			return
		view.break_window(cells)
		_glass(cells, dir)
		slow_t = maxf(slow_t, 0.5)
	elif t == Level.GLASS:
		var cells := sim.level.shatter(cell)
		view.shatter(cells)
		hud.radar.rebuild_map()
		_glass(cells, dir)
	else:
		return
	sound.at("glass", at)
	trauma = minf(1.0, trauma + 0.3)
	if not sim.over:
		sim.noise(at, 9.0, "glass")


func _glass(cells: Array, dir: Vector2) -> void:
	for c: Vector2i in cells:
		var q := sim.level.center(c)
		_shatter(_v3(q, 1.3), dir)
		var at := q + dir * randf_range(0.1, 0.6)
		if sim.level.contains(at) and sim.level.type[sim.level.idx(at)] == Level.FLOOR:
			gore.shards(at, randf_range(0.8, 1.2))


## Weapons lying about, falling or flying.
func _weapons(dt: float) -> void:
	var live := {}
	for it in sim.items:
		live[it.id] = true
		if not item_nodes.has(it.id):
			_item_node(it, _v3(it.from, 1.1), 0.0)
		var d: Dictionary = item_nodes[it.id]
		var n: Node3D = d.node
		if it.t >= 1.0:
			if not d.down:
				d.down = true
				n.position = _v3(it.pos, 0.035)
				n.rotation = Vector3(PI * 0.5, d.turn, 0)
			continue
		if d.down or d.to != it.to:
			d.down = false
			d.to = it.to
			d.from = n.position
		var k := it.t
		var up: float = 0.35 if it.thrown else 0.55
		n.position = Vector3(it.pos.x, lerpf(d.from.y, 0.035, k * k) + sin(k * PI) * up, it.pos.y)
		d.turn += dt * d.spin
		n.rotation = Vector3(lerpf(0.0, PI * 0.5, minf(1.0, k * 1.5)), d.turn, 0)
	for id: int in item_nodes.keys():
		if not live.has(id):
			item_nodes[id].node.queue_free()
			item_nodes.erase(id)
	_laser()


func _item_node(it: Sim.Item, at: Vector3, turn: float) -> void:
	var n := Models.gun(it.arm.kind)
	n.mesh = Models.far("gun_" + it.arm.kind)
	world.add_child(n)
	n.position = at
	item_nodes[it.id] = {"node": n, "from": at, "to": it.to, "turn": turn, "spin": 19.0 if it.thrown else randf_range(-9.0, 9.0), "down": false}


## The laser sight's beam, from under the barrel to whatever it meets.
func _laser() -> void:
	var p := sim.player
	var on: bool = p.alive and sim.fitted("laser") > 0 and p.act == "" and p.lock <= 0.0 and p.roll <= 0.0 and p.vault <= 0.0 and hero.gun and hero.gun.visible
	if beam == null:
		if not on:
			return
		beam = MeshInstance3D.new()
		var m := BoxMesh.new()
		m.size = Vector3(1, 0.008, 0.008)
		beam.mesh = m
		beam.material_override = Models.plain(Color("ff1a2a"), 0.5, 0.0, 3.0)
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world.add_child(beam)
	beam.visible = on
	if not on:
		return
	var from := hero.muzzle() - Vector3(0, 0.04, 0)
	var dir := Vector2.from_angle(p.ang)
	var start := Vector2(from.x, from.z)
	var d := sim.level.cast(start, dir, 24.0, Level.STOP_BULLET & ~(1 << Level.GLASS))
	for g in sim.guards:
		if g.alive:
			var q := g.pos - start
			if absf(q.cross(dir)) < 0.25 and q.dot(dir) > 0.0:
				d = minf(d, q.dot(dir) - 0.15)
	d = maxf(d, 0.05)
	beam.scale = Vector3(d, 1, 1)
	beam.position = Vector3(from.x, from.y, from.z) + _v3(dir) * d * 0.5
	beam.rotation = Vector3(0, -p.ang, 0)


## Dropped guns and spent casings.
func _scraps(dt: float) -> void:
	while debris.size() > 90:
		var old: Dictionary = debris.pop_front()
		old.node.queue_free()
	for d in debris:
		if d.vel == Vector3.ZERO:
			continue
		var n: Node3D = d.node
		d.vel.y -= 9.8 * dt
		var q: Vector3 = n.position + d.vel * dt
		var flat := Vector2(q.x, q.z)
		var ground := -80.0
		if sim.level.contains(flat):
			var t := sim.level.type[sim.level.idx(flat)]
			ground = Level.TOP[t] if t != Level.FLOOR else 0.0
			if q.y < ground - 0.15:
				d.vel.x *= -0.3
				d.vel.z *= -0.3
				q = n.position
				ground = 0.0
		if q.y < ground + d.lift:
			q.y = ground + d.lift
			if absf(d.vel.y) < 0.8:
				d.vel = Vector3.ZERO
				if d.flat:
					n.rotation = Vector3(PI * 0.5, n.rotation.y, 0)
			else:
				d.vel = Vector3(d.vel.x * 0.5, -d.vel.y * 0.35, d.vel.z * 0.5)
				d.spin *= 0.5
		if q.y < -70.0:
			d.vel = Vector3.ZERO
		n.position = q
		if d.vel != Vector3.ZERO:
			n.rotation += d.spin * dt


func _casing(at: Vector3, ang: float) -> void:
	var n := MeshInstance3D.new()
	var m := CylinderMesh.new()
	m.top_radius = 0.009
	m.bottom_radius = 0.010
	m.height = 0.04
	m.radial_segments = 8
	n.mesh = m
	n.material_override = Models.plain(Color("d8a84a"), 0.25, 0.9)
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(n)
	n.position = at
	var side := Vector2.from_angle(ang + PI / 2 + randf_range(-0.4, 0.4)) * randf_range(1.4, 2.6)
	debris.append({"node": n, "vel": Vector3(side.x, randf_range(1.6, 2.6), side.y), "spin": Vector3(randf_range(-20, 20), 0, randf_range(-20, 20)), "flat": true, "lift": 0.01})
	var where := Vector2(at.x, at.z)
	get_tree().create_timer(randf_range(0.42, 0.55)).timeout.connect(func() -> void: sound.at("brass", where, 0.0, 0.12))


# ------------------------------------------------------------------ camera

func _title_pose(dt: float) -> void:
	title_t += dt
	var p := sim.player
	hero.position = _v3(p.pos)
	hero.want_ready = 0.0
	# A draught through the lobby, so hair, tie and coat stir.
	var gust := 0.5 + 0.5 * sin(title_t * 0.7) * sin(title_t * 0.43 + 1.0)
	hero.wind = _v3(Vector2.from_angle(p.ang + 1.9)) * (1.2 + 3.4 * gust * gust)
	hero.animate(dt, Vector2.ZERO, p.ang + 0.25 * sin(title_t * 0.3))
	# Key light from one side, so half the face falls into shadow.
	var f := Vector2.from_angle(p.ang)
	halo.visible = false
	var s := Vector2(-f.y, f.x)
	# Key from one side, a cold rim over the far shoulder and a warm kicker behind.
	for i in 3:
		stage[i].visible = true
		stage[i].light_energy = [0.85, 5.0, 3.4][i]
		stage[i].look_at_from_position(_v3(p.pos + [f * 1.7 + s * 2.0, f * -0.55 - s * 1.5, f * -0.6 + s * 1.3][i], [2.5, 2.35, 2.2][i]), _v3(p.pos, 1.35))


func _camera(dt: float) -> void:
	if state == TITLE or state == CALL:
		# Low three-quarter view with the character on the right, clear of the menu.
		var p := sim.player
		var fwd := Vector2.from_angle(p.ang)
		var side := Vector2(-fwd.y, fwd.x)
		var at := p.pos + fwd * 2.9 + side * (0.9 + 0.12 * sin(title_t * 0.2))
		cam.fov = 30.0
		cam.position = _v3(at, 1.55)
		var right := Vector2(fwd.y, -fwd.x)
		cam.look_at(_v3(p.pos + right * 0.0, 1.28))
		cam.rotate_object_local(Vector3.UP, 0.22 if state == TITLE else 0.0)
		low_view = cam.transform
		return
	var p := sim.player
	if panel.holds():
		# Frozen for lighting work: WASD looks around the floor.
		var k := func(c: Key) -> int: return int(Input.is_physical_key_pressed(c))
		focus += Vector2(k.call(KEY_D) - k.call(KEY_A), k.call(KEY_S) - k.call(KEY_W)) * dt * height_now * 0.8
		height_now = lerpf(height_now, height, 1.0 - exp(-8.0 * dt))
		cam.position = Vector3(focus.x, height_now, focus.y + height_now * 0.282)
		return
	var want := p.pos
	# A takedown or finisher takes the camera: it closes in on the two of them and ignores the mouse, then stays
	# long enough to see the body land.
	if p.lock > 0.0 and p.move != "" and state == PLAY:
		hush_t = 0.30 if Sim.SILENT.has(p.move) else 0.45
		hush_at = p.pos.lerp(p.victim.pos, 0.5) if p.victim else hush_at.lerp(p.pos, 1.0 - exp(-3.0 * dt))
	else:
		hush_t -= dt
	hush = move_toward(hush, 1.0 if hush_t > 0.0 and state == PLAY else 0.0, dt * (6.0 if hush_t > 0.0 else 2.6))
	var held := smoothstep(0.0, 1.0, hush)
	zoom = lerpf(zoom, p.ads if state == PLAY else 0.0, 1.0 - exp(-7.0 * dt))
	if state == PLAY:
		var m := get_viewport().get_mouse_position() / get_viewport().get_visible_rect().size - Vector2(0.5, 0.5)
		if pilot.is_valid():
			m = Vector2.from_angle(p.ang) * 0.25
		# Aiming pushes the view out along the shot and closes in.
		var near := height_now / 22.0
		want += (m * Vector2(9.0, 7.0) * near * (1.0 + 0.9 * zoom)).limit_length((4.5 + 3.0 * zoom) * near)
	focus = focus.lerp(want.lerp(hush_at, held), 1.0 - exp(-lerpf(7.0, 13.0, held) * dt))
	trauma = maxf(0.0, trauma - dt * 2.0)
	var s := trauma * trauma * 0.55
	var j := Vector3(randf_range(-s, s), 0, randf_range(-s, s))
	cam.fov = FOV - 3.5 * zoom - 2.0 * minf(1.0, reflex * 3.0)
	height_now = lerpf(height_now, lerpf(height, minf(height, maxf(8.0, height * 0.58)), held), 1.0 - exp(-8.0 * dt))
	cam.position = Vector3(focus.x, height_now, focus.y + height_now * 0.282) + j
	cam.rotation = Vector3(-atan2(1.0, 0.282), 0, 0)
	if rise < 1.0:
		# Up and out of the lift.
		rise = minf(1.0, rise + dt / 1.1)
		var k := rise * rise * (3.0 - 2.0 * rise)
		var over := cam.transform
		var hero_at := _v3(p.pos, lerpf(1.28, 0.6, k))
		# Climbs in an arc, and never takes its eyes off whoever got out.
		var from := low_view.origin.lerp(over.origin, k)
		from.y = lerpf(low_view.origin.y, over.origin.y, pow(k, 0.7))
		var aim := hero_at.lerp(Vector3(focus.x, 0.0, focus.y), smoothstep(0.5, 1.0, k))
		cam.look_at_from_position(from, aim, Vector3.UP.lerp(Vector3.FORWARD, smoothstep(0.35, 0.95, k)).normalized())
		if k > 0.8:
			cam.transform = cam.transform.interpolate_with(over, smoothstep(0.8, 1.0, k))
		cam.fov = lerpf(30.0, cam.fov, k)


# ------------------------------------------------------------------ effects

func _burst(at: Vector3, dir: Vector2, col: Color, n: int, sz: Vector3, speed: float, life: float, glow := 0.0) -> void:
	var g := GPUParticles3D.new()
	var m := ParticleProcessMaterial.new()
	m.direction = Vector3(dir.x, 0.35, dir.y)
	m.spread = 38.0
	m.initial_velocity_min = speed * 0.25
	m.initial_velocity_max = speed
	m.gravity = Vector3(0, -9.8, 0)
	m.angular_velocity_min = -500.0
	m.angular_velocity_max = 500.0
	m.particle_flag_rotate_y = true
	m.scale_min = 0.35
	m.scale_max = 1.0
	var b := BoxMesh.new()
	b.size = sz
	b.material = Models.plain(col, 0.2, 0.0, glow)
	g.process_material = m
	g.draw_pass_1 = b
	_emit(g, at, n, life)


## Triangular slivers of clear glass that catch the light as they tumble.
func _shatter(at: Vector3, dir: Vector2) -> void:
	var g := GPUParticles3D.new()
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(0.22, 0.8, 0.22)
	m.direction = Vector3(dir.x, 0.12, dir.y)
	m.spread = 32.0
	m.initial_velocity_min = 0.8
	m.initial_velocity_max = 7.0
	m.gravity = Vector3(0, -9.8, 0)
	m.angle_min = -180.0
	m.angle_max = 180.0
	m.angular_velocity_min = -700.0
	m.angular_velocity_max = 700.0
	m.particle_flag_rotate_y = true
	m.scale_min = 0.2
	m.scale_max = 1.0
	var b := PrismMesh.new()
	b.size = Vector3(0.09, 0.13, 0.006)
	b.left_to_right = 0.2
	var mt := StandardMaterial3D.new()
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.cull_mode = BaseMaterial3D.CULL_DISABLED
	mt.albedo_color = Color(0.62, 0.85, 0.90, 0.34)
	mt.metallic = 0.6
	mt.roughness = 0.06
	mt.emission_enabled = true
	mt.emission = Color("7fc4d6")
	mt.emission_energy_multiplier = 0.10
	b.material = mt
	g.process_material = m
	g.draw_pass_1 = b
	_emit(g, at, 44, 1.1)


## Soft cloud: drywall dust, blood mist, gun smoke.
func _puff(at: Vector3, dir: Vector2, col: Color, n: int, size: float, speed: float, life: float) -> void:
	var g := GPUParticles3D.new()
	var m := ParticleProcessMaterial.new()
	m.direction = Vector3(dir.x, 0.15, dir.y)
	m.spread = 24.0
	m.initial_velocity_min = speed * 0.2
	m.initial_velocity_max = speed
	m.damping_min = speed * 1.6
	m.damping_max = speed * 2.4
	m.gravity = Vector3(0, -0.4, 0)
	m.scale_min = 0.5
	m.scale_max = 1.0
	var ramp := GradientTexture1D.new()
	ramp.gradient = Gradient.new()
	ramp.gradient.colors = PackedColorArray([col, Color(col, 0.0)])
	m.color_ramp = ramp
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	var mt := StandardMaterial3D.new()
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mt.vertex_color_use_as_albedo = true
	mt.albedo_texture = soft
	mt.roughness = 1.0
	q.material = mt
	g.process_material = m
	g.draw_pass_1 = q
	_emit(g, at, n, life)


func _emit(g: GPUParticles3D, at: Vector3, n: int, life: float) -> void:
	g.amount = n
	g.lifetime = life
	g.one_shot = true
	g.explosiveness = 0.95
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.position = at
	world.add_child(g)
	g.emitting = true
	g.finished.connect(g.queue_free)


func _ring(at: Vector2, r: float) -> void:
	var n := MeshInstance3D.new()
	var m := TorusMesh.new()
	m.inner_radius = 0.988
	m.outer_radius = 1.0
	m.rings = 96
	n.mesh = m
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.albedo_color = Color(0.95, 0.9, 0.75, 0.35)
	n.material_override = mt
	n.position = _v3(at, 0.06)
	n.scale = Vector3(0.1, 0.1, 0.1)
	world.add_child(n)
	var t := create_tween().set_parallel()
	t.tween_property(n, "scale", Vector3(r, 0.1, r), 0.4).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	t.tween_property(mt, "albedo_color:a", 0.0, 0.45)
	t.chain().tween_callback(n.queue_free)


## Put a point on the face of the wall it is nearest to.
func _on_face(p: Vector2, normal: Vector2) -> Vector2:
	var axis := 0 if normal.x != 0.0 else 1
	var c := sim.level.cell_of(p - normal * 0.2)
	if sim.level.type[sim.level.idx(sim.level.center(c))] in [Level.WALL, Level.DRY]:
		p[axis] = sim.level.center(c)[axis] + normal[axis] * sim.level.face(c, axis)
	else:
		p[axis] = roundf(p[axis] / Level.CELL) * Level.CELL
	return p


# ------------------------------------------------------------------ events

func _events() -> void:
	var list := sim.events
	sim.events = []
	for e in list:
		var p: Vector2 = e.get("pos", Vector2.ZERO)
		match e.t:
			"shot": _shot_fx(e, p)
			"noise":
				if e.kind in ["coin", "shot", "glass"]:
					_ring(p, e.r)
			"step":
				sound.at("step1" if randf() < 0.5 else "step2", p, -9.0 if e.quiet else 0.0, 0.12)
				gore.step(-1, p, sim.player.vel.angle() if sim.player.vel.length() > 0.2 else sim.player.ang)
			"guard_step":
				sound.at("step_heavy" if e.heavy else ("step1" if randf() < 0.5 else "step2"), p, 3.0, 0.15)
				var near := p.distance_to(sim.player.pos)
				var known := false
				for g in sim.guards:
					if g.alive and g.pos.distance_to(p) < 0.1:
						known = seen[g.id] < 0.16
						gore.step(g.id, p, g.ang)
				if not known and near < 7.5:
					hud.overlay.ping(p, 1.0 - near / 9.0)
			"door": sound.at("door", p)
			"glass":
				view.shatter(e.cells)
				hud.radar.rebuild_map()
				_glass(e.cells, e.dir)
				sound.at("glass", p)
				trauma = minf(1.0, trauma + 0.3)
			"window":
				view.break_window(e.cells)
				_glass(e.cells, e.dir)
				sound.at("glass", p)
				trauma = minf(1.0, trauma + 0.2)
			"impact":
				var stone: bool = e.kind == "stone"
				_burst(_v3(p, 1.3), -e.dir, Color("c9b79a") if stone else Color("8a5c34"), 8, Vector3(0.04, 0.04, 0.04), 3.4, 0.4)
				_puff(_v3(p, 1.3), e.normal, Color(0.62, 0.58, 0.53, 0.5), 5, 0.45, 1.6, 0.7)
				gore.hole(_v3(_on_face(p, e.normal), 1.3), _v3(e.normal), "stone" if stone else "wood")
				sound.at("impact", p)
			"pierce": _pierce_fx(e, p)
			"takedown":
				sound.at("takedown", p)
				slow_t = 0.16
			"finisher":
				sound.at("whoosh", p, 0.0, 0.05)
			"swing":
				sound.at("bat_swing" if e.move == "swing" else "whoosh", p, 0.0 if e.move == "swing" else -4.0)
			"blow": _blow_fx(e, p)
			"smack":
				sound.at("bat_hit" if e.kind == "bat" else "punch", p)
				_flinch_of(e.id, e.dir, 1.6)
				trauma = minf(1.0, trauma + 0.2)
			"wound":
				sound.at("hit", p)
				hud.overlay.hit_mark = 1.0
				gore.shot(_v3(e.at, WOUND[e.part][0]), _v3(e.dir), e.part)
				_flinch_of(e.id, e.dir, 1.3)
				_hint("reel", "They're reeling. Close in and press F to finish it.")
			"drop":
				for it in sim.items:
					if it.id == e.id:
						var held: Figure = figures[e.guard]
						var shown: bool = held.gun and held.gun.visible and held.visible
						_item_node(it, held.gun.global_position if shown else _v3(p, 0.95), held.gun.global_rotation.y if shown else randf() * TAU)
			"throw":
				sound.at("bat_swing", p, -2.0)
				for it in sim.items:
					if it.id == e.id:
						_item_node(it, hero.hand(), -sim.player.ang)
			"land":
				sound.at("clatter", p, 2.0 if e.kind == "bat" else 0.0)
				_hint("take", "E picks up a weapon. You can carry two: X switches, G throws.")
			"take":
				sound.at("grab", p)
				if not e.merged:
					hud.toast("%s, %d rounds" % [Sim.WEAPONS[e.kind].name, sim.player.mag] if sim.player.armed() else Sim.WEAPONS[e.kind].name)
			"swap": sound.at("grab", p, -4.0)
			"rearm":
				sound.at("grab", p, -3.0)
				_bark("rearm", e.id)
			"vest":
				sound.at("vest", p)
				hud.toast("The vest took it. You won't get another.", Hud.BLOOD, 2.6)
				hud.hurt_flash = 0.7
				trauma = 0.8
				slow_t = 0.35
				hero.flinch(e.dir, 1.6)
				_puff(_v3(p, 1.3), -e.dir, Color(0.55, 0.55, 0.58, 0.6), 8, 0.35, 2.4, 0.6)
			"kill": _kill_fx(e, p)
			"objective":
				if sim.objective_done():
					sound.ui("objective")
					slow_t = 0.45
					hud.toast("Contract fulfilled. Get to the lift.", Hud.BRASS)
				elif sim.need_intel and sim.intel < 1.0:
					hud.toast("Target down. Now copy the files.", Hud.BRASS)
				else:
					hud.toast("Files copied. The target is still breathing.", Hud.BRASS)
			"huh":
				sound.at("huh", p)
				_bark("huh", e.id)
			"alert":
				sound.at("alert", p, 0.0)
				_bark("alert", e.id)
			"lost", "calm", "recover": _bark(e.t, e.id)
			"witness": _bark("witness", e.id, e.body, 0.25)
			"reel": _bark(e.kind, e.id)
			"reflex":
				if state == PLAY and sim.player.alive:
					reflex = 0.85 * (1 + sim.perk("cold"))
			"body":
				hud.toast("A body was found", Hud.BLOOD)
				sound.at("alert", p, -3.0)
				_bark("body", e.id, e.body)
				if e.also >= 0:
					_bark("body_answer", e.also, e.body, 1.5)
			"radio":
				hud.toast("Security is converging on you", Hud.BLOOD)
				sound.ui("radio")
				_bark("radio", e.id)
			"toss": sound.at("toss", p)
			"coin": sound.at("coin", p)
			"reload": sound.at("reload", p, 0.0, 0.0)
			"empty": sound.at("empty", p)
			"ammo":
				sound.at("ammo", p)
				hud.toast("+%d %s" % [e.n, "shells" if e.kind == "shell" else "rounds"])
			"roll": sound.at("roll", p)
			"vault": sound.at("roll", p, -2.0)
			"drag": sound.at("swing", p, -5.0)
			"dead": _death(e, p)
			"win":
				state = CLEAR
				sound.ui("lift")
				sound.muffled = true
				if perks.get("vest", 0) > 0 and not sim.player.vest:
					perks.erase("vest")
				if floor_no > best:
					best = floor_no
					_save()
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
				hud.show_clear(floor_no, _choices())


func _shot_fx(e: Dictionary, p: Vector2) -> void:
	var at := _v3(p, 1.35)
	var dir := Vector2.from_angle(e.ang)
	if e.foe:
		var f: Figure = figures[e.id]
		if f.visible:
			at = f.muzzle()
		f.fire_kick(1.6 if e.kind == "heavy" else 0.9)
		sound.at("shotgun" if e.kind == "heavy" else "gun", p, 4.0)
	else:
		at = hero.muzzle()
		hero.fire_kick()
		if sound.fx.has("shot_%s_1" % e.kind):
			sound.shot(e.kind)
		else:
			sound.at({"heavy": "shotgun", "elite": "smg"}.get(e.kind, "gun"), p, 3.0, 0.05)
			trauma = minf(1.0, trauma + 0.15)
		hud.overlay.kick = 1.0
		trauma = minf(1.0, trauma + 0.2)
		_casing(hero.hand() + Vector3(0, 0.08, 0), e.ang)
	flash.position = at + Vector3(0, 0.1, 0)
	flash.light_color = Color("ffb066")
	var loud: bool = e.foe or not sound.fx.has("shot_%s_1" % e.kind)
	flash.light_energy = (5.0 if loud else 1.6) * lighting.now("flash_energy")
	_burst(at, dir, Color("ffc27a"), 6 if loud else 2, Vector3(0.07, 0.02, 0.02), 7.0, 0.09, 8.0)
	_puff(at, dir, Color(0.55, 0.56, 0.60, 0.07), 6, 0.55, 1.6, 0.7)


func _pierce_fx(e: Dictionary, p: Vector2) -> void:
	var wood: bool = e.kind == "door"
	var col := Color("8a5c34") if wood else Color("e6e0d2")
	var dust := Color(0.50, 0.38, 0.26, 0.5) if wood else Color(0.86, 0.84, 0.78, 0.6)
	gore.hole(_v3(p, 1.3), _v3(e.normal), e.kind)
	_puff(_v3(p, 1.3), e.normal, dust, 5, 0.4, 1.4, 0.8)
	if not e.stop:
		# The far side blows out harder than the entry.
		var o: Vector2 = e.out
		gore.hole(_v3(o, 1.3), _v3(-e.normal), e.kind)
		_burst(_v3(o, 1.3), e.dir, col, 14, Vector3(0.05, 0.02, 0.04), 4.6, 0.6)
		_puff(_v3(o, 1.3), e.dir, dust, 9, 0.6, 3.2, 1.0)
	sound.at("impact", p, -2.0)


func _kill_fx(e: Dictionary, p: Vector2) -> void:
	var g := sim.guards[e.id]
	_collapse(figures[e.id], g, e)
	hud.felled()
	sound.at("body", p)
	if e.how == "melee":
		return
	hud.overlay.hit_mark = 1.0
	if e.how == "finisher":
		var kick: bool = e.move in ["roundhouse", "thrust"]
		sound.at("kick" if kick else "slam", p, 2.0)
		slow_t = maxf(slow_t, 0.26)
		trauma = minf(1.0, trauma + (0.5 if kick else 0.65))
		_puff(_v3(p, 1.0 if kick else 0.1), e.dir, Color(0.55, 0.53, 0.50, 0.08), 10, 0.55, 2.6, 0.5)
		return
	if e.how == "blunt":
		slow_t = maxf(slow_t, 0.09)
		trauma = minf(1.0, trauma + 0.3)
	sound.at("hit", p)
	var at := _v3(e.at, WOUND[e.part][0])
	gore.shot(at, _v3(e.dir), e.part)
	_puff(at + _v3(e.dir) * 0.15, e.dir, Color(0.32, 0.01, 0.02, 0.6), 7, 0.34, 3.2, 0.35)
	trauma = minf(1.0, trauma + 0.12)
	slow_t = maxf(slow_t, 0.10 if e.part == "head" else 0.05)


## A fist, elbow, boot or bat landing.
func _blow_fx(e: Dictionary, p: Vector2) -> void:
	sound.at({"swing": "bat_hit", "teep": "kick"}.get(e.move, "punch"), p, 0.0 if e.hard else -3.0)
	_flinch_of(e.id, e.dir, 2.0 if e.hard else 1.1)
	trauma = minf(1.0, trauma + (0.26 if e.hard else 0.14))
	slow_t = maxf(slow_t, 0.05)
	hud.overlay.hit_mark = 0.7
	if not e.hard and sim.guards[e.id].type == "heavy":
		_hint("heavy", "Heavies need the whole combo, or a bullet in the leg.")


func _flinch_of(id: int, dir: Vector2, power: float) -> void:
	figures[id].flinch(dir, power)


## A guard says something about what just happened, if they have breath to and haven't only just spoken.
func _bark(what: String, id: int, about := -1, wait := 0.0) -> void:
	if id < 0:
		return
	if wait > 0.0:
		var n := sim
		get_tree().create_timer(wait).timeout.connect(func() -> void:
			if sim == n and state == PLAY:
				_bark(what, id, about))
		return
	var g := sim.guards[id]
	var mood: int = Story.MOOD.get(what, 1)
	if not g.alive or g.held or sim.over or hushed.get(id, 0.0) > sim.time and mood < 2:
		return
	var d := g.pos.distance_to(sim.player.pos)
	if d > (20.0 if mood == 2 else 13.0):
		return
	# One conversation at a time, unless somebody is shouting.
	if mood < 2 and hud.overlay.says.size() >= 2 or hud.overlay.says.size() >= 3:
		return
	var line := Story.bark(what, g.type, Wardrobe.PARTNERS[partner].model, Story.name_of(about, run_seed) if about >= 0 else "", floor_no)
	if about >= 0 and sim.guards[about].type == "target":
		line = Story.bark("alert" if what == "witness" else what, g.type, Wardrobe.PARTNERS[partner].model, "the boss", floor_no)
	if line == "":
		return
	hushed[id] = sim.time + 3.0
	hud.overlay.say(g, line, mood)
	sound.say(g.type, id, g.pos, line, mood)


## Say something once per run.
func _hint(key: String, text: String) -> void:
	if not told.has(key):
		told[key] = true
		hud.toast(text, Hud.BRASS, 3.0)


func _death(e: Dictionary, p: Vector2) -> void:
	_collapse(hero, null, {"dir": e.dir, "part": ["chest", "shoulder", "head"][randi() % 3], "at": p, "power": 13.0, "how": "shot"})
	gore.shot(_v3(p, 1.3), _v3(e.dir), "chest")
	sound.at("hurt", p)
	sound.at("dead", p)
	sound.dying = true
	hud.hurt_flash = 1.0
	trauma = 1.0
	slow_t = 1.2
	state = DEAD
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var n := sim
	get_tree().create_timer(1.6).timeout.connect(func() -> void:
		if state == DEAD and sim == n:
			hud.show_dead(floor_no))
