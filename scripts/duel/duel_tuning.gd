class_name DuelTuning
extends Resource
## Every number that defines how a DUEL fighter feels, in one place.
##
## This is deliberately NOT scripts/core/tuning.gd. The adventure character is
## built on weight: a six-frame run-up, a wind-up on the turn, coyote time and
## a jump buffer so a late tap on a touchscreen is forgiven, and a level
## grammar (2-tile hop, 3-tile step, 4-tile grab, 3-tile gap) derived from
## those numbers and pinned by tests. A duellist is the opposite animal. It
## reaches top speed in two frames, stops in three and falls like a brick. It
## is forgiven exactly what a thumb on glass needs and nothing that changes the
## arc: the jump's three frame windows below. Putting both sets of numbers in one file would
## mean every duel retune threatened the levels, so the duel carries its own
## profile and the fighter reads it through `Fighter.setup(id, profile)`.
##
## Units are pixels and seconds, as everywhere else, and the physics tick is a
## fixed 60 Hz (see docs/architecture.md), so a "frame" below is exactly one
## simulation step and the spec's frame counts map 1:1.
##
## The accelerations are written as px/s^2 but chosen in px/frame:
##
##   ground_accel 4800 = 80 px/frame   -> 0 to 120 px/s in 2 frames (120/80)
##   ground_friction 2400 = 40 px/frame -> 120 px/s to 0 in 3 frames
##   gravity 2400 = 40 px/frame        -> a 420 jump peaks 33 px up, hangs
##                                        at the apex (apex_gravity_scale) and
##                                        is over in 22 frames
##
## tests/fighter_profile_test.gd asserts those three counts against this
## resource rather than against literals, so a retune reports what it did to
## the feel instead of silently changing it.

## The three sword heights. Also the first three columns of the combat matrix,
## so the ordinals matter: see DuelCombat.MATRIX.
enum Stance { HIGH, MID, LOW }

## The matrix's fourth defender column. Not a stance — a posture: a fighter who
## is ducking, rolling or lying on the floor has no stance at all, because the
## blade is not up at any height.
const DUCKED := 3

# --- body and blade geometry ------------------------------------------------
#
# The three bands are cut so that the geometry alone already produces the duck
# and roll columns of the combat matrix, and the matrix only has to resolve
# what two standing fighters do to each other:
#
#   HIGH  22..15 above the feet   over a 13px duck, over a 7px roll
#   MID   15..9                   into a duck's head, over a roll
#   LOW   9..1                    into a duck's torso, into a roll's back
#
# Changing a band therefore changes the rules, not just the pixels, and
# tests/combat_matrix_test.gd will say so.

@export var body_width: float = 9.0
@export var body_height: float = 22.0
@export var duck_height: float = 13.0
## ~30% of standing height: under HIGH and MID, and under a thrown sword.
@export var roll_height: float = 7.0

@export var band_high_top: float = 22.0
@export var band_high_bottom: float = 15.0
@export var band_mid_bottom: float = 9.0
@export var band_low_bottom: float = 1.0

## How far past the body edge the blade reaches in the four active frames of a
## thrust, and how far it rests the rest of the time. The resting blade is what
## a clash and a disarm are measured against, so it is short but not zero: you
## can turn a blade aside slightly further out than it can reach your body.
@export var blade_reach: float = 18.0
@export var blade_rest: float = 10.5

## A sword lying on the floor or in flight.
@export var blade_length: float = 14.0
@export var blade_thickness: float = 4.0

# --- horizontal motion -----------------------------------------------------

@export var run_speed: float = 120.0
## WALK held: the guarded shuffle, which keeps the fighter facing the way it
## faces. Slow enough that backing off is a choice with a cost -- a runner
## gains 75 px a second on it -- and quick enough to step out of a reach in a
## few frames: 27 px of reach is given up in about half a second.
@export var walk_speed: float = 48.0
@export var ground_accel: float = 4800.0
@export var ground_friction: float = 2400.0
## Air control is deliberately weaker than ground control, but still immediate:
## a committed jump can be steered, not re-aimed.
@export var air_accel: float = 2400.0
@export var air_friction: float = 900.0

