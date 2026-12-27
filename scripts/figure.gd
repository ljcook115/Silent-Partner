class_name Figure
extends Node3D
## A sculpted, skinned character. Living bodies are posed by foot planting, inverse kinematics and
## springs; dead ones hand their joints to a Ragdoll. The node only translates: every bone is posed
## directly in world axes relative to the node.

enum { HIPS, SPINE, CHEST, NECK, HEAD, R_ARM, R_FORE, R_HAND, L_ARM, L_FORE, L_HAND, R_THIGH, R_SHIN, R_FOOT, L_THIGH, L_SHIN, L_FOOT,
	R_TWIST, L_TWIST, R_TOE, L_TOE, R_CLAV, L_CLAV, TIE, TAIL = 29, R_GRIP = 41, L_GRIP, HALF = 43, FING = 51, BONES = 81 }
const UP := Vector3.UP
## Which model each kind of character uses. Guards of the same kind get different people.
const CAST := {"guard": ["guard_a", "guard_d", "guard_b", "guard_c", "guard_e"], "heavy": ["heavy"], "elite": ["elite_a", "elite_b"], "target": ["target_a", "target_b"]}
static var partner := "player_suit"        # the look chosen on the title screen

# How each weapon is held: reach, height and side offset from the chest, and how far ahead the support hand
# goes on a long gun. rake: how far the grip leans back. off: moves a pistol's support hand. tip: the muzzle.
# post: an upright grip for the support hand, that far ahead. well: where a long gun is loaded.
const HOLD := {
	"beretta": {"reach": 0.44, "up": 0.13, "side": 0.015, "support": 0.0, "rake": 0.30, "off": Vector3.ZERO, "tip": 0.344},
	"1911": {"reach": 0.44, "up": 0.13, "side": 0.015, "support": 0.0, "rake": 0.29, "off": Vector3.ZERO, "tip": 0.345},
	"tec9": {"reach": 0.38, "up": 0.11, "side": 0.03, "support": 0.0, "rake": 0.22, "off": Vector3(0.084, 0.004, 0.016), "tip": 0.384},
	"guard": {"reach": 0.44, "up": 0.13, "side": 0.015, "support": 0.0, "rake": 0.30, "off": Vector3.ZERO, "tip": 0.18},
	"elite": {"reach": 0.33, "up": 0.10, "side": 0.09, "support": 0.20, "rake": 0.30, "tip": 0.33, "well": Vector3(0.12, -0.10, 0)},
	"mp5": {"reach": 0.33, "up": 0.10, "side": 0.09, "support": 0.25, "rake": 0.30, "tip": 0.40, "well": Vector3(0.12, -0.10, 0)},
	"uzi": {"reach": 0.36, "up": 0.10, "side": 0.08, "support": 0.15, "rake": 0.06, "tip": 0.25, "well": Vector3(0.0, -0.15, 0)},
	"p90": {"reach": 0.34, "up": 0.09, "side": 0.09, "support": 0.11, "rake": 0.20, "tip": 0.22, "post": 0.108, "well": Vector3(-0.02, 0.11, 0)},
	"m4": {"reach": 0.33, "up": 0.10, "side": 0.09, "support": 0.25, "rake": 0.34, "tip": 0.48, "post": 0.180, "well": Vector3(0.07, -0.11, 0)},
	"ak": {"reach": 0.32, "up": 0.10, "side": 0.09, "support": 0.27, "rake": 0.36, "tip": 0.47, "well": Vector3(0.13, -0.10, 0)},
	"aug": {"reach": 0.35, "up": 0.09, "side": 0.10, "support": 0.20, "rake": 0.30, "tip": 0.43, "post": 0.196, "well": Vector3(-0.19, -0.11, 0)},
	"heavy": {"reach": 0.30, "up": 0.10, "side": 0.10, "support": 0.33, "rake": 0.0, "tip": 0.62, "well": Vector3(0.05, 0.01, 0)},
	"sawn": {"reach": 0.40, "up": 0.09, "side": 0.06, "support": 0.20, "rake": 0.42, "tip": 0.34, "well": Vector3(0.05, 0.07, 0)},
	"spas": {"reach": 0.35, "up": 0.09, "side": 0.10, "support": 0.27, "rake": 0.28, "tip": 0.56, "well": Vector3(0.06, 0.01, 0)},
	"striker": {"reach": 0.36, "up": 0.09, "side": 0.10, "support": 0.24, "rake": 0.28, "tip": 0.43, "post": 0.232, "well": Vector3(0.09, -0.02, 0)},
	"bat": {"reach": 0.20, "up": 0.0, "side": 0.2, "support": 0.0, "rake": 0.0, "tip": 0.70, "off": Vector3.ZERO, "club": true},
}
## How far round a roll has turned: a quick dive on to the shoulder, over the back, and up.
const OVER := [[0.0, 0.0], [0.16, 1.05], [0.32, 2.55], [0.52, 4.35], [0.68, 5.80], [0.80, 6.72], [0.90, 6.62], [1.0, TAU]]
# How far the thighs come up to the chest and the knees fold through it.
const FLEX := [[0.0, 0.35], [0.18, 1.45], [0.34, 2.25], [0.54, 2.35], [0.70, 2.10], [0.82, 1.80], [0.92, 1.05], [1.0, 0.35]]
const FOLD := [[0.0, 0.55], [0.18, 1.35], [0.34, 2.35], [0.54, 2.50], [0.70, 2.45], [0.82, 2.25], [0.92, 1.40], [1.0, 0.55]]
## Finger poses. The first twelve numbers are how far each joint curls in degrees, index to little finger. The rest
## are the directions of the thumb's three bones: along the fingers, toward the palm, toward the index side.
## "pistol" is how the hands are modelled. The others are measured from a straight hand.
const FISTS := {
	"pistol": [38, 62, 38, 56, 78, 42, 62, 80, 44, 66, 78, 44],
	"bat": [58, 84, 46, 64, 86, 48, 68, 86, 50, 72, 84, 50, 0.62, 0.62, 0.48, 0.42, 0.90, 0.10, 0.10, 0.98, -0.16],
	"fist": [70, 98, 56, 72, 100, 58, 74, 100, 58, 76, 98, 58, 0.72, 0.55, 0.42, 0.66, 0.74, -0.12, 0.30, 0.80, -0.52],
	"loose": [14, 22, 12, 20, 28, 15, 25, 32, 18, 30, 34, 20, 0.80, 0.30, 0.52, 0.92, 0.22, 0.32, 0.96, 0.16, 0.22],
	"cup": [16, 26, 16, 18, 28, 18, 22, 30, 18, 26, 32, 20, 0.52, 0.34, 0.78, 0.66, 0.42, 0.62, 0.72, 0.52, 0.46],
	"claw": [30, 58, 34, 34, 60, 36, 36, 62, 36, 40, 62, 38, 0.60, 0.50, 0.62, 0.62, 0.72, 0.30, 0.50, 0.84, 0.10],
	"barrel": [40, 58, 34, 44, 62, 36, 48, 62, 36, 52, 62, 36, 0.55, 0.55, 0.62, 0.40, 0.86, 0.30, 0.20, 0.96, 0.05],
}
## Where each attachment sits on each gun, and how far it is turned with the grip.
const MOUNT := {
	"beretta": {"sight": [Vector3(0.012, 0.0755, 0), 0.0], "laser": [Vector3(0.120, 0.0350, 0), 0.0], "mag": [Vector3(-0.0035, -0.0630, 0), -0.08], "well": [Vector3(-0.0030, -0.0555, 0), 0.0], "barrel": [Vector3(0.222, 0.066, 0), 0.0], "trigger": [Vector3(0.0545, 0.0190, 0), 0.0]},
	"1911": {"sight": [Vector3(0.010, 0.0785, 0), 0.0], "laser": [Vector3(0.088, 0.0350, 0), 0.0], "mag": [Vector3(-0.027, -0.0625, 0), -0.29], "well": [Vector3(-0.0235, -0.0520, 0), -0.29], "barrel": [Vector3(0.205, 0.0665, 0), 0.0], "trigger": [Vector3(0.0350, 0.0205, 0), 0.0]},
	"tec9": {"sight": [Vector3(-0.030, 0.0825, 0), 0.0], "laser": [Vector3(0.152, 0.0490, 0), 0.0], "mag": [Vector3(0.1050, -0.1600, 0), 0.05], "well": [Vector3(0.0960, -0.0080, 0), 0.0], "barrel": [Vector3(0.248, 0.066, 0), 0.0], "trigger": [Vector3(0.0465, 0.0190, 0), 0.0]},
	"bat": {"nails": [Vector3.ZERO, 0.0]},
}


## Damped spring toward a moving target, for weight and follow-through.
class Spring:
	var x := Vector3.ZERO
	var v := Vector3.ZERO
	var k := 180.0
	var c := 20.0
	func _init(stiff := 180.0, damping := 20.0) -> void:
		k = stiff
		c = damping
	func go(to: Vector3, dt: float) -> Vector3:
		var n := maxi(1, ceili(dt / 0.008))
		var h := dt / n
		for i in n:
			v += ((to - x) * k - v * c) * h
			x += v * h
		return x


var kind := "player"
var model := ""
var hair: Hair
var scalp: MeshInstance3D                # the solid layer under a haircut that comes separately
var l_upper := 0.27
var l_fore := 0.27
var l_thigh := 0.445
var l_shin := 0.47
var ankle_h := 0.08
var hip_h := 1.0
var has_tie := false
var tie_p: Array[Vector3] = []            # hanging cloth, in world space
var tie_o: Array[Vector3] = []
var tail_p: Array[Vector3] = []
var tail_o: Array[Vector3] = []
var cloth_bank := 0.0
var wind := Vector3.ZERO
var skel := Skeleton3D.new()
var body := MeshInstance3D.new()
var gun: MeshInstance3D
var hold: Dictionary
var long_gun := false
var joints: PackedVector3Array
var pos: Array[Vector3] = []
var rot: Array[Basis] = []
var doll: Ragdoll
var gun_at := Transform3D.IDENTITY

