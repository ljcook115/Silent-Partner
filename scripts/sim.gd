class_name Sim
extends RefCounted
## All game rules, with no rendering. The view reads this state and drains `events`.

enum { PATROL, SUSPECT, INVESTIGATE, SEARCH, COMBAT, FLEE }

# poise: how much of a beating someone takes before a strike leaves them reeling
const TYPES := {
	"guard":  {"walk": 1.5, "run": 3.4, "fov": 1.75, "sight": 11.0, "react": 0.60, "cd": 0.70, "spread": 0.115, "sharp": 1.0, "burst": 1, "poise": 1},
	"heavy":  {"walk": 1.2, "run": 2.7, "fov": 1.55, "sight": 10.0, "react": 0.75, "cd": 1.35, "spread": 0.17,  "sharp": 0.9, "burst": 1, "poise": 4},
	"elite":  {"walk": 1.7, "run": 4.0, "fov": 2.0,  "sight": 13.0, "react": 0.45, "cd": 1.05, "spread": 0.10,  "sharp": 1.3, "burst": 3, "poise": 2},
	"target": {"walk": 1.2, "run": 3.5, "fov": 1.6,  "sight": 8.0,  "react": 0.8,  "cd": 9.0,  "spread": 0.2,   "sharp": 0.7, "burst": 1, "poise": 1},
}

## Everything you can hold. mag: rounds, cd: seconds between shots, cone: how wide it shoots, kick: spread added
## by each shot, loud: how far off guards hear it in metres, stop: how long a limb hit leaves someone reeling.
const WEAPONS := {
	"beretta": {"name": "Beretta 92", "ammo": "pistol", "mag": 12, "cd": 0.17, "cone": 1.0, "kick": 0.022, "loud": 6.0, "reload": 1.15, "stop": 1.0},
	"1911": {"name": "1911", "ammo": "pistol", "mag": 8, "cd": 0.22, "cone": 0.85, "kick": 0.028, "loud": 6.0, "reload": 1.05, "stop": 1.5},
	"tec9": {"name": "TEC-9", "ammo": "pistol", "mag": 20, "cd": 0.09, "cone": 1.7, "kick": 0.014, "loud": 7.0, "reload": 1.4, "stop": 0.9, "auto": true},
	"guard": {"name": "Service pistol", "ammo": "pistol", "mag": 10, "cd": 0.19, "cone": 1.15, "kick": 0.024, "loud": 15.0, "reload": 1.15, "stop": 1.0},
	"elite": {"name": "Submachine gun", "ammo": "pistol", "mag": 24, "cd": 0.075, "cone": 1.5, "kick": 0.012, "loud": 15.0, "reload": 1.4, "stop": 0.9, "auto": true},
	"heavy": {"name": "Shotgun", "ammo": "shell", "mag": 5, "cd": 0.70, "cone": 1.0, "kick": 0.05, "loud": 18.0, "reload": 1.7, "stop": 1.6, "pellets": 6},
	"bat": {"name": "Baseball bat", "melee": true, "loud": 4.5, "swing": 0.46, "reach": 1.8},
}

## Unarmed strikes, thrown as a combo, and the finishers for someone who is already reeling.
## len: seconds, hit: share of that before it lands, dmg: poise it takes, shove: metres per second
const STRIKES := {
	"cross": {"len": 0.34, "hit": 0.42, "dmg": 1, "reach": 1.35, "shove": 1.2},
	"elbow": {"len": 0.36, "hit": 0.44, "dmg": 1, "reach": 1.2, "shove": 1.6},
	"teep": {"len": 0.50, "hit": 0.46, "dmg": 2, "reach": 1.55, "shove": 5.0},
}
const COMBO := ["cross", "elbow", "teep"]
const FINISHERS := {
	"roundhouse": {"name": "Roundhouse kick", "len": 0.86, "hit": 0.47, "gap": 0.95, "power": 13.0, "part": "head"},
	"thrust": {"name": "Thrust kick", "len": 0.74, "hit": 0.42, "gap": 0.95, "power": 17.0, "part": "chest"},
	"osoto": {"name": "Leg reap", "len": 0.98, "hit": 0.56, "gap": 0.52, "power": 5.0, "part": "chest"},
	"seoi": {"name": "Shoulder throw", "len": 1.10, "hit": 0.62, "gap": 0.42, "power": 6.0, "part": "chest"},
	"suplex": {"name": "Suplex", "len": 1.20, "hit": 0.62, "gap": 0.42, "power": 5.0, "part": "neck"},
}

## Takedowns on somebody who isn't fighting you. gap: metres between you. The choke is for creeping up, the snap for
## arriving in a hurry, and the bar is what the Broker does with a bat.
const SILENT := {
	"snap": {"len": 0.84, "hit": 0.60, "gap": 0.36},
	"choke": {"len": 1.30, "hit": 0.84, "gap": 0.27},
	"bar": {"len": 1.20, "hit": 0.84, "gap": 0.36},
}
## Nobody can hurt you during a takedown or finisher, or for this long afterwards, and anyone shooting has to
## find their aim again.
const GRACE := 0.6
const ROLL := 0.50                # seconds a dodge roll takes

## Between floors you take either an attachment for your own weapon or something about yourself.
## kind: gun, bat (only offered with that kind of weapon) or self
const PERKS := {
	"sight":   {"name": "Reflex Sight", "desc": "Aimed shots spread 45% less, and your aim settles twice as fast", "max": 1, "kind": "gun"},
	"laser":   {"name": "Laser Sight", "desc": "Shots from the hip spread 40% less. The beam shows where they go", "max": 1, "kind": "gun"},
	"mag":     {"name": "Extended Magazine", "desc": "Your gun holds half as many rounds again", "max": 2, "kind": "gun"},
	"well":    {"name": "Flared Magwell", "desc": "Reload 40% faster", "max": 1, "kind": "gun"},
	"trigger": {"name": "Competition Trigger", "desc": "Fire 35% faster", "max": 1, "kind": "gun"},
	"barrel":  {"name": "Heavy Barrel", "desc": "Bullets carry on through one body, and kick half as much", "max": 1, "kind": "gun"},
	"sub":     {"name": "Long Suppressor", "desc": "Guards hear your shots from 35% less far", "max": 2, "kind": "gun"},
	"hollow":  {"name": "Hollow Points", "desc": "Limb hits leave people reeling twice as long", "max": 1, "kind": "gun"},
	"spare":   {"name": "Spare Magazine", "desc": "Start every floor with one more magazine", "max": 2, "kind": "gun"},
	"tape":    {"name": "Grip Tape", "desc": "Swing the bat 30% faster", "max": 1, "kind": "bat"},
	"nails":   {"name": "Framing Nails", "desc": "One swing puts down anybody, heavies included", "max": 1, "kind": "bat"},
	"core":    {"name": "Weighted Core", "desc": "Swings reach further and knock back everyone nearby", "max": 1, "kind": "bat"},
	"vest":    {"name": "Kevlar Vest", "desc": "Stops one bullet that would have killed you, then it's spent", "max": 1, "kind": "self"},
	"belt":    {"name": "Black Belt", "desc": "One strike leaves anyone reeling, and takedowns are 30% faster", "max": 1, "kind": "self"},
	"arm":     {"name": "Strong Arm", "desc": "Weapons you throw kill whoever they hit", "max": 1, "kind": "self"},
	"scav":    {"name": "Scavenger", "desc": "Take twice the rounds from bodies and dropped guns", "max": 1, "kind": "self"},
	"cold":    {"name": "Cold Blood", "desc": "Time slows for twice as long when you're spotted", "max": 1, "kind": "self"},
	"soles":   {"name": "Soft Soles", "desc": "Your walk is 35% quieter", "max": 2, "kind": "self"},
	"shadow":  {"name": "Tailored Shadow", "desc": "Guards notice you 20% slower", "max": 3, "kind": "self"},
	"coins":   {"name": "Loose Change", "desc": "+2 coins every floor", "max": 2, "kind": "self"},
	"radar":   {"name": "Inside Man", "desc": "Radar reaches 5 m further", "max": 2, "kind": "self"},
}


## A weapon in somebody's hands or on the floor.
class Arm:
	var kind := ""
	var mag := 0
	var size := 0

	static func make(k: String, rounds: int, holds: int) -> Arm:
		var a := Arm.new()
		a.kind = k
		a.mag = rounds
		a.size = holds
		return a


class Item:
	var id := 0
	var arm: Arm
	var pos := Vector2.ZERO
	var from := Vector2.ZERO
	var to := Vector2.ZERO
	var t := 1.0             # 0 to 1 while in the air
	var len := 1.0
	var thrown := false      # by you, so it hits people