# --- vertical motion -------------------------------------------------------

@export var gravity: float = 2400.0
@export var max_fall_speed: float = 660.0
@export var jump_speed: float = 420.0
## The apex float. Below apex_threshold px/s, either way, gravity is scaled by
## apex_gravity_scale: the fighter hangs for a few frames at the top of the arc
## instead of falling off it at once. Without it a duel jump was the same height
## and twice as fast, and read as chunky.
##
## These are the adventure's own two numbers (APEX_GRAVITY_SCALE and
## APEX_THRESHOLD in scripts/core/tuning.gd), which is the point: the duel
## floats as the prince does. They are copied here, not read from there: this
## file may not name the adventure's table (tests/fighter_profile_test.gd holds
## it to that), so a retune of the prince never moves a duel by accident.
## jump_speed is left where it was, so the peak is the 33 px it always was and
## only the hang is new -- 22 frames of airtime against 20 without it.
##
## THE STRIPS CAP THIS, NOT FEEL, and from two sides at once. Widen the band
## and the float buys horizontal reach, because the fighter keeps running at
## run_speed while it hangs: a mound top on a strip is one tile wide, and a hop
## onto one is the tightest landing in the duel. At 0.5 over a 120 px/s band --
## 25 frames -- the hop overshoots that tile, DuelFeet.leap() rightly calls the
## landing unfooted, and the computer then will not jump at all: it backs up,
## re-approaches and backs up again, for ever, so a match never finishes
## (tests/unit/test_duel_cpu_feet.gd, stuck at x=827, with
## tests/unit/test_duel_cpu_bouts.gd red behind it).
##
## Narrow the band instead and the arc loses height, which is worse. Dropping
## jump_speed to 410 to hold the peak down costs about a pixel of rise, and a
## 2-tile climb is 32 px: a 32.2 px peak reads as enough and is not, because
## the integration loses about 2 px against the continuous arc. The climbs on
## floodgates and roofs then stop being climbable and those matches stall
## instead (tests/unit/test_duel_strip_cpu.gd, which is the suite that catches
## it -- it is the only one that plays every strip).
##
## So the hang is what gives, never the height. Retune by all means, but run
## all three of those suites, and watch the peak as closely as the band.
@export var apex_threshold: float = 52.0
@export var apex_gravity_scale: float = 0.62
## Gravity's multiple while the fighter still rises and JUMP is up: letting go
## is a heavier pull, so the rise slows evenly to its top. It used to be a cut,
## the speed times 0.35 on every such frame, and a tap went from 4.3 px a frame
## to 0.9 in one: the hop met a ceiling nobody could see, on most jumps a thumb
## makes. With jump_min_hold this keeps a tap at the height and airtime the cut
## gave it (22 px, 15 frames) and changes only how it gets there.
##
## Not a rounder number: at 2.5 a tap comes to exactly zero speed on one frame,
## and at 2.6 a four-frame one to exactly apex_threshold, and which side of the
## line that frame falls would hang on the last bit of a float.
@export var jump_release_gravity: float = 2.55

# --- the jump's forgiveness, in frames ---------------------------------------
#
# This used to say "no coyote time and no jump buffer: a duel does not forgive
# a late press, it punishes it". On a phone that punished the glass, not the
# player: a thumb's tap is one to four frames, and with the cut live from the
# first frame a one-frame tap rose 8 px and a four-frame one 22, against 33 for
# a held jump; a press a frame after the feet left an edge, or a frame before
# they landed, did nothing at all. The owner's verdict was that jumping felt
# better in the adventure than in the duel, and these three are the difference
# docs/duel-combat.md ("The jump") measured. None of them moves the arc of a
# held jump -- its apex, airtime and reach are unchanged -- so no strip's gap or
# ledge changes. Each is under Fighter.JUMP_COUNTER_MAX (15), which is what
# lets the three ride in the snapshot's flags word.