var facing := 0.0
var phase := 0.0
var time := 0.0
var quick := 1.0                         # how much faster the arms and the aim move than the rest, in slow motion
var hip_yaw := 0.0
var last_vel := Vector3.ZERO
var feet: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var foot_yaw := [0.0, 0.0]
var lift_from: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var lift_at := [0.0, 0.0]                # how far into its swing each foot already was when it left the floor
var swinging := [false, false]
var idle_step := [0.0, 0.0]
var foot_h := [0.0, 0.0]
var foot_pitch := [0.0, 0.0]
var fresh := true
var ready_amt := 0.0
var ads := 0.0
var low := 0.0
var hips_y := 0.93
var lean := Spring.new(70.0, 13.0)
var jolt := Spring.new(150.0, 14.0)      # flinches and recoil through the torso
var gun_lag := Spring.new(320.0, 26.0)
var kick := Spring.new(420.0, 24.0)
var head_yaw := 0.0

# Set by the game each frame
var crouch := false
var want_ready := 0.0
var want_ads := 0.0
var roll := 0.0
var roll_dir := Vector2.RIGHT
var reload := 0.0                        # 0..1 progress, 0 = not reloading
var held := false
var cower := false
var dragging := false
var vault := 0.0                         # 0..1 progress over a desk, 0 = not vaulting
var brace := Vector3.ZERO                # toward the wall the character is pressed against
var peek := Vector3.ZERO                 # lean out of cover, in metres
var brace_now := Vector3.ZERO
var tuck := 0.0                          # 1 = a wall is right in front, so the gun comes up to high ready
var tuck_now := 0.0
var move := ""                           # a strike, finisher or swing from moves.gd
var move_k := 0.0                        # 0 to 1 through it
var reel_kind := ""                      # leg, arm, daze or down
var reel := 0.0                          # 1 while reeling, eased in and out
var reel_want := 0.0
var disarmed := false
var carry := {}                          # being thrown: {move, k, by, dir}
var now := {}                            # this frame's tracks
var turned := 0.0                        # how far the move under way has turned them
var weapon := ""
var stowed: MeshInstance3D               # the second weapon, on the hip or across the back
var stowed_kind := ""
var holes: Array[MeshInstance3D] = []    # bullet holes, see wounds.gd
var mask: MeshInstance3D

# Contact between the arms and the body
var torso: Torso
var swivel := [0.0, 0.0]                 # how far each elbow has swung out to clear the body, right then left
# Fingers: the pose each hand is in, the one it wants, and every finger bone relative to the hand
var grasp := ["pistol", "pistol"]
var bend: Array[PackedFloat32Array] = [PackedFloat32Array(), PackedFloat32Array()]
var digits: Array[Array] = [[], []]
var fist: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]      # from the wrist to the middle of whatever it holds
var foe: Figure                          # whoever this character has hold of, or is held by
# A roll under way: knees, ankles and shins, and how far the ball has taken over from standing
var tuck_k: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var tuck_a: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var tuck_f: Array[Vector3] = [Vector3.DOWN, Vector3.DOWN]
var tuck_w := 0.0
var snapped := 0.0                       # a broken neck stays turned
var press: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]     # what is still inside after that
var nudge: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]     # how far each free hand is held off, in chest space
var gun_nudge := Vector3.ZERO            # the same for the gun and the hands on it

func _init(k := "player", seed_value := 0) -> void:
	kind = k
	model = partner if k == "player" else CAST[k][seed_value % CAST[k].size()]
	var d := Models.fetch(model)
	joints = d.joints
	torso = Torso.of(model, d)
	for i in joints.size():
		skel.add_bone("b%d" % i)
		skel.set_bone_rest(i, Transform3D(Basis(), joints[i]))
		pos.append(joints[i])
		rot.append(Basis())
	add_child(skel)
	body.mesh = d.mesh
	skel.add_child(body)
	body.skin = skel.create_skin_from_rest_transforms()
	body.skeleton = NodePath("..")
	body.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	body.custom_aabb = AABB(Vector3(-1.6, -0.4, -1.6), Vector3(3.2, 2.8, 3.2))
	var mats := Wardrobe.dress(model, d)
	for i in d.slots.size():
		body.set_surface_override_material(i, mats[i])
	if Props.worn(model):
		var extra := MeshInstance3D.new()       # flowers, badges, keys: see tools/blender/trinkets.py
		extra.mesh = Props.worn(model)
		skel.add_child(extra)
		extra.skin = body.skin
		extra.skeleton = NodePath("..")
		extra.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		extra.custom_aabb = body.custom_aabb
	_hands()
	has_tie = Wardrobe.LOOKS[model].get("tie", false)
	_barber(d)
	if PartnerBody.has(model):
		PartnerBody.dress(self)
	l_upper = joints[R_ARM].distance_to(joints[R_FORE])
	l_fore = joints[R_FORE].distance_to(joints[R_HAND])
	l_thigh = joints[R_THIGH].distance_to(joints[R_SHIN])
	l_shin = joints[R_SHIN].distance_to(joints[R_FOOT])
	ankle_h = joints[R_FOOT].y
	hip_h = joints[HIPS].y
	hips_y = hip_h
	for i in 7:
		tie_p.append(Vector3.ZERO)
		tie_o.append(Vector3.ZERO)
	for i in 12:
		tail_p.append(Vector3.ZERO)
		tail_o.append(Vector3.ZERO)
	wield(Wardrobe.gun(model) if k == "player" else k)
	if Wardrobe.LOOKS[model].has("mask"):
		mask = Models.gun(Wardrobe.mask().key, "mask_", Wardrobe.hide())
		mask.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		add_child(mask)
		if hair is StripHair:
			PartnerBody.under_fur(self)
	phase = fposmod(seed_value * 0.37, 1.0)


## Put a weapon in this character's hands, with whatever is fitted to it. An empty name means bare hands.
func wield(w: String, perks := {}, near := true) -> void:
	weapon = w
	if gun:
		gun.queue_free()
		gun = null
	hold = HOLD.get(w, HOLD.guard)
	long_gun = hold.support > 0.0
	if not HOLD.has(w):
		return
	gun = assemble(w, perks)
	add_child(gun)
	if not near:
		close_up(false)


## A weapon with everything fitted to it.
static func assemble(w: String, perks: Dictionary) -> MeshInstance3D:
	var g := Models.gun(w)
	g.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	for key: String in MOUNT.get(w, {}):
		if perks.get(key, 0) > 0:
			var n := Models.gun(key, "att_")
			var at: Array = MOUNT[w][key]
			n.position = at[0]
			n.rotation.z = at[1]
			if key == "barrel" and w == "tec9":
				n.scale = Vector3(1, 1.25, 1.25)
			n.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			n.name = key
			g.add_child(n)
	if perks.get("sub", 0) > 0 and HOLD[w].has("tip") and w != "bat":
		var n := MeshInstance3D.new()
		var m := CylinderMesh.new()
		var r: float = {"beretta": 0.0155, "1911": 0.0175, "tec9": 0.0190}.get(w, 0.016)
		m.top_radius = r
		m.bottom_radius = r
		m.height = 0.045 * perks.sub
		n.mesh = m
		n.material_override = Models.plain(Color("1a1b1f"), 0.5, 0.5)
		n.rotation.z = PI * 0.5
		n.position = Vector3(HOLD[w].tip + m.height * 0.5, 0.066, 0)
		g.add_child(n)
	return g


## Hang the second weapon on the hip, or across the back if it is long.
func stow(w: String) -> void:
	if w == stowed_kind:
		return
	stowed_kind = w
	if stowed:
		stowed.queue_free()
		stowed = null
	if HOLD.has(w):
		stowed = Models.gun(w)
		stowed.mesh = Models.far("gun_" + w)
		stowed.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		add_child(stowed)


## Puts the chosen haircut on. Styles come with their own base layer, which moves with the head like the skin does.
func _barber(d: Dictionary) -> void:
	var l := Wardrobe.haircut(model)
	var under := []
	if Haircuts.styled(model):
		hair = Haircuts.hair(model)
		under = Haircuts.scalp(model, hair)
	else:
		hair = Hair.new(model, l)
		if l.get("style", "") != "":
			under = [Models.fetch("%s@%s" % [model, l.style]).mesh, Wardrobe.cap(l)]
	add_child(hair)
	if under.is_empty():
		return
	scalp = MeshInstance3D.new()
	scalp.mesh = under[0]
	scalp.material_override = under[1]
	skel.add_child(scalp)
	scalp.skin = body.skin
	scalp.skeleton = NodePath("..")
	scalp.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	scalp.custom_aabb = body.custom_aabb


# ------------------------------------------------------------------ fingers

## Works out where this model's hands close, from its own finger joints.
func _hands() -> void:
	for i in 2:
		var s := 1.0 if i == 0 else -1.0
		var u := Vector3(0, -0.70711, s * 0.70711)
		var palm := Vector3(0, -0.70711, -s * 0.70711)
		var at := FING + i * 15
		var knuckles := (joints[at + 3] + joints[at + 6] + joints[at + 9] + joints[at + 12]) * 0.25
		fist[i] = knuckles - joints[R_HAND if i == 0 else L_HAND] + palm * 0.033 - u * 0.017
		for n in 15:
			digits[i].append(Transform3D.IDENTITY)
		bend[i].resize(21)


func _fingers(i: int, dt: float) -> void:
	var hand_ := R_HAND if i == 0 else L_HAND
	var s := 1.0 if i == 0 else -1.0
	var u := Vector3(0, -0.70711, s * 0.70711)
	var palm := Vector3(0, -0.70711, -s * 0.70711)
	var at := FING + i * 15
	var want: Array = FISTS[grasp[i]]
	var k := 1.0 if fresh else 1.0 - exp(-18.0 * dt)
	var b := bend[i]
	var moving := fresh
	for n in 21:
		var to: float
		if n < want.size():
			to = want[n]
		else:
			# The thumb as modelled, lying along the frame of a gun.
			var j := at + mini((n - 12) / 3, 1)
			var d := (joints[j + 1] - joints[j]).normalized()
			to = [d.dot(u), d.dot(palm), d.x][n % 3]
		if absf(to - b[n]) > 0.0005 * (90.0 if n < 12 else 1.0):
			b[n] = lerpf(b[n], to, k)
			moving = true
	if moving:
		bend[i] = b
		for f in 5:
			var r := Basis()
			var p := joints[at + f * 3] - joints[hand_]
			var axis := (Vector3(s, 0, 0) + u * ((f + 1 - 3.2) * -0.05 * s)).normalized()
			for q in 3:
				var j := at + f * 3 + q
				if q > 0:
					p += r * (joints[j] - joints[j - 1])
				if f > 0:
					r = r * Basis(axis, deg_to_rad(b[(f - 1) * 3 + q] - float(FISTS.pistol[(f - 1) * 3 + q])))
				else:
					var n := 12 + q * 3
					var to := (u * b[n] + palm * b[n + 1] + Vector3(b[n + 2], 0, 0)).normalized()
					var rest := (joints[at + mini(q, 1) + 1] - joints[at + mini(q, 1)]).normalized()
					r = Basis(Quaternion(rest, to))
				digits[i][f * 3 + q] = Transform3D(r, p)
	var h := Transform3D(rot[hand_], pos[hand_])
	for n in 15:
		var t: Transform3D = h * (digits[i][n] as Transform3D)
		pos[at + n] = t.origin
		rot[at + n] = t.basis


