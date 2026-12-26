class_name Moves
extends RefCounted
## Fight choreography: keyed poses laid over the normal animation.
##
## Strikes follow Muay Thai: hips turn before the hand or shin arrives, and the standing foot pivots with them.
## Throws follow judo's three beats: break the balance, fit in, execute.
##
## Every track is a list of [time from 0 to 1, value] pairs.
##   rh, lh   hands: forward, up, right of the breastbone, leaning with the torso
##   rf, lf   feet: forward, height, right of where the body stands
##   rp       which way the right elbow points
##   bg, bd   the bat's handle and the way its barrel points
##   yaw      whole body turning right, in radians. twist: the chest alone
##   lean     torso forward, tilt: to the right, drop: hips down, hip: hips forward, lift: off the ground
##   rfp      toes up on the kicking foot. side: the shin leads, as in a roundhouse
##   hide     hands need to be empty
##   hold     hands are on the other person, claw: hands pull at what is round the neck. See Figure._contact
##   head     turned to the right, tipped back, tipped to the right, in radians
##   got_*    what the person on the receiving end does, in time with the move

const V := Vector3.ZERO

const SETS := {
	# Straight right off the back foot.
	"cross": {
		"twist": [[0.0, 0.0], [0.18, 0.45], [0.42, -0.80], [0.62, -0.60], [1.0, 0.0]],
		"lean": [[0.0, 0.0], [0.42, 0.22], [1.0, 0.0]],
		"hip": [[0.0, 0.0], [0.42, 0.10], [1.0, 0.0]],
		"rh": [[0.0, Vector3(0.24, -0.02, 0.15)], [0.18, Vector3(0.12, 0.05, 0.24)], [0.42, Vector3(0.70, 0.17, 0.02)], [0.60, Vector3(0.52, 0.12, 0.06)], [1.0, Vector3(0.26, 0.0, 0.13)]],
		"lh": [[0.0, Vector3(0.27, 0.08, -0.13)], [0.42, Vector3(0.19, 0.12, -0.13)], [1.0, Vector3(0.27, 0.06, -0.13)]],
		"lf": [[0.0, Vector3(0.12, 0.0, -0.13)], [0.30, Vector3(0.32, 0.0, -0.13)], [1.0, Vector3(0.14, 0.0, -0.13)]],
		"rf": [[0.0, Vector3(-0.14, 0.0, 0.13)], [0.42, Vector3(-0.24, 0.05, 0.11)], [1.0, Vector3(-0.12, 0.0, 0.13)]],
	},
	# Horizontal elbow: the hand folds to the chest and the hips throw the point of the elbow across.
	"elbow": {
		"twist": [[0.0, -0.35], [0.20, 0.60], [0.44, -1.05], [0.66, -0.80], [1.0, 0.0]],
		"lean": [[0.0, 0.05], [0.44, 0.26], [1.0, 0.0]],
		"hip": [[0.0, 0.05], [0.44, 0.14], [1.0, 0.0]],
		"rh": [[0.0, Vector3(0.26, 0.02, 0.14)], [0.20, Vector3(0.16, 0.12, 0.20)], [0.44, Vector3(0.30, 0.16, -0.12)], [0.66, Vector3(0.26, 0.12, -0.10)], [1.0, Vector3(0.26, 0.0, 0.13)]],
		"rp": [[0.0, Vector3(-0.3, -0.8, 0.5)], [0.20, Vector3(-0.2, 0.25, 1.0)], [0.44, Vector3(1.0, 0.25, 0.45)], [0.70, Vector3(0.6, -0.1, 0.8)], [1.0, Vector3(-0.3, -0.9, 0.4)]],
		"lh": [[0.0, Vector3(0.24, 0.08, -0.12)], [0.44, Vector3(0.16, 0.12, -0.14)], [1.0, Vector3(0.27, 0.06, -0.13)]],
		"lf": [[0.0, Vector3(0.20, 0.0, -0.13)], [0.44, Vector3(0.30, 0.0, -0.13)], [1.0, Vector3(0.14, 0.0, -0.13)]],
		"rf": [[0.0, Vector3(-0.16, 0.0, 0.13)], [0.44, Vector3(-0.18, 0.06, 0.10)], [1.0, Vector3(-0.12, 0.0, 0.13)]],
	},
	# Teep: knee up, then the hips drive the sole straight through.
	"teep": {
		"twist": [[0.0, 0.0], [0.24, 0.25], [0.46, -0.45], [1.0, 0.0]],
		"lean": [[0.0, 0.0], [0.24, -0.05], [0.46, -0.48], [0.62, -0.36], [1.0, 0.0]],
		"hip": [[0.0, 0.0], [0.24, 0.0], [0.46, 0.16], [1.0, 0.0]],
		"rf": [[0.0, Vector3(-0.14, 0.0, 0.13)], [0.24, Vector3(0.20, 0.55, 0.10)], [0.46, Vector3(0.92, 0.88, 0.02)], [0.62, Vector3(0.66, 0.74, 0.05)], [0.84, Vector3(0.22, 0.16, 0.12)], [1.0, Vector3(0.12, 0.0, 0.13)]],
		"rfp": [[0.0, 0.0], [0.24, 0.3], [0.46, 1.25], [0.70, 0.6], [1.0, 0.0]],
		"lf": [[0.0, Vector3(0.06, 0.0, -0.10)], [0.46, Vector3(0.02, 0.05, -0.05)], [1.0, Vector3(-0.04, 0.0, -0.12)]],
		"rh": [[0.0, Vector3(0.24, 0.02, 0.15)], [0.46, Vector3(0.05, -0.24, 0.30)], [1.0, Vector3(0.26, 0.0, 0.13)]],
		"lh": [[0.0, Vector3(0.27, 0.08, -0.13)], [0.46, Vector3(0.30, 0.10, -0.16)], [1.0, Vector3(0.27, 0.06, -0.13)]],
	},
	# Spinning roundhouse: chamber out to the side, pelvis whips round, shin lands, and the spin carries through.
	"roundhouse": {
		"yaw": [[0.0, 0.0], [0.16, 0.42], [0.34, -0.45], [0.47, -1.50], [0.62, -2.90], [0.82, -5.10], [1.0, -TAU]],
		"tilt": [[0.0, 0.0], [0.30, -0.18], [0.47, -0.62], [0.62, -0.30], [1.0, 0.0]],
		"lean": [[0.0, 0.0], [0.16, 0.12], [0.47, -0.10], [0.82, 0.18], [1.0, 0.0]],
		"rf": [[0.0, Vector3(-0.16, 0.0, 0.15)], [0.16, Vector3(-0.36, 0.05, 0.30)], [0.33, Vector3(0.02, 0.72, 0.62)], [0.47, Vector3(0.90, 1.02, 0.06)], [0.58, Vector3(0.62, 0.92, -0.62)], [0.72, Vector3(-0.20, 0.42, -0.66)], [0.86, Vector3(-0.34, 0.03, -0.08)], [1.0, Vector3(-0.12, 0.0, 0.15)]],
		"side": [[0.0, 0.0], [0.28, 0.6], [0.40, 1.0], [0.62, 1.0], [0.80, 0.0], [1.0, 0.0]],
		"lf": [[0.0, Vector3(0.10, 0.0, -0.12)], [0.20, Vector3(0.08, 0.0, -0.06)], [0.47, Vector3(0.05, 0.06, -0.03)], [0.80, Vector3(0.02, 0.0, 0.0)], [1.0, Vector3(0.12, 0.0, -0.12)]],
		"rh": [[0.0, Vector3(0.24, 0.02, 0.15)], [0.47, Vector3(-0.14, -0.18, 0.34)], [0.75, Vector3(0.18, -0.05, 0.26)], [1.0, Vector3(0.26, 0.0, 0.13)]],
		"lh": [[0.0, Vector3(0.27, 0.08, -0.13)], [0.47, Vector3(0.24, 0.14, -0.10)], [0.75, Vector3(0.10, 0.0, -0.36)], [1.0, Vector3(0.27, 0.06, -0.13)]],
	},
	# Off the run: both feet leave the ground and the heel goes through them.
	"thrust": {
		"yaw": [[0.0, 0.0], [0.20, 0.30], [0.42, -0.85], [0.70, -0.55], [1.0, 0.0]],
		"lean": [[0.0, 0.10], [0.22, 0.05], [0.42, -0.55], [0.60, -0.30], [1.0, 0.0]],
		"tilt": [[0.0, 0.0], [0.42, -0.35], [1.0, 0.0]],
		"hip": [[0.0, 0.0], [0.42, 0.24], [0.70, 0.10], [1.0, 0.0]],
		"lift": [[0.0, 0.0], [0.22, 0.06], [0.42, 0.20], [0.62, 0.05], [1.0, 0.0]],
		"rf": [[0.0, Vector3(-0.20, 0.0, 0.13)], [0.22, Vector3(0.12, 0.78, 0.18)], [0.42, Vector3(1.02, 1.14, 0.0)], [0.56, Vector3(0.86, 0.98, 0.0)], [0.80, Vector3(0.36, 0.10, 0.10)], [1.0, Vector3(0.14, 0.0, 0.13)]],
		"rfp": [[0.0, 0.0], [0.22, 0.4], [0.42, 1.20], [0.70, 0.4], [1.0, 0.0]],
		"lf": [[0.0, Vector3(0.14, 0.0, -0.10)], [0.22, Vector3(-0.02, 0.10, -0.08)], [0.42, Vector3(-0.10, 0.44, -0.06)], [0.66, Vector3(0.0, 0.06, -0.10)], [1.0, Vector3(-0.06, 0.0, -0.12)]],
		"rh": [[0.0, Vector3(0.20, 0.0, 0.18)], [0.42, Vector3(-0.12, -0.16, 0.32)], [1.0, Vector3(0.26, 0.0, 0.13)]],
		"lh": [[0.0, Vector3(0.27, 0.04, -0.14)], [0.42, Vector3(0.26, 0.12, -0.20)], [1.0, Vector3(0.27, 0.06, -0.13)]],
	},
	# Osoto gari: sleeve and lapel, step beside them, then reap the leg back as the chest drives through.
	"osoto": {
		"lean": [[0.0, 0.05], [0.28, -0.08], [0.44, 0.10], [0.58, 0.78], [0.78, 0.62], [1.0, 0.0]],
		"twist": [[0.0, 0.0], [0.28, 0.35], [0.58, -0.45], [1.0, 0.0]],
		"drop": [[0.0, 0.0], [0.28, 0.05], [0.58, 0.10], [0.80, 0.14], [1.0, 0.0]],
		"lf": [[0.0, Vector3(0.06, 0.0, -0.12)], [0.26, Vector3(0.36, 0.0, -0.24)], [0.80, Vector3(0.36, 0.0, -0.22)], [1.0, Vector3(0.12, 0.0, -0.12)]],
		"rf": [[0.0, Vector3(-0.10, 0.0, 0.14)], [0.28, Vector3(0.10, 0.12, 0.26)], [0.44, Vector3(0.74, 0.42, 0.24)], [0.58, Vector3(-0.10, 0.34, 0.16)], [0.70, Vector3(-0.42, 0.40, 0.14)], [0.90, Vector3(-0.10, 0.02, 0.15)], [1.0, Vector3(-0.08, 0.0, 0.14)]],
		"rh": [[0.0, Vector3(0.26, 0.0, 0.14)], [0.20, Vector3(0.46, 0.16, 0.12)], [0.40, Vector3(0.36, 0.14, 0.16)], [0.58, Vector3(0.56, 0.0, 0.02)], [0.75, Vector3(0.48, -0.12, 0.04)], [1.0, Vector3(0.26, 0.0, 0.13)]],
		"lh": [[0.0, Vector3(0.27, 0.06, -0.13)], [0.20, Vector3(0.44, 0.0, -0.18)], [0.40, Vector3(0.28, -0.12, -0.24)], [0.58, Vector3(0.34, -0.22, -0.20)], [1.0, Vector3(0.27, 0.06, -0.13)]],
		"hide": [[0.0, 1.0], [0.80, 1.0], [0.95, 0.0], [1.0, 0.0]],
	},
	# Seoi nage: turn in under the arm, knees bent, then straighten and bow so they go over the shoulder.
	"seoi": {
		"yaw": [[0.0, 0.0], [0.10, -0.2], [0.34, -PI], [0.80, -PI], [1.0, -PI]],
		"drop": [[0.0, 0.0], [0.30, 0.26], [0.42, 0.24], [0.58, 0.02], [0.75, 0.10], [1.0, 0.0]],
		"lean": [[0.0, 0.0], [0.34, 0.18], [0.46, 0.45], [0.62, 1.60], [0.78, 1.30], [1.0, 0.0]],
		"hip": [[0.0, 0.0], [0.46, -0.10], [0.62, -0.16], [1.0, 0.0]],
		"rh": [[0.0, Vector3(0.26, 0.0, 0.14)], [0.16, Vector3(0.44, 0.14, 0.06)], [0.36, Vector3(0.20, 0.24, 0.20)], [0.62, Vector3(0.42, 0.04, 0.10)], [0.80, Vector3(0.36, -0.10, 0.10)], [1.0, Vector3(0.26, 0.0, 0.13)]],
		"lh": [[0.0, Vector3(0.27, 0.06, -0.13)], [0.16, Vector3(0.44, 0.10, -0.10)], [0.36, Vector3(0.28, 0.18, 0.04)], [0.62, Vector3(0.40, -0.06, -0.06)], [1.0, Vector3(0.27, 0.06, -0.13)]],
		"hide": [[0.0, 1.0], [0.84, 1.0], [0.95, 0.0], [1.0, 0.0]],
	},
	# Suplex: arms locked round the waist, hips under, then arch and take them over the top.
	"suplex": {
		"lean": [[0.0, 0.1], [0.22, 0.42], [0.36, 0.20], [0.50, -0.55], [0.62, -2.10], [0.78, -1.90], [0.92, -0.3], [1.0, 0.0]],
		"drop": [[0.0, 0.0], [0.24, 0.22], [0.42, 0.04], [0.62, 0.30], [0.78, 0.34], [1.0, 0.0]],
		"hip": [[0.0, 0.0], [0.24, 0.02], [0.62, 0.26], [0.78, 0.24], [1.0, 0.0]],
		"rf": [[0.0, Vector3(-0.08, 0.0, 0.18)], [0.62, Vector3(0.0, 0.0, 0.22)], [1.0, Vector3(-0.10, 0.0, 0.13)]],
		"lf": [[0.0, Vector3(0.0, 0.0, -0.18)], [0.62, Vector3(0.04, 0.0, -0.22)], [1.0, Vector3(0.10, 0.0, -0.13)]],
		"rh": [[0.0, Vector3(0.26, 0.0, 0.14)], [0.20, Vector3(0.44, -0.16, 0.05)], [0.62, Vector3(0.42, -0.10, 0.05)], [0.78, Vector3(0.34, 0.05, 0.14)], [1.0, Vector3(0.26, 0.0, 0.13)]],
		"lh": [[0.0, Vector3(0.27, 0.06, -0.13)], [0.20, Vector3(0.46, -0.17, -0.05)], [0.62, Vector3(0.44, -0.11, -0.05)], [0.78, Vector3(0.34, 0.05, -0.14)], [1.0, Vector3(0.27, 0.06, -0.13)]],
		"hide": [[0.0, 1.0], [0.84, 1.0], [0.95, 0.0], [1.0, 0.0]],
	},
	# Bat, right to left, with the back foot turning over.
	"swing": {
		"twist": [[0.0, 0.0], [0.17, 0.75], [0.40, -0.55], [0.58, -1.20], [0.78, -0.80], [1.0, 0.0]],
		"lean": [[0.0, 0.0], [0.17, 0.02], [0.40, 0.18], [1.0, 0.0]],
		"hip": [[0.0, 0.0], [0.17, -0.06], [0.40, 0.12], [1.0, 0.0]],
		"lf": [[0.0, Vector3(0.10, 0.0, -0.14)], [0.17, Vector3(0.12, 0.10, -0.14)], [0.32, Vector3(0.36, 0.0, -0.14)], [1.0, Vector3(0.14, 0.0, -0.14)]],
		"rf": [[0.0, Vector3(-0.16, 0.0, 0.14)], [0.40, Vector3(-0.20, 0.06, 0.12)], [1.0, Vector3(-0.12, 0.0, 0.14)]],
		"bg": [[0.0, Vector3(0.14, 0.02, 0.22)], [0.17, Vector3(-0.02, 0.10, 0.32)], [0.30, Vector3(0.26, 0.04, 0.24)], [0.40, Vector3(0.44, 0.02, 0.04)], [0.54, Vector3(0.32, 0.06, -0.24)], [0.72, Vector3(0.12, 0.14, -0.26)], [1.0, Vector3(0.14, 0.02, 0.20)]],
		"bd": [[0.0, Vector3(-0.45, 0.80, 0.38)], [0.17, Vector3(-0.85, 0.45, 0.25)], [0.30, Vector3(0.10, 0.10, 1.0)], [0.40, Vector3(1.0, -0.02, 0.12)], [0.50, Vector3(0.45, 0.05, -1.0)], [0.64, Vector3(-0.65, 0.25, -0.75)], [0.80, Vector3(-0.75, 0.60, -0.10)], [1.0, Vector3(-0.45, 0.80, 0.38)]],
	},
	# Neck snap: step in, one hand across the jaw and one behind the skull, set, then wrench with the hips.
	"snap": {
		"twist": [[0.0, 0.0], [0.20, -0.18], [0.40, -0.30], [0.52, 0.72], [0.66, 0.60], [1.0, 0.0]],
		"lean": [[0.0, 0.0], [0.22, 0.16], [0.42, 0.10], [0.54, 0.20], [1.0, 0.0]],
		"drop": [[0.0, 0.0], [0.24, 0.02], [0.42, 0.05], [0.54, 0.12], [1.0, 0.0]],
		"lf": [[0.0, Vector3(0.10, 0.0, -0.13)], [0.22, Vector3(0.20, 0.0, -0.17)], [0.80, Vector3(0.20, 0.0, -0.17)], [1.0, Vector3(0.12, 0.0, -0.13)]],
		"rf": [[0.0, Vector3(-0.12, 0.0, 0.13)], [0.42, Vector3(-0.16, 0.0, 0.16)], [0.54, Vector3(-0.20, 0.05, 0.12)], [1.0, Vector3(-0.12, 0.0, 0.13)]],
		"rh": [[0.0, Vector3(0.28, 0.10, 0.18)], [0.62, Vector3(0.24, 0.18, 0.30)], [1.0, Vector3(0.26, 0.0, 0.13)]],
		"lh": [[0.0, Vector3(0.28, 0.14, -0.16)], [0.62, Vector3(0.34, 0.20, -0.10)], [1.0, Vector3(0.27, 0.06, -0.13)]],
		"hold": [[0.0, 0.0], [0.17, 1.0], [0.60, 1.0], [0.70, 0.0], [1.0, 0.0]],
		"hide": [[0.0, 1.0], [0.80, 1.0], [0.95, 0.0], [1.0, 0.0]],
	},
	"got_snap": {
		"lean": [[0.0, 0.0], [0.20, -0.14], [0.42, -0.20], [0.55, 0.06]],
		"drop": [[0.0, 0.0], [0.24, 0.05], [0.44, 0.09], [0.58, 0.20]],
		"head": [[0.0, Vector3.ZERO], [0.18, Vector3(-0.12, 0.10, 0.0)], [0.42, Vector3(-0.38, 0.16, 0.06)], [0.51, Vector3(1.38, 0.10, -0.22)], [1.0, Vector3(1.38, 0.10, -0.22)]],
		"rh": [[0.0, Vector3(0.20, -0.30, 0.22)], [0.26, Vector3(0.18, 0.10, 0.20)], [0.52, Vector3(0.22, -0.02, 0.26)]],
		"lh": [[0.0, Vector3(0.20, -0.30, -0.22)], [0.26, Vector3(0.16, 0.12, -0.18)], [0.52, Vector3(0.24, 0.02, -0.26)]],
		"hide": [[0.0, 1.0]],
	},
	# Rear choke: the arm goes round, the other locks it, then lean back and sink until they stop.
	"choke": {
		"lean": [[0.0, 0.05], [0.14, 0.20], [0.30, -0.16], [0.62, -0.24], [0.80, -0.06], [0.92, 0.10], [1.0, 0.0]],
		"twist": [[0.0, 0.0], [0.14, -0.55], [0.40, -0.42], [0.80, -0.36], [1.0, 0.0]],
		"tilt": [[0.0, 0.0], [0.36, -0.07], [0.50, 0.06], [0.64, -0.05], [0.85, 0.0], [1.0, 0.0]],
		"drop": [[0.0, 0.0], [0.24, 0.06], [0.50, 0.16], [0.74, 0.30], [0.86, 0.34], [1.0, 0.0]],
		"hip": [[0.0, 0.0], [0.30, 0.05], [0.80, 0.03], [1.0, 0.0]],
		"lf": [[0.0, Vector3(0.08, 0.0, -0.14)], [0.30, Vector3(0.04, 0.0, -0.24)], [0.86, Vector3(0.10, 0.0, -0.26)], [1.0, Vector3(0.12, 0.0, -0.13)]],
		"rf": [[0.0, Vector3(-0.12, 0.0, 0.14)], [0.30, Vector3(-0.26, 0.0, 0.22)], [0.86, Vector3(-0.34, 0.02, 0.22)], [1.0, Vector3(-0.12, 0.0, 0.13)]],
		"rh": [[0.0, Vector3(0.30, 0.12, 0.18)], [0.90, Vector3(0.30, 0.02, 0.08)], [1.0, Vector3(0.26, 0.0, 0.13)]],
		"lh": [[0.0, Vector3(0.26, 0.12, -0.18)], [0.90, Vector3(0.28, 0.02, -0.12)], [1.0, Vector3(0.27, 0.06, -0.13)]],
		"hold": [[0.0, 0.0], [0.13, 1.0], [0.82, 1.0], [0.90, 0.0], [1.0, 0.0]],
		"hide": [[0.0, 1.0], [0.84, 1.0], [0.95, 0.0], [1.0, 0.0]],
	},
	"got_choke": {
		"lean": [[0.0, 0.0], [0.14, -0.10], [0.30, -0.34], [0.62, -0.40], [0.80, -0.46]],
		"tilt": [[0.0, 0.0], [0.34, 0.10], [0.46, -0.12], [0.58, 0.08], [0.72, 0.0]],
		"drop": [[0.0, 0.0], [0.20, 0.03], [0.50, 0.20], [0.74, 0.42], [0.82, 0.50]],
		"hip": [[0.0, 0.0], [0.30, 0.10], [0.80, 0.16]],
		"head": [[0.0, Vector3.ZERO], [0.16, Vector3(0.0, 0.26, 0.0)], [0.40, Vector3(-0.18, 0.34, 0.10)], [0.54, Vector3(0.16, 0.30, -0.08)], [0.70, Vector3(0.05, 0.05, 0.12)], [0.82, Vector3(0.10, -0.42, 0.22)]],
		"rf": [[0.0, Vector3(0.05, 0.0, 0.13)], [0.28, Vector3(0.28, 0.02, 0.14)], [0.38, Vector3(0.44, 0.22, 0.12)], [0.48, Vector3(0.38, 0.02, 0.18)], [0.62, Vector3(0.52, 0.10, 0.16)], [0.82, Vector3(0.62, 0.03, 0.20)]],
		"lf": [[0.0, Vector3(-0.05, 0.0, -0.13)], [0.28, Vector3(0.16, 0.10, -0.12)], [0.42, Vector3(0.36, 0.02, -0.16)], [0.54, Vector3(0.50, 0.24, -0.14)], [0.66, Vector3(0.46, 0.03, -0.18)], [0.82, Vector3(0.56, 0.02, -0.18)]],
		"rh": [[0.0, Vector3(0.20, -0.30, 0.22)], [0.60, Vector3(0.18, 0.12, 0.10)], [0.80, Vector3(0.14, -0.44, 0.30)]],
		"lh": [[0.0, Vector3(0.20, -0.30, -0.22)], [0.60, Vector3(0.18, 0.12, -0.10)], [0.80, Vector3(0.10, -0.44, -0.30)]],
		"claw": [[0.0, 0.0], [0.12, 0.0], [0.22, 1.0], [0.62, 1.0], [0.74, 0.0], [1.0, 0.0]],
		"hide": [[0.0, 1.0]],
	},
	# The Broker's: the bat goes over the head, across the throat, and both hands haul it in.
	"bar": {
		"lean": [[0.0, 0.05], [0.16, 0.18], [0.34, -0.22], [0.66, -0.30], [0.84, -0.05], [1.0, 0.0]],
		"tilt": [[0.0, 0.0], [0.42, 0.08], [0.58, -0.08], [0.80, 0.0], [1.0, 0.0]],
		"drop": [[0.0, 0.0], [0.30, 0.05], [0.60, 0.12], [0.80, 0.22], [1.0, 0.0]],
		"hip": [[0.0, 0.0], [0.34, 0.10], [0.70, 0.10], [1.0, 0.0]],
		"lf": [[0.0, Vector3(0.10, 0.0, -0.14)], [0.30, Vector3(0.12, 0.0, -0.20)], [0.84, Vector3(0.12, 0.0, -0.20)], [1.0, Vector3(0.12, 0.0, -0.13)]],
		"rf": [[0.0, Vector3(-0.12, 0.0, 0.14)], [0.30, Vector3(-0.30, 0.0, 0.18)], [0.84, Vector3(-0.30, 0.0, 0.18)], [1.0, Vector3(-0.12, 0.0, 0.13)]],
		"bg": [[0.0, Vector3(0.20, 0.02, 0.20)], [0.10, Vector3(0.24, 0.36, 0.26)], [0.88, Vector3(0.26, 0.10, 0.24)], [1.0, Vector3(0.20, 0.0, 0.18)]],
		"bd": [[0.0, Vector3(-0.45, 0.80, 0.38)], [0.10, Vector3(0.20, 0.30, -0.95)], [0.88, Vector3(0.10, 0.40, -0.90)], [1.0, Vector3(-0.42, 0.88, 0.20)]],
		"hold": [[0.0, 0.0], [0.08, 0.0], [0.20, 1.0], [0.80, 1.0], [0.90, 0.0], [1.0, 0.0]],
	},
	"got_bar": {
		"lean": [[0.0, 0.0], [0.20, -0.14], [0.36, -0.38], [0.66, -0.44], [0.82, -0.36]],
		"tilt": [[0.0, 0.0], [0.40, -0.10], [0.54, 0.12], [0.70, 0.0]],
		"lift": [[0.0, 0.0], [0.34, 0.05], [0.60, 0.04], [0.76, 0.0]],
		"drop": [[0.0, 0.0], [0.50, 0.04], [0.70, 0.24], [0.82, 0.44]],
		"hip": [[0.0, 0.0], [0.36, 0.14], [0.80, 0.14]],
		"head": [[0.0, Vector3.ZERO], [0.22, Vector3(0.0, 0.36, 0.0)], [0.44, Vector3(0.22, 0.42, -0.10)], [0.58, Vector3(-0.22, 0.40, 0.10)], [0.72, Vector3(0.0, 0.10, 0.10)], [0.82, Vector3(0.0, -0.45, 0.20)]],
		"rf": [[0.0, Vector3(0.05, 0.0, 0.13)], [0.32, Vector3(0.22, 0.10, 0.15)], [0.42, Vector3(0.40, 0.34, 0.12)], [0.52, Vector3(0.26, 0.06, 0.18)], [0.64, Vector3(0.44, 0.22, 0.16)], [0.82, Vector3(0.50, 0.03, 0.20)]],
		"lf": [[0.0, Vector3(-0.05, 0.0, -0.13)], [0.32, Vector3(0.12, 0.06, -0.14)], [0.47, Vector3(0.42, 0.36, -0.14)], [0.58, Vector3(0.28, 0.08, -0.18)], [0.70, Vector3(0.40, 0.06, -0.18)], [0.82, Vector3(0.44, 0.02, -0.18)]],
		"rh": [[0.0, Vector3(0.20, -0.30, 0.22)], [0.60, Vector3(0.18, 0.12, 0.10)], [0.82, Vector3(0.12, -0.44, 0.30)]],
		"lh": [[0.0, Vector3(0.20, -0.30, -0.22)], [0.60, Vector3(0.18, 0.12, -0.10)], [0.82, Vector3(0.08, -0.44, -0.30)]],
		"claw": [[0.0, 0.0], [0.18, 0.0], [0.28, 1.0], [0.64, 1.0], [0.76, 0.0], [1.0, 0.0]],
		"hide": [[0.0, 1.0]],
	},
	# How people hold themselves while they are open to a finisher.
	"reel_leg": {
		"drop": [[0.0, 0.43]], "lean": [[0.0, 0.34]], "tilt": [[0.0, 0.10]], "twist": [[0.0, 0.25]],
		"lf": [[0.0, Vector3(0.24, 0.0, -0.15)]], "rf": [[0.0, Vector3(-0.44, 0.04, 0.13)]],
		"rh": [[0.0, Vector3(0.22, -0.46, 0.20)]], "lh": [[0.0, Vector3(0.30, -0.36, -0.10)]],
	},
	"reel_arm": {
		"drop": [[0.0, 0.08]], "lean": [[0.0, 0.34]], "tilt": [[0.0, 0.22]], "twist": [[0.0, 0.40]],
		"lh": [[0.0, Vector3(0.20, -0.04, 0.17)]], "rh": [[0.0, Vector3(0.10, -0.40, 0.18)]],
	},
	"reel_daze": {
		"drop": [[0.0, 0.10]], "lean": [[0.0, -0.10]], "twist": [[0.0, -0.20]],
		"lh": [[0.0, Vector3(0.20, 0.30, -0.05)]], "rh": [[0.0, Vector3(0.16, -0.32, 0.24)]],
	},
	"reel_down": {
		"drop": [[0.0, 0.60]], "lean": [[0.0, 1.45]], "hip": [[0.0, -0.20]],
		"rf": [[0.0, Vector3(-0.62, 0.04, 0.14)]], "lf": [[0.0, Vector3(-0.50, 0.04, -0.14)]],
		"rh": [[0.0, Vector3(0.40, 0.04, 0.22)]], "lh": [[0.0, Vector3(0.42, 0.02, -0.20)]],
	},
}