class Player:
	var pos := Vector2.ZERO
	var vel := Vector2.ZERO
	var ang := 0.0
	var slots: Array[Arm] = [null, null]
	var hand := 0            # which slot is in use
	var spare := {"pistol": 0, "shell": 0}
	var swap := 0.0          # bringing up the other weapon
	var mag: int:            # rounds in the weapon in hand
		get: return slots[hand].mag if slots[hand] else 0
		set(v):
			if slots[hand]:
				slots[hand].mag = v
	var mag_size: int:
		get: return slots[hand].size if slots[hand] else 0
	var reserve: int:        # loose rounds that fit the weapon in hand
		get: return spare[ammo()] if ammo() != "" else 0
		set(v):
			if ammo() != "":
				spare[ammo()] = v
	var reload_len := 1.15
	var vest := false
	var act := ""            # strike or bat swing under way
	var act_t := 0.0
	var act_len := 1.0
	var act_hit := false     # it has landed
	var combo := -1
	var combo_t := 0.0
	var move := ""           # takedown or finisher under way
	var hit_at := 0.0        # `lock` left when it lands
	var pull_from := Vector2.ZERO  # where the other person stood and faced when you took hold of them
	var pull_to := Vector2.ZERO
	var pull_ang := 0.0
	var slide_from := Vector2.ZERO
	var slide_to := Vector2.ZERO
	var use_t := 0.0         # how long E has been down with a gun and a body both in reach
	var coins := 3
	var crouch := false
	var light := 1.0
	var fire_cd := 0.0
	var trigger := 0.0       # a click just before the gun is ready still counts
	var reload := 0.0
	var roll := 0.0
	var roll_cd := 0.0
	var roll_dir := Vector2.ZERO
	var lock := 0.0          # frozen in a takedown animation
	var lock_len := 1.0
	var victim: Guard = null
	var stagger := 0.0
	var safe := 0.0          # brief invulnerability
	var drag: Guard = null
	var step := 0.0
	var alive := true
	var ads := 0.0           # 0 = hip, 1 = settled aim
	var bloom := 0.0         # extra spread from rapid fire
	var hot := 0.0           # seconds the gun stays raised after a shot
	var press := 0.0         # how long you have been pushing into a wall
	var cover := Vector2.ZERO# direction of the surface you are pressed against
	var cover_low := false
	var peek := Vector2.ZERO # how far you are leaning out of cover
	var vault := 0.0
	var vault_len := 1.0
	var vault_from := Vector2.ZERO
	var vault_to := Vector2.ZERO

	func eye() -> Vector2:
		return pos + peek

	func kind() -> String:
		return slots[hand].kind if slots[hand] else ""

	func ammo() -> String:
		return WEAPONS[kind()].get("ammo", "") if kind() != "" else ""

	func armed() -> bool:
		return ammo() != ""

class Guard:
	var id := 0
	var type := "guard"
	var t: Dictionary
	var pos := Vector2.ZERO
	var vel := Vector2.ZERO
	var ang := 0.0
	var state := PATROL
	var alive := true
	var held := false
	var detect := 0.0
	var sees := false
	var wary := false
	var route: Array[Vector2] = []
	var ri := 0
	var wait := 0.0
	var look := 0.0
	var poi := Vector2.ZERO
	var hurry := false
	var looks := 0
	var path := PackedVector2Array()
	var pi := 0
	var goal := Vector2.INF
	var repath := 0.0
	var react := 0.0
	var fire_cd := 0.0
	var stun := 0.0
	var lost := 0.0
	var strafe := 1.0
	var body_check := 0.0
	var found := false       # corpse has been discovered
	var push := Vector2.ZERO # corpse slide
	var physical := false    # a ragdoll in the view owns this corpse's position
	var gone := false        # fell out of the building
	var burst := 0
	var fresh := true        # first shot of a fight goes wide
	var leader: Guard = null
	var ammo := 0
	var step := 0.0
	var armed := true
	var poise := 1
	var limb := ""           # wounded: arm or leg. A second limb hit kills
	var reel := 0.0          # seconds left of being open to a finisher
	var reel_len := 1.0
	var reel_kind := ""      # leg, arm, daze or down
	var fall := Vector2.ZERO # stumbling


class Bullet:
	var pos := Vector2.ZERO
	var from := Vector2.ZERO
	var dir := Vector2.ZERO
	var speed := 40.0
	var foe := false
	var life := 1.0
	var dead := false
	var pierced := 0
	var inside := 0.0        # distance travelled inside a thin wall
	var cell := Vector2i(-1, -1)
	var low := false         # aimed at the floor in front of them: takes the legs
	var stop := 1.0
	var through := 0         # bodies it can still pass through
	var struck := []


var level: Level
var player := Player.new()
var guards: Array[Guard] = []
var bullets: Array[Bullet] = []
var coins: Array[Dictionary] = []    # in flight: {from, to, t, len}
var items: Array[Item] = []          # weapons on the floor or in the air
var item_id := 0
var own := "beretta"                # the weapon you walked in with, which carries the attachments
var events: Array[Dictionary] = []
var perks := {}
var floor_no := 1
var rng := RandomNumberGenerator.new()
var time := 0.0
var over := false
var won := false

var need_kill := true
var need_intel := false
var target: Guard = null
var intel := 0.0
var exit_t := 0.0
var radio := 0.0
var radio_cd := 0.0
var spot_cd := 0.0
var aim_dist := 5.0
var stats := {"kills": 0, "takedowns": 0, "finishers": 0, "shots": 0, "hits": 0, "spotted": 0, "bodies": 0}


func _init(lv: Level, n: int, owned: Dictionary, seed_value: int, weapon := "beretta") -> void:
	level = lv
	own = weapon
	floor_no = n
	perks = owned
	rng.seed = seed_value
	var p := player
	p.pos = level.start
	p.ang = (level.center(level.areas[level.start_area].rect.get_center()) - p.pos).angle()
	# One full magazine, and nothing in the other hand.
	p.slots[0] = Arm.make(own, capacity(own), capacity(own))
	if p.armed():
		p.reserve = capacity(own) * perk("spare")
	p.vest = perk("vest") > 0
	p.coins = 3 + perk("coins") * 2
	need_intel = n % 3 == 2 or n >= 6
	need_kill = n % 3 != 2 or n >= 6
	_populate()


func perk(key: String) -> int:
	return perks.get(key, 0)


## Attachments only fit the weapon you walked in with.
func fitted(key: String) -> int:
	return perk(key) if player.kind() == own else 0


func capacity(kind: String) -> int:
	return roundi(WEAPONS[kind].get("mag", 0) * (1.0 + 0.5 * (perk("mag") if kind == own else 0)))


func objective_done() -> bool:
	return not (need_kill and target and target.alive) and not (need_intel and intel < 1.0)


## 0 = calm, 1 = someone is suspicious, 2 = open combat. Drives music and lighting.
func tension() -> int:
	var worst := 0
	for g in guards:
		if not g.alive or g.held:
			continue
		if g.state == COMBAT:
			return 2
		if g.state != PATROL:
			worst = 1
	return worst


## A random spot in the room that is not on top of, or in plain view of, the player's lift.
func _safe_point(area: int) -> Vector2:
	var best := Vector2.ZERO
	var bd := -1e9
	for i in 16:
		var q := level.random_point(area)
		var d := q.distance_to(level.start) + (0.0 if level.los(q, level.start, Level.SEE_OVER) else 5.0)
		if q.distance_to(level.start) < 6.0:
			d -= 50.0    # a wall between you doesn't make next door a fair place to start: only the far end will do
		if d > 14.0:
			return q
		if d > bd:
			bd = d
			best = q
	return best


func _spawn(type: String, area: int) -> Guard:
	var g := Guard.new()
	g.id = guards.size()
	g.type = type
	g.t = TYPES[type]
	g.pos = _safe_point(area)
	g.ang = rng.randf() * TAU
	g.strafe = 1.0 if rng.randf() < 0.5 else -1.0
	g.poise = g.t.poise
	g.armed = WEAPONS.has(type)
	match type:
		"guard": g.ammo = rng.randi_range(2, 4)
		"elite": g.ammo = rng.randi_range(6, 9)
		"heavy": g.ammo = rng.randi_range(1, 2)
	guards.append(g)
	return g


func _populate() -> void:
	var far: Array[int] = []
	for a in level.areas:
		var c: Vector2 = level.center(level.nearest_nav(level.center(a.rect.get_center())))
		if a.id != level.start_area and level.reach[level.idx(c)] * Level.CELL > 11.0 and c.distance_to(level.start) > 7.5 and not level.los(c, level.start, Level.SEE_OVER):
			far.append(a.id)
	if far.is_empty():
		far.append(level.exit_area)
	if need_kill:
		target = _spawn("target", level.boss_area)
		target.route = [level.random_point(level.boss_area), level.random_point(level.boss_area),
			level.random_point(far[rng.randi_range(0, far.size() - 1)])]
		for i in (0 if floor_no < 2 else 1 if floor_no < 6 else 2):
			var e := _spawn("heavy" if floor_no >= 4 and i == 0 else "guard", level.boss_area)
			e.leader = target
	else:
		_give_route(_spawn("guard", level.boss_area), [level.boss_area])
	var count := mini(5 + ceili(floor_no * 1.4), 20)
	var heavies := maxi(0, (floor_no - 1) / 2)
	var elites := maxi(0, (floor_no - 3) / 2)
	for i in count:
		var type := "guard"
		if i < heavies:
			type = "heavy"
		elif i < heavies + elites:
			type = "elite"
		var home: int = far[(i * 7 + rng.randi_range(0, 2)) % far.size()]
		_give_route(_spawn(type, home), far)


