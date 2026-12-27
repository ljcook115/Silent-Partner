extends SceneTree
## Measures how people walk, sneak, strafe and run, for you and for every guard's build: how long a step is, how far a
## planted foot ever gets from the body, and whether it slides.
##   godot --headless --path . --script tests/gait.gd
const DT := 1.0 / 60.0
## name: [speed, crouched, ready, longest step allowed in metres]
const GAITS := {
	"guard walk": [1.5, false, 0.0, 0.66], "guard alert walk": [2.0, false, 0.3, 0.80], "guard run": [3.4, false, 1.0, 1.06], "elite run": [4.0, false, 1.0, 1.18],
	"aimed walk": [2.0, false, 1.0, 0.74], "crouched aim": [1.5, true, 1.0, 0.58], "sneak": [2.1, true, 0.35, 0.68], "run": [4.5, false, 0.0, 1.26],
}
var fails := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("FAIL  ", what)


## Walks somebody about. `way` gives the direction of travel at a time, `face` which way they look.
func _go(who: Array, speed: float, low: bool, ready: float, way: Callable, face: Callable, seconds := 5.0) -> Dictionary:
	var f := Figure.new(who[0], who[1])
	root.add_child(f)
	f.crouch = low
	f.want_ready = ready
	f.want_ads = 1.0 if ready > 0.9 else 0.0
	var vel := Vector2.ZERO
	var out := {"step": 0.0, "far": 0.0, "slide": 0.0, "steps": 0, "gone": 0.0, "straight": 0.0}
	var down := [Vector3.INF, Vector3.INF]
	var t := 0.0
	while t < seconds:
		t += DT
		vel = vel.move_toward(way.call(t) * speed, 28.0 * DT)
		f.position += Vector3(vel.x, 0, vel.y) * DT
		out.gone += vel.length() * DT
		var before: Array = f.feet.duplicate()
		var was_up: Array = f.swinging.duplicate()
		f.animate(DT, vel, face.call(t))
		if t < 0.5:
			continue
		for i in 2:
			var flat: Vector3 = f.feet[i] - f.global_position
			flat.y = 0.0
			if not f.swinging[i]:
				out.far = maxf(out.far, flat.length())
				if not was_up[i] and vel.length() > 0.3:
					out.slide = maxf(out.slide, (f.feet[i] - before[i]).length() / DT)
				if was_up[i] and f.feet[1 - i] != Vector3.INF:
					out.steps += 1
					out.step = maxf(out.step, (f.feet[i] - f.feet[1 - i]).length())
			var hip: Vector3 = f.pos[Figure.R_THIGH if i == 0 else Figure.L_THIGH]
			var foot: Vector3 = f.pos[Figure.R_FOOT if i == 0 else Figure.L_FOOT]
			out.straight = maxf(out.straight, hip.distance_to(foot) / (f.l_thigh + f.l_shin))
	f.queue_free()
	return out


func _process(_dt: float) -> bool:
	print("%-34s %6s %6s %6s %8s" % ["", "step", "reach", "slide", "steps/min"])
	for name: String in GAITS:
		var g: Array = GAITS[name]
		var on := func(_t: float) -> Vector2: return Vector2.RIGHT
		var r := _go(["guard", 0] if name.begins_with("guard") else ["elite", 0] if name.begins_with("elite") else ["player", 0], g[0], g[1], g[2], on, func(_t: float) -> float: return 0.0)
		print("%-34s %6.2f %6.2f %6.2f %8.0f" % [name, r.step, r.far, r.slide, r.steps / 4.5 * 60.0])
		check(r.step <= g[3], "%s: a step is %.2f m, at most %.2f wanted" % [name, r.step, g[3]])
		check(r.slide < 0.6, "%s: planted feet slide at %.2f m/s" % [name, r.slide])
	# Changing direction is where legs get left behind.
	var turns := {
		"run, back and forth": [4.5, 0.0, func(t: float) -> Vector2: return Vector2.RIGHT * (1.0 if fmod(t, 0.62) < 0.31 else -1.0), func(_t: float) -> float: return 0.0],
		"run in circles": [4.5, 0.0, func(t: float) -> Vector2: return Vector2.from_angle(t * 5.0), func(t: float) -> float: return t * 5.0],
		"strafe in a fight": [4.5, 1.0, func(t: float) -> Vector2: return Vector2(0, 1.0 if fmod(t, 0.9) < 0.45 else -1.0), func(_t: float) -> float: return 0.0],
		"back away": [4.5, 1.0, func(_t: float) -> Vector2: return Vector2.LEFT, func(_t: float) -> float: return 0.0],
		"stop and start": [4.5, 0.0, func(t: float) -> Vector2: return Vector2.RIGHT if fmod(t, 0.7) < 0.4 else Vector2.ZERO, func(_t: float) -> float: return 0.0],
		"zigzag": [4.5, 0.35, func(t: float) -> Vector2: return Vector2(1, 1.0 if fmod(t, 0.5) < 0.25 else -1.0).normalized(), func(_t: float) -> float: return 0.0],
	}
	for name: String in turns:
		var g: Array = turns[name]
		var r := _go(["player", 0], g[0], false, g[1], g[2], g[3])
		print("%-34s %6.2f %6.2f %6.2f %8.0f" % [name, r.step, r.far, r.slide, r.steps / 4.5 * 60.0])
		check(r.far <= 0.72, "%s: a planted foot is %.2f m from the body" % [name, r.far])
		check(r.step <= 1.30, "%s: a step of %.2f m" % [name, r.step])
	print("RESULT: ", "ALL PASS" if fails == 0 else "%d FAILED" % fails)
	quit(1 if fails else 0)
	return true
