class_name ExecutionPoses
extends RefCounted
## What an execution looks like: the three strokes, whoever is under them, the
## glint that says when, and the three ways the body takes it.
##
## THREE JOKES, TOLD STRAIGHT. HIGH is the headsman: they kneel, the sword goes
## up in both hands, the head comes off. MID nails them to the floor with a foot
## on the chest, and then the sword will not come out. LOW is golf: the blade is
## laid to the ball, a full backswing, and he shades his eyes to see where it
## went. Nobody in it finds any of this funny.
##
## Poses over PlayerArt's vocabulary, pure in the state's own frame: a replay
## and a slowed match draw the same stroke. The frames they are hung on are
## DuelTuning's, so the picture of the blow is the frame of the blow.

const HIGH := DuelTuning.Stance.HIGH
const MID := DuelTuning.Stance.MID
## A sword in both hands, for a stroke that is meant to be seen.
const LONG := 13.0
## The frames a stroke takes to come down, and how long it is left there.
const FALL := 3.0
const LEFT_IN := 7.0


## Whoever does it, `frame` into it; `blow` is the frame it lands on and `whole`
## the last.
static func stroke(stance: int, frame: float, blow: float, whole: float) -> Dictionary:
	var up := smoothstep(0.0, minf(12.0, blow - FALL - 1.0), frame)
	var down := clampf((frame - (blow - FALL)) / FALL, 0.0, 1.0)
	var home := smoothstep(blow + LEFT_IN, whole, frame)
	match stance:
		HIGH:
			return _chop(up, down * down, home)
		MID:
			return _nail(up, down * down, home, frame - blow)
	return _drive(up, down, home, frame)


static func _chop(up: float, down: float, home: float) -> Dictionary:
	var arm := lerpf(lerpf(0.3, -1.9, up), 0.75, down)
	return {
		"squash": 0.98 + 0.05 * up * (1.0 - down) - 0.07 * down * (1.0 - home),
		"lean": lerpf(lerpf(0.4, -1.8, up), 3.4, down) * (1.0 - home) + 0.4 * home,
		"stride": 2.6 * down * (1.0 - home), "stance": 2.2, "knee": -0.8, "shadow_spread": 1.2,
		"arm_a": lerpf(arm, 0.6, home), "arm_a_len": 6.4,
		"arm_b": lerpf(arm + 0.15, 1.5, home), "arm_b_len": 6.0,
		"blade": lerpf(lerpf(lerpf(-0.2, -2.5, up), 0.6, down), 0.1, home), "blade_len": LONG,
		"blade_hot": 1.0 if down > 0.0 and home <= 0.0 else 0.0,
	}


static func _nail(up: float, down: float, home: float, since: float) -> Dictionary:
	# Pulling: two tugs that do nothing, and the third.
	var tug := 0.0
	if since > 3.0 and home < 0.5:
		tug = absf(sin((since - 3.0) * 0.62)) * 1.6
	return {
		"squash": 1.0 - 0.1 * down * (1.0 - home),
		"lean": lerpf(lerpf(0.4, 0.6, up), 1.2, down) * (1.0 - home) - tug,
		# The foot on the chest.
		"stride": 4.6 * up * (1.0 - home), "knee": 3.4 * up * (1.0 - home), "stance": 1.4,
		"arm_a": lerpf(lerpf(lerpf(0.3, -1.0, up), 1.2, down), 0.6, home) - tug * 0.12,
		"arm_a_len": 7.0,
		"arm_b": lerpf(lerpf(lerpf(1.2, -1.2, up), 1.1, down), 1.5, home) - tug * 0.12,
		"arm_b_len": 6.8,
		"blade": lerpf(lerpf(0.0, 1.45, up), 0.1, home), "blade_len": LONG,
		"blade_hot": 1.0 if down > 0.0 and since < 2.0 else 0.0,
	}


static func _drive(up: float, down: float, home: float, frame: float) -> Dictionary:
	# Laid to the ball, a waggle, and only then back and up behind.
	var waggle := 0.12 * sin(frame * 1.5) * (1.0 - smoothstep(6.0, 9.0, frame))
	var back := smoothstep(0.45, 1.0, up)
	var through := down + 0.0
	var arm := lerpf(lerpf(0.75, 2.5, back), -0.9, through)
	return {
		"squash": 0.97 + 0.05 * through * (1.0 - home),
		"lean": lerpf(lerpf(1.6, -0.6, back), 1.8, through) * (1.0 - home) + 0.6 * home,
		"stride": lerpf(-0.6 * back, 1.2, through), "stance": 2.6, "knee": -0.9 + 1.2 * through,
		"shadow_spread": 1.4, "face": 1.0,
		"arm_a": lerpf(arm + waggle, 1.1, home), "arm_a_len": 6.6,
		# After it: a hand to the brow, looking where it went.
		"arm_b": lerpf(lerpf(arm + 0.1, -0.9, through), -0.62, home),
		"arm_b_len": lerpf(6.2, 4.6, home),
		"blade": lerpf(lerpf(lerpf(0.45, 3.9, back), -1.9, through), 0.3, home) + waggle,
		"blade_len": LONG,
		"blade_hot": 1.0 if down > 0.0 and home <= 0.0 else 0.0,
	}