## Which way a thrown body turns over, and how high it is carried, against the time until it lands.
const CARRY := {
	"osoto": {"turn": [[0.0, 0.0], [0.45, 0.12], [0.75, 0.55], [1.0, 1.40]]},
	"seoi": {"turn": [[0.0, 0.0], [0.45, 0.10], [0.66, 0.80], [0.85, 2.40], [1.0, 3.90]], "mid": [[0.0, 0.95], [0.60, 1.02], [0.85, 0.95], [1.0, 0.35]], "arm": [[0.0, 0.42], [0.55, 0.26], [0.80, 0.55], [1.0, 0.85]]},
	"suplex": {"turn": [[0.0, 0.0], [0.40, 0.05], [0.66, 0.90], [0.86, 2.30], [1.0, 3.25]], "mid": [[0.0, 0.95], [0.60, 1.05], [0.86, 0.95], [1.0, 0.50]], "arm": [[0.0, 0.42], [0.55, 0.34], [0.80, 0.45], [1.0, 0.75]]},
}


## The value of a track at time t, passing smoothly through its keys.
static func track(keys: Array, t: float) -> Variant:
	var n := keys.size()
	if n == 1 or t <= keys[0][0]:
		return keys[0][1]
	if t >= keys[n - 1][0]:
		return keys[n - 1][1]
	var i := 0
	while t > keys[i + 1][0]:
		i += 1
	var a: Array = keys[i]
	var b: Array = keys[i + 1]
	var pre: Array = keys[maxi(i - 1, 0)]
	var post: Array = keys[mini(i + 2, n - 1)]
	var span: float = b[0] - a[0]
	var k: float = (t - a[0]) / span
	# Times are measured from key a; a missing neighbour stands in as a held pose.
	var pt: float = pre[0] - a[0] if i > 0 else -span
	var qt: float = post[0] - a[0] if i + 2 < n else span * 2.0
	if a[1] is Vector3:
		return (a[1] as Vector3).cubic_interpolate_in_time(b[1], pre[1], post[1], k, span, pt, qt)
	return cubic_interpolate_in_time(a[1], b[1], pre[1], post[1], k, span, pt, qt)


