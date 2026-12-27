class_name Sound
extends Node
## Layered club soundtrack plus positional effects. Six synced stems per track fade with tension.
## The tracks are the album in album/, cut into loops by album/Loops.cs. main.gd only says where the player is
## (title, lift, floor_music, dying) and the choice of music is made here.
## Loudness and tone are baked into each file by tools/Synth.cs; volumes here are only small offsets.
## Buses: Music, Fx and Voice go to the master, and the options screen sets all four. Weapon goes through Fx, and each of the player's shots briefly
## pushes the music down so it lands hard without being loud.

## Beats per minute of each track.
const TRACKS := {"whereas": 92.0, "hold": 80.0, "closing": 128.0, "hostile": 134.0, "parachute": 130.0,
	"misstatement": 118.0, "repossession": 100.0, "bell": 124.0, "fifth": 128.0}
## Whose music is whose, in the order of Wardrobe.PARTNERS.
const THEMES := ["misstatement", "parachute", "repossession", "bell"]
## The music of each story floor. "own" is the theme of whoever you are playing, a number is one of the other three.
## Floor 11, where the last tape plays, is the only place the tune is finished. Then it goes round again without it.
const FLOORS := ["closing", "own", "hostile", 0, 1, 2, "own", "closing", "hostile", "own", "fifth"]
## What each gun without a silencer sounds like.
const REPORTS := {"guard": "gun", "elite": "smg", "mp5": "gun_mp5", "uzi": "gun_uzi", "p90": "gun_p90", "m4": "gun_m4", "ak": "gun_ak", "aug": "gun_aug",
	"heavy": "shotgun", "sawn": "gun_sawn", "spas": "gun_spas", "striker": "gun_striker"}
const STEMS := ["kick", "bass", "tops", "clap", "dark", "lead"]
const OFF := -60.0
#                 kick  bass  tops  clap  dark  lead
const MIX := {
	"title":  [-7.0, -10.0, -15.0, OFF, -1.0, -1.0],
	"call":   [-9.0, -14.0, OFF, OFF, -6.0, -3.5],     # hold music, and the next floor getting closer
	"last":   [OFF, OFF, OFF, OFF, -1.0, OFF],         # under the final tape
	"calm":   [-7.0, -7.5, -11.0, OFF, -3.0, OFF],
	"tense":  [-3.0, -3.5, -2.5, -4.5, -5.0, OFF],
	"combat": [-1.0, -1.0, 1.0, 0.5, -16.0, -0.5],
}

var player := AudioStreamPlayer.new()
var sync_stream: AudioStreamSynchronized
var levels := [OFF, OFF, OFF, OFF, OFF, OFF]
var mode := "title"
var muffled := false
## The music is stopped by hand like a tape, then the epilogue plays once.
var dying := false:
	set(on):
		if on and not dying:
			mourned = false
		dying = on
		if not on and epilogue.playing:
			create_tween().tween_property(epilogue, "volume_db", OFF, 0.25).finished.connect(epilogue.stop)