func _give_route(g: Guard, pool: Array) -> void:
	var here := g.pos
	g.route = [here]
	var near := pool.duplicate()
	near.sort_custom(func(a: int, b: int) -> bool:
		return level.center(level.areas[a].rect.get_center()).distance_squared_to(here) < level.center(level.areas[b].rect.get_center()).distance_squared_to(here))
	for i in rng.randi_range(1, 3):
		g.route.append(_safe_point(near[rng.randi_range(0, mini(4, near.size() - 1))]))


# -------------------------------------------------------------------- update

## inp: move:Vector2, aim:Vector2 (world), fire, fire_held, melee, sneak, roll, use, use_held, reload, coin, swap, slot, toss
func update(dt: float, inp: Dictionary) -> void:
	if over:
		_update_corpses(dt)
		return
	time += dt
	spot_cd -= dt
	_update_player(dt, inp)
	_update_doors(dt)
	for g in guards:
		if g.alive and not g.held:
			_update_guard(g, dt)
	_separate()
	_update_corpses(dt)
	_update_bullets(dt)
	_update_coins(dt)
	_update_items(dt)
	_update_radio(dt)
	if player.alive and objective_done() and player.pos.distance_to(level.exit) < 1.1:
		exit_t += dt
		if exit_t > 0.7:
			over = true
			won = true
			events.append({"t": "win"})
	else:
		exit_t = 0.0


func _update_player(dt: float, inp: Dictionary) -> void:
	var p := player
	p.fire_cd -= dt
	p.roll_cd -= dt
	p.stagger -= dt
	p.safe -= dt
	p.hot -= dt
	p.bloom = maxf(0.0, p.bloom - dt * 0.11)
	p.light = lerpf(p.light, level.light_at(p.pos), minf(1.0, dt * 10.0))
	if p.reload > 0.0:
		p.reload -= dt
		if p.reload <= 0.0 and p.armed():
			var n := mini(p.mag_size - p.mag, p.reserve)
			p.mag += n
			p.reserve -= n
			events.append({"t": "reloaded"})
	if p.lock > 0.0:
		p.lock -= dt
		p.vel = Vector2.ZERO
		p.ads = 0.0
		var gone := 1.0 - p.lock / p.lock_len
		if p.move != "" and gone < 0.3:
			p.pos = level.move_circle(p.slide_from.lerp(p.slide_to, smoothstep(0.0, 0.24, gone)), Vector2.ZERO, 0.3)
		if p.victim and SILENT.has(p.move):
			# Drawn in and, from the front, spun round.
			var k := smoothstep(0.0, 0.18, gone)
			p.victim.pos = level.move_circle(p.pull_from.lerp(p.pull_to, k), Vector2.ZERO, 0.24)
			p.victim.ang = lerp_angle(p.pull_ang, p.ang, k)
		if p.victim and p.lock < p.hit_at:
			_land_takedown()
		if p.lock <= 0.0:
			p.move = ""
		return
	if p.vault > 0.0:
		p.vault -= dt
		var k := clampf(1.0 - p.vault / p.vault_len, 0.0, 1.0)
		var before_v := p.pos
		p.pos = p.vault_from.lerp(p.vault_to, k)
		p.vel = (p.pos - before_v) / maxf(dt, 0.0001)
		if p.vault <= 0.0:
			p.pos = level.move_circle(p.vault_to, Vector2.ZERO, 0.3)
			p.vel = (p.vault_to - p.vault_from).normalized() * 3.0
			events.append({"t": "step", "pos": p.pos, "quiet": false})
		return

	p.swap -= dt
	p.combo_t -= dt
	if p.act != "":
		_update_act(dt)
	var move: Vector2 = inp.move.limit_length(1.0)
	var aiming: bool = inp.ads and p.roll <= 0.0 and p.stagger <= 0.0 and not p.drag and p.armed() and p.act == ""
	p.ads = move_toward(p.ads, 1.0 if aiming else 0.0, dt * (3.6 * (1.0 + fitted("sight")) if aiming else 7.0))
	# Aiming from behind a desk raises you over it, like a stance pop.
	p.crouch = inp.sneak and not (aiming and p.cover_low and p.cover.dot(Vector2.from_angle(p.ang)) > 0.2)
	_update_cover(dt, move, aiming)
	var aim: Vector2 = inp.aim - p.eye()
	aim_dist = aim.length()
	if aim.length() > 0.2:
		p.ang = aim.angle()

	var speed := 4.5
	if p.crouch:
		speed = 2.1
	if aiming:
		speed = 1.5 if p.crouch else 2.0
	if p.drag:
		speed = 1.7
	if p.stagger > 0.0:
		speed = 1.2
	if p.act != "":
		speed = minf(speed, 2.6 if p.act == "swing" else 1.4)
	if inp.roll and p.roll_cd <= 0.0 and move.length() > 0.1 and not p.drag:
		if _try_vault(move.normalized()):
			return
		p.roll = ROLL
		p.roll_cd = 1.0
		p.roll_dir = move.normalized()
		p.safe = maxf(p.safe, 0.34)
		events.append({"t": "roll", "pos": p.pos})
		noise(p.pos, 3.5, "step")
	if p.roll > 0.0:
		p.roll -= dt
		# Off the mark hard, slowing as the feet come back under you.
		p.vel = p.roll_dir * lerpf(5.2, 8.4, smoothstep(0.0, 0.75, p.roll / ROLL))
		# Diving through an office partition breaks it.
		var c := level.cell_of(p.pos + p.roll_dir * 0.55)
		if level.type[c.y * level.W + c.x] == Level.GLASS:
			events.append({"t": "glass", "pos": p.pos + p.roll_dir * 0.5, "cells": level.shatter(c), "dir": p.roll_dir})
			noise(p.pos, 9.0, "glass")
	else:
		# Weight: speed is built up and shed rather than switched on.
		var want := move * speed
		var rate := 24.0 if want.length() > p.vel.length() else 30.0
		if p.vel.length() > 1.0 and want.length() > 1.0 and p.vel.normalized().dot(want.normalized()) < 0.2:
			rate = 34.0
		p.vel = p.vel.move_toward(want, rate * dt)
	var before := p.pos
	p.pos = level.move_circle(p.pos, p.vel * dt, 0.3)
	p.step += before.distance_to(p.pos)
	if p.step > (1.0 if p.crouch else 1.35):
		p.step = 0.0
		events.append({"t": "step", "pos": p.pos, "quiet": p.crouch or aiming})
		if not p.crouch:
			noise(p.pos, (2.0 if aiming else 3.6) * pow(0.65, perk("soles")), "step")

	if p.drag:
		var b := p.drag
		var off := b.pos - p.pos
		if off.length() > 0.75 and not b.physical:
			b.pos = level.move_circle(b.pos, off.normalized() * (0.75 - off.length()), 0.2)
			b.ang = off.angle()
		if off.length() > 2.4 or b.gone:
			p.drag = null

	if inp.get("swap", false) or inp.get("slot", -1) == 1 - p.hand:
		_swap()
	if inp.get("toss", false):
		_throw()
	if inp.reload and p.reload <= 0.0 and p.mag < p.mag_size and p.reserve > 0:
		_start_reload()
	p.trigger = 0.14 if inp.fire else p.trigger - dt
	var auto: bool = inp.get("fire_held", false) and p.armed() and WEAPONS[p.kind()].get("auto", false) and p.mag > 0
	if inp.melee:
		_melee()
	elif (p.trigger > 0.0 or auto) and p.fire_cd <= 0.0 and p.roll <= 0.0 and p.stagger <= 0.0 and p.swap <= 0.0 and p.act == "":
		_fire()
	if inp.coin and p.coins > 0:
		p.coins -= 1
		var d := minf(aim.length(), 10.0)
		var dir := Vector2.from_angle(p.ang)
		d = maxf(0.3, minf(d, level.cast(p.pos, dir, d + 0.4, Level.STOP_BULLET) - 0.4))
		coins.append({"from": p.pos, "to": p.pos + dir * d, "t": 0.0, "len": 0.25 + d * 0.045})
		events.append({"t": "toss", "pos": p.pos})

	# E: hack terminal, then drag / drop bodies.
	if need_intel and intel < 1.0 and p.pos.distance_to(level.terminal) < 2.0:
		if inp.use_held:
			intel += dt / 2.5
			if intel >= 1.0:
				events.append({"t": "intel"})
				events.append({"t": "objective"})
		else:
			intel = maxf(0.0, intel - dt)
	else:
		_use(dt, inp)
	for g in guards:
		if not g.alive and g.ammo > 0 and g.pos.distance_to(p.pos) < 0.9:
			_gain(WEAPONS[g.type].ammo, g.ammo, g.pos)
			g.ammo = 0


## E takes a weapon or drags a body. With both in reach, a tap takes the weapon and holding drags the body.
func _use(dt: float, inp: Dictionary) -> void:
	var p := player
	if inp.use and p.drag:
		p.drag = null
		p.use_t = 0.0
		return
	var it := item_near()
	var b := body_near()
	if inp.use:
		if it and b:
			p.use_t = 0.001
		elif it:
			_take(it)
		elif b:
			_grab(b)
	elif p.use_t > 0.0:
		if not inp.use_held:
			p.use_t = 0.0
			if it:
				_take(it)
		else:
			p.use_t += dt
			if p.use_t > 0.25:
				p.use_t = 0.0
				if b:
					_grab(b)


