class_name LakeGait
extends RefCounted
## How somebody at the Lake walks and runs: with the foot standing still on the ground.
##
## The game's own walk is a pair of scissors, one sine for both legs, forward and back by the
## same way. On a drawn figure that is a rhythm; on a photographed one it is a man skating.
## Here a leg does what a leg does: it is put down in front, stays where it was put while the
## body goes over it, pushes off, and comes forward through the air with its knee bent.
##
## So that the foot does stay, the step is measured in ground and not in time: STRIDE is how
## far one takes him, and where he stands says where he is in it (phase()).
##
## Presentation only. It moves the points of a rig that has been built (PlayerArt, PatrolArt)
## and nothing else reads them. tools/lake/pose_dump.gd films through this same file, so the
## pictures and what asks for them agree.

enum Kind { WALK, RUN, MARCH }

## Units of ground to one step of both feet.
## Long ones: at the length his legs would take by themselves he made six a second, running,
## and pattered. A monk in a long habit glides.
const STRIDE: Array[float] = [19.0, 44.0, 13.1]
## The share of it a foot is on the ground: under a half there is a moment on neither.
const STANDS: Array[float] = [0.56, 0.28, 0.58]
## How far in front the foot comes down, and as far behind it leaves.
const REACH: Array[float] = [4.75, 5.5, 3.4]
const LIFT: Array[float] = [1.2, 3.3, 1.3]
## The hips go up and down twice a step: over the standing leg in a walk, off it in a run.
const BOB: Array[float] = [0.12, -0.25, 0.35]
const ARM: Array[float] = [0.2, 0.26, 0.3]
const FREE_ARM: Array[float] = [0.26, 0.42, 0.4]
## A runner's free arm is bent.
const FREE_LENGTH: Array[float] = [5.6, 4.7, 5.0]

const BODY: Array[StringName] = [
	&"_hip", &"_waist", &"_belt", &"_chest", &"_shoulder", &"_head", &"_hand_front", &"_hand_back",
]


static func phase(kind: Kind, x: float, facing: float) -> float:
	return fposmod(x * facing / STRIDE[kind], 1.0)


## Which step of the ground it is that `him` is on, walking or running: a foot comes down
## where it changes (PlayerAudio.footfall).
static func footfall(him: Player) -> int:
	var kind := Kind.RUN if him.state == Player.State.RUN else Kind.WALK
	return floori(him.position.x * him.facing / STRIDE[kind] * 2.0)


## Where a foot is, `at` of the way through its step: forward of the hips, and down.
static func foot(kind: Kind, at: float) -> Vector2:
	var stands := STANDS[kind]
	var reach := REACH[kind]
	if at < stands:
		return Vector2(lerpf(reach, -reach, at / stands), 0.0)
	var swing := (at - stands) / (1.0 - stands)
	# High soon after it leaves: the heel comes up behind him before the knee comes through.
	return Vector2(lerpf(-reach, reach, smoothstep(0.0, 1.0, swing)),
		-LIFT[kind] * sin(PI * pow(swing, 0.75)))


## How far the toes point down, in degrees: heel first, flat, and off the ball of the foot.
static func pitch(kind: Kind, at: float) -> float:
	var stands := STANDS[kind]
	var push := 46.0 if kind == Kind.RUN else 34.0
	if at < stands:
		var gone := at / stands
		return lerpf(-14.0, 0.0, smoothstep(0.0, 0.25, gone)) + push * smoothstep(0.55, 1.0, gone)
	return lerpf(push, -14.0, smoothstep(0.1, 0.95, (at - stands) / (1.0 - stands)))


## Puts the rig of `art` that far into a step, `much` of the way from how it stood. With
## `arms` they swing too; without, they are busy with a sword.
static func put(art: Node2D, facing: float, kind: Kind, at: float, much: float,
		arms: bool) -> void:
	var stands := STANDS[kind]
	var bob := BOB[kind] * cos(TAU * 2.0 * (at - stands * 0.5)) * -much
	for field: StringName in BODY:
		if field in art:
			var point: Vector2 = art.get(field)
			art.set(field, point + Vector2(0.0, bob))
	var hip: Vector2 = art.get(&"_hip")
	var feet: Array[Vector2] = [foot(kind, at), foot(kind, fposmod(at + 0.5, 1.0))]
	var names: Array[StringName] = [&"_foot_front", &"_foot_back"]
	var knees: Array[StringName] = [&"_knee_front", &"_knee_back"]
	for i: int in 2:
		var there := Vector2(feet[i].x * facing, feet[i].y)
		_draw_to(art, names[i], there, much)
		_draw_to(art, knees[i], (hip + there) * 0.5 + Vector2(2.4 * facing, -0.4), much)
	if not arms:
		return
	var shoulder: Vector2 = art.get(&"_shoulder")
	var ahead := feet[0].x / REACH[kind]
	var front := 1.3 + ahead * ARM[kind]
	var back := 1.45 - ahead * FREE_ARM[kind]
	_draw_to(art, &"_hand_back", shoulder + Vector2(cos(back) * facing, sin(back))
		* FREE_LENGTH[kind], much)
	if kind != Kind.MARCH:
		_draw_to(art, &"_hand_front", shoulder + Vector2(cos(front) * facing, sin(front)) * 5.7,
			much)


static func _draw_to(art: Node2D, field: StringName, there: Vector2, much: float) -> void:
	var now: Vector2 = art.get(field)
	art.set(field, now.lerp(there, much))
