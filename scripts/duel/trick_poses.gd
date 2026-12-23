class_name TrickPoses
extends RefCounted
## What the two tricks look like (DuelTricks): the unscrewing and the throw, a face
## that has just met a pommel, and a fighter somebody has stood on.
##
## Told straight, as the executions are: the thrower gives the thing three patient
## turns, in the middle of a duel, before he lets go of it.
##
## Pure in the state's own frame, so a replay and a slowed match draw the same, and
## the pommel is drawn where the referee looks for it (DuelTricks.pommel_at).

const STARS := 3


## `frame` into the throw. The sword stands on its point, the free hand turns.
static func unscrew(frame: float, tuning: DuelTuning) -> Dictionary:
	var leaves := float(tuning.pommel_release)
	var turning := 1.0 - smoothstep(leaves - 4.0, leaves - 1.0, frame)
	var thrown := clampf((frame - leaves + 1.0) / 2.0, 0.0, 1.0)
	var home := smoothstep(leaves + 9.0, float(tuning.pommel_frames), frame)
	var twist := sin(frame * 1.35) * turning
	# Wound up behind the ear, then straight at them.
	var wound := lerpf(-2.2, 0.5 + 0.22 * twist, turning)
	return {
		"squash": 0.98 - 0.04 * thrown * (1.0 - home),
		"lean": lerpf(lerpf(-1.4, 0.5, turning), 3.0, thrown) * (1.0 - home) + 0.6 * home,
		"stride": 2.6 * thrown * (1.0 - home), "stance": 1.5, "knee": -0.7,
		"head_push": 0.7 * turning, "shadow_spread": 1.0,
		"arm_a": 0.62, "arm_a_len": 5.4,
		"arm_b": lerpf(lerpf(wound, -0.12, thrown), 1.5, home),
		"arm_b_len": lerpf(5.0, 7.0, thrown * (1.0 - home)),
		"blade": 1.25, "blade_len": 9.5,
	}


## It has hit them in the face: the head goes back, the arms go round, and slowly
## they come to.
static func struck(frame: float, whole: float) -> Dictionary:
	var jolt := exp(-frame * 0.16)
	var sway := sin(frame * 0.42) * (1.0 - frame / whole)
	return {
		"squash": 1.0 + 0.05 * jolt,
		"lean": -3.6 * jolt + 1.5 * sway, "tilt": -0.3 * jolt + 0.07 * sway,
		"head_push": -1.6 * jolt, "stride": 1.2 * sway, "stance": 1.7, "knee": -0.5,
		"arm_a": lerpf(1.35, -0.7, jolt) + 0.3 * sway, "arm_a_len": 5.6,
		"arm_b": lerpf(1.6, -1.2, jolt) - 0.3 * sway, "arm_b_len": 5.4,
		"blade": 1.5 + 0.3 * sway, "blade_len": 9.0, "glint": 0.0,
	}


## How much further down than a duck, for whoever is under the feet.
static func trodden(duck: Dictionary, frame: float, whole: float) -> Dictionary:
	var press := exp(-frame * 0.3)
	duck["squash"] = 1.0 - 0.24 * press
	duck["stance"] = 1.6 + 1.6 * press
	duck["head_push"] = 0.8
	duck["arm_a"] = lerpf(0.6, -0.5, press)
	duck["arm_b"] = lerpf(1.3, -0.9, press)
	duck["lean"] = 1.2 + 0.5 * sin(frame * 0.7) * (1.0 - frame / whole)
	return duck


## The pommel, on its way or coming back off whatever it met.
static func draw_pommel(canvas: CanvasItem, fighter: Fighter, frame: float) -> void:
	if fighter.state != Fighter.State.POMMEL:
		return
	var tuning := fighter.tuning
	var met := float(fighter.pommel_met)
	var at := DuelTricks.pommel_at(tuning, frame if met <= 0.0 else minf(frame, met))
	if not at.is_finite():
		return
	if met > 0.0 and frame > met:
		var since := frame - met
		at += Vector2(-1.3 * since, -2.4 * since + 0.22 * since * since)
		at.y = minf(at.y, -1.3)
	else:
		canvas.draw_line(Vector2((at.x - 7.0) * fighter.facing, at.y),
			Vector2(at.x * fighter.facing, at.y), Palette.with_alpha(Palette.paper, 0.5), 1.0)
	at.x *= fighter.facing
	canvas.draw_circle(at, 2.1, Palette.shadow_warm)
	canvas.draw_circle(at, 1.5, Palette.light_warm)
	canvas.draw_circle(at + Vector2(-0.4, -0.5), 0.6, Palette.paper)


## Stars, round a head that is somewhere else.
static func draw_stars(canvas: CanvasItem, head: Vector2, frame: float, whole: float) -> void:
	var fade := clampf((whole - frame) / 6.0, 0.0, 1.0)
	for i: int in STARS:
		var turn := frame * 0.24 + TAU * float(i) / float(STARS)
		var at := head + Vector2(cos(turn) * 7.0, sin(turn) * 1.9 - 5.0)
		var arm := 1.7 if sin(turn) > 0.0 else 1.1
		var tone := Palette.with_alpha(Palette.light_soft, fade)
		canvas.draw_line(at - Vector2(arm, 0.0), at + Vector2(arm, 0.0), tone, 0.9)
		canvas.draw_line(at - Vector2(0.0, arm), at + Vector2(0.0, arm), tone, 0.9)