## Frames of rise before letting go of JUMP may shorten it. Every tap up to
## this long is one hop: 22 px, two thirds of a full jump -- the same share the
## adventure's tap gets (its MIN_JUMP_HOLD) -- so a tap clears a body and a held
## press is still the only way up two tiles. Four while letting go was a cut;
## three now, because the release takes frames of its own to stop the rise.
@export var jump_min_hold: int = 3
## Frames after the feet leave an edge in which JUMP still jumps as if from it:
## a press on any of the first six frames off the lip jumps, exactly as many as
## the adventure's 0.1 s gives the prince (measured the same way for both,
## tests/unit/test_duel_jump_feel.gd). Six frames of fall at 2400 px/s^2 is
## 14 px, so the jump still clears the ledge it was taken from by 19.
@export var coyote_frames: int = 7
## Frames a JUMP pressed too early -- in the air, or in the last of a thrust, a
## rise or a landing -- is kept, and fired on the first frame a jump can be,
## the frame it was pressed on included: a press up to seven frames before the
## feet land jumps on landing, as the adventure's 0.14 s does for the prince.
## Only a plain JUMP is kept: down + JUMP is a roll or a dive kick, and a
## commitment is chosen on its frame, not queued.
@export var jump_buffer: int = 9

# --- the moveset, in frames ------------------------------------------------

## 12-15 frames total per the spec. Frames 1..thrust_active are the active
## blade; the rest is recovery with the blade out of position.
@export var thrust_frames: int = 14
@export var thrust_active: int = 4
## "The fighter drifts slightly forward during the thrust": 36 px/s over 14
## frames is 8.4 px, half a tile, which reads as a lunge and closes no gap.
@export var thrust_drift: float = 36.0

@export var roll_frames: int = 21
@export var roll_speed: float = 160.0
## Frames spent getting up at the end of a roll (Fighter.State.RISING): body
## standing, blade not yet up, no input read. A roll used to cost nothing, so
## two rolls chained kept a fighter 7 px tall for 116 frames in 120. Seven is
## enough for a fighter standing where the roll ends to thrust into it -- a
## thrust is live on its first frame. The rise still carries the roll's speed:
## the price is the standing body and the empty hands, not the ground, so a
## roll past a blade from outside its reach is still the way past, and still
## out-runs a chaser (roll_travel()).
@export var roll_recover: int = 12

@export var divekick_speed_x: float = 180.0
@export var divekick_speed_y: float = 420.0
## Frames spent planted after a dive kick lands. The commitment is the cost.
## Longer than the kick's knockdown (kick_downed_frames), so a fighter kicked
## off their feet is up, blade raised, before the kicker can move: the kick
## buys a reset at close range, not a free kill. docs/duel-combat.md, "The dive
## kick", has the numbers it replaced.
@export var divekick_recover: int = 16
## How long a dive kick keeps the fighter it lands on down. The sweep keeps its
## own, much longer downed_frames: it is the empty hand's way back into a
## fight, and its finisher is the ground pound.
@export var kick_downed_frames: int = 12

## The unarmed sub-machine.
@export var disarmed_frames: int = 10
@export var sweep_frames: int = 16
@export var sweep_active_from: int = 3
@export var sweep_active_to: int = 8
@export var sweep_reach: float = 13.0
@export var pound_speed_y: float = 600.0
@export var pound_recover: int = 12
@export var downed_frames: int = 45
## Frames after getting up in which no sweep and no kick puts the fighter down
## again. Without them a sweep timed for the moment they rise could not be answered
## by any button, nor the next, nor the one after: a round that never ended. Enough
## to outlast the sweep that was waiting and to act before the one after it. At most
## Fighter.JUMP_COUNTER_MAX.
@export var steady_frames: int = 14

## Frames from the start of a thrust during which a defender who moves their
## blade into its height disarms the attacker. THE most important number in the
## combat system; see docs/duel-combat.md for why it is 5 and not 4 or 6.
@export var disarm_window: int = 5

## The pseudocode's applyKnockback(-2.0): 2 px per frame at 60 Hz.
@export var clash_knockback: float = 120.0

## A thrown sword flies in a straight line — no gravity at all until it hits
## something — and `up` + throw angles it slightly up instead of level.
@export var throw_speed: float = 330.0
@export var throw_rise: float = 90.0
## A dropped sword does fall, and settles where it lands.
@export var blade_fall_gravity: float = 1200.0

