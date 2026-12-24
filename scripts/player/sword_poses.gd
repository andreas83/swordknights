class_name SwordPoses
extends RefCounted
## The prince's poses with the sword in play that are not strokes of it: the plunge and
## its landing, the parry and the backstep. The strokes are StrokePoses'.
##
## They live apart from PlayerArt because they are the part of the vocabulary
## that grows -- four of the first five arrived together -- and because they share
## one rule the rest of the poses do not: a blade drawn in a pose here is a
## promise about a hitbox in Player, so a curve here and a window there change
## together. Each returns only the fields it overrides; PlayerArt._pose()
## fills in the rest, exactly as it does for a pose written in PlayerArt.
##
## Pure functions of the state's clock and Tuning, like every pose, so a
## replay draws the same frames.


## Both hands on the hilt at the hip, point straight down past the feet, knees
## drawn up out of its way and every piece of cloth streaming up. The only pose
## in the game that is a vertical line: at 22 px a plunge has to read as
## "coming down" before it reads as anything else.
static func plunge() -> Dictionary:
	return {
		"squash": 1.1,
		"lean": 0.8,
		"dangle": -2.0,
		"stride": 0.6,
		"stance": 0.5,
		"knee": 4.6,
		"arm_a": 1.15, "arm_a_len": 6.0,
		"arm_b": 1.3, "arm_b_len": 5.4,
		"blade": 1.48, "blade_len": 12.0,
		"blade_hot": 1.0,
	}


## Down on one knee over the blade, point bitten into the floor, then dragging
## it free and standing. The blade is drawn short while it is buried, because
## the part in the stone is not there to see. Long enough to read as stuck:
## this is the price of a plunge that met stone.
static func plunge_land(t: float) -> Dictionary:
	var phase := clampf(t / Tuning.PLUNGE_RECOVER, 0.0, 1.0)
	var free := smoothstep(0.6, 1.0, phase)
	return {
		"squash": lerpf(0.84, 0.98, free),
		"sink": lerpf(4.6, 0.6, free),
		"lean": lerpf(3.2, 1.2, free),
		"stride": 1.4,
		"stance": 1.8,
		"knee": -1.2,
		"shadow_spread": 2.4,
		"arm_a": lerpf(1.25, 1.45, free), "arm_a_len": 5.6,
		"arm_b": 1.35, "arm_b_len": 5.0,
		"blade": lerpf(1.42, 2.3, free), "blade_len": lerpf(7.0, 9.0, free),
	}


## The high guard: weight back on the rear foot, both hands up over the head
## and the blade held across above it, edge up, where the sentinel's overhead
## cut comes down. The edge gleams only while the parry can turn a cut, so the
## player can see the window close.
static func parry(t: float) -> Dictionary:
	var up := smoothstep(0.0, 0.05, t)
	return {
		"squash": 0.97,
		"sink": 1.0,
		"lean": lerpf(0.4, -1.0, up),
		"stride": -1.2,
		"stance": 1.7,
		"knee": 0.4,
		"shadow_spread": 0.8,
		"arm_a": lerpf(0.6, -1.3, up), "arm_a_len": 6.6,
		"arm_b": lerpf(1.6, -1.75, up), "arm_b_len": 6.2,
		"blade": lerpf(0.4, -0.22, up), "blade_len": 10.0,
		"blade_hot": 1.0 if t < Tuning.PARRY_ACTIVE else 0.0,
	}


## A skip back on the rear foot, the blade raised upright in front of the body
## and across it, the free arm flung back for balance. It has to read as the
## opposite of the parry at 22 px: the parry plants and holds the blade level
## OVER the head, where an overhead cut lands; this one leans away and holds it
## upright IN FRONT of the face -- a man getting out of the way, not standing
## in it. The feet leave the floor for the middle of the slide (bob and dangle
## together lift the whole figure, not just the legs), then the knees take the
## weight for the recovery. The edge gleams only while a cut from the front
## would miss, as the parry's does, so the window can be seen to close.
static func backstep(t: float) -> Dictionary:
	var slide := clampf(t / Tuning.BACKSTEP_SLIDE, 0.0, 1.0)
	var rest := Tuning.BACKSTEP_TIME - Tuning.BACKSTEP_SLIDE
	var settle := smoothstep(0.0, 1.0, clampf((t - Tuning.BACKSTEP_SLIDE) / rest, 0.0, 1.0))
	var up := smoothstep(0.0, 0.25, slide)
	var hop := sin(slide * PI) * (1.0 - settle)
	var plant := smoothstep(0.7, 1.0, slide) * (1.0 - settle)
	return {
		"squash": 1.0 - plant * 0.06,
		"sink": plant * 1.8 + settle * 0.4,
		"bob": -hop * 1.6,
		"dangle": -hop * 1.6,
		"lean": lerpf(-2.6, -0.4, settle),
		"stride": lerpf(2.4, 1.2, settle),
		"stance": lerpf(1.6, 1.2, settle),
		"knee": lerpf(1.4, 0.2, settle),
		"shadow_spread": 0.6,
		"arm_a": lerpf(0.9, 0.2, up) + settle * 0.3, "arm_a_len": 5.4,
		"arm_b": lerpf(1.6, 2.7, up) - settle * 0.4, "arm_b_len": 5.6,
		"blade": lerpf(1.6, -1.2, up) + settle * 0.35, "blade_len": 10.0,
		"blade_hot": 1.0 if t < Tuning.BACKSTEP_ACTIVE else 0.0,
	}