func _grab(b: Guard) -> void:
	player.drag = b
	events.append({"t": "drag", "pos": b.pos})


func _gain(ammo: String, n: int, at: Vector2) -> void:
	n *= 1 + perk("scav")
	player.spare[ammo] += n
	events.append({"t": "ammo", "n": n, "pos": at, "kind": ammo})


# ------------------------------------------------------------------ weapons

func item_near() -> Item:
	var best: Item = null
	var bd := 1.25
	for it in items:
		if it.t >= 1.0 and it.pos.distance_to(player.pos) < bd:
			bd = it.pos.distance_to(player.pos)
			best = it
	return best


## Pick a weapon up. The same gun again is just its rounds. With both hands full it replaces the one in use.
func _take(it: Item) -> void:
	var p := player
	for a in p.slots:
		if a and a.kind == it.arm.kind and a.kind != "bat":
			if it.arm.mag > 0:
				_gain(WEAPONS[a.kind].ammo, it.arm.mag, it.pos)
			items.erase(it)
			events.append({"t": "take", "id": it.id, "pos": it.pos, "kind": a.kind, "merged": true})
			return
	items.erase(it)
	p.reload = 0.0
	if p.slots[p.hand] != null:
		if p.slots[1 - p.hand] == null:
			p.hand = 1 - p.hand
		else:
			_lay(p.slots[p.hand], p.pos, p.pos + Vector2.from_angle(p.ang + PI * 0.5) * 0.5, 0.3)
	p.slots[p.hand] = it.arm
	p.swap = 0.25
	p.ads = 0.0
	events.append({"t": "take", "id": it.id, "pos": it.pos, "kind": it.arm.kind, "merged": false})


func _swap() -> void:
	var p := player
	if p.act != "" or p.swap > 0.0 or (p.slots[0] == null and p.slots[1] == null):
		return
	p.hand = 1 - p.hand
	p.swap = 0.28
	p.reload = 0.0
	p.ads = 0.0
	events.append({"t": "swap", "pos": p.pos})


## Put a weapon on the floor, or into the air on its way there.
func _lay(arm: Arm, from: Vector2, to: Vector2, seconds: float, thrown := false) -> Item:
	var it := Item.new()
	it.id = item_id
	item_id += 1
	it.arm = arm
	it.from = from
	it.pos = from
	# Never inside a wall or a desk.
	var d := to - from
	var l := d.length()
	while l > 0.1 and (not level.contains(from + d.normalized() * l) or level.type[level.idx(from + d.normalized() * l)] != Level.FLOOR):
		l -= 0.1
	it.to = from + d.normalized() * maxf(l, 0.0)
	it.t = 0.0
	it.len = maxf(0.12, seconds * (l / maxf(d.length(), 0.01)))
	it.thrown = thrown
	items.append(it)
	return it


func _throw() -> void:
	var p := player
	var a := p.slots[p.hand]
	if a == null or p.act != "" or p.roll > 0.0 or p.stagger > 0.0:
		return
	var dir := Vector2.from_angle(p.ang)
	var d := clampf(aim_dist, 2.5, 10.0)
	d = maxf(0.4, minf(d, level.cast(p.pos, dir, d + 0.4, Level.STOP_BULLET) - 0.35))
	p.slots[p.hand] = null
	p.reload = 0.0
	p.drag = null
	var it := _lay(a, p.eye(), p.eye() + dir * d, d / 14.0, true)
	p.fire_cd = 0.25
	events.append({"t": "throw", "pos": p.pos, "id": it.id})


func _update_items(dt: float) -> void:
	for it in items:
		if it.t >= 1.0:
			continue
		var before := it.pos
		it.t = minf(1.0, it.t + dt / it.len)
		it.pos = it.from.lerp(it.to, it.t)
		if it.thrown:
			for g in guards:
				if g.alive and not g.held and Geometry2D.get_closest_point_to_segment(g.pos, before, it.pos).distance_to(g.pos) < 0.5:
					var dir := (it.to - it.from).normalized()
					it.thrown = false
					it.from = it.pos
					it.to = level.move_circle(g.pos, -dir * 0.5, 0.2)
					it.t = 0.0
					it.len = 0.35
					events.append({"t": "smack", "pos": g.pos, "id": g.id, "kind": it.arm.kind, "dir": dir})
					noise(g.pos, 5.0, "fight")
					if perk("arm"):
						_kill(g, "blunt", dir, "head", g.pos, 9.0)
					elif g.type == "heavy":
						_flinch(g, dir, 1.5)
					else:
						_reel(g, "down", dir, 2.6)
					break
		if it.t >= 1.0:
			events.append({"t": "land", "pos": it.pos, "id": it.id, "kind": it.arm.kind})
			if it.thrown:
				noise(it.pos, 5.0, "coin")
			it.thrown = false


## What somebody was holding ends up on the floor near them.
func _disarm(g: Guard, dir: Vector2) -> void:
	if not g.armed or not WEAPONS.has(g.type):
		return
	g.armed = false
	var holds: int = WEAPONS[g.type].mag
	var a := Arm.make(g.type, rng.randi_range(ceili(holds * 0.4), holds), holds)
	var to := g.pos + dir.rotated(rng.randf_range(-0.9, 0.9)) * rng.randf_range(0.5, 1.1)
	events.append({"t": "drop", "id": _lay(a, g.pos, to, 0.5).id, "pos": g.pos, "guard": g.id})


## Push into a wall or desk and you press against it. Hold aim near its edge and you lean out.
func _update_cover(dt: float, move: Vector2, aiming: bool) -> void:
	var p := player
	var found := Vector2.ZERO
	if p.roll <= 0.0 and not p.drag:
		for d: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP]:
			var c := level.cell_of(p.pos + d * 0.46)
			var t := level.type[c.y * level.W + c.x]
			if t == Level.FLOOR:
				continue
			var pushing := move.dot(d) > 0.35
			if pushing or (p.cover == d and move.dot(d) > -0.3):
				found = d
				p.cover_low = t == Level.LOW
				if pushing:
					break
	var side_speed := absf(p.vel.dot(Vector2(-found.y, found.x)))
	if found != Vector2.ZERO and (p.crouch or aiming or side_speed < 1.3):
		p.press += dt
	else:
		p.press = 0.0
	p.cover = found if p.press > 0.09 else Vector2.ZERO
	var lean := Vector2.ZERO
	if aiming and p.cover != Vector2.ZERO and not p.cover_low:
		var best := -0.2
		var aim_dir := Vector2.from_angle(p.ang)
		for s: float in [-1.0, 1.0]:
			var side := Vector2(-p.cover.y, p.cover.x) * s
			for reach: float in [0.35, 0.6]:
				var q := p.pos + side * reach
				if level.type[level.idx(q)] == Level.FLOOR and level.type[level.idx(q + p.cover * 0.5)] == Level.FLOOR and level.type[level.idx(q + p.cover * 0.9)] == Level.FLOOR:
					if aim_dir.dot(side) + aim_dir.dot(p.cover) > best:
						best = aim_dir.dot(side) + aim_dir.dot(p.cover)
						lean = side * reach
					break
	p.peek = p.peek.lerp(lean, 1.0 - exp(-14.0 * dt))


## Low furniture in the way: go over it.
func _try_vault(dir: Vector2) -> bool:
	var p := player
	var d := 0.3
	while d < 0.95 and level.type[level.idx(p.pos + dir * d)] == Level.FLOOR:
		d += 0.1
	if level.type[level.idx(p.pos + dir * d)] != Level.LOW:
		return false
	while d < 3.4:
		d += 0.1
		var q := p.pos + dir * d
		var t := level.type[level.idx(q)]
		if t == Level.LOW:
			continue
		if t != Level.FLOOR:
			return false
		var land := q + dir * 0.34
		if level.type[level.idx(land)] != Level.FLOOR:
			return false
		p.vault_from = p.pos
		p.vault_to = level.move_circle(land, Vector2.ZERO, 0.3)
		p.vault_len = 0.30 + p.vault_from.distance_to(p.vault_to) * 0.13
		p.vault = p.vault_len
		p.roll_cd = p.vault_len + 0.2
		p.cover = Vector2.ZERO
		p.peek = Vector2.ZERO
		events.append({"t": "vault", "pos": p.pos})
		noise(p.pos, 4.0, "step")
		return true
	return false


## Half-angle of the shot cone for a target `d` metres away. Aim settles it; distance and movement open it.
func aim_spread(d: float) -> float:
	var p := player
	var base := lerpf(0.050, 0.011, p.ads) * (1.0 + p.vel.length() * 0.16) + p.bloom * (1.0 - 0.5 * p.ads)
	var cone: float = WEAPONS[p.kind()].get("cone", 1.0) if p.kind() != "" else 1.0
	cone *= lerpf(1.0 - 0.4 * fitted("laser"), 1.0 - 0.45 * fitted("sight"), p.ads)
	return base * (1.0 + maxf(0.0, d - 4.0) * lerpf(0.10, 0.05, p.ads)) * cone