## Elbows, knees, shoulders and hips: a bone in the joint takes half of the bend.
func _halves() -> void:
	const PAIRS := [[R_ARM, R_FORE], [L_ARM, L_FORE], [R_THIGH, R_SHIN], [L_THIGH, L_SHIN], [R_CLAV, R_ARM], [L_CLAV, L_ARM], [HIPS, R_THIGH], [HIPS, L_THIGH]]
	for i in 8:
		var a := rot[PAIRS[i][0]].get_rotation_quaternion()
		pos[HALF + i] = pos[PAIRS[i][1]]
		rot[HALF + i] = Basis(a.slerp(rot[PAIRS[i][1]].get_rotation_quaternion(), 0.5))


## Where the wrist goes so that the fist closes round `at`. `along` runs out of the thumb side of the fist.
func _round(right: bool, at: Vector3, u: Vector3, along: Vector3) -> Array:
	var b := hand_basis(right, _flat(u, along), along)
	return [at - b * fist[0 if right else 1], b]


## A flat hand laid at a point: `u` is the way the fingers run and `palm` the way the palm faces.
static func _laid(right: bool, u: Vector3, palm: Vector3) -> Basis:
	palm = (palm - u * palm.dot(u)).normalized()
	return hand_basis(right, u, u.cross(palm) if right else palm.cross(u))

# ------------------------------------------------------------------- maths

static func frame(fwd: Vector3, up: Vector3) -> Basis:
	var z := fwd.cross(up).normalized()
	return Basis(fwd, z.cross(fwd).normalized(), z)


## Rotation that carries a limb from its rest direction to `dir`, bending toward `pole`.
static func limb(dir: Vector3, pole: Vector3, rest_dir: Vector3, rest_pole: Vector3) -> Basis:
	return frame(dir, pole) * frame(rest_dir, rest_pole).transposed()


static func elbow(a: Vector3, b: Vector3, l1: float, l2: float, pole: Vector3) -> Vector3:
	var d := b - a
	var l := clampf(d.length(), absf(l1 - l2) + 0.01, (l1 + l2) * 0.998)
	d = d.normalized()
	var along := (l1 * l1 - l2 * l2 + l * l) / (2.0 * l)
	var side := (pole - d * pole.dot(d)).normalized()
	return a + d * along + side * sqrt(maxf(0.0, l1 * l1 - along * along))


func _arm(right: bool, hand: Vector3, pole: Vector3, hand_basis: Variant = null) -> void:
	var b := R_ARM if right else L_ARM
	var s := 1.0 if right else -1.0
	var rest_dir := Vector3(0, -0.70711, s * 0.70711)
	# The collarbone follows the arm a little, so a raised arm lifts the shoulder.
	var cl := R_CLAV if right else L_CLAV
	var want := rot[CHEST].transposed() * (hand - pos[b]).normalized()
	var shrug := Quaternion.IDENTITY.slerp(Quaternion(rest_dir, want), 0.16) if rest_dir.dot(want) > -0.95 else Quaternion.IDENTITY
	rot[cl] = rot[CHEST] * Basis(shrug)
	pos[cl] = pos[CHEST] + rot[CHEST] * (joints[cl] - joints[CHEST])
	pos[b] = pos[cl] + rot[cl] * (joints[b] - joints[cl])
	var sh := pos[b]
	var reach := hand - sh
	hand = sh + reach.limit_length((l_upper + l_fore) * 0.995)
	if hand_basis != null:
		rot[b + 2] = hand_basis
	pole = _clear(b, s, sh, hand, pole, hand_basis != null)
	var e := elbow(sh, hand, l_upper, l_fore, pole)
	var out := (e - (sh + hand) * 0.5)
	if out.length() < 0.01:
		out = pole
	rot[b] = limb((e - sh).normalized(), out, rest_dir, Vector3(-1, 0, 0))
	pos[b + 1] = e
	rot[b + 1] = limb((hand - e).normalized(), out, rest_dir, Vector3(-1, 0, 0))
	pos[b + 2] = hand
	rot[b + 2] = hand_basis if hand_basis != null else rot[b + 1]
	_twist(b)


## Swings the elbow out until the arm clears the body, and notes how much still has to give.
func _clear(b: int, s: float, sh: Vector3, hand: Vector3, pole: Vector3, gripping: bool) -> Vector3:
	var n := 0 if b == R_ARM else 1
	var d := (hand - sh).normalized()
	var flat := (pole - d * pole.dot(d)).normalized()
	var side := rot[CHEST].z * s
	var wide := side - d * side.dot(d) - flat * side.dot(flat)
	if wide.length() < 0.04:
		wide = d.cross(flat) * s
	wide = wide.normalized()
	var before: float = swivel[n]
	var a := maxf(0.0, before - 0.05)
	var best := a
	var least := 9.0
	for i in (12 if fresh else 4):
		var p := flat * cos(a) + wide * sin(a)
		var e := elbow(sh, hand, l_upper, l_fore, p)
		var ring := maxf(0.04, (e - sh - d * (e - sh).dot(d)).length())
		var worst := 0.0
		var turn := 0.0
		var left := Vector3.ZERO
		var left_by := 0.0
		for k in Torso.SPOTS.size():
			var part: int = Torso.SPOTS[k][0]
			var f: float = Torso.SPOTS[k][1]
			var q := sh.lerp(e, f)
			if part == Torso.FORE:
				q = e.lerp(hand, f)
			elif part == Torso.HAND:
				q = hand + (rot[b + 2] * Vector3(0, -0.70711, s * 0.70711) if gripping else (hand - e).normalized()) * Torso.FIST * f
			var deep := torso.depth(self, q, torso.thick[k])
			if deep <= 0.0:
				continue
			worst = maxf(worst, deep)
			var lever := f if part == Torso.UPPER else 1.0 - f if part == Torso.FORE else 0.0
			turn = maxf(turn, deep / (ring * maxf(lever, 0.35)) if lever > 0.0 else 0.0)
			var give := (deep if f > 0.9 else 0.0) if part == Torso.UPPER else deep / maxf(f, 0.4) if part == Torso.FORE else deep
			if give > left_by:
				left_by = give
				left = torso.way * minf(give, 0.12)
		if worst < least - 0.0005:
			least = worst
			best = a
			press[n] = left
		if worst < 0.003 or turn <= 0.0 or a >= 1.75:
			break
		a = minf(1.75, a + clampf(turn, 0.04, 0.6))
	swivel[n] = best if fresh else lerpf(before, best, 0.9 if now.has("hold") else 0.6)
	return flat * cos(swivel[n]) + wide * sin(swivel[n])


## The lower half of the forearm takes part of the hand's roll, as the two bones there really do.
func _twist(b: int) -> void:
	var tw := R_TWIST if b == R_ARM else L_TWIST
	var axis := Vector3(0, -0.70711, 0.70711 if b == R_ARM else -0.70711)
	var q := (rot[b + 1].transposed() * rot[b + 2]).get_rotation_quaternion()
	var ang := 2.0 * atan2(Vector3(q.x, q.y, q.z).dot(axis), q.w)
	pos[tw] = pos[b + 1] + rot[b + 1] * (joints[tw] - joints[b + 1])
	rot[tw] = rot[b + 1] * Basis(axis, wrapf(ang, -PI, PI) * 0.5)
	var g := R_GRIP if b == R_ARM else L_GRIP
	pos[g] = pos[b + 2] + rot[b + 2] * (joints[g] - joints[b + 2])
	rot[g] = rot[b + 2]


## u: along the fingers, f: toward the thumb.
static func hand_basis(right: bool, u: Vector3, f: Vector3) -> Basis:
	var s := 1.0 if right else -1.0
	return frame(u, f) * frame(Vector3(0, -0.70711, s * 0.70711), Vector3(1, 0, 0)).transposed()


func _leg(right: bool, ankle: Vector3, pole: Vector3, foot: Basis) -> void:
	var b := R_THIGH if right else L_THIGH
	var hip := pos[b]
	ankle = hip + (ankle - hip).limit_length((l_thigh + l_shin) * 0.998)
	var k := elbow(hip, ankle, l_thigh, l_shin, pole)
	var out := pole
	rot[b] = limb((k - hip).normalized(), out, Vector3.DOWN, Vector3.RIGHT)
	pos[b + 1] = k
	rot[b + 1] = limb((ankle - k).normalized(), out, Vector3.DOWN, Vector3.RIGHT)
	pos[b + 2] = ankle
	rot[b + 2] = foot
	var toe := R_TOE if right else L_TOE
	pos[toe] = ankle + foot * (joints[toe] - joints[b + 2])
	rot[toe] = foot * Basis(Vector3(0, 0, 1), maxf(0.0, -foot_pitch[0 if right else 1]) * 0.85)


func _push(dt: float) -> void:
	_halves()
	_fingers(0, dt)
	_fingers(1, dt)
	if mask:
		mask.transform = Transform3D(rot[HEAD], pos[HEAD] + rot[HEAD] * Vector3(-0.005, -0.055, 0))
	if stowed:
		if HOLD[stowed_kind].support > 0.0 or HOLD[stowed_kind].has("club"):
			# Slung from the right shoulder down across the back.
			var b := rot[CHEST] * Basis(Vector3(0.10, -0.80, -0.59).normalized(), Vector3(-0.99, -0.12, 0.0).normalized(), Vector3(0.10, -0.80, -0.59).normalized().cross(Vector3(-0.99, -0.12, 0.0).normalized())).orthonormalized()
			stowed.transform = Transform3D(b, pos[CHEST] + rot[CHEST] * Vector3(-0.175, 0.20, 0.10))
		else:
			var b := rot[HIPS] * Basis(Vector3(0, 0, 1), -1.45)
			stowed.transform = Transform3D(b, pos[HIPS] + rot[HIPS] * Vector3(0.03, 0.02, 0.205))
	for i in pos.size():
		skel.set_bone_pose(i, Transform3D(rot[i], pos[i]))