# --- the catch ---------------------------------------------------------------
#
# THROW with an empty hand opens both hands in front of the chest: a SNATCH.
# A sword flying into them while they are open is caught. docs/duel-combat.md
# argues each number; tests/fighter_frames_test.gd pins the window frame by
# frame and tests/combat_sword_test.gd plays it.

## The whole snatch, a commitment like the thrust: the hands are open on frames
## 1..catch_window and the rest is recovery, standing, unable to duck, roll or
## jump. A snatch at nothing leaves you twelve frames in front of a throw.
@export var snatch_frames: int = 18
@export var catch_window: int = 6
## How far past the body edge the open hands reach. Not less than one frame of a
## throw's travel (throw_speed / 60 = 5.5 px), or a blade could step from clear
## air straight into the body between two samples without ever being in the
## hands. tests/unit/test_duel_catch.gd holds that.
@export var catch_reach: float = 8.0
## Frames spent taking the caught blade into the hand before the fighter is free
## to use it -- the thrower's one chance to get away or sweep.
@export var catch_settle: int = 6

# --- the execution (DuelExecution) --------------------------------------------

## How far off a fighter who is down may lie, feet to feet: what a sweep leaves
## between the two and a step. And where the executioner stands to do it.
@export var execute_reach: float = 30.0
@export var execute_stand: float = 16.0
## The whole of it, and of one turned round, with the frame that one kills on.
@export var execute_frames: int = 40
@export var reversal_frames: int = 28
@export var reversal_blow: int = 14
## Frames the glint stands at the point, in which JUMP turns the move round. Well
## under anybody's reaction, so it is met by following the glint up the blade and
## not by waiting for it to arrive.
@export var escape_window: int = 5
## Frames the glint takes from the hilt to the point.
@export var glint_run: int = 12

# --- the two tricks (DuelTricks) ------------------------------------------------

## Unscrewing it, the frame it leaves the hand, and the whole of it. It covers its
## range in eight frames. From within three tiles or so the thrower is in reach with
## a thrust before they have shaken it off; from further away it only buys time.
@export var pommel_release: int = 14
@export var pommel_frames: int = 32
@export var pommel_speed: float = 600.0
@export var pommel_range: float = 80.0
## Frames somebody stands there with it having hit them in the face.
@export var stagger_frames: int = 30
## Frames under somebody's feet: less than their jump takes to come down again.
@export var squash_frames: int = 18


## The default profile. A match may load a .tres over it; nothing in the
## fighter reads anything but the resource it is handed.
static func default() -> DuelTuning:
	return DuelTuning.new()


## (top, bottom) heights above the feet of a stance's blade band.
func band_of(stance: int) -> Vector2:
	match stance:
		Stance.HIGH:
			return Vector2(band_high_top, band_high_bottom)
		Stance.MID:
			return Vector2(band_high_bottom, band_mid_bottom)
		_:
			return Vector2(band_mid_bottom, band_low_bottom)


## The blade's AABB, `reach` px past the body edge at the stance's height.
##
## Axis-aligned, and that is not a shortcut: in a 2D side view with exactly
## three discrete stances a thrust is horizontal at one of three heights, so an
## oriented rectangle would describe the same pixels with more arithmetic and
## less determinism. See the engineering note in docs/duel-spec.md.
func blade_rect(feet: Vector2, facing: int, stance: int, reach: float) -> Rect2:
	var band := band_of(stance)
	var half := body_width * 0.5
	var x := (feet.x + half) if facing > 0 else (feet.x - half - reach)
	return Rect2(x, feet.y - band.x, reach, band.x - band.y)


