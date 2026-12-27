extends SceneTree
## Records what the game really puts out and checks the balance. Add --audio-driver Dummy to run it silently:
##   godot --path . --headless --audio-driver Dummy --script tests/sound.gd [-- mix | -- guns]
## It runs in real time. The two halves, the mix and how the guns compare, can run at once.
## Loudness here is a plain average in dB, enough to compare one moment with another.

var sound: Sound
var tap := AudioEffectCapture.new()        # everything, after the limiter
var music_tap := AudioEffectCapture.new()  # music after it has been pushed down
var t := 0.0
var step := -1
var until := 0.0
var got := {}
var fails := 0
var plan: Array = []


func check(ok: bool, what: String) -> void:
	print("PASS  " if ok else "FAIL  ", what)
	fails += int(not ok)


func _initialize() -> void:
	sound = Sound.new()
	root.add_child(sound)
	root.add_child(Camera3D.new())       # positional sound needs a camera in the scene


func _setup() -> void:
	tap.buffer_length = 3.0
	music_tap.buffer_length = 3.0
	AudioServer.add_bus_effect(0, tap)
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Music"), music_tap)
	sound.set_volume("Music", 0.8)
	sound.set_volume("Fx", 0.9)
	sound.floor_music(1, 0)
	sound.hear(Vector2(30, 20))
	# name, seconds to settle, seconds to record, what to do when recording starts
	plan = [["calm", 3.0, 1.9, func() -> void: pass], ["tense", 2.5, 1.9, func() -> void: pass], ["combat", 2.5, 1.9, func() -> void: pass],
		["combat+shot", 0.3, 0.25, func() -> void: sound.shot("beretta")], ["combat+foe", 1.2, 0.3, func() -> void: sound.at("gun", Vector2(35, 20), 4.0)],
		["combat after", 0.6, 0.4, func() -> void: pass]]
	# Every floor track in a fight, then with a shot over it.
	for n: String in FIGHTS:
		plan.append(["fight " + n, 1.6, 1.2, func() -> void: pass])
		plan.append(["over " + n, 0.3, 0.25, func() -> void: sound.shot("beretta")])
	for g: String in ["beretta", "1911", "tec9"]:
		plan.append(["solo " + g, 1.0, 0.25, sound.shot.bind(g)])
	for d: float in [2.0, 7.0, 14.0, 28.0]:
		plan.append(["gun at %d m" % d, 1.0, 0.3, sound.at.bind("gun", Vector2(30 + d, 20), 4.0, 0.0)])
	plan.append(["step", 0.8, 0.2, sound.at.bind("step1", Vector2(30, 20), 0.0, 0.0)])
	plan.append(["quiet step", 0.8, 0.2, sound.at.bind("step1", Vector2(30, 20), -9.0, 0.0)])
	var half := "".join(OS.get_cmdline_user_args())
	if half == "guns":
		plan = []
	if half != "mix":
		for g: String in Sound.REPORTS:
			plan.append(["solo foe " + g, 0.9, 0.3, sound.report.bind(g, Vector2(35, 20), 4.0)])


static func db(a: PackedVector2Array) -> float:
	var s := 0.0
	for v in a:
		s += v.x * v.x + v.y * v.y
	return 10.0 * log(s / maxf(1.0, a.size() * 2.0) + 1e-10) / log(10.0)


static func peak(a: PackedVector2Array) -> float:
	var m := 0.0
	for v in a:
		m = maxf(m, maxf(absf(v.x), absf(v.y)))
	return 20.0 * log(m + 1e-9) / log(10.0)


const FIGHTS := ["hostile", "parachute", "misstatement", "repossession", "bell", "fifth"]
var recording := false


func _process(dt: float) -> bool:
	if step < 0:
		_setup()
		step = 0
		until = plan[0][1]
		sound.mode = "calm"
	t += dt
	if t < until:
		return false
	var p: Array = plan[step]
	if not recording:
		tap.clear_buffer()
		music_tap.clear_buffer()
		(p[3] as Callable).call()
		recording = true
		until = t + p[2]
		return false
	var a := tap.get_buffer(tap.get_frames_available())
	var m := music_tap.get_buffer(music_tap.get_frames_available())
	got[p[0]] = [db(a), peak(a), db(m)]
	print("%-14s %6.1f dB  peak %5.1f dB  music alone %6.1f dB" % [p[0], got[p[0]][0], got[p[0]][1], got[p[0]][2]])
	recording = false
	step += 1
	if step >= plan.size():
		return _done()
	until = t + plan[step][1]
	var name_: String = plan[step][0]
	if name_ in ["calm", "tense", "combat"]:
		sound.mode = name_
	if name_.begins_with("fight"):
		sound.start_track(name_.trim_prefix("fight "))
	if name_.begins_with("solo"):
		sound.player.stop()
	return false