# --------------------------------------------------------------- locomotion

## Strides a second. Quick, short steps rather than lunges, and shorter still when crouched or aiming.
func cadence(speed: float, sideways := 0.0) -> float:
	var step := (0.25 + 0.185 * speed) * (1.0 - 0.20 * low) * (1.0 - 0.22 * sideways) * (1.0 - 0.12 * ready_amt * (1.0 - smoothstep(2.0, 3.4, speed)))
	return maxf(1.0, speed / (2.0 * step))


func _feet(dt: float, vel: Vector3) -> void:
	var speed := vel.length()
	var here := global_position
	var side := Vector3(-sin(hip_yaw), 0, cos(hip_yaw))
	var ahead := Vector3(cos(hip_yaw), 0, sin(hip_yaw))
	var wide := 0.112 + 0.05 * low + (0.03 if ready_amt > 0.5 else 0.0)
	var pace := clampf(speed / 4.4, 0.0, 1.0)
	var freq := cadence(speed, absf(vel.normalized().dot(side)))
	var air := lerpf(0.38, 0.62, pace)
	# How far a planted foot trails in a steady stride, and a little more. Past that it was left behind by a change of
	# direction, so it steps at once instead of stretching.
	var trail := speed * (1.0 - air) / freq * 0.5 + 0.12
	if speed >= 0.3 and not fresh:
		for i in 2:
			var s := 1.0 if i == 0 else -1.0
			var left := feet[i] - (here + side * wide * s)
			left.y = 0.0
			if not swinging[i] and left.length() > trail:
				var other := fposmod(phase + 0.5 * (1 - i), 1.0)
				if not swinging[1 - i] or other / air > 0.8:
					phase = 0.5 if i == 1 else 0.0
				break
	for i in 2:
		var s := 1.0 if i == 0 else -1.0
		var home := here + side * wide * s
		if speed < 0.3:
			home += ahead * (0.10 if i == 1 else -0.09) * maxf(ready_amt, 0.35)
		if fresh or vault > 0.0 or roll > 0.0 or feet[i].distance_to(here) > 1.7:
			feet[i] = home
			foot_yaw[i] = hip_yaw
			swinging[i] = false
			idle_step[i] = 0.0
		if speed >= 0.3:
			idle_step[i] = 0.0
			var ph := fposmod(phase + 0.5 * i, 1.0)
			if ph < air:
				var u := ph / air
				if not swinging[i]:
					swinging[i] = true
					lift_from[i] = feet[i]
					lift_at[i] = minf(u, 0.85)
				var land := home + vel * ((1.0 - u) * air + (1.0 - air) * 0.5) / freq
				var through: float = clampf((u - lift_at[i]) / (1.0 - lift_at[i]), 0.0, 1.0)
				var e := through * through * (3.0 - 2.0 * through)
				feet[i] = lift_from[i].lerp(land, e)
				feet[i].y = here.y
				# Running, the heel kicks up behind before the knee drives through.
				foot_h[i] = sin(PI * pow(u, lerpf(0.8, 0.6, pace))) * lerpf(0.07, 0.40, pace)
				foot_pitch[i] = lerpf(-0.9 * pace - 0.25, 0.42, smoothstep(0.1, 0.9, u))
				foot_yaw[i] = lerp_angle(foot_yaw[i], hip_yaw, 0.3)
			else:
				swinging[i] = false
				# Never further from the body than a leg would let it be.
				var off := feet[i] - home
				off.y = 0.0
				if off.length() > trail + 0.10:
					feet[i] = feet[i].move_toward(home + off.limit_length(trail + 0.10), (speed + 3.5) * dt)
				var v := (ph - air) / (1.0 - air)
				foot_h[i] = 0.0
				# Heel strike, roll flat, push off from the toe.
				foot_pitch[i] = lerpf(0.42, 0.0, minf(1.0, v * 5.0)) - smoothstep(0.62, 1.0, v) * (0.35 + 0.5 * pace)
		else:
			swinging[i] = false
			if idle_step[i] > 0.0:
				idle_step[i] = maxf(0.0, idle_step[i] - dt / 0.24)
				var u: float = 1.0 - idle_step[i]
				feet[i] = lift_from[i].lerp(home, u * u * (3.0 - 2.0 * u))
				foot_h[i] = sin(PI * u) * 0.055
				foot_yaw[i] = lerp_angle(foot_yaw[i], hip_yaw + s * 0.16, u)
			elif idle_step[1 - i] <= 0.0 and (feet[i].distance_to(home) > 0.13 or absf(angle_difference(foot_yaw[i], hip_yaw + s * 0.16)) > 0.5):
				idle_step[i] = 1.0
				lift_from[i] = feet[i]
			else:
				foot_h[i] = move_toward(foot_h[i], 0.0, dt)
			foot_pitch[i] = lerpf(foot_pitch[i], 0.0, 1.0 - exp(-14.0 * dt))
	if speed >= 0.3:
		phase = fposmod(phase + dt * freq, 1.0)


func animate(dt: float, vel2: Vector2, face: float) -> void:
	if doll:
		return
	time += dt
	var vel := Vector3(vel2.x, 0, vel2.y)
	var speed := vel.length()
	if fresh:
		facing = face
		hip_yaw = face
		last_vel = vel
	facing = lerp_angle(facing, face, 1.0 - exp(-26.0 * dt * quick))
	low = lerpf(low, 1.0 if crouch or cower else 0.0, 1.0 - exp(-11.0 * dt))
	ready_amt = lerpf(ready_amt, want_ready, 1.0 - exp(-10.0 * dt * quick))
	ads = lerpf(ads, want_ads, 1.0 - exp(-13.0 * dt * quick))
	brace_now = brace_now.lerp(brace, 1.0 - exp(-10.0 * dt))
	tuck_now = lerpf(tuck_now, tuck, 1.0 - exp(-16.0 * dt))
	reel = move_toward(reel, reel_want, dt * (7.0 if reel_want > reel else 3.2))
	now = {}
	if move != "":
		now = Moves.at(move, move_k)
	elif reel > 0.0 and reel_kind != "":
		now = Moves.at("reel_" + reel_kind, 0.0, smoothstep(0.0, 1.0, reel))
		now.lean += 0.07 * sin(time * 3.1)
		now["tilt"] = now.get("tilt", 0.0) + (0.16 if reel_kind == "daze" else 0.05) * sin(time * 2.3 + 1.0)
	var w: float = now.get("w", 0.0)
	var spin: float = now.get("yaw", 0.0)
	if move == "" and turned != 0.0:
		facing += wrapf(turned, -PI, PI)
		hip_yaw += wrapf(turned, -PI, PI)
		for i in 2:
			foot_yaw[i] += wrapf(turned, -PI, PI)
	turned = spin if move != "" else 0.0
	var ahead := Vector3(cos(facing), 0, sin(facing))      # where they stand facing, whatever the hips are doing
	var beside := Vector3(-ahead.z, 0, ahead.x)
	var fwd := ahead.rotated(UP, -spin)
	var right := Vector3(-fwd.z, 0, fwd.x)

	# Hips turn toward travel, so strafing and backing up look different from running.
	var rel := 0.0
	if speed > 0.3:
		rel = angle_difference(facing, vel2.angle())
		if absf(rel) > PI * 0.6:
			rel -= PI * signf(rel)
		rel = clampf(rel, -1.0, 1.0)
	else:
		rel = 0.42 * maxf(ready_amt, 0.2)
	hip_yaw = lerp_angle(hip_yaw, facing + rel, 1.0 - exp(-10.0 * dt))
	_feet(dt, vel)
	var accel := (vel - last_vel) / maxf(dt, 0.001)
	last_vel = vel
	var tilt := lean.go((vel * 0.022 + accel * 0.0075).limit_length(0.36), dt)
	var shake := jolt.go(Vector3.ZERO, dt)

	# Drop the hips until every planted foot can reach the ground: gives the walk its natural bob.
	if fresh:
		hair.fresh = true
	var here := global_position
	var breathe := sin(time * 1.9) * 0.004
	var want_y := hip_h - 0.018 - low * 0.30 - minf(speed / 4.4, 1.0) * 0.035 + breathe
	for i in 2:
		if not swinging[i]:
			var flat := Vector2(feet[i].x - here.x, feet[i].z - here.z).length() * 0.86
			want_y = minf(want_y, sqrt(maxf(0.1, pow(l_thigh + l_shin, 2.0) * 0.985 - flat * flat)) + ankle_h + 0.02 + maxf(0.0, -foot_pitch[i]) * 0.09)
	if vault > 0.0:
		want_y = hip_h - 0.03 + 0.44 * sin(PI * clampf(vault * 1.05, 0.0, 1.0))
	hips_y = lerpf(hips_y, want_y, 1.0 - exp(-(40.0 if vault > 0.0 else 24.0) * dt))
	var stride := sin(phase * TAU + PI * 0.5) * minf(speed / 4.4, 1.0)
	var hf := Vector3(cos(hip_yaw), 0, sin(hip_yaw)).rotated(UP, -spin)
	if w > 0.0:
		hf = hf.lerp(fwd.rotated(UP, -float(now.get("twist", 0.0)) * 0.45), w).normalized()
	var hr := Vector3(-hf.z, 0, hf.x)
	var sway := hr * sin(phase * TAU) * -0.022 * minf(speed, 1.6)
	var hip_up := (UP + tilt * 0.6 + hr * sin(phase * TAU) * 0.05 * minf(speed, 1.0) + (fwd * float(now.get("lean", 0.0)) * 0.35 + right * float(now.get("tilt", 0.0)) * 0.6) * w).normalized()
	var shift: Vector3 = (UP * (float(now.get("lift", 0.0)) - float(now.get("drop", 0.0))) + fwd * float(now.get("hip", 0.0))) * w
	pos[HIPS] = Vector3(0, hips_y, 0) + shift + sway - fwd * low * 0.10 + shake * 0.10 + peek * 0.45 + brace_now * 0.07
	rot[HIPS] = frame(_flat(hf, hip_up), hip_up).rotated(UP, stride * 0.10)
	for b: int in [R_THIGH, L_THIGH]:
		pos[b] = pos[HIPS] + rot[HIPS] * (joints[b] - joints[HIPS])

	# Torso leans into acceleration and squares up to the aim while the hips do their own thing.
	var pitch := 0.05 + low * 0.48 + ready_amt * 0.07 + ads * 0.05
	if vault > 0.0:
		pitch += 0.55 * sin(PI * vault)
	var chest_up := (UP + tilt * 1.5 + fwd * pitch + shake + peek * 0.55 + brace_now * 0.10 + (fwd * float(now.get("lean", 0.0)) + right * float(now.get("tilt", 0.0))) * w).normalized()
	var twist := (1.0 - ready_amt) * -stride * 0.22 + ready_amt * (0.0 if long_gun else -0.10)
	var chest_f := fwd.rotated(UP, lerpf(twist, -float(now.get("twist", 0.0)), w))
	rot[CHEST] = frame(_flat(chest_f, chest_up), chest_up)
	rot[SPINE] = Basis(rot[HIPS].get_rotation_quaternion().slerp(rot[CHEST].get_rotation_quaternion(), 0.55))
	pos[SPINE] = pos[HIPS] + rot[HIPS] * (joints[SPINE] - joints[HIPS])
	pos[CHEST] = pos[SPINE] + rot[SPINE] * (joints[CHEST] - joints[SPINE])
	pos[NECK] = pos[CHEST] + rot[CHEST] * (joints[NECK] - joints[CHEST])
	var look_up := (UP + (fwd * float(now.get("lean", 0.0)) * 0.55 + right * float(now.get("tilt", 0.0)) * 0.5) * w + fwd * (0.02 + low * 0.12 + ads * 0.10) + right * ads * 0.10 + shake * 1.6).normalized()
	rot[HEAD] = frame(_flat(fwd, look_up), look_up)
	if now.has("head"):
		# x: turned to the right, y: tipped back, z: tipped to the right
		var q: Vector3 = now.head * w
		rot[HEAD] = rot[HEAD] * Basis(UP, -q.x) * Basis(Vector3(0, 0, 1), q.y) * Basis(Vector3(1, 0, 0), q.z)
	rot[NECK] = Basis(rot[CHEST].get_rotation_quaternion().slerp(rot[HEAD].get_rotation_quaternion(), 0.5))
	pos[HEAD] = pos[NECK] + rot[NECK] * (joints[HEAD] - joints[NECK])
	for b: int in [R_ARM, L_ARM]:
		pos[b] = pos[CHEST] + rot[CHEST] * (joints[b] - joints[CHEST])

	tuck_w = 0.0
	if roll > 0.0:
		_tumble(fwd)
	for i in (10 if fresh else 1):
		_arms(dt, fwd, right, speed)

	for i in 2:
		var b := R_THIGH if i == 0 else L_THIGH
		var s := 1.0 if i == 0 else -1.0
		var ff := Vector3(cos(foot_yaw[i]), 0, sin(foot_yaw[i])).rotated(UP, -spin)
		var fb := frame(ff, UP) * Basis(Vector3(0, 0, 1), foot_pitch[i])
		var ankle: Vector3 = feet[i] - here + UP * (foot_h[i] + ankle_h + maxf(0.0, -foot_pitch[i]) * 0.11) - ff * minf(0.0, foot_pitch[i]) * 0.04
		if vault > 0.0:
			# Legs swing through to one side, over the desk.
			var tuck := sin(PI * vault)
			var trail := Vector3(lerpf(-0.30, 0.34, vault), lerpf(-0.84, -0.30, tuck), s * 0.1 + 0.26 * tuck)
			ankle = pos[HIPS] + rot[HIPS] * trail
		var knee := (hf + ff * 0.6 + hr * s * (0.12 + low * 0.35)).normalized()
		var step: Variant = now.get("rf" if i == 0 else "lf")
		if step != null and w > 0.0:
			var to: Vector3 = ahead * step.x + UP * (step.y + ankle_h) + beside * step.z
			ankle = ankle.lerp(to, w)
			fb = fb * Basis(Vector3(0, 0, 1), float(now.get("rfp", 0.0)) * w if i == 0 else 0.0)
			if step.y > 0.2:
				knee = knee.lerp((UP * 0.7 + (to - pos[b]).normalized()).normalized(), w * smoothstep(0.2, 0.6, step.y)).normalized()
			var side: float = now.get("side", 0.0) if i == 0 else 0.0
			if side > 0.0:
				# The shin comes round flat, so the knee points along the turn and the toes along the leg.
				var along := (to - pos[b]).normalized()
				knee = knee.lerp((along.rotated(UP, 1.2) + UP * 0.35).normalized(), side * w).normalized()
				fb = Basis(fb.get_rotation_quaternion().slerp(frame(along, _flat(-right + UP * 0.2, along)).get_rotation_quaternion(), side * w))
		if tuck_w > 0.0:
			ankle = ankle.lerp(tuck_a[i], tuck_w)
			knee = knee.lerp((tuck_k[i] - (pos[b] + tuck_a[i]) * 0.5).normalized(), tuck_w).normalized()
			var sole := frame(_flat(rot[HIPS] * Vector3(1, 0, 0), -tuck_f[i]), -tuck_f[i]) * Basis(Vector3(0, 0, 1), -0.35)
			fb = Basis(fb.get_rotation_quaternion().slerp(sole.get_rotation_quaternion(), tuck_w))
		_leg(i == 0, ankle, knee, fb)
	if not carry.is_empty():
		_carried()
	_swing(dt)
	fresh = false
	_push(dt)
	_comb(dt)
	if gun:
		gun.transform = gun_at