func body_near() -> Guard:
	var best: Guard = null
	var bd := 1.3
	for g in guards:
		if not g.alive and not g.gone and g.pos.distance_to(player.pos) < bd:
			bd = g.pos.distance_to(player.pos)
			best = g
	return best


func _start_reload() -> void:
	player.reload_len = WEAPONS[player.kind()].reload * (1.0 - 0.4 * fitted("well"))
	player.reload = player.reload_len
	events.append({"t": "reload", "pos": player.pos})


func _fire() -> void:
	var p := player
	p.trigger = 0.0
	if p.kind() == "bat":
		_swing()
		return
	if not p.armed():
		_strike()
		return
	if p.reload > 0.0:
		return
	if p.mag <= 0:
		p.fire_cd = 0.3
		events.append({"t": "empty", "pos": p.pos})
		if p.reserve > 0:
			_start_reload()
		return
	var w: Dictionary = WEAPONS[p.kind()]
	p.drag = null
	p.mag -= 1
	p.fire_cd = w.cd * (1.0 - 0.26 * fitted("trigger"))
	p.hot = 0.9
	stats.shots += 1
	var spread := aim_spread(aim_dist)
	var dir := Vector2.from_angle(p.ang + rng.randf_range(-spread, spread))
	p.bloom = minf(0.10, p.bloom + w.kick * (1.0 - 0.5 * fitted("barrel")))
	var pellets: int = w.get("pellets", 1)
	for i in pellets:
		var b := _shoot(p.eye(), dir if pellets == 1 else dir.rotated((float(i) / (pellets - 1) - 0.5) * 0.20 + rng.randf_range(-0.02, 0.02)), 60.0, false)
		b.stop = w.stop * (1.0 + fitted("hollow"))
		b.through = fitted("barrel")
		b.low = aiming_low()
	events.append({"t": "shot", "pos": p.eye() + dir * 0.6, "ang": dir.angle(), "foe": false, "kind": p.kind()})
	noise(p.pos, w.loud * pow(0.65, fitted("sub")), "shot")


func _shoot(from: Vector2, dir: Vector2, speed: float, foe: bool) -> Bullet:
	var b := Bullet.new()
	b.pos = from + dir * 0.25
	b.from = from
	b.dir = dir
	b.speed = speed
	b.foe = foe
	bullets.append(b)
	return b


## Aim at the floor just in front of somebody and you shoot their legs.
func aiming_low() -> bool:
	var p := player
	if p.ads < 0.5:
		return false
	var dir := Vector2.from_angle(p.ang)
	for g in guards:
		if not g.alive or g.held:
			continue
		var d := g.pos - p.eye()
		var along := d.dot(dir)
		if along > aim_dist + 0.3 and along < aim_dist + 1.9 and absf(d.cross(dir)) < 0.36:
			return true
	return false


# ------------------------------------------------------------ hand to hand

## Who F would act on right now, or null. People already reeling can be reached from further off.
func melee_target() -> Guard:
	var best: Guard = null
	var bd := 9.0
	for g in guards:
		if not g.alive or g.held:
			continue
		var d := g.pos - player.pos
		var reach := 2.5 if g.reel > 0.0 else 1.55
		if d.length() < reach and absf(angle_difference(player.ang, d.angle())) < 1.4 and level.los(player.pos, g.pos, Level.STOP_BULLET):
			var rank := d.length() - (1.5 if g.reel > 0.0 else 0.0)
			if rank < bd:
				bd = rank
				best = g
	return best


## What F would do to them: a finisher, a silent takedown, or a strike.
func melee_kind(g: Guard) -> String:
	if g == null:
		return ""
	if g.reel > 0.0:
		if _behind(g, player.pos):
			return "suplex"
		if player.vel.length() > 3.0:
			return "thrust"
		return {"leg": "roundhouse", "down": "roundhouse", "arm": "osoto"}.get(g.reel_kind, "seoi")
	if g.state != COMBAT or _behind(g, player.pos):
		return "silent"
	return "strike"


func _behind(g: Guard, p: Vector2) -> bool:
	return absf(angle_difference(g.ang, (p - g.pos).angle())) > 1.75


func _melee() -> void:
	var p := player
	if p.roll > 0.0 or p.stagger > 0.0 or p.act != "":
		return
	var g := melee_target()
	var how := melee_kind(g)
	if how == "" or how == "strike":
		if p.kind() == "bat":
			_swing()
		else:
			_strike()
		return
	var quick := 0.7 if perk("belt") else 1.0
	var quiet := how == "silent"
	var dir := (g.pos - p.pos).normalized()
	p.drag = null
	p.reload = 0.0
	p.ang = dir.angle()
	p.move = ("bar" if p.kind() == "bat" else "choke" if p.crouch else "snap") if quiet else how
	p.victim = g
	p.slide_from = p.pos
	g.held = true
	g.vel = Vector2.ZERO
	g.fall = Vector2.ZERO
	if quiet:
		var m: Dictionary = SILENT[p.move]
		p.lock_len = m.len * quick
		p.hit_at = p.lock_len * (1.0 - m.hit)
		p.pull_from = g.pos
		p.pull_ang = g.ang
		# Step in close, unless a wall is in the way.
		p.slide_to = level.move_circle(p.pos, dir * maxf(0.0, p.pos.distance_to(g.pos) - 0.6), 0.3)
		p.pull_to = p.slide_to + dir * m.gap
		events.append({"t": "takedown", "pos": g.pos, "move": p.move, "id": g.id})
	else:
		var m: Dictionary = FINISHERS[how]
		p.lock_len = m.len * quick
		p.hit_at = p.lock_len * (1.0 - m.hit)
		p.slide_to = level.move_circle(g.pos, -dir * m.gap, 0.3)
		g.ang = p.ang if how == "suplex" else p.ang + PI
		events.append({"t": "finisher", "pos": g.pos, "move": how, "id": g.id, "len": p.lock_len, "hit": m.hit})
	p.lock = p.lock_len
	p.safe = p.lock_len + GRACE


func _land_takedown() -> void:
	var p := player
	var v := p.victim
	p.victim = null
	v.held = false
	stats.takedowns += 1
	var dir := Vector2.from_angle(p.ang)
	if SILENT.has(p.move):
		_kill(v, "melee", dir, "neck", v.pos, 3.0, p.move)
		return
	stats.finishers += 1
	var m: Dictionary = FINISHERS[p.move]
	var away := dir
	match p.move:
		"roundhouse": away = dir.rotated(-0.55)
		"suplex": away = -dir
	noise(p.pos, 5.0, "fight")
	_kill(v, "finisher", away, m.part, v.pos, m.power, p.move)
	# Anyone standing where the body goes is bowled over.
	var far := 2.8 if p.move in ["roundhouse", "thrust"] else 1.3
	for g in guards:
		if g.alive and not g.held and g != v:
			var d := g.pos - v.pos
			if d.length() < 0.9 or d.length() < far and absf(angle_difference(away.angle(), d.angle())) < 0.6:
				if level.los(v.pos, g.pos, Level.STOP_BULLET):
					_reel(g, "down", away, 2.4)


## The next strike of the combo: straight right, elbow, push kick.
func _strike() -> void:
	var p := player
	if p.act != "" or p.lock > 0.0:
		return
	p.combo = (p.combo + 1) % COMBO.size() if p.combo_t > 0.0 else 0
	_begin(COMBO[p.combo], STRIKES[COMBO[p.combo]].len)


func _swing() -> void:
	if player.act == "" and player.lock <= 0.0:
		_begin("swing", WEAPONS.bat.swing * (1.0 - 0.3 * fitted("tape")))


func _begin(what: String, seconds: float) -> void:
	var p := player
	p.act = what
	p.act_len = seconds
	p.act_t = seconds
	p.act_hit = false
	p.combo_t = seconds + 0.55
	p.drag = null
	p.reload = 0.0
	p.ads = 0.0
	# Step in toward whoever is in front.
	for g in guards:
		var d := g.pos - p.pos
		if g.alive and not g.held and d.length() < 2.3 and d.length() > 0.9 and absf(angle_difference(p.ang, d.angle())) < 0.9:
			p.vel = d.normalized() * minf(6.5, (d.length() - 0.7) * 11.0)
			break
	events.append({"t": "swing", "pos": p.pos, "move": what, "len": seconds})


func _update_act(dt: float) -> void:
	var p := player
	p.act_t -= dt
	var at: float = 0.40 if p.act == "swing" else STRIKES[p.act].hit
	if not p.act_hit and 1.0 - p.act_t / p.act_len >= at:
		p.act_hit = true
		_land_blow()
	if p.act_t <= 0.0:
		p.act = ""


