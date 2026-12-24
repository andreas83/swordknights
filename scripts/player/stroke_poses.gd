class_name StrokePoses
extends RefCounted
## What each stroke of the prince's sword looks like, as keys on a timeline.
##
## There was one swing, a formula with two curves in it, and it was drawn for every press of
## the button: the same arc, the same lunge, the same drift back to where it began. However
## good one stroke is, the third in a row is a pump handle. So a stroke is data here, and
## there are thirteen of them (PrinceStrokes says which one a press is).
##
## ## What they have in common, because the fight depends on it
##
## Tuning.ATTACK_TIME is the whole commitment and Player.attack_rect() is live from LIVE_FROM
## to LIVE_TO of it, for every stroke. Times below are in shares of ATTACK_TIME, so the
## promise can be read off the table: wound up by 0.2, across the front inside the live
## part, and spent by 0.7. tests/unit/test_strokes.gd holds each row to it. A stroke may
## differ in everything the eye reads and in nothing a guard can feel.
##
## ## How one is written
##
## Wind-up, cut, follow-through, rest: four or five keys, and the ease into each. The cut is
## OUT -- fast off the mark and slowing -- which is the snap; the key after it goes past
## where the cut was aimed and the last one comes back a little, which is the settle. A key
## names only the fields it changes. Angles are written through, never wrapped, so the way
## round the blade goes is the way the numbers go.
##
## The first key is already the wind-up and never the guard: PoseBlend brings the figure
## there from wherever the last stroke left it, so the end of one is the start of the next
## without a row for every pair.
##
## Pure functions of the stroke's clock, like every pose, so a replay draws the same frames.

enum Kind {
	CUT, BACKHAND, TURN, THRUST, PASS, LOW, LOW_BACK, RIPOSTE, RISE, CHOP,
	AIR_WHEEL, AIR_CLEAVE, AIR_RISE,
}
## Straight to the next key; there slowly and away slowly; fast and slowing.
enum Ease { LINE, SOFT, OUT }

## The live part of Player.attack_rect(), in shares of the stroke.
const LIVE_FROM := 0.25
const LIVE_TO := 0.8
## After the commitment is over he stands in guard this long before the blade goes down
## again, and takes this long over it. Drawing only: he can already do anything.
const TO_GUARD := 0.7
const GUARD_UNTIL := 3.0
const LOWERED_BY := 4.0

const AIR: Array[Kind] = [Kind.AIR_WHEEL, Kind.AIR_CLEAVE, Kind.AIR_RISE]
const LOWS: Array[Kind] = [Kind.LOW, Kind.LOW_BACK]
## The ones that go along the blade and not across it.
const POINTS: Array[Kind] = [Kind.THRUST, Kind.RIPOSTE]

const FOLD := Tuning.BODY_HEIGHT - Tuning.CROUCH_HEIGHT

## What a stroke is until a key says otherwise. `skim` keeps the blade out of the floor.
const BASE := {
	"squash": 1.0, "sink": 0.0, "lean": 0.0, "hips": 0.0, "bob": 0.0, "dangle": 0.0,
	"stride": 0.0, "stance": 1.4, "knee": 0.0, "shadow_spread": 0.6, "head_push": 0.0,
	"yaw": 0.0, "arm_a": 0.0, "arm_a_len": 6.6, "arm_b": 2.4, "arm_b_len": 5.6,
	"blade": 0.0, "blade_len": 11.0, "skim": 1.0,
}

## The fencer's guard: sideways on, knees soft, point at the other one's face and the free
## hand up behind for balance.
const GUARD := {
	"squash": 0.98, "sink": 1.0, "lean": 0.2, "hips": 0.2, "stride": 1.4, "stance": 1.7,
	"knee": -0.3, "arm_a": 0.55, "arm_a_len": 5.8, "arm_b": -2.55, "arm_b_len": 5.4,
	"blade": -0.55, "blade_len": 10.0, "skim": 1.0,
}
## What the guard keeps of itself while the legs are busy with something else.
const ARMS: Array[String] = [
	"arm_a", "arm_a_len", "arm_b", "arm_b_len", "blade", "blade_len", "skim",
]