## Turns them on the spot as if they stood on a turntable, feet and all.
func spin(by: float) -> void:
	facing += by
	hip_yaw += by
	for i in 2:
		foot_yaw[i] += by
		feet[i] = global_position + (feet[i] - global_position).rotated(UP, -by)
		lift_from[i] = global_position + (lift_from[i] - global_position).rotated(UP, -by)


func _flat(f: Vector3, up: Vector3) -> Vector3:
	return (f - up * f.dot(up)).normalized()


func _arms(dt: float, fwd: Vector3, right: Vector3, speed: float) -> void:
	var up := rot[CHEST].y
	var chest := (pos[R_ARM] + pos[L_ARM]) * 0.5 - up * 0.185
	var swing := sin(phase * TAU + PI * 0.5) * clampf(speed / 3.2, 0.0, 1.0)
	var kv := kick.go(Vector3.ZERO, dt * quick)
	# Weapon position: tucked and low when relaxed, out in front when ready, up to the eye when aiming.
	var up_pt: Vector3 = chest + fwd * (hold.reach + ads * 0.07) + UP * (hold.up + ads * (0.17 if not long_gun else 0.12)) + right * hold.side * (1.0 - ads * 0.5)
	var rest_pt := chest + fwd * 0.29 - UP * (0.22 if not long_gun else 0.15) + right * 0.03
	var want := rest_pt.lerp(up_pt, ready_amt)
	want = want.lerp(chest + fwd * (0.21 if not long_gun else 0.17) + UP * 0.02 + right * 0.05, tuck_now)
	want += UP * absf(cos(phase * TAU)) * 0.012 * minf(speed, 3.0) + right * sin(phase * TAU) * 0.006 * speed * (1.0 - ads)
	if fresh:
		gun_lag.x = want
	var grip := gun_lag.go(want, dt * quick) - fwd * kv.x + UP * kv.y * 0.35 + rot[CHEST] * gun_nudge
	var aim := (fwd + right * (1.0 - ready_amt) * -0.55 - UP * (1.0 - ready_amt) * (0.75 if not long_gun else 0.6) + UP * kv.y * 2.2).normalized()
	aim = aim.lerp((UP + fwd * 0.18).normalized(), tuck_now * 0.92).normalized()
	if reload > 0.0:
		aim = (aim + UP * 0.35 * sin(reload * PI) - right * 0.3 * sin(reload * PI)).normalized()
	var gun_up := (UP.lerp(-fwd, tuck_now) + right * (0.18 * (1.0 - ads) if not long_gun else 0.0)).normalized()
	var gb := frame(aim, gun_up)
	gun_at = Transform3D(gb, grip)
	var wing := lerpf(0.22, 0.50, ready_amt)   # elbows drop to the sides when the gun is lowered
	var pole_r := (-UP * 0.9 + right * wing - fwd * 0.3).normalized()
	var pole_l := (-UP * 0.9 - right * wing - fwd * 0.3).normalized()
	# The fingers wrap square to the grip, which leans back from the barrel.
	var rake: float = hold.rake * 0.5
	var knuckles := aim * cos(rake) - gb.y * sin(rake)
	var thumb := gb.y * cos(rake) + aim * sin(rake)
	var hand_r := grip - knuckles * 0.07 + gb.z * 0.03 - thumb * 0.006
	var hand_l := grip - aim * 0.040 - gb.z * 0.064 - gb.y * 0.024 + (gb * (hold.off as Vector3) if not long_gun else Vector3.ZERO)
	var left_b := hand_basis(false, (aim + gb.z * 0.25).normalized(), gb.y)
	if long_gun:
		hand_l = grip + aim * (hold.support - 0.07) + gb.y * 0.005 - gb.z * 0.01
		left_b = hand_basis(false, (aim + gb.z * 0.2).normalized(), -gb.z)
		if hold.has("post"):
			hand_l = grip + aim * (hold.post - 0.07) - gb.z * 0.03 - gb.y * 0.012
			left_b = hand_basis(false, aim, gb.y)
	var body := frame(_flat(fwd, up), up)
	var fists := gun == null or disarmed
	var club: bool = hold.has("club") and gun != null and not disarmed
	var right_b := hand_basis(true, knuckles, thumb)
	if club:
		# Resting on the shoulder, or cocked behind the ear when there is trouble.
		var at_: Vector3 = Vector3(0.29, -0.19, 0.10).lerp(Vector3(0.27, 0.00, 0.15), ready_amt)
		var way_: Vector3 = Vector3(-0.42, 0.88, 0.20).lerp(Vector3(-0.45, 0.80, 0.38), ready_amt)
		if roll > 0.0:
			at_ = Vector3(0.35, 0.05, 0.12)
			way_ = Vector3(0.10, 0.55, 0.85)
		if now.has("bg"):
			at_ = at_.lerp(now.bg, now.w)
			way_ = way_.normalized().slerp((now.bd as Vector3).normalized(), now.w)
		aim = (body * way_).normalized()
		grip = chest + body * at_ + rot[CHEST] * gun_nudge
		gun_at = Transform3D(frame(aim, _flat(fwd * 0.9 - right * 0.35, aim)), grip)
		# Left hand down by the knob, right hand on top of it, each turned to suit its own forearm.
		var one := _round(true, grip + aim * 0.040, (grip - pos[R_FORE]).normalized() + fwd * 0.4, aim)
		var two := _round(false, grip - aim * 0.056, (grip - pos[L_FORE]).normalized() + fwd * 0.4, aim)
		hand_r = one[0]
		right_b = one[1]
		hand_l = two[0]
		left_b = two[1]
	elif fists:
		hand_r = chest + body * Vector3(0.27, 0.05, 0.12)
		hand_l = chest + body * Vector3(0.33, 0.08, -0.12)
	# Unarmed swing for patrolling guards with holstered pistols.
	var loose := 0.0 if (long_gun or kind == "player") and not fists else 1.0 - smoothstep(0.1, 0.6, ready_amt)
	if dragging:
		loose = 1.0
	if gun:
		gun.visible = loose < 0.6 and not (dragging and kind != "player") and not disarmed
	var hang_r := pos[R_ARM] - UP * 0.47 + right * 0.07 + fwd * (0.05 - swing * 0.24) + UP * absf(swing) * 0.05
	var hang_l := pos[L_ARM] - UP * 0.47 - right * 0.07 + fwd * (0.05 + swing * 0.24) + UP * absf(swing) * 0.05
	if dragging:
		hang_l = pos[L_ARM] - UP * 0.42 - fwd * 0.28
		hang_r = pos[R_ARM] - UP * 0.42 - fwd * 0.28
		if gun:
			gun.visible = false
	if reload > 0.0 and not long_gun:
		var pouch := pos[HIPS] - right * 0.17 + fwd * 0.05 + UP * 0.03
		hand_l = hand_l.lerp(pouch, smoothstep(0.05, 0.35, reload) * (1.0 - smoothstep(0.5, 0.8, reload)))
	elif reload > 0.0:
		# Off the fore-end to the magazine, down to the belt for another, back up to seat it, and home.
		var pouch := pos[HIPS] - right * 0.23 + fwd * 0.12 + UP * 0.05
		var well: Vector3 = gun_at * (hold.well as Vector3) - gb.y * 0.05 - gb.z * 0.05 - aim * 0.02
		var fetch := smoothstep(0.24, 0.42, reload) * (1.0 - smoothstep(0.48, 0.66, reload))
		hand_l = hand_l.lerp(well.lerp(pouch, fetch), smoothstep(0.02, 0.16, reload) * (1.0 - smoothstep(0.82, 0.96, reload)))
	if held:
		var neck := pos[NECK] - up * 0.03 + fwd * maxf(0.15, torso.half.x + 0.04)
		hand_r = hand_r.lerp(neck + right * 0.09 + UP * sin(time * 31.0) * 0.03, 0.95)
		hand_l = hand_l.lerp(neck - right * 0.09 + UP * cos(time * 27.0) * 0.03, 0.95)
		loose = 0.0
		if gun:
			gun.visible = false
	if vault > 0.0:
		var plant := pos[L_ARM] - right * 0.06 + fwd * lerpf(0.22, -0.25, vault)
		plant.y = 0.86
		hand_l = hand_l.lerp(plant, sin(PI * clampf(vault * 1.2, 0.0, 1.0)))
	if roll > 0.0:
		# The near hand reaches for the floor and steers, then folds in over the shins.
		var t := 1.0 - roll
		var reach := smoothstep(0.0, 0.14, t) * (1.0 - smoothstep(0.30, 0.48, t))
		var hug := smoothstep(0.32, 0.50, t) * (1.0 - smoothstep(0.72, 0.95, t))
		hand_l = hand_l.lerp(pos[L_ARM] + rot[CHEST] * Vector3(0.26, 0.40, 0.10), reach)
		hand_l = hand_l.lerp(pos[HIPS] + rot[HIPS] * Vector3(0.40, 0.02, -0.10), hug)
		if not club:
			# The gun is hugged across the belly, muzzle down and away.
			var close := smoothstep(0.0, 0.14, t) * (1.0 - smoothstep(0.80, 1.0, t))
			var q := frame(rot[CHEST] * Vector3(0.30, -0.75, -0.58).normalized(), rot[CHEST] * Vector3(0.90, 0.40, 0.0).normalized())
			var g := Basis(gun_at.basis.get_rotation_quaternion().slerp(q.get_rotation_quaternion(), close))
			gun_at = Transform3D(g, grip.lerp(chest + rot[CHEST] * Vector3(0.29, 0.02, 0.10), close))
			knuckles = g.x * cos(rake) - g.y * sin(rake)
			thumb = g.y * cos(rake) + g.x * sin(rake)
			hand_r = gun_at.origin - knuckles * 0.07 + g.z * 0.03 - thumb * 0.006
			right_b = hand_basis(true, knuckles, thumb)
	if cower and speed < 0.3:
		hand_r = pos[HEAD] + UP * 0.12 + right * 0.11
		hand_l = pos[HEAD] + UP * 0.12 - right * 0.11
		loose = 0.0
		pole_r = (fwd + right * 0.7).normalized()
		pole_l = (fwd - right * 0.7).normalized()
	var act: float = now.get("w", 0.0)
	var free := held or cower or fists
	if act > 0.0 and now.has("rh"):
		loose *= 1.0 - act
		hand_r = hand_r.lerp(chest + body * (now.rh as Vector3), act)
		hand_l = hand_l.lerp(chest + body * (now.lh as Vector3), act)
		if now.has("rp"):
			pole_r = pole_r.lerp((body * (now.rp as Vector3)).normalized(), act)
		free = free or act > 0.3
		if gun and act > 0.3:
			# Whatever is in the right hand goes with it.
			var way := (hand_r - pos[R_ARM]).normalized()
			if club:
				way = (UP * 0.9 - fwd * 0.4 + right * 0.3).normalized()
				right_b = hand_basis(true, _flat(hand_r - pos[R_FORE], way), way)
			gun_at = Transform3D(frame(way, _flat(UP - fwd * 0.2, way)), hand_r + (right_b * fist[0] - way * 0.040 if club else way * 0.07))
			if now.get("hide", 0.0) > 0.5 or reel_kind in ["arm", "down"] and move == "":
				gun.visible = false
	hand_r = hand_r.lerp(hang_r, loose)
	hand_l = hand_l.lerp(hang_l, loose)
	grasp[0] = "loose" if loose > 0.4 or cower else "fist" if fists or act > 0.3 and gun and not gun.visible else "bat" if club else "pistol"
	grasp[1] = "loose" if loose > 0.4 or cower or vault > 0.0 or roll > 0.0 or reload > 0.15 else "fist" if fists or act > 0.3 and not now.has("bg") else "bat" if club else "pistol"
	# A hand on the gun moves with it. A free hand gives way on its own.
	var off_gun := loose > 0.4 or held or cower or dragging or fists or act > 0.3
	var free_r := off_gun
	var free_l := free_r or reload > 0.0 or vault > 0.0 or roll > 0.0
	hand_r += rot[CHEST] * nudge[0]
	hand_l += rot[CHEST] * nudge[1]
	var back := -fwd * 0.9 + UP * -0.3
	pole_r = pole_r.lerp((back + right * 0.3).normalized(), loose)
	pole_l = pole_l.lerp((back - right * 0.3).normalized(), loose)
	var turn_r: Variant = null if free and not (club and gun.visible) or loose > 0.4 else right_b
	var turn_l: Variant = null if free and not now.has("bg") or free_l or loose > 0.4 or reload > 0.15 else left_b
	if now.has("hold") or now.has("claw"):
		var c := _contact(fwd, right, hand_r, hand_l, pole_r, pole_l)
		hand_r = c[0]
		hand_l = c[1]
		pole_r = c[2]
		pole_l = c[3]
		turn_r = c[4] if c[4] != null else turn_r
		turn_l = c[5] if c[5] != null else turn_l
	_arm(true, hand_r, pole_r, turn_r)
	_arm(false, hand_l, pole_l, turn_l)
	var fade := exp(-3.0 * dt)
	gun_nudge *= fade
	var back_to_body := rot[CHEST].transposed()
	for i in 2:
		nudge[i] *= fade
		if [free_r, free_l][i]:
			nudge[i] = (nudge[i] + back_to_body * press[i] * 0.6).limit_length(0.25)
		else:
			gun_nudge += back_to_body * press[i] * (0.9 if hold.has("club") else 0.45)
	if not off_gun and gun and not long_gun and not hold.has("club"):
		# The gun itself: the back of the slide, the middle and the muzzle.
		for x: float in [-0.05, hold.tip * 0.5, hold.tip]:
			var deep := torso.depth(self, gun_at * Vector3(x, 0.055, 0), 0.02)
			if deep > 0.0:
				gun_nudge += back_to_body * torso.way * minf(deep, 0.08) * 0.45
	gun_nudge = gun_nudge.limit_length(0.22)