func _land_blow() -> void:
	var p := player
	var bat := p.act == "swing"
	var reach: float = WEAPONS.bat.reach + 0.5 * fitted("core") if bat else STRIKES[p.act].reach
	var wide := 1.15 if bat else 0.75
	var hits: Array[Guard] = []
	for g in guards:
		if not g.alive or g.held:
			continue
		var d := g.pos - p.pos
		if d.length() < reach and absf(angle_difference(p.ang, d.angle())) < wide and level.los(p.pos, g.pos, Level.STOP_BULLET):
			hits.append(g)
	if hits.is_empty():
		_break_glass(reach)
		return
	hits.sort_custom(func(a: Guard, b: Guard) -> bool: return a.pos.distance_squared_to(p.pos) < b.pos.distance_squared_to(p.pos))
	if not bat:
		hits = [hits[0]]
	noise(p.pos, WEAPONS.bat.loud if bat else 3.0, "fight")
	for g in hits:
		var dir := (g.pos - p.pos).normalized()
		if bat:
			# The bat comes round from the right, so it carries people off to the left.
			dir = dir.rotated(-0.7)
			var tough := g.type == "heavy" and g.reel <= 0.0 and not fitted("nails")
			events.append({"t": "blow", "pos": g.pos, "id": g.id, "move": "swing", "dir": dir, "hard": not tough})
			if tough:
				_reel(g, "daze", dir, 2.0)
			else:
				_kill(g, "blunt", dir, "head", g.pos, 14.0)
				if fitted("core"):
					for o in guards:
						if o.alive and o != g and not o.held and o.pos.distance_to(g.pos) < 1.8:
							_reel(o, "down", (o.pos - g.pos).normalized(), 2.0)
			continue
		var s: Dictionary = STRIKES[p.act]
		g.poise -= 9 if perk("belt") else int(s.dmg)
		var broken := g.poise <= 0
		events.append({"t": "blow", "pos": g.pos, "id": g.id, "move": p.act, "dir": dir, "hard": broken})
		if broken:
			_reel(g, "down" if p.act == "teep" else "daze", dir, 2.2 if g.type != "heavy" else 1.8, s.shove)
		else:
			_flinch(g, dir, s.shove)


## A blow at a glass partition goes through it.
func _break_glass(reach: float) -> void:
	var p := player
	var dir := Vector2.from_angle(p.ang)
	var c := level.cell_of(p.pos + dir * minf(reach, 0.9))
	if level.type[c.y * level.W + c.x] == Level.GLASS:
		events.append({"t": "glass", "pos": p.pos + dir * 0.8, "cells": level.shatter(c), "dir": dir})
		noise(p.pos, 9.0, "glass")


## Hit but not broken: thrown off their aim for a moment.
func _flinch(g: Guard, dir: Vector2, shove: float) -> void:
	g.fall = dir * shove * 0.6
	g.stun = maxf(g.stun, 0.40)
	g.react = maxf(g.react, 0.45)
	g.fire_cd = maxf(g.fire_cd, 0.45)
	g.burst = 0
	_rouse(g)


## Leaves somebody helpless for a few seconds: down on a knee, clutching an arm, dazed or floored.
func _reel(g: Guard, kind: String, dir: Vector2, seconds: float, shove := 2.4) -> void:
	g.reel = maxf(g.reel, seconds)
	g.reel_len = g.reel
	g.reel_kind = kind
	g.poise = g.t.poise
	g.fall = dir * shove
	g.sees = false
	g.burst = 0
	events.append({"t": "reel", "pos": g.pos, "id": g.id, "kind": kind, "dir": dir})
	_rouse(g)


## Pain wakes anybody up, but does not raise the whole floor.
func _rouse(g: Guard) -> void:
	g.wary = true
	g.detect = 1.0
	g.poi = player.pos
	if g.type == "target":
		_flee(g)
	elif g.state != COMBAT:
		g.state = COMBAT
		g.lost = 0.0
		g.react = g.t.react


func hurt(_n: int, dir: Vector2) -> void:
	var p := player
	if p.safe > 0.0 or not p.alive:
		return
	if p.vest:
		p.vest = false
		p.safe = 0.9
		p.stagger = 0.35
		p.vel = dir * 5.0
		events.append({"t": "vest", "pos": p.pos, "dir": dir})
		return
	p.alive = false
	over = true
	events.append({"t": "dead", "pos": p.pos, "dir": dir})

func _kill(g: Guard, how: String, dir: Vector2, part := "chest", at := Vector2.ZERO, power := 14.0, move := "") -> void:
	g.alive = false
	g.vel = Vector2.ZERO
	g.reel = 0.0
	g.push = dir * (3.6 if how != "melee" else 0.8)
	stats.kills += 1
	_disarm(g, dir)
	events.append({"t": "kill", "pos": g.pos, "id": g.id, "how": how, "dir": dir, "part": part, "at": at, "power": power, "move": move})
	if g == target:
		events.append({"t": "objective"})
	# Whoever is nearest and watching has something to say about it.
	var near: Guard = null
	for o in guards:
		if o.alive and not o.held and o.reel <= 0.0 and o.pos.distance_to(g.pos) < 9.0 and (near == null or o.pos.distance_to(g.pos) < near.pos.distance_to(g.pos)):
			if absf(angle_difference(o.ang, (g.pos - o.pos).angle())) < 1.3 and level.los(o.pos, g.pos, Level.SEE_OVER):
				near = o
	if near:
		events.append({"t": "witness", "pos": near.pos, "id": near.id, "body": g.id})


func _update_corpses(dt: float) -> void:
	for g in guards:
		if not g.alive and not g.physical and g.push.length() > 0.05:
			g.pos = level.move_circle(g.pos, g.push * dt, 0.25)
			g.push *= exp(-7.0 * dt)


func _update_bullets(dt: float) -> void:
	for b in bullets:
		var left := b.speed * dt
		b.life -= dt
		if b.life <= 0.0:
			b.dead = true
		while left > 0.0 and not b.dead:
			var s := minf(left, 0.12)
			left -= s
			b.pos += b.dir * s
			if not level.contains(b.pos):
				if not Rect2(-4, -4, level.W * Level.CELL + 8, level.H * Level.CELL + 8).has_point(b.pos):
					b.dead = true
				continue
			var c := level.cell_of(b.pos)
			var i := c.y * level.W + c.x
			var ty := level.type[i]
			var door: bool = level.door_at[i] >= 0 and level.doors[level.door_at[i]].open < 0.45
			if c != b.cell:
				var normal := _face_normal(b, c)
				b.cell = c
				if ty == Level.GLASS:
					events.append({"t": "glass", "pos": b.pos, "cells": level.shatter(c), "dir": b.dir})
					noise(b.pos, 9.0, "glass")
				elif ty == Level.WINDOW and not level.broken.has(i):
					events.append({"t": "window", "pos": b.pos, "cells": level.break_window(c), "dir": b.dir})
					noise(b.pos, 9.0, "glass")
				elif ty == Level.WALL or ty == Level.TALL:
					b.dead = true
					var kind := "wood" if ty == Level.TALL else "stone"
					events.append({"t": "impact", "pos": b.pos - b.dir * 0.06, "dir": b.dir, "normal": normal, "kind": kind})
				elif (ty == Level.DRY or door) and b.inside <= 0.0:
					# Drywall and doors only slow a bullet down and knock it off line.
					b.pierced += 1
					b.inside = 0.001
					var kind := "door" if door else "dry"
					var mid := level.center(c)
					var face := b.pos
					var half := 0.045 if door else level.face(c, 0 if normal.x != 0.0 else 1)
					if normal.x != 0.0:
						face.x = mid.x + normal.x * half
					else:
						face.y = mid.y + normal.y * half
					events.append({"t": "pierce", "pos": face, "out": face - normal * half * 2.0, "dir": b.dir, "normal": normal, "kind": kind, "stop": b.pierced > 2})
					if b.pierced > 2:
						b.dead = true
					else:
						b.dir = b.dir.rotated(rng.randf_range(-0.045, 0.045))
						b.speed *= 0.8
				elif ty == Level.LOW and b.foe and player.crouch and b.pos.distance_to(b.from) > 1.6 and b.pos.distance_to(player.pos) < 2.5:
					b.dead = true
					events.append({"t": "impact", "pos": b.pos, "dir": b.dir, "normal": normal, "kind": "wood"})
			if b.inside > 0.0:
				b.inside = b.inside + s if ty == Level.DRY or door else 0.0
				if b.inside > 1.0:
					b.dead = true
			if b.dead:
				break
			if b.foe:
				if player.alive and b.pos.distance_to(player.pos) < 0.32 and player.safe <= 0.0:
					b.dead = true
					hurt(1, b.dir)
			else:
				for g in guards:
					if g.alive and not g.held and not b.struck.has(g.id) and b.pos.distance_to(g.pos) < 0.36:
						b.struck.append(g.id)
						b.dead = b.through <= 0
						b.through -= 1
						_hit_guard(g, b)
						break
	bullets = bullets.filter(func(b: Bullet) -> bool: return not b.dead)


func _face_normal(b: Bullet, c: Vector2i) -> Vector2:
	var d := c - b.cell
	if b.cell.x < 0 or (d.x != 0 and d.y != 0) or d == Vector2i.ZERO:
		return Vector2(-signf(b.dir.x), 0) if absf(b.dir.x) > absf(b.dir.y) else Vector2(0, -signf(b.dir.y))
	return -Vector2(d).normalized()