const KEYS := {
	# From over the shoulder down across the front, the front foot stepping into it.
	Kind.CUT: [
		[0.0, Ease.LINE, {"lean": -1.6, "hips": -1.0, "sink": 0.4, "stride": -0.8, "knee": 1.0,
			"arm_a": -2.3, "blade": -2.8, "arm_b": 0.2}],
		[0.2, Ease.SOFT, {"lean": -2.6, "hips": -1.6, "sink": 0.9, "stride": -0.2, "knee": 2.2,
			"arm_a": -2.6, "blade": -3.5}],
		[0.46, Ease.OUT, {"squash": 0.98, "lean": 4.2, "hips": 1.6, "sink": 2.2, "stride": 4.2,
			"stance": 1.9, "knee": -0.6, "arm_a": 0.35, "arm_a_len": 7.5, "blade": 0.55,
			"arm_b": 2.5, "shadow_spread": 1.4}],
		[0.64, Ease.OUT, {"lean": 5.0, "sink": 2.9, "arm_a": 0.75, "blade": 1.05, "arm_b": 3.4,
			"arm_b_len": 6.4}],
		[1.0, Ease.SOFT, {"lean": 4.2, "sink": 2.5, "arm_a": 0.95, "arm_a_len": 7.0, "blade": 1.3}],
	],
	# Back up the way it came, and the rear foot passes the front one.
	Kind.BACKHAND: [
		[0.0, Ease.LINE, {"lean": 2.8, "hips": 0.4, "sink": 2.6, "stride": 2.6, "stance": 1.6,
			"arm_a": 1.7, "arm_a_len": 6.0, "blade": 2.3, "blade_len": 9.0, "arm_b": 0.9,
			"arm_b_len": 4.6}],
		[0.2, Ease.SOFT, {"lean": 1.0, "hips": -0.6, "sink": 3.4, "stride": 1.0, "arm_a": 2.1,
			"blade": 2.9, "arm_b": 0.5}],
		[0.34, Ease.LINE, {"lean": 2.6, "sink": 2.4, "stride": -1.4, "stance": 0.8, "arm_a": 1.0,
			"blade": 1.2}],
		[0.48, Ease.OUT, {"squash": 1.04, "lean": 3.6, "hips": 1.4, "sink": 0.6, "stride": -3.8,
			"stance": 0.3, "arm_a": -0.3, "arm_a_len": 7.7, "blade": -0.4, "blade_len": 11.5,
			"arm_b": 2.2, "arm_b_len": 6.2}],
		[0.66, Ease.OUT, {"squash": 1.06, "lean": 2.4, "sink": 0.0, "arm_a": -1.15, "blade": -1.6,
			"arm_b": 2.6}],
		[1.0, Ease.SOFT, {"squash": 1.02, "lean": 1.4, "sink": 0.6, "arm_a": -1.5, "blade": -2.3}],
	],
	# Once round on the ball of the foot, both arms out, and down into a long stance.
	Kind.TURN: [
		[0.0, Ease.LINE, {"squash": 1.04, "yaw": 1.5, "sink": 0.6, "stride": 0.4, "stance": 0.7,
			"knee": 1.6, "arm_a": 0.0, "arm_a_len": 5.8, "blade": 0.05, "arm_b": 3.0}],
		[0.22, Ease.LINE, {"yaw": 3.5, "sink": 1.4, "knee": 2.6}],
		[0.48, Ease.OUT, {"squash": 0.97, "yaw": TAU, "sink": 3.8, "lean": 4.2, "hips": 1.0,
			"stride": 4.8, "stance": 2.2, "knee": -1.2, "arm_a": 0.05, "arm_a_len": 7.8,
			"blade": 0.1, "blade_len": 12.0, "arm_b": 3.3, "arm_b_len": 6.8, "shadow_spread": 2.0}],
		[0.68, Ease.OUT, {"yaw": TAU + 0.75, "arm_a": -0.05, "blade": -0.05, "sink": 4.2}],
		[1.0, Ease.SOFT, {"yaw": TAU + 0.55, "lean": 3.8, "sink": 3.6}],
	],
	# The hand drawn back to the hip, then everything in one line behind the point.
	Kind.THRUST: [
		[0.0, Ease.LINE, {"lean": -1.2, "hips": -1.4, "sink": 1.6, "stride": 0.6, "stance": 1.6,
			"knee": 1.0, "arm_a": 2.2, "arm_a_len": 4.6, "blade": -0.2, "arm_b": -0.5}],
		[0.2, Ease.SOFT, {"lean": -2.4, "hips": -2.2, "sink": 2.3, "knee": 2.6, "arm_a": 2.6,
			"arm_a_len": 5.4, "blade": -0.06, "arm_b": -0.2}],
		[0.4, Ease.OUT, {"squash": 0.96, "lean": 6.4, "hips": 2.4, "sink": 3.9, "stride": 6.0,
			"stance": 1.8, "knee": -1.4, "arm_a": 0.02, "arm_a_len": 8.2, "blade": 0.03,
			"blade_len": 11.5, "arm_b": 2.8, "arm_b_len": 7.0, "shadow_spread": 2.2}],
		[0.72, Ease.SOFT, {"lean": 6.8, "sink": 4.2}],
		[1.0, Ease.SOFT, {"lean": 4.4, "hips": 1.0, "sink": 2.9, "stride": 4.4, "arm_a": 0.35,
			"arm_a_len": 6.6, "blade": -0.25}],
	],
	# Out of a run: the blade trailing, then flat past the front and up as he goes by.
	Kind.PASS: [
		[0.0, Ease.LINE, {"lean": 3.0, "sink": 1.6, "stride": -2.4, "stance": 0.4, "knee": 1.0,
			"arm_a": 2.5, "arm_a_len": 6.8, "blade": 2.95, "arm_b": 0.3}],
		[0.2, Ease.SOFT, {"lean": 4.0, "sink": 2.8, "stride": 0.8, "arm_a": 2.8, "blade": 3.25}],
		[0.33, Ease.LINE, {"lean": 5.0, "stride": 3.4, "arm_a": 1.4, "arm_a_len": 4.4,
			"blade": 1.5, "blade_len": 6.0}],
		[0.46, Ease.OUT, {"squash": 0.97, "lean": 6.0, "hips": 1.6, "sink": 3.4, "stride": 5.6,
			"stance": 1.2, "knee": -0.8, "arm_a": 0.2, "arm_a_len": 7.8, "blade": 0.0,
			"blade_len": 11.5, "arm_b": 3.4, "arm_b_len": 6.8, "shadow_spread": 1.8}],
		[0.68, Ease.OUT, {"lean": 4.6, "sink": 2.0, "arm_a": -0.8, "blade": -1.3}],
		[1.0, Ease.SOFT, {"lean": 2.6, "sink": 1.2, "stride": 3.4, "arm_a": -1.3, "blade": -2.1}],
	],
	# Down where he crouches: along the floor, and back over it.
	Kind.LOW: [
		[0.0, Ease.LINE, {"sink": FOLD, "lean": 0.2, "stance": 1.8, "knee": -1.2, "arm_a": 2.5,
			"arm_a_len": 5.4, "blade": 2.95, "arm_b": 0.5, "arm_b_len": 4.6, "shadow_spread": 2.0}],
		[0.2, Ease.SOFT, {"lean": -1.0, "arm_a": 2.8, "blade": 3.2}],
		[0.33, Ease.LINE, {"lean": 1.4, "arm_a": 1.2, "arm_a_len": 3.4, "blade": 1.3,
			"blade_len": 6.0}],
		[0.46, Ease.OUT, {"lean": 4.4, "stride": 3.6, "arm_a": 0.3, "arm_a_len": 7.4, "blade": 0.1,
			"blade_len": 11.5, "arm_b": 3.3, "arm_b_len": 6.0}],
		[0.66, Ease.OUT, {"arm_a": -0.3, "blade": -0.6}],
		[1.0, Ease.SOFT, {"lean": 3.0, "arm_a": -0.5, "blade": -0.95}],
	],
	Kind.LOW_BACK: [
		[0.0, Ease.LINE, {"sink": FOLD - 0.6, "lean": 0.6, "stance": 1.8, "knee": -1.0,
			"arm_a": -1.7, "arm_a_len": 5.8, "blade": -2.3, "arm_b": 0.4, "arm_b_len": 4.8,
			"shadow_spread": 2.0}],
		[0.2, Ease.SOFT, {"lean": -0.6, "arm_a": -2.1, "blade": -3.0}],
		[0.46, Ease.OUT, {"sink": FOLD + 0.2, "lean": 4.8, "stride": 4.0, "arm_a": 0.0,
			"arm_a_len": 7.6, "blade": 0.25, "blade_len": 11.5, "arm_b": 3.0, "arm_b_len": 6.2}],
		[0.66, Ease.OUT, {"arm_a": 0.35, "blade": 0.6}],
		[1.0, Ease.SOFT, {"lean": 3.6, "arm_a": 0.6, "blade": 0.9}],
	],
	# From under the high guard: the hand stays up and the point drops over the other's arm.
	Kind.RIPOSTE: [
		[0.0, Ease.LINE, {"lean": -1.6, "hips": -1.2, "sink": 0.6, "stride": -0.6, "stance": 1.6,
			"knee": 1.4, "arm_a": -1.8, "arm_a_len": 5.8, "blade": 0.05, "arm_b": -2.1}],
		[0.2, Ease.SOFT, {"lean": -2.8, "hips": -1.8, "knee": 3.2, "arm_a": -2.3, "arm_a_len": 5.4,
			"blade": 0.3}],
		[0.4, Ease.OUT, {"squash": 1.0, "lean": 6.0, "hips": 2.0, "sink": 2.4, "stride": 5.6,
			"stance": 1.8, "knee": -0.8, "arm_a": -0.42, "arm_a_len": 8.2, "blade": 0.42,
			"blade_len": 12.0, "arm_b": 2.7, "arm_b_len": 6.8, "shadow_spread": 1.8}],
		[0.72, Ease.SOFT, {"lean": 6.4, "sink": 2.8, "blade": 0.46}],
		[1.0, Ease.SOFT, {"lean": 4.0, "sink": 2.0, "stride": 4.4, "arm_a": 0.2, "arm_a_len": 7.0,
			"blade": 0.6}],
	],
	# Out of a crouch or a roll, at somebody above: the legs do it.
	Kind.RISE: [
		[0.0, Ease.LINE, {"sink": 4.6, "lean": 1.4, "stance": 1.7, "knee": -1.0, "arm_a": 1.9,
			"arm_a_len": 6.0, "blade": 2.5, "blade_len": 9.0, "arm_b": 2.1, "arm_b_len": 5.0}],
		[0.2, Ease.SOFT, {"sink": 6.0, "lean": 0.4, "arm_a": 2.2, "arm_b": 2.4, "blade": 2.9}],
		[0.32, Ease.LINE, {"sink": 5.0, "lean": 2.2, "arm_a": 0.9, "arm_b": 1.2, "blade": 1.0}],
		[0.42, Ease.LINE, {"sink": 3.6, "lean": 3.4, "hips": 1.4, "stride": 1.6, "arm_a": 0.1,
			"arm_a_len": 7.6, "arm_b": 0.4, "arm_b_len": 6.4, "blade": 0.0, "blade_len": 12.0}],
		[0.62, Ease.OUT, {"squash": 1.14, "sink": -0.6, "lean": 1.6, "hips": 0.6, "stride": 0.6,
			"stance": 0.8, "bob": -1.0, "arm_a": -1.35, "arm_b": -1.1, "blade": -1.5}],
		[1.0, Ease.SOFT, {"squash": 1.04, "lean": 0.6, "bob": 0.0, "arm_a": -1.55, "arm_b": -1.35,
			"blade": -1.9}],
	],
	# Both hands on it, straight down on something small, the knees going with it.
	Kind.CHOP: [
		[0.0, Ease.LINE, {"squash": 1.05, "lean": -0.8, "stride": 0.4, "arm_a": -1.8,
			"arm_b": -1.65, "arm_b_len": 6.2, "blade": -2.4}],
		[0.2, Ease.SOFT, {"squash": 1.1, "lean": -1.8, "arm_a": -2.1, "arm_b": -1.95,
			"blade": -3.0}],
		[0.46, Ease.OUT, {"squash": 0.92, "sink": 4.4, "lean": 4.4, "hips": -0.6, "stride": 3.4,
			"stance": 2.1, "knee": -1.6, "arm_a": 0.4, "arm_a_len": 7.4, "arm_b": 0.55,
			"arm_b_len": 6.8, "blade": 0.5, "shadow_spread": 2.4}],
		[0.62, Ease.OUT, {"sink": 5.4, "arm_a": 0.6, "arm_b": 0.75, "blade": 0.72}],
		[1.0, Ease.SOFT, {"sink": 5.0}],
	],
	# The somersault with a sword in it: Acrobatics turns him, this holds the blade out.
	Kind.AIR_WHEEL: [
		[0.0, Ease.LINE, {"squash": 1.06, "lean": -0.8, "dangle": -1.6, "stride": 1.6,
			"stance": 0.6, "knee": 4.4, "arm_a": -2.3, "arm_a_len": 6.8, "arm_b": -0.6,
			"arm_b_len": 5.8, "blade": -2.5, "blade_len": 12.0, "skim": 0.0}],
		[0.16, Ease.LINE, {}],
		[0.5, Ease.SOFT, {"squash": 0.98, "lean": 3.2, "dangle": -2.8, "stride": 3.0,
			"knee": 3.6, "arm_a": 1.2, "arm_b": 2.2, "blade": 1.2}],
		[1.0, Ease.SOFT, {"arm_a": 0.8, "blade": 0.7}],
	],
	# Both hands, from behind the head to past the feet, and the legs kicked back against it.
	Kind.AIR_CLEAVE: [
		[0.0, Ease.LINE, {"squash": 1.08, "lean": -1.6, "dangle": -1.4, "stride": -0.6,
			"stance": 0.6, "knee": 2.6, "arm_a": -2.2, "arm_a_len": 6.8, "arm_b": -1.95,
			"arm_b_len": 6.4, "blade": -2.9, "blade_len": 12.0, "skim": 0.0}],
		[0.2, Ease.SOFT, {"squash": 1.12, "lean": -3.0, "stride": 1.6, "arm_a": -2.6,
			"arm_b": -2.35, "blade": -3.7}],
		[0.48, Ease.OUT, {"squash": 0.98, "lean": 4.8, "hips": -1.0, "dangle": -3.4,
			"stride": -3.4, "knee": 1.4, "arm_a": 0.5, "arm_a_len": 7.6, "arm_b": 0.75,
			"arm_b_len": 6.8, "blade": 0.7}],
		[0.68, Ease.OUT, {"lean": 5.2, "arm_a": 1.0, "arm_b": 1.2, "blade": 1.4}],
		[1.0, Ease.SOFT, {"lean": 3.6, "dangle": -2.0, "arm_a": 1.15, "arm_b": 1.4, "blade": 1.7}],
	],
	# The other way up, at somebody over him, the body drawn out after the point.
	Kind.AIR_RISE: [
		[0.0, Ease.LINE, {"lean": 1.4, "dangle": -3.4, "stride": 1.8, "stance": 0.5, "knee": 4.6,
			"arm_a": 1.7, "arm_a_len": 6.2, "blade": 2.3, "arm_b": 0.6, "skim": 0.0}],
		[0.2, Ease.SOFT, {"lean": 0.4, "dangle": -4.0, "arm_a": 2.1, "blade": 2.9}],
		[0.46, Ease.OUT, {"squash": 1.1, "lean": 3.0, "dangle": -0.6, "stride": -1.8, "knee": 1.6,
			"arm_a": -0.2, "arm_a_len": 7.6, "blade": -0.25, "blade_len": 12.0, "arm_b": 2.2,
			"arm_b_len": 6.4}],
		[0.68, Ease.OUT, {"squash": 1.14, "lean": 1.8, "dangle": 0.0, "arm_a": -1.2,
			"blade": -1.45}],
		[1.0, Ease.SOFT, {"squash": 1.05, "arm_a": -1.5, "blade": -2.1}],
	],
}