var mourned := false
var epilogue := AudioStreamPlayer.new()
var wear := 0.0                  # how worn the hold music's tape is, 0 on the first floor to 1 at the top
var since := 0.0                 # seconds since the track started
var hush := false                # reflex slow motion
var bpm := 128.0
var current := ""
var filter := AudioEffectLowPassFilter.new()
var fx := {}
var ears := AudioListener3D.new()
var pool: Array[AudioStreamPlayer3D] = []
var flat: Array[AudioStreamPlayer] = []
var barrel: Array[AudioStreamPlayer] = []
var next := 0
var take := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for b: String in ["Music", "Fx", "Weapon", "Voice"]:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, b)
	filter.cutoff_hz = 600.0
	filter.resonance = 0.6
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Music"), filter)
	AudioServer.set_bus_send(AudioServer.get_bus_index("Weapon"), "Fx")
	var duck := AudioEffectCompressor.new()
	duck.sidechain = "Weapon"
	duck.threshold = -17.0
	duck.ratio = 1.5
	duck.attack_us = 800.0
	duck.release_ms = 170.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Music"), duck)
	var lim := AudioEffectHardLimiter.new()
	lim.ceiling_db = -1.0
	AudioServer.add_bus_effect(0, lim)
	player.bus = "Music"
	add_child(player)
	epilogue.bus = "Music"
	epilogue.stream = load("res://audio/written_off.wav")
	add_child(epilogue)
	for g in ["beretta", "1911", "tec9"]:
		for i in 3:
			var f := "shot_%s_%d" % [g, i + 1]
			fx[f] = load("res://audio/fx/%s.wav" % f)
	for f: String in REPORTS.values():
		fx[f] = load("res://audio/fx/%s.wav" % f)
	for f in ["brass", "punch", "kick", "slam", "whoosh", "bat_swing", "bat_hit", "clatter", "grab", "vest", "step1", "step2", "step_heavy", "glass", "takedown", "swing", "body", "hit", "impact", "wall_hit", "wall_break", "lift_door", "door", "toss", "coin",
			"reload", "empty", "ammo", "huh", "alert", "radio", "hurt", "roll", "objective", "lift", "ui", "dead"]:
		fx[f] = load("res://audio/fx/%s.wav" % f)
	for v in ["guard", "low", "cool", "posh", "wire"]:
		for i in 6:
			var f := "say_%s_%d" % [v, i + 1]
			fx[f] = load("res://audio/fx/%s.wav" % f)
	for f in ["tape_on", "ring", "stamp"]:
		fx[f] = load("res://audio/fx/%s.wav" % f)
	add_child(ears)
	ears.make_current()
	for i in 32:
		var p := AudioStreamPlayer3D.new()
		p.bus = "Fx"
		p.unit_size = 9.0
		p.max_distance = 34.0
		p.panning_strength = 0.5
		p.attenuation_filter_cutoff_hz = 9000.0
		add_child(p)
		pool.append(p)
	for i in 6:
		var p := AudioStreamPlayer.new()
		p.bus = "Fx"
		add_child(p)
		flat.append(p)
	for i in 4:
		var p := AudioStreamPlayer.new()
		p.bus = "Weapon"
		add_child(p)
		barrel.append(p)


func title() -> void:
	mode = "title"
	start_track("whereas")


## Between floors, on the phone. The tape is older every time, and past the story the voice has nothing left to say.
func lift(floor_no: int) -> void:
	var last := floor_no == FLOORS.size()
	mode = "last" if last else "call"
	wear = clampf((floor_no - 1) / 9.0, 0.0, 1.0)
	start_track("fifth" if last else "hold")


func floor_music(floor_no: int, partner: int) -> void:
	mode = "calm"
	start_track(track_for(floor_no, partner))


static func track_for(floor_no: int, partner: int) -> String:
	var pick: Variant = FLOORS[floor_no - 1] if floor_no <= FLOORS.size() else FLOORS[(floor_no - FLOORS.size() - 1) % (FLOORS.size() - 1)]
	if pick is int:
		return THEMES[(partner + 1 + pick) % THEMES.size()]
	return THEMES[partner] if pick == "own" else pick


func start_track(name_: String) -> void:
	if name_ == current and player.playing:
		return
	current = name_
	bpm = TRACKS[name_]
	since = 0.0
	sync_stream = AudioStreamSynchronized.new()
	sync_stream.stream_count = STEMS.size()
	for s in STEMS.size():
		levels[s] = minf(levels[s], MIX[mode][s])     # a layer nobody asked for never leaks in from the last track
		var path := "res://audio/%s_%s.wav" % [name_, STEMS[s]]
		if not ResourceLoader.exists(path):
			continue                                    # the title and the hold music have no drums to speak of
		var w: AudioStreamWAV = load(path)
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = roundi(w.get_length() * w.mix_rate)
		sync_stream.set_sync_stream(s, w)
		sync_stream.set_sync_stream_volume(s, levels[s])
	player.stream = sync_stream
	player.pitch_scale = 1.0
	player.play()


## 1 on the kick, falling to 0 before the next one.
func beat() -> float:
	if not player.playing:
		return 0.0
	var t := player.get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency()
	return exp(-fposmod(t * bpm / 60.0, 1.0) * 4.5)


func set_volume(bus: String, v: float) -> void:
	var i := AudioServer.get_bus_index(bus)
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v, 0.0001)))
	if i > 0:                    # tests mute the master to run quietly
		AudioServer.set_bus_mute(i, v <= 0.001)