func _hit_guard(g: Guard, b: Bullet) -> void:
	stats.hits += 1
	# Where the bullet crossed the body decides what it hit: centre line is head or chest, edges are shoulders and arms.
	var side := (b.from - g.pos).cross(b.dir)
	var at := g.pos + Vector2(-b.dir.y, b.dir.x) * clampf(-side, -0.3, 0.3)
	var off := absf(side)
	var roll := rng.randf()
	var part := "chest"
	if b.low:
		part = "leg"
	elif off < 0.10:
		part = "head" if roll < lerpf(0.35, 0.8, player.ads) else "chest"
	elif off >= 0.19:
		part = "arm" if roll < 0.55 else "leg"
	var power := 15.0 if b.pierced == 0 else 9.0
	# Head and body hits kill. A limb leaves them reeling and open to a finisher; a second one kills.
	if part in ["head", "chest"] or g.limb != "" or g.reel > 0.0:
		_kill(g, "head" if part == "head" else "shot", b.dir, part, at, power)
		return
	g.limb = part
	events.append({"t": "wound", "pos": g.pos, "id": g.id, "part": part, "dir": b.dir, "at": at})
	_reel(g, part, b.dir, 2.6 * b.stop, 1.8)
	if part == "arm":
		_disarm(g, b.dir)
	noise(g.pos, 4.5, "shout")

func _update_coins(dt: float) -> void:
	for c in coins:
		c.t += dt
		if c.t >= c.len:
			events.append({"t": "coin", "pos": c.to})
			noise(c.to, 8.0, "coin")
	coins = coins.filter(func(c: Dictionary) -> bool: return c.t < c.len)


func _update_doors(dt: float) -> void:
	for d in level.doors:
		if not d.hinged:
			continue
		var near := player.pos.distance_squared_to(d.pos) < 1.45
		var who := player.pos
		if not near:
			for g in guards:
				if g.pos.distance_squared_to(d.pos) < 1.45:
					near = true
					who = g.pos
					break
		if near:
			if d.open <= 0.0:
				var off: Vector2 = d.pos - who
				d.side = signf(off.y if d.axis == 0 else off.x)
				events.append({"t": "door", "pos": d.pos})
			d.hold = 0.7
		d.hold -= dt
		d.open = move_toward(d.open, 1.0 if d.hold > 0.0 else 0.0, dt * (5.5 if d.hold > 0.0 else 3.0))


func _update_radio(dt: float) -> void:
	radio_cd -= dt
	var fighting := false
	for g in guards:
		if g.alive and not g.held and g.state == COMBAT and g.lost < 2.0 and g.stun <= 0.0 and g.reel <= 0.0:
			fighting = true
	radio = clampf(radio + (dt / 3.6 if fighting and radio_cd <= 0.0 else -dt), 0.0, 1.0)
	if radio >= 1.0:
		radio = 0.0
		radio_cd = 14.0
		var caller := -1
		for g in guards:
			if g.alive and not g.held and g.state == COMBAT and g.type != "target":
				caller = g.id
		events.append({"t": "radio", "id": caller})
		for g in guards:
			if g.alive and not g.held and g.type != "target" and g.state != COMBAT:
				_investigate(g, player.pos, true)


# ------------------------------------------------------------------ guard AI

func noise(at: Vector2, radius: float, kind: String) -> void:
	events.append({"t": "noise", "pos": at, "r": radius, "kind": kind})
	for g in guards:
		if not g.alive or g.held or g.state == COMBAT or g.state == FLEE:
			continue
		var d := g.pos.distance_to(at)
		if d > radius or (d > radius * 0.6 and not level.los(g.pos, at, Level.SEE_OVER)):
			continue
		if kind == "step":
			g.detect = maxf(g.detect, 0.3)
			if g.state == PATROL:
				_suspect(g, at)
		elif g.type == "target" and kind != "coin":
			_flee(g)
		elif kind == "coin":
			_suspect(g, at)
			g.wait = 0.5
		else:
			_investigate(g, at, true)


func _suspect(g: Guard, at: Vector2) -> void:
	if g.state == PATROL:
		events.append({"t": "huh", "pos": g.pos, "id": g.id})
	g.state = SUSPECT
	g.poi = at
	g.wait = 1.0


func _investigate(g: Guard, at: Vector2, hurry: bool) -> void:
	g.state = INVESTIGATE
	g.poi = at + Vector2(rng.randf_range(-0.8, 0.8), rng.randf_range(-0.8, 0.8))
	g.hurry = hurry
	g.wary = true
	g.goal = Vector2.INF


func _flee(g: Guard) -> void:
	g.state = FLEE
	g.wait = 14.0
	var best := g.pos
	var bd := -1.0
	for i in 10:
		var a: Dictionary = level.areas[rng.randi_range(0, level.areas.size() - 1)]
		var q := level.random_point(a.id)
		var d := q.distance_to(player.pos) - q.distance_to(g.pos) * 0.4
		if d > bd:
			bd = d
			best = q
	g.poi = best


func _enter_combat(g: Guard, seen: bool) -> void:
	if g.type == "target":
		if g.state != FLEE:
			events.append({"t": "alert", "pos": g.pos, "id": g.id})
			_flee(g)
			noise(g.pos, 9.0, "shout")
		return
	if g.state == COMBAT:
		return
	g.state = COMBAT
	g.detect = 1.0
	g.poi = player.pos
	g.react = g.t.react
	g.lost = 0.0
	g.wary = true
	events.append({"t": "alert", "pos": g.pos, "id": g.id})
	if seen and spot_cd <= 0.0:
		stats.spotted += 1
		events.append({"t": "reflex", "pos": g.pos, "id": g.id})
	spot_cd = 5.0
	for o in guards:
		if o != g and o.alive and not o.held and o.state != COMBAT and o.pos.distance_to(g.pos) < 9.0:
			if o.type == "target":
				_flee(o)
			else:
				_investigate(o, player.pos, true)


## How clearly the guard sees the player this instant (0 = not at all).
func sight(g: Guard) -> float:
	var p := player
	if not p.alive:
		return 0.0
	var d := p.pos - g.pos
	var dd := d.length()
	var combat := g.state == COMBAT
	var reach: float = g.t.sight * (1.3 if combat else lerpf(0.5, 1.0, p.light))
	if dd > reach:
		return 0.0
	var off := absf(angle_difference(g.ang, d.angle()))
	if off > g.t.fov * (0.8 if combat else 0.5):
		return 0.0
	var mask := Level.SEE_OVER
	if p.crouch and dd > 1.6:
		mask = Level.SEE_CROUCHED
	if not level.los(g.pos, p.pos, mask) and not (p.peek.length() > 0.2 and level.los(g.pos, p.eye(), Level.SEE_OVER)):
		return 0.0
	if combat:
		return 1.0
	var k := (1.0 - 0.78 * dd / reach) * lerpf(0.4, 1.0, p.light)
	if p.crouch:
		k *= 0.65
	if off > g.t.fov * 0.3:
		k *= 0.6
	if dd < 2.4:
		k *= 2.2
	return maxf(k, 0.06)


func _update_guard(g: Guard, dt: float) -> void:
	g.repath -= dt
	g.fire_cd -= dt
	if g.fall.length() > 0.05:
		g.pos = level.move_circle(g.pos, g.fall * dt, 0.28)
		g.fall *= exp(-6.0 * dt)
	if g.reel > 0.0:
		g.reel -= dt
		g.sees = false
		g.vel = Vector2.ZERO
		if g.reel <= 0.0:
			g.react = 0.35
			g.fresh = true
			events.append({"t": "recover", "pos": g.pos, "id": g.id})
		return
	if g.stun > 0.0:
		g.stun -= dt
		g.vel = Vector2.ZERO
		return
	if not g.armed and g.type != "target" and g.state != PATROL:
		if _rearm(g, dt):
			return
	var k := sight(g)
	g.sees = k > 0.0
	if g.sees and g.state != COMBAT:
		var rate: float = k * 2.1 * g.t.sharp * (1.35 if g.wary else 1.0) * pow(0.8, perk("shadow"))
		g.detect = minf(1.0, g.detect + rate * dt)
		if g.detect >= 1.0:
			_enter_combat(g, true)
		elif g.state == PATROL and g.detect > 0.35:
			_suspect(g, player.pos)
	elif g.state != COMBAT:
		g.detect = maxf(0.0, g.detect - dt * 0.3)
	if g.state != COMBAT and g.state != FLEE:
		_look_for_bodies(g, dt)
	var speed_before := g.vel
	g.vel = Vector2.ZERO
	match g.state:
		PATROL: _patrol(g, dt)
		SUSPECT:
			if g.sees:
				g.poi = player.pos
			_face(g, (g.poi - g.pos).angle(), 5.0, dt)
			g.wait -= dt
			if g.wait <= 0.0:
				_investigate(g, g.poi, false)
		INVESTIGATE:
			if g.sees:
				g.poi = player.pos
			if _go(g, g.poi, g.t.run if g.hurry else g.t.walk * 1.35, dt):
				g.state = SEARCH
				g.looks = 4 if g.hurry else 2
				g.wait = 1.6
				g.look = g.ang
				g.poi = g.pos
		SEARCH:
			if g.pos.distance_to(g.poi) > 0.6 and g.wait > 0.0:
				if _go(g, g.poi, g.t.walk * 1.4, dt):
					g.poi = g.pos
					g.look = g.ang
			else:
				g.wait -= dt
				_face(g, g.look + sin(g.wait * 2.6) * 1.5, 4.0, dt)
				if g.wait <= 0.0:
					g.looks -= 1
					g.wait = 1.8
					if g.looks <= 0:
						g.state = PATROL
						g.goal = Vector2.INF
						events.append({"t": "calm", "pos": g.pos, "id": g.id})
					else:
						g.poi = _point_near(g.pos, 7.0)
		COMBAT: _combat(g, dt)
		FLEE:
			g.wait -= dt
			if _go(g, g.poi, g.t.run, dt):
				_face(g, (player.pos - g.pos).angle(), 3.0, dt)
			if g.wait <= 0.0:
				g.state = PATROL
	g.vel = speed_before.lerp(g.vel, 1.0 - exp(-12.0 * dt))
	if g.vel.length() > 0.05:
		g.pos = level.move_circle(g.pos, g.vel * dt, 0.28)
		g.step += g.vel.length() * dt
		if g.step > 1.4:
			g.step = 0.0
			events.append({"t": "guard_step", "pos": g.pos, "heavy": g.type == "heavy"})