## Hands on another person: the jaw and skull for a neck snap, round the throat for a choke, both ends of the bat
## for the Broker's. On the other end, the victim's hands pull at whatever is round their neck.
## Returns both wrists, both elbow directions and both hand rotations (null leaves a hand as it was).
func _contact(fwd: Vector3, right: Vector3, hr: Vector3, hl: Vector3, pr: Vector3, pl: Vector3) -> Array:
	var out := [hr, hl, pr, pl, null, null]
	var o := global_position
	# Where the other person's head and throat are. Alone in a test, somebody is imagined standing there.
	var head := Transform3D(frame(fwd, UP), fwd * 0.34 + UP * 1.60)
	var throat := fwd * 0.42 + UP * 1.50
	if foe and is_instance_valid(foe):
		head = Transform3D(foe.rot[HEAD], foe.global_position + foe.pos[HEAD] - o)
		throat = foe.global_position + foe.pos[NECK] + foe.rot[NECK] * Vector3(0.062, 0.035, 0) - o
	var h: float = now.get("hold", 0.0) * now.w
	var hb := head.basis
	if h > 0.0 and move == "snap":
		# Right palm across the jaw, left palm behind the skull.
		var rb := _laid(true, hb * Vector3(0.50, 0.05, -0.86), hb * Vector3(-0.80, 0.0, -0.55))
		var lb := _laid(false, hb * Vector3(0.05, 0.62, 0.78), hb * Vector3(0.95, 0.10, 0.20))
		out[0] = hr.lerp(head * Vector3(0.050, 0.010, 0.098), h)
		out[1] = hl.lerp(head * Vector3(-0.112, 0.045, -0.055), h)
		out[2] = pr.lerp((right * 0.8 - UP * 0.5 + fwd * 0.2).normalized(), h)
		out[3] = pl.lerp((-right * 0.9 - UP * 0.35).normalized(), h)
		if h > 0.4:
			out[4] = rb
			out[5] = lb
			grasp = ["cup", "cup"]
	elif h > 0.0 and move == "choke":
		# The crook of the right arm under the chin, its hand locked on the other arm, and the left behind the head.
		var lock := pos[L_ARM].lerp(pos[L_FORE], 0.62) + fwd * 0.05 + UP * 0.02
		var crook := throat + hb.x * 0.045 - hb.y * 0.02
		var mid := (pos[R_ARM] + lock) * 0.5
		out[0] = hr.lerp(lock, h)
		out[1] = hl.lerp(head * Vector3(-0.115, 0.055, -0.03), h)
		out[2] = pr.lerp((crook + right * 0.06 - mid).normalized(), h)
		out[3] = pl.lerp((-right * 0.35 - UP * 0.9).normalized(), h)
		if h > 0.4:
			out[5] = _laid(false, hb * Vector3(0.05, 0.75, 0.66), hb * Vector3(0.95, 0.05, 0.25))
			grasp = ["claw", "cup"]
	elif h > 0.0 and move == "bar":
		# The bat laid across the throat and hauled back from both ends.
		var way := -right * cos(0.10) + UP * sin(0.10)
		var at := throat + fwd * 0.022 + right * 0.33
		var g := Transform3D(frame(way, _flat(UP, way)), at)
		gun_at = Transform3D(Basis(gun_at.basis.get_rotation_quaternion().slerp(g.basis.get_rotation_quaternion(), h)), gun_at.origin.lerp(at, h))
		if gun:
			gun.visible = true
		var pull := (fwd * 0.9 + UP * 0.45).normalized()
		var one := _round(true, gun_at * Vector3(0.03, 0, 0), pull, -way)
		var two := _round(false, gun_at * Vector3(0.62, -0.012, 0), pull, way)
		out[0] = hr.lerp(one[0], h)
		out[1] = hl.lerp(two[0], h)
		out[2] = pr.lerp((right * 0.8 - UP * 0.6 - fwd * 0.3).normalized(), h)
		out[3] = pl.lerp((-right * 0.8 - UP * 0.6 - fwd * 0.3).normalized(), h)
		if h > 0.4:
			out[4] = one[1]
			out[5] = two[1]
			grasp = ["bat", "barrel"]
	var c: float = now.get("claw", 0.0) * now.w
	if c > 0.0:
		# Fingers hooked over the arm or the bat, tugging.
		var neck := pos[NECK] + rot[NECK] * Vector3(maxf(0.10, torso.half.x - 0.02), 0.02, 0)
		var tug := 0.012 * sin(time * 23.0)
		var bar := foe != null and is_instance_valid(foe) and foe.move == "bar"
		for i in 2:
			var s := 1.0 if i == 0 else -1.0
			var at := neck + right * s * (0.105 if bar else 0.06) + fwd * (0.035 + tug) - UP * (0.055 - tug * s)
			out[i] = (out[i] as Vector3).lerp(at, c)
			out[2 + i] = (out[2 + i] as Vector3).lerp((right * s * 0.75 - UP * 0.6 + fwd * 0.35).normalized(), c)
			if c > 0.5:
				out[4 + i] = _laid(i == 0, (UP * 0.80 - fwd * 0.45 - right * s * 0.25).normalized(), -fwd)
				grasp[i] = "claw"
		if gun and c > 0.3:
			gun.visible = false
	return out