## KEYS with every key made whole, so that sampling one is one pass over its fields.
static var _whole := {}


## The figure `t` seconds into the stroke. It may be past the end of it: the stroke's last
## key, on its way to the guard.
static func at(kind: Kind, t: float) -> Dictionary:
	var p := maxf(0.0, t / Tuning.ATTACK_TIME)
	var out := _sample(_keys_of(kind), p)
	if p > 1.0:
		var home := GUARD.duplicate()
		if kind in LOWS:
			home["sink"] = FOLD
		out = PoseBlend.eased(out, _filled(home), smoothstep(0.0, TO_GUARD, p - 1.0), true)
	out["blade_hot"] = 1.0 if p > LIVE_FROM - 0.03 and p < LIVE_TO + 0.02 else 0.0
	if not is_zero_approx(float(out["yaw"])):
		out["face"] = cos(float(out["yaw"]))
	return out


## A slash that came down on its feet: the arms go on with it and the legs stand.
static func landed(pose: Dictionary, t: float) -> Dictionary:
	var out := pose.duplicate()
	var give := 1.0 - smoothstep(0.6, 1.4, t / Tuning.ATTACK_TIME)
	out.merge({"dangle": 0.0, "knee": -0.6, "stance": 2.0, "stride": 1.6, "sink": 2.6 * give + 0.6,
		"squash": 0.97, "hips": 0.0, "skim": 1.0, "shadow_spread": 1.4}, true)
	return out