## Whoever is under it. `spent` is a way out already tried: the eyes shut.
static func held(stance: int, frame: float, spent: bool) -> Dictionary:
	var shake := sin(frame * (1.9 if spent else 0.9)) * (0.12 if spent else 0.04)
	var eye := 0.0 if spent else 1.0
	match stance:
		HIGH:
			return kneeling(shake, eye)
		MID:
			return {
				# Head to the executioner, on their back under his boot.
				"tilt": 1.36, "sink": 1.6, "stance": 1.4, "glint": eye, "face": -1.0,
				"stride": -1.4 - 6.0 * absf(shake), "knee": 1.6,
				# Both hands up at it: this is a misunderstanding.
				"arm_a": -1.35 + shake * 3.0, "arm_a_len": 5.8,
				"arm_b": -1.8 - shake * 3.0, "arm_b_len": 5.6,
			}
	return sitting(shake, eye)


static func kneeling(shake: float, eye: float) -> Dictionary:
	return {
		"sink": 6.0, "knee": -2.0, "stance": 1.2, "stride": 0.4, "lean": 2.8 + shake,
		"head_push": 1.6, "glint": eye, "arm_a": 1.5 + shake, "arm_a_len": 5.0,
		"arm_b": 1.8 - shake, "arm_b_len": 5.0,
	}


static func sitting(shake: float, eye: float) -> Dictionary:
	return {
		"sink": 8.0, "bob": -3.0, "squash": 0.74, "lean": -0.2 + shake * 4.0, "tilt": -0.2,
		"stance": 0.6, "knee": 3.4, "glint": eye,
		"arm_a": 2.4 + shake, "arm_a_len": 4.6, "arm_b": 2.8 - shake, "arm_b_len": 4.4,
	}


## --- and after it ---------------------------------------------------------------

## On the knees, without: a moment of nothing, hands that come up to look for it,
## and forward. A neck with its head on goes over at once.
static func chopped(t: float, off: bool) -> Dictionary:
	var wait := 0.75 if off else 0.05
	var down := smoothstep(wait, wait + 0.3, t)
	var grope := smoothstep(0.2, 0.4, t) * (1.0 - down) if off else 0.0
	var pose := kneeling(0.0, 0.0)
	pose["sink"] = lerpf(6.0, 2.4, down)
	pose["tilt"] = 1.42 * down
	pose["lean"] = 2.8 * (1.0 - down)
	pose["arm_a"] = lerpf(lerpf(1.5, -1.1 + 0.3 * sin(t * 19.0), grope), 0.3, down)
	pose["arm_b"] = lerpf(lerpf(1.8, -1.5 + 0.3 * cos(t * 16.0), grope), 0.6, down)
	return pose


## Nailed down: one jump at the blow, a jerk at every tug, and flat.
static func nailed(t: float) -> Dictionary:
	var jerk := exp(-t * 9.0)
	var tug := 0.0
	if t > 0.05 and t < 0.22:
		tug = absf(sin((t * 60.0 - 3.0) * 0.62))
	return {
		"tilt": 1.42 - 0.12 * tug, "sink": 1.6, "stance": 1.4, "glint": 0.0, "face": -1.0,
		"stride": -1.3 - 2.0 * jerk, "knee": 5.0 * jerk,
		"arm_a": lerpf(0.25, -1.4, jerk), "arm_b": lerpf(-0.3, -1.9, jerk),
	}


## Sitting there without it for rather too long, and then over backwards.
static func driven(t: float, off: bool) -> Dictionary:
	var wait := 1.0 if off else 0.05
	var down := smoothstep(wait, wait + 0.4, t)
	var pose := sitting(0.0, 0.0)
	pose["tilt"] = lerpf(-0.2, -1.42, down)
	pose["sink"] = lerpf(8.0, 2.4, down)
	pose["bob"] = -3.0 * (1.0 - down)
	pose["squash"] = lerpf(0.74, 1.0, down)
	pose["knee"] = 3.4 * (1.0 - down)
	return pose


## --- the glint --------------------------------------------------------------------

## How far up the blade the glint is, 0 at the hilt and 1 at the point, or -1 for
## none. At 1 it stands for as long as the way out is open.
static func glint_at(tuning: DuelTuning, stance: int, frame: float) -> float:
	var opens := float(tuning.escape_opens(stance))
	if frame < opens - tuning.glint_run or frame >= opens + tuning.escape_window:
		return -1.0
	return clampf(1.0 - (opens - frame) / float(tuning.glint_run), 0.0, 1.0)


## A bead of light running along the blade, and a star at the point.
static func draw_glint(canvas: CanvasItem, hilt: Vector2, tip: Vector2, along: float) -> void:
	if along < 0.0:
		return
	var at := hilt.lerp(tip, along)
	if along < 1.0:
		var tail := hilt.lerp(tip, maxf(0.0, along - 0.3))
		canvas.draw_line(tail, at, Palette.light_soft, 1.6)
		canvas.draw_circle(at, 1.5, Palette.paper)
		return
	canvas.draw_circle(at, 5.0, Palette.with_alpha(Palette.light_soft, 0.35))
	for ray: Vector2 in [Vector2(9.0, 0.0), Vector2(0.0, 9.0), Vector2(4.0, 4.0),
			Vector2(4.0, -4.0)]:
		canvas.draw_line(at - ray, at + ray, Palette.light_soft, 1.4)
	canvas.draw_circle(at, 2.2, Palette.paper)