func _process(dt: float) -> void:
	if not sync_stream:
		return
	since += dt
	for s in STEMS.size():
		var want: float = MIX[mode][s]
		if mode == "call" and s < 2:
			want -= 16.0 * (1.0 - smoothstep(0.0, 24.0, since))
		# Layers slam in quickly and leave slowly.
		levels[s] = lerpf(levels[s], want, 1.0 - exp(-(7.0 if want > levels[s] else 1.1) * dt))
		sync_stream.set_sync_stream_volume(s, levels[s])
	var cut := 20000.0
	if mode == "calm":
		cut = 5200.0
	if hush:
		cut = 700.0
	if muffled:
		cut = 420.0
	if dying and not mourned:
		cut = 700.0
	filter.cutoff_hz = exp(lerpf(log(filter.cutoff_hz), log(cut), 1.0 - exp(-5.0 * dt)))
	var speed := 1.0
	if mode == "call":
		speed = 1.0 - 0.045 * wear + 0.017 * wear * sin(since * 2.6) + 0.004 * wear * sin(since * 39.0)
	player.pitch_scale = lerpf(player.pitch_scale, 0.02 if dying else speed, 1.0 - exp(-(1.7 if dying else 9.0) * dt))
	if dying and not mourned and player.pitch_scale < 0.12:
		mourned = true
		player.stop()
		epilogue.volume_db = 0.0
		epilogue.play()


## Where the player is standing. The screen's right is the listener's right.
func hear(p: Vector2) -> void:
	ears.position = Vector3(p.x, 1.0, p.y)


## The player's own silenced shot, right in the ears rather than out in the room.
func shot(gun: String) -> void:
	take = (take + randi_range(1, 2)) % 3
	var s := barrel[next % barrel.size()]
	next += 1
	s.stream = fx["shot_%s_%d" % [gun, take + 1]]
	s.pitch_scale = randf_range(0.985, 1.015)
	s.play()


func silenced(gun: String) -> bool:
	return not REPORTS.has(gun)


## Somebody's gun going off out in the room.
func report(gun: String, p: Vector2, db := 0.0) -> void:
	at("shot_%s_%d" % [gun, randi_range(1, 3)] if silenced(gun) else REPORTS[gun], p, db, 0.05)


func at(name_: String, p: Vector2, db := 0.0, vary := 0.07) -> void:
	var s := pool[next % pool.size()]
	next += 1
	s.bus = _bus(name_)
	s.stream = fx[name_]
	s.position = Vector3(p.x, 1.0, p.y)
	s.volume_db = db
	s.max_db = clampf(db, -24.0, 6.0)      # full level close by, never more, so quiet sounds stay quiet
	s.pitch_scale = randf_range(1.0 - vary, 1.0 + vary)
	s.play()


func ui(name_: String, db := 0.0) -> void:
	for s in flat:
		if not s.playing:
			s.bus = _bus(name_)
			s.stream = fx[name_]
			s.volume_db = db
			s.play()
			return


## Anything out of somebody's mouth has a volume of its own.
static func _bus(name_: String) -> String:
	return "Voice" if name_.begins_with("say_") or name_ == "huh" else "Fx"


## Lets you hear what a volume you have just changed sounds like.
func sample(bus: String) -> void:
	match bus:
		"Voice": ui("say_wire_%d" % randi_range(1, 6))
		"Fx": ui("reload")
		"Master": ui("ui")


## Which voice each kind of person has.
const VOICE := {"guard": "guard", "heavy": "low", "elite": "cool", "target": "posh"}


## Mumbles a line of dialogue: a few syllables from where they stand, faster and higher when they are upset.
func say(type: String, id: int, p: Vector2, text: String, mood: int) -> void:
	var n := clampi(text.length() / 6, 2, 7)
	var pitch: float = (0.92 + 0.045 * (id % 5)) * [1.0, 1.05, 1.16][mood]
	for i in n:
		var beat_: float = i * [0.150, 0.130, 0.105][mood] * randf_range(0.9, 1.12)
		var f := "say_%s_%d" % [VOICE.get(type, "guard"), randi_range(1, 6)]
		var up: float = pitch * (1.06 if i == n - 1 and text.ends_with("?") else 1.0 - 0.02 * i) * randf_range(0.97, 1.03)
		get_tree().create_timer(beat_).timeout.connect(func() -> void:
			at(f, p, [-3.0, -1.0, 2.0][mood], 0.0)
			pool[(next - 1) % pool.size()].pitch_scale = up)


## One syllable of the voice on the phone.
func wire() -> void:
	ui("say_wire_%d" % randi_range(1, 6), -2.0)