## `pose`, the state he is in now, with what is left of the last stroke over it: all of him
## while he stands, his arms only while his legs are taking him somewhere.
static func over(pose: Dictionary, kind: Kind, t: float, standing: bool) -> Dictionary:
	var p := t / Tuning.ATTACK_TIME
	var gone := smoothstep(GUARD_UNTIL, LOWERED_BY, p) if standing else smoothstep(1.0, 2.2, p)
	if gone >= 1.0:
		return pose
	var left := at(kind, t)
	if not standing:
		var arms := {}
		for field: String in ARMS:
			arms[field] = left[field]
		left = arms
	var out := pose.duplicate()
	out["blade_hot"] = 0.0
	left.erase("blade_hot")
	out.merge(PoseBlend.eased(left, _only(pose, left), gone, true), true)
	return out


static func _only(pose: Dictionary, fields: Dictionary) -> Dictionary:
	var out := {}
	for field: String in fields:
		out[field] = pose.get(field, fields[field])
	return out


static func _filled(over_base: Dictionary) -> Dictionary:
	var out := BASE.duplicate()
	out.merge(over_base, true)
	return out


static func _keys_of(kind: Kind) -> Array:
	if not _whole.has(kind):
		var whole: Array = []
		var so_far := BASE
		for key: Array in KEYS[kind]:
			so_far = so_far.duplicate()
			so_far.merge(key[2] as Dictionary, true)
			whole.append([key[0], key[1], so_far])
		_whole[kind] = whole
	return _whole[kind]


static func _sample(keys: Array, p: float) -> Dictionary:
	var last := keys.size() - 1
	var i := 0
	while i < last and float(keys[i + 1][0]) <= p:
		i += 1
	var from: Dictionary = keys[i][2]
	if i == last:
		return from.duplicate()
	var to: Dictionary = keys[i + 1][2]
	var start := float(keys[i][0])
	var w := clampf((p - start) / (float(keys[i + 1][0]) - start), 0.0, 1.0)
	match int(keys[i + 1][1]):
		Ease.SOFT:
			w = smoothstep(0.0, 1.0, w)
		Ease.OUT:
			w = 1.0 - (1.0 - w) * (1.0 - w)
	var out := {}
	for field: String in to:
		out[field] = lerpf(float(from[field]), float(to[field]), w)
	return out