## Hangs the tie and the skirt of the jacket from the body and lets them swing.
func _swing(dt: float) -> void:
	var o := global_position
	var anchor := pos[CHEST] + rot[CHEST] * (joints[TIE] - joints[CHEST])
	if fresh or tie_p[0].distance_to(o + anchor) > 1.5:
		for i in 7:
			tie_p[i] = o + _tie_rest(i)
			tie_o[i] = tie_p[i]
		for i in 6:
			for j in 2:
				tail_p[i * 2 + j] = o + pos[HIPS] + rot[HIPS] * (joints[TAIL + i * 2] - joints[HIPS] - Vector3(0, 0.24 * (j + 1), 0))
				tail_o[i * 2 + j] = tail_p[i * 2 + j]
		cloth_bank = 0.0
	cloth_bank = minf(cloth_bank + dt, 0.05)
	var h := 1.0 / 90.0
	while cloth_bank >= h:
		cloth_bank -= h
		var gust := (wind * (0.6 + 0.4 * sin(time * 5.0 + phase * 9.0)) - Vector3(0, 9.8, 0)) * h * h
		if has_tie:
			tie_p[0] = o + anchor
			for i in range(1, 7):
				var p := tie_p[i]
				var q := p + (p - tie_o[i]) * 0.965 + gust
				tie_o[i] = p
				var seg := _tie_rest(i).distance_to(_tie_rest(i - 1))
				q = tie_p[i - 1] + (q - tie_p[i - 1]).normalized() * seg
				# It lies on the shirt front and cannot swing through the chest.
				var skin := o + _tie_rest(i)
				var f := rot[CHEST].x if i < 4 else rot[HIPS].x
				var into := (q - skin).dot(f)
				if into < 0.0:
					q -= f * into
				q = q.lerp(skin, 0.03 if i < 3 else 0.008)
				tie_p[i] = q
		for i in 6:
			var a := o + pos[HIPS] + rot[HIPS] * (joints[TAIL + i * 2] - joints[HIPS])
			var out := rot[HIPS] * Vector3(joints[TAIL + i * 2].x, 0, joints[TAIL + i * 2].z).normalized()
			var hang := (Vector3.DOWN + out * 0.10).normalized()
			var up_p := a
			var side := R_THIGH if i % 2 == 0 else L_THIGH
			for j in 2:
				var n := i * 2 + j
				var p := tail_p[n]
				var q := p + (p - tail_o[n]) * 0.93 + gust * 1.2
				tail_o[n] = p
				q = q.lerp(up_p + hang * 0.24, 0.10)
				# Legs push the cloth out of the way.
				var k0 := o + pos[side]
				var d := pos[side + 1] - pos[side]
				var c := k0 + d * clampf((q - k0).dot(d) / d.length_squared(), 0.0, 1.0)
				var away := q - c
				var r := 0.118
				if away.dot(out) < r * 0.6:
					q += out * (r * 0.6 - away.dot(out))
				q = up_p + (q - up_p).normalized() * 0.24
				q.y = maxf(q.y, o.y + 0.03)
				tail_p[n] = q
				up_p = q
	if has_tie:
		for i in 6:
			var down := (tie_p[i + 1] - tie_p[i]).normalized()
			pos[TIE + i] = tie_p[i] - o
			rot[TIE + i] = frame(_flat(rot[CHEST].x, -down), -down)
	for i in 6:
		var a := pos[HIPS] + rot[HIPS] * (joints[TAIL + i * 2] - joints[HIPS])
		var p1 := tail_p[i * 2] - o
		var p2 := tail_p[i * 2 + 1] - o
		pos[TAIL + i * 2] = a
		rot[TAIL + i * 2] = Basis(Quaternion(-rot[HIPS].y, (p1 - a).normalized())) * rot[HIPS]
		pos[TAIL + i * 2 + 1] = p1
		rot[TAIL + i * 2 + 1] = Basis(Quaternion(-rot[HIPS].y, (p2 - p1).normalized())) * rot[HIPS]


func _tie_rest(i: int) -> Vector3:
	var j := joints[TIE + mini(i, 5)] - Vector3(0, 0.075, 0) * float(i - mini(i, 5))
	var b := CHEST if i < 4 else SPINE if i < 6 else HIPS
	return pos[b] + rot[b] * (j - joints[b])


func _comb(dt: float) -> void:
	var head := Transform3D(rot[HEAD], pos[HEAD])
	var nape := pos[NECK] - rot[NECK].x * 0.005
	hair.pose(dt, head, [[nape, pos[HEAD] - rot[HEAD].y * 0.01 - rot[HEAD].x * 0.02, 0.066], [pos[R_ARM] + rot[CHEST].y * -0.012, pos[L_ARM] + rot[CHEST].y * -0.012, 0.075], [pos[CHEST] + rot[CHEST].y * 0.02, pos[NECK] - rot[CHEST].y * 0.07, 0.118]], wind, 0.01 - global_position.y)


## Being thrown: the whole posed body turns over and follows the thrower's arc.
func _carried() -> void:
	var c: Dictionary = Moves.CARRY.get(carry.move, {})
	if c.is_empty():
		return
	var k: float = clampf(carry.k, 0.0, 1.0)
	var dir: Vector3 = carry.dir
	var axis := dir.cross(UP).normalized()
	var turn: float = Moves.track(c.turn, k)
	var mid := Vector3(0, 0.95, 0)
	var spin: Basis
	var to := mid
	if carry.move == "osoto":
		# Straight over backwards, off their own heels.
		spin = Basis(axis, -turn)
		to = spin * mid + dir * 0.10 * k
	else:
		spin = Basis(axis, turn)
		var arm: float = Moves.track(c.arm, k)
		var hub: Vector3 = carry.by - global_position
		var arc := Vector3(hub.x, 0, hub.z) + dir * arm * cos(minf(turn, PI)) + UP * (float(Moves.track(c.mid, k)) + arm * maxf(0.0, sin(minf(turn, PI))))
		to = mid.lerp(arc, smoothstep(0.0, 0.35, k))
	for i in pos.size():
		pos[i] = spin * (pos[i] - mid) + to
		rot[i] = spin * rot[i]
	gun_at = Transform3D(spin * gun_at.basis, spin * (gun_at.origin - mid) + to)
	carry.at = to