## Where the open hands of a snatch can take a thrown blade: in front of the
## body, `catch_reach` deep, from the top of the HIGH band down to the bottom of
## MID. Not LOW. Hands catch at the chest and the face, not at the ankles, so a
## LOW throw cannot be caught and has to be jumped -- which is the thrower's
## answer to a fighter waiting with open hands. Geometry, like the duck and the
## roll: the rect says it, and no rule has to.
func catch_rect(feet: Vector2, facing: int) -> Rect2:
	var half := body_width * 0.5
	var x := (feet.x + half) if facing > 0 else (feet.x - half - catch_reach)
	return Rect2(x, feet.y - band_high_top, catch_reach, band_high_top - band_mid_bottom)


## The stance a blade caught at `height` px above the feet is held in: HIGH if
## it came in over the MID band, otherwise MID. Never LOW, which the hands do
## not reach.
func catch_stance(height: float) -> int:
	return Stance.HIGH if height > band_high_bottom else Stance.MID


## The first frame of an execution at `stance` on which JUMP gets out of it.
func escape_opens(stance: int) -> int:
	match stance:
		Stance.HIGH:
			return 19
		Stance.MID:
			return 15
		_:
			return 23


## The frame it kills on: the first one past the way out.
func execute_blow(stance: int) -> int:
	return escape_opens(stance) + escape_window


## A sword lying on the floor or in flight, centred on its own position.
func loose_blade_rect(at: Vector2) -> Rect2:
	return Rect2(
		at.x - blade_length * 0.5, at.y - blade_thickness * 0.5, blade_length, blade_thickness
	)


## Where a thrown or dropped blade leaves the hand.
func hand_position(feet: Vector2, facing: int, stance: int) -> Vector2:
	var band := band_of(stance)
	var half := body_width * 0.5
	return Vector2(
		feet.x + (half + blade_length * 0.5) * facing, feet.y - (band.x + band.y) * 0.5
	)


## How far a roll carries, the rise at the end of it included.
func roll_travel() -> float:
	return roll_speed * float(roll_frames + roll_recover) / 60.0


## Frames to go from a standing start to top speed on the ground.
func frames_to_top_speed() -> int:
	return int(ceil(run_speed / (ground_accel / 60.0)))


## Frames to stop from top speed with no input.
func frames_to_stop() -> int:
	return int(ceil(run_speed / (ground_friction / 60.0)))


## Frames a standing jump spends off the ground, integrated the way the
## simulation integrates it rather than solved in closed form — semi-implicit
## Euler and the continuous arc do not agree, and the engine runs the former.
func jump_frames() -> int:
	return _air_frames(600)


## Frames the shortest jump spends off the ground: JUMP let go at once, which
## the fighter flies as a hold of jump_min_hold and then cuts. The figure's
## running-jump flip is timed to this (FighterArt._flip()), so that a tap --
## which is most jumps on a phone -- turns once over and lands upright.
func hop_frames() -> int:
	return _air_frames(jump_min_hold)


## Airtime on level ground with JUMP held for `hold` frames from take-off,
## the release's pull applied where Fighter._advance_free() applies it: every
## rising frame the button is up, once jump_min_hold frames have risen.
func _air_frames(hold: int) -> int:
	var dt := 1.0 / 60.0
	var vy := -jump_speed
	var height := 0.0
	var frames := 0
	while frames < 600:
		frames += 1
		var released := frames > maxi(hold, jump_min_hold)
		vy = minf(vy + gravity * gravity_scale(vy, released) * dt, max_fall_speed)
		height += vy * dt
		if height >= 0.0:
			break
	return frames


## Gravity's share at this vertical speed: the release's pull while a jump let
## go of still rises, the apex float near the top of an arc, full gravity
## everywhere else. Used by the simulation, the computer's feet and the
## arithmetic above, so they cannot disagree.
func gravity_scale(vy: float, released: bool = false) -> float:
	if released and vy < 0.0:
		return jump_release_gravity
	return apex_gravity_scale if absf(vy) < apex_threshold else 1.0


## Apex of a standing jump, in pixels.
func jump_rise() -> float:
	var dt := 1.0 / 60.0
	var vy := -jump_speed
	var height := 0.0
	var best := 0.0
	for _frame: int in 600:
		vy = minf(vy + gravity * gravity_scale(vy) * dt, max_fall_speed)
		height += vy * dt
		best = minf(best, height)
		if height >= 0.0:
			break
	return -best