## Somebody who lost their gun runs for the nearest one on the floor, or away if there is none.
func _rearm(g: Guard, dt: float) -> bool:
	var best: Item = null
	var bd := 9.0
	for it in items:
		if not it.thrown and it.arm.kind != "bat" and it.pos.distance_to(g.pos) < bd:
			bd = it.pos.distance_to(g.pos)
			best = it
	if best == null:
		if g.state != FLEE:
			_flee(g)
		return false
	g.vel = Vector2.ZERO
	if g.pos.distance_to(best.pos) < 0.55 or _go(g, best.pos, g.t.run, dt):
		if best.t < 1.0:
			return true
		items.erase(best)
		g.state = COMBAT
		g.lost = 0.0
		g.armed = true
		g.react = 0.4
		events.append({"t": "rearm", "pos": g.pos, "id": g.id, "item": best.id})
	else:
		g.pos = level.move_circle(g.pos, g.vel * dt, 0.28)
	return true


func _patrol(g: Guard, dt: float) -> void:
	if g.leader:
		if g.leader.alive:
			var back := g.leader.pos - Vector2.from_angle(g.leader.ang + 0.5 * g.strafe) * 1.5
			if g.pos.distance_to(back) > 1.0:
				_go(g, back, g.t.walk * 1.15, dt)
			else:
				g.look += dt * 0.7
				_face(g, g.leader.ang + sin(g.look) * 1.3, 2.5, dt)
			return
		g.leader = null
		_give_route(g, [level.boss_area, level.area_of(g.pos) if level.area_of(g.pos) >= 0 else level.boss_area])
	if g.wait > 0.0:
		g.wait -= dt
		_face(g, g.look + sin(g.wait * 1.3) * 1.1, 2.2, dt)
		return
	if g.route.is_empty() or _go(g, g.route[g.ri], g.t.walk, dt):
		g.ri = (g.ri + 1) % maxi(1, g.route.size())
		g.wait = rng.randf_range(1.5, 4.5)
		g.look = _open_direction(g.pos)


## Guards look toward open space instead of staring at a wall.
func _open_direction(p: Vector2) -> float:
	var best := 0.0
	var bd := -1.0
	for i in 8:
		var a := rng.randf() * TAU
		var d := level.cast(p, Vector2.from_angle(a), 10.0, Level.SEE_OVER)
		if d > bd:
			bd = d
			best = a
	return best


func _combat(g: Guard, dt: float) -> void:
	if g.sees:
		g.poi = player.pos
		g.lost = 0.0
		if player.lock > 0.0:
			g.react = maxf(g.react, 0.45)      # no clean shot while you have hold of somebody
		g.react -= dt
		var d := player.pos - g.pos
		_face(g, d.angle(), 8.0, dt)
		if g.react <= 0.0 and g.fire_cd <= 0.0 and absf(angle_difference(g.ang, d.angle())) < 0.2:
			_guard_fire(g, d, 1.0 + maxf(0.0, d.length() - 5.0) * 0.05)
			if rng.randf() < 0.3:
				g.strafe = -g.strafe
		var side := Vector2(-d.y, d.x).normalized() * g.strafe * 1.3
		var want: Vector2 = d.normalized() * (g.t.run * 0.75 if d.length() > 7.5 else -1.0 if d.length() < 3.0 else 0.0)
		g.vel = side + want
		return
	g.lost += dt
	# You ducked behind something thin: they shoot through it.
	if g.lost > 0.25 and g.lost < 1.6 and g.fire_cd <= 0.0 and g.react <= 0.0:
		var d := g.poi - g.pos
		if d.length() > 1.5 and d.length() < 9.0 and level.cast(g.pos, d.normalized(), d.length(), Level.HARD, false) >= d.length() - 0.3:
			_face(g, d.angle(), 9.0, dt)
			_guard_fire(g, d, 1.7)
			return
	if g.lost > 9.0 or _go(g, g.poi, g.t.run, dt):
		g.state = SEARCH
		events.append({"t": "lost", "pos": g.pos, "id": g.id})
		g.looks = 5
		g.wait = 1.4
		g.look = g.ang
		g.poi = g.pos
		g.detect = 0.6
		g.fresh = true


func _guard_fire(g: Guard, d: Vector2, wild: float) -> void:
	g.burst += 1
	if g.burst >= g.t.burst:
		g.burst = 0
		g.fire_cd = g.t.cd * rng.randf_range(0.85, 1.3)
	else:
		g.fire_cd = 0.09
	var spread: float = g.t.spread * wild * (2.2 if g.fresh else 1.0)
	g.fresh = false
	for i in (4 if g.type == "heavy" else 1):
		_shoot(g.pos, Vector2.from_angle(d.angle() + rng.randf_range(-spread, spread)), 21.0, true)
	events.append({"t": "shot", "pos": g.pos + Vector2.from_angle(g.ang) * 0.6, "ang": g.ang, "foe": true, "kind": g.type, "id": g.id})
	noise(g.pos, 15.0, "gun")


func _look_for_bodies(g: Guard, dt: float) -> void:
	g.body_check -= dt
	if g.body_check > 0.0:
		return
	g.body_check = 0.2
	for b in guards:
		if b.alive or b.found or b.gone:
			continue
		var d := b.pos - g.pos
		if d.length() > 9.0 or absf(angle_difference(g.ang, d.angle())) > g.t.fov * 0.5:
			continue
		if d.length() > 3.5 + 6.0 * level.light_at(b.pos) or not level.los(g.pos, b.pos, Level.SEE_CROUCHED):
			continue
		b.found = true
		stats.bodies += 1
		var also := -1
		for o in guards:
			if o != g and o.alive and not o.held and o.pos.distance_to(g.pos) < 12.0 and (also < 0 or o.pos.distance_to(g.pos) < guards[also].pos.distance_to(g.pos)):
				also = o.id
		events.append({"t": "body", "pos": b.pos, "id": g.id, "body": b.id, "also": also})
		if g.type == "target":
			_flee(g)
		else:
			_investigate(g, b.pos, true)
		for o in guards:
			if o != g and o.alive and not o.held and o.type != "target" and o.state != COMBAT and o.pos.distance_to(g.pos) < 9.0:
				_investigate(o, b.pos, true)
		return


func _point_near(p: Vector2, r: float) -> Vector2:
	for i in 12:
		var q := p + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(2.0, r)
		q = q.clamp(Vector2.ONE, Vector2(level.W, level.H) * Level.CELL - Vector2.ONE)
		var c := level.cell_of(q)
		var i2 := c.y * level.W + c.x
		if level.nav[i2] and level.reach[i2] >= 0:
			return level.center(c)
	return p


func _face(g: Guard, a: float, rate: float, dt: float) -> void:
	g.ang += clampf(angle_difference(g.ang, a), -rate * dt, rate * dt)


func _go(g: Guard, to: Vector2, speed: float, dt: float) -> bool:
	if g.pos.distance_to(to) < 0.4:
		return true
	if g.goal.distance_to(to) > 0.7 and g.repath <= 0.0:
		g.goal = to
		g.repath = 0.35
		g.path = level.find_path(g.pos, to)
		g.pi = 0
	while g.pi < g.path.size() and g.pos.distance_to(g.path[g.pi]) < 0.3:
		g.pi += 1
	if g.pi >= g.path.size():
		if g.goal.distance_to(to) <= 0.7:
			g.goal = Vector2.INF
			return true
		return false
	var d := g.path[g.pi] - g.pos
	_face(g, d.angle(), 7.0, dt)
	var align := clampf(1.3 - absf(angle_difference(g.ang, d.angle())), 0.15, 1.0)
	g.vel = d.normalized() * speed * align * (0.55 if g.limb == "leg" else 1.0)
	return false


func _separate() -> void:
	for i in guards.size():
		var a := guards[i]
		if not a.alive or a.held:
			continue
		for j in range(i + 1, guards.size()):
			var b := guards[j]
			if not b.alive or b.held:
				continue
			var d := a.pos - b.pos
			var l := d.length()
			if l < 0.62 and l > 0.001:
				var s := d / l * (0.62 - l) * 0.5
				a.pos = level.move_circle(a.pos, s, 0.28)
				b.pos = level.move_circle(b.pos, -s, 0.28)