## Every track of a move at once. `w` is how strongly it replaces the normal pose.
static func at(name: String, t: float, w := -1.0) -> Dictionary:
	var out := {}
	for k: String in SETS[name]:
		out[k] = track(SETS[name][k], t)
	for k: String in ["hold", "claw"]:
		if out.has(k):
			out[k] = clampf(out[k], 0.0, 1.0)      # the smooth curve overshoots a held value
	# Whoever is on the receiving end does not get back up, so their pose holds to the end.
	out.w = w if w >= 0.0 else smoothstep(0.0, 0.10, t) * (1.0 if name.begins_with("got_") else 1.0 - smoothstep(0.86, 1.0, t))
	return out


## Sends a body on its way when the move lands. dir is the way the attacker faces.
static func launch(doll: Ragdoll, move: String, dir: Vector3, power := -1.0) -> void:
	var left := dir.rotated(Vector3.UP, PI * 0.5)
	match move:
		"roundhouse": doll.strike(doll.p[Ragdoll.HEAD], (dir * 0.8 + left * 0.75).normalized(), power if power > 0.0 else 13.0, 0.42, 1.4)
		"thrust": doll.strike((doll.p[Ragdoll.SH_R] + doll.p[Ragdoll.HIP_L]) * 0.5, dir, power if power > 0.0 else 17.0, 0.55, 1.2)
		"swing": doll.strike(doll.p[Ragdoll.HEAD], (dir * 0.7 + left * 0.8).normalized(), power if power > 0.0 else 14.0, 0.34, 1.0)
		"snap":
			doll.strike(doll.p[Ragdoll.HEAD], left * -1.0, 2.6, 0.08)
		"choke", "bar": doll.strike(doll.p[Ragdoll.NECK], (dir * 0.3 + Vector3.DOWN).normalized(), 1.2, 0.5)
		"osoto": doll.strike(doll.p[Ragdoll.NECK], (dir * 0.35 + Vector3.DOWN).normalized(), 7.0, 0.55)
		"seoi", "suplex": doll.strike(doll.p[Ragdoll.NECK], (-dir * 0.45 + Vector3.DOWN).normalized(), 7.0, 0.75)