## A shoulder roll. The body dives, curls into a ball that turns over its leading shoulder, and is carried up on to
## the feet again. Whatever is lowest rests on the floor the whole way round.
func _tumble(fwd: Vector3) -> void:
	var t := 1.0 - roll
	var way := Vector3(roll_dir.x, 0, roll_dir.y).normalized()
	# Going backward, the body stays facing its enemies and rolls over the other way.
	var sense := 1.0 if way.dot(fwd) > -0.35 else -1.0
	var face := way * sense
	var over := float(Moves.track(OVER, t)) * sense
	var curl := smoothstep(0.02, 0.26, t) * (1.0 - smoothstep(0.62, 0.95, t))
	var side := Vector3(-face.z, 0, face.x)
	# The axis leans, so the weight passes from one shoulder to the opposite hip instead of over the head.
	var axis := (-side + UP * 0.10 * curl).normalized()
	var lead := Basis(face, -0.42 * sin(PI * clampf(t * 1.25, 0.0, 1.0)))
	var hips := Basis(axis, over) * lead * frame(face, UP)
	var bow := func(k: float) -> Basis: return Basis(Vector3(0, 0, 1), -k * curl)
	var k := smoothstep(0.0, 0.10, t) * (1.0 - smoothstep(0.90, 1.0, t))
	var set_ := func(b: int, r: Basis) -> void: rot[b] = Basis(rot[b].get_rotation_quaternion().slerp(r.get_rotation_quaternion(), k))
	set_.call(HIPS, hips)
	set_.call(SPINE, hips * bow.call(0.50))
	set_.call(CHEST, hips * bow.call(1.05))
	set_.call(NECK, hips * bow.call(1.45))
	set_.call(HEAD, hips * bow.call(1.85))
	pos[HIPS] = pos[HIPS].lerp(Vector3.ZERO, k)
	_stack()
	# Thighs to the chest, heels to the seat, opening out again as the feet come down.
	var low_ := 9.0
	for i in 2:
		var s := 1.0 if i == 0 else -1.0
		var lag := 0.16 * s * sin(PI * t)
		var up_ := float(Moves.track(FLEX, t)) + lag
		var back_ := float(Moves.track(FOLD, t)) - lag
		var thigh := rot[HIPS] * Vector3(sin(up_), -cos(up_), s * 0.10).normalized()
		var shin := rot[HIPS] * Vector3(sin(up_ - back_), -cos(up_ - back_), s * 0.04).normalized()
		var hip := pos[R_THIGH if i == 0 else L_THIGH]
		tuck_k[i] = hip + thigh * l_thigh
		tuck_a[i] = tuck_k[i] + shin * l_shin
		tuck_f[i] = shin
		low_ = minf(low_, minf(tuck_k[i].y - 0.075, tuck_a[i].y - 0.085))
	for q: Array in [[HIPS, Vector3(-0.03, 0, 0), 0.135], [SPINE, Vector3(-0.03, 0, 0), 0.125], [CHEST, Vector3(-0.05, 0.10, 0), 0.115], [CHEST, Vector3(-0.02, 0.16, 0.15), 0.085], [CHEST, Vector3(-0.02, 0.16, -0.15), 0.085], [NECK, Vector3(-0.02, 0, 0), 0.075], [HEAD, Vector3(0.0, 0.10, 0), 0.115]]:
		low_ = minf(low_, (pos[q[0]] + rot[q[0]] * (q[1] as Vector3)).y - (q[2] as float))
	var hop := 0.07 * sin(PI * clampf(t / 0.26, 0.0, 1.0))
	var rise := Vector3(0, (hop - low_) * k, 0)
	for b: int in [HIPS, SPINE, CHEST, NECK, HEAD, R_ARM, L_ARM, R_THIGH, L_THIGH]:
		pos[b] += rise
	for i in 2:
		tuck_k[i] += rise
		tuck_a[i] += rise
	tuck_w = k


## Joints up the spine, and where the limbs hang from it, from the rotations already set.
func _stack() -> void:
	pos[SPINE] = pos[HIPS] + rot[HIPS] * (joints[SPINE] - joints[HIPS])
	pos[CHEST] = pos[SPINE] + rot[SPINE] * (joints[CHEST] - joints[SPINE])
	pos[NECK] = pos[CHEST] + rot[CHEST] * (joints[NECK] - joints[CHEST])
	pos[HEAD] = pos[NECK] + rot[NECK] * (joints[HEAD] - joints[NECK])
	for b: int in [R_ARM, L_ARM]:
		pos[b] = pos[CHEST] + rot[CHEST] * (joints[b] - joints[CHEST])
	for b: int in [R_THIGH, L_THIGH]:
		pos[b] = pos[HIPS] + rot[HIPS] * (joints[b] - joints[HIPS])


func muzzle() -> Vector3:
	return global_position + gun_at * Vector3(hold.tip, 0.066, 0)


## True if this part of the body is bare skin rather than something worn.
func skinned(surface: int) -> bool:
	var slots: PackedInt32Array = Models.fetch(model).slots
	return surface < slots.size() and slots[surface] == Models.SKIN


func hand() -> Vector3:
	return global_position + pos[R_HAND]


## Full detail for close-ups, a lighter gun when seen from overhead.
func close_up(on: bool) -> void:
	if gun and (kind == "player" or not on):
		gun.mesh = Models.fetch("gun_" + weapon).mesh if on else Models.far("gun_" + weapon)
	if mask:
		mask.mesh = Models.fetch("mask_" + Wardrobe.mask().key).mesh if on else Models.far("mask_" + Wardrobe.mask().key)


func fire_kick(power := 1.0) -> void:
	kick.v += Vector3(1.5, 2.6, 0) * power
	jolt.v -= Vector3(cos(facing), 0, sin(facing)) * 0.7 * power


func flinch(dir: Vector2, power := 1.0) -> void:
	jolt.v += Vector3(dir.x, 0, dir.y) * 7.0 * power


# ----------------------------------------------------------------- ragdoll

func collapse(level: Level, vel2: Vector2) -> Ragdoll:
	grasp = ["loose", "loose"]
	var o := global_position
	var fingers := func(b: int) -> Vector3: return pos[b] + rot[b] * Vector3(0, -0.05, 0.05 if b == R_HAND else -0.05)
	var pts: Array[Vector3] = [
		o + pos[HEAD] + rot[HEAD] * Vector3(0, 0.12, 0), o + pos[NECK], o + pos[R_ARM], o + pos[L_ARM], o + pos[R_FORE], o + pos[L_FORE],
		o + fingers.call(R_HAND), o + fingers.call(L_HAND), o + pos[R_THIGH], o + pos[L_THIGH], o + pos[R_SHIN], o + pos[L_SHIN], o + pos[R_FOOT], o + pos[L_FOOT]]
	for i in pts.size():
		pts[i].y = maxf(pts[i].y, 0.07)
	doll = Ragdoll.new(level, pts, Vector3(vel2.x, 0, vel2.y))
	doll.girth = torso.half + Vector2.ONE * 0.04
	return doll


## Rebuild the skeleton from the ragdoll's points.
func follow_doll(dt := 0.0) -> void:
	var p := doll.p
	var c := doll.center()
	global_position = c
	var sh := (p[Ragdoll.SH_R] + p[Ragdoll.SH_L]) * 0.5
	var hip := (p[Ragdoll.HIP_R] + p[Ragdoll.HIP_L]) * 0.5
	var up := (sh - hip).normalized()
	var cr := (p[Ragdoll.SH_R] - p[Ragdoll.SH_L]).normalized()
	var hr := (p[Ragdoll.HIP_R] - p[Ragdoll.HIP_L]).normalized()
	rot[CHEST] = frame(up.cross(cr).normalized(), up)
	rot[HIPS] = frame(up.cross(hr).normalized(), up)
	rot[SPINE] = Basis(rot[HIPS].get_rotation_quaternion().slerp(rot[CHEST].get_rotation_quaternion(), 0.5))
	pos[HIPS] = hip - c + rot[HIPS] * Vector3(0, 0.03, 0)
	var mid := (joints[R_ARM] + joints[L_ARM]) * 0.5
	pos[CHEST] = sh - c - rot[CHEST] * (mid - joints[CHEST])
	pos[SPINE] = pos[HIPS].lerp(pos[CHEST], 0.4)
	pos[NECK] = pos[CHEST] + rot[CHEST] * (joints[NECK] - joints[CHEST])
	var hu := (p[Ragdoll.HEAD] - (c + pos[NECK])).normalized()
	rot[HEAD] = frame(_flat(rot[CHEST].x, hu), hu)
	if snapped != 0.0:
		rot[HEAD] = rot[HEAD] * Basis(UP, -snapped)
	rot[NECK] = Basis(rot[CHEST].get_rotation_quaternion().slerp(rot[HEAD].get_rotation_quaternion(), 0.5))
	pos[HEAD] = pos[NECK] + rot[NECK] * (joints[HEAD] - joints[NECK])
	for s in 2:
		var side := 1.0 if s == 0 else -1.0
		var b := R_ARM if s == 0 else L_ARM
		var a := pos[CHEST] + rot[CHEST] * (joints[b] - joints[CHEST])
		var cl := R_CLAV if s == 0 else L_CLAV
		pos[cl] = pos[CHEST] + rot[CHEST] * (joints[cl] - joints[CHEST])
		rot[cl] = rot[CHEST]
		var e := p[Ragdoll.EL_R + s] - c
		var h := p[Ragdoll.HA_R + s] - c
		var rd := Vector3(0, -0.70711, side * 0.70711)
		var out := (e - (a + h) * 0.5) - rot[CHEST].x * 0.05
		pos[b] = a
		rot[b] = limb((e - a).normalized(), out, rd, Vector3(-1, 0, 0))
		pos[b + 1] = a + (e - a).normalized() * l_upper
		rot[b + 1] = limb((h - e).normalized(), out, rd, Vector3(-1, 0, 0))
		pos[b + 2] = pos[b + 1] + (h - e).normalized() * l_fore
		rot[b + 2] = rot[b + 1]
		_twist(b)
		var t := R_THIGH if s == 0 else L_THIGH
		var q := pos[HIPS] + rot[HIPS] * (joints[t] - joints[HIPS])
		var k := p[Ragdoll.KN_R + s] - c
		var f := p[Ragdoll.FT_R + s] - c
		var kout := (k - (q + f) * 0.5) + rot[HIPS].x * 0.06
		pos[t] = q
		rot[t] = limb((k - q).normalized(), kout, Vector3.DOWN, Vector3.RIGHT)
		pos[t + 1] = q + (k - q).normalized() * l_thigh
		rot[t + 1] = limb((f - k).normalized(), kout, Vector3.DOWN, Vector3.RIGHT)
		pos[t + 2] = pos[t + 1] + (f - k).normalized() * l_shin
		rot[t + 2] = rot[t + 1] * Basis(Vector3(0, 0, 1), -0.5)
		var toe := R_TOE if s == 0 else L_TOE
		pos[toe] = pos[t + 2] + rot[t + 2] * (joints[toe] - joints[t + 2])
		rot[toe] = rot[t + 2]
	_swing(dt)
	fresh = false
	_push(dt)
	_comb(dt)
