class_name JumpWatch
extends RefCounted
## Tells a fighter's take-offs and landings to whoever draws or sounds them.
##
## A jump has no signal, and must not grow one: the fighter across the strip
## online arrives as state in a correction, and a signal rung while the match
## replays is suppressed, so half their jumps would be missed. This reads the
## state instead, one look a frame, as the art and the audio already read
## everything else. Each keeps a watch of its own, because each looks on its own
## clock. Nothing here writes to the fighter and the simulation never reads it.
##
## Only a body that comes down on its feet lands. A dive kick, a roll and a
## corpse have their own thuds (FighterArt, FighterAudio), so a fall is only
## remembered in the two states that end standing.

enum Beat { NONE, TOOK_OFF, LANDED }

## Slower than this is a step down, not a landing: a kerb should not puff.
const LEAST_FALL := 180.0

## How hard the last landing was, 0 to 1 of terminal speed.
var weight := 0.0

var _seen := false
var _rising := false
var _fall := 0.0


func look(fighter: Fighter) -> Beat:
	# A replayed frame is not a new one: the last look stands until it is over.
	if fighter.replaying:
		return Beat.NONE
	var beat := Beat.NONE
	var up := fighter.state == Fighter.State.JUMPING and not fighter.grounded \
		and fighter.velocity.y < 0.0
	if up and _seen and not _rising:
		beat = Beat.TOOK_OFF
	elif fighter.grounded and _fall >= LEAST_FALL and fighter.state != Fighter.State.DEAD:
		beat = Beat.LANDED
		weight = clampf(_fall / fighter.tuning.max_fall_speed, 0.0, 1.0)
	_seen = true
	_rising = up
	var on_its_feet := fighter.state == Fighter.State.JUMPING \
		or fighter.state == Fighter.State.THRUSTING
	_fall = fighter.velocity.y if on_its_feet and not fighter.grounded else 0.0
	return beat