## The right music in the right place, and layers that line up.
func _music() -> void:
	var own := 0
	var heard := {}
	for who in Wardrobe.PARTNERS.size():
		for n in range(1, 24):
			var track := Sound.track_for(n, who)
			heard[track] = true
			own += int(track == Sound.THEMES[who])
			if (track == "fifth") != (n == 11):
				check(false, "the finished tune is only on floor 11, not on floor %d" % n)
	check(Sound.THEMES.size() == Wardrobe.PARTNERS.size() and own == 7 * 4 and heard.size() == 7, "each partner has a theme and hears it on their floors, and all %d floor tracks get used" % heard.size())
	var uneven := []
	for track: String in Sound.TRACKS:
		var short := 0
		for s: String in Sound.STEMS:
			var path := "res://audio/%s_%s.wav" % [track, s]
			if ResourceLoader.exists(path):
				var w: AudioStreamWAV = load(path)
				var n := roundi(w.get_length() * w.mix_rate)
				short = mini(short, n) if short else n
		for s: String in Sound.STEMS:
			var path := "res://audio/%s_%s.wav" % [track, s]
			if ResourceLoader.exists(path):
				var w: AudioStreamWAV = load(path)
				if roundi(w.get_length() * w.mix_rate) % short:
					uneven.append(track + "_" + s)
			elif track in FIGHTS or track == "closing":
				uneven.append(track + "_" + s + " missing")
	check(uneven.is_empty(), "every layer of every track stays in step %s" % [uneven])
	# Dying stops the tape and plays the epilogue once. Trying again brings the floor back at full speed.
	sound.floor_music(1, 0)
	sound.dying = true
	for i in 200:
		sound._process(0.016)
	check(sound.epilogue.playing and not sound.player.playing, "dying stops the music and plays the epilogue")
	sound.dying = false
	sound.floor_music(1, 0)
	check(sound.player.playing and is_equal_approx(sound.player.pitch_scale, 1.0), "trying again starts the floor over at full speed")
	sound.lift(11)
	sound.floor_music(11, 2)
	check(sound.current == "fifth" and sound.mode == "calm", "the last call and floor 11 share one unbroken track")


## Every gun without a silencer is about as loud as the next, whoever fires it.
func _reports() -> void:
	for g: String in Sound.REPORTS:
		var off: float = got["solo foe " + g][0] - got["solo foe guard"][0]
		check(off > -4.5 and off < 4.5, "%s is %.1f dB from the service pistol" % [g, off])


func _done() -> bool:
	if got.has("solo foe guard"):
		_reports()
	if not got.has("calm"):
		print("sound RESULT: ", "ALL PASS" if fails == 0 else "%d FAILED" % fails)
		return true
	var top := -99.0
	for k: String in got:
		top = maxf(top, got[k][1])
	check(top <= -0.9, "nothing goes over the ceiling (highest peak %.1f dB)" % top)
	check(got.calm[0] < got.tense[0] and got.tense[0] < got.combat[0], "the music builds: %.1f, %.1f, %.1f dB" % [got.calm[0], got.tense[0], got.combat[0]])
	var drop: float = got.combat[2] - got["combat+shot"][2]
	check(drop > 3.0 and drop < 10.0, "a shot pushes the music down by %.1f dB" % drop)
	check(absf(got["combat after"][2] - got.combat[2]) < 2.5, "and it comes straight back (%.1f dB off)" % (got["combat after"][2] - got.combat[2]))
	for n: String in FIGHTS:
		var stands: float = got["solo beretta"][0] - got["over " + n][2]
		check(absf(got["fight " + n][2] - got.combat[2]) < 2.5 and stands > 4.0, "%s is as loud as the rest (%.1f dB off) and a shot stands %.1f dB over it" % [n, got["fight " + n][2] - got.combat[2], stands])
	for g: String in ["beretta", "1911", "tec9"]:
		var over: float = got["solo " + g][0] - got["combat+shot"][2]
		check(over > 4.0, "%s stands %.1f dB over combat music" % [g, over])
	check(got["gun at 7 m"][0] > got["solo beretta"][0], "an unsilenced gun nearby is louder than yours (%.1f against %.1f dB)" % [got["gun at 7 m"][0], got["solo beretta"][0]])
	check(absf(got["gun at 2 m"][0] - got["gun at 7 m"][0]) < 2.0, "close sounds don't jump in level")
	check(got["gun at 14 m"][0] < got["gun at 7 m"][0] - 3.0 and got["gun at 28 m"][0] < got["gun at 14 m"][0] - 3.0, "distance fades: %.1f, %.1f, %.1f dB" % [got["gun at 7 m"][0], got["gun at 14 m"][0], got["gun at 28 m"][0]])
	check(got.step[0] < got["solo beretta"][0] - 12.0, "footsteps sit well under a shot")
	check(got["quiet step"][0] < got.step[0] - 6.0, "sneaking is quieter than walking by %.1f dB" % (got.step[0] - got["quiet step"][0]))
	_music()
	# What guards hear is a rule, not a volume.
	var lv := Level.generate(4242, 1)
	var s := Sim.new(lv, 1, {}, 3)
	s.player.safe = 1.0
	s._fire()
	var r := 0.0
	for e in s.events:
		if e.t == "noise" and e.kind == "shot":
			r = e.r
	check(is_equal_approx(r, 6.0), "guards still hear a silenced shot from %.0f m, against 15 m for their own" % r)
	print("sound RESULT: ", "ALL PASS" if fails == 0 else "%d FAILED" % fails)
	return true
