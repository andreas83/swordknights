class_name PrinceFeign
extends RefCounted
## Playing dead: hold down, keep still for three seconds, and the prince lies
## down among the others. The guards walk past. One stops and prods him.
##
## Its own file beside PrinceCrawl, for the same reason. Player asks one
## question of it, which of the two a still crouch is by now.
##
## ## Down alone, though WALK may be held with it
##
## A phone's stick says WALK only together with a direction (TouchControls), so
## a move that needed down and WALK and no direction could not be made on the
## thing the game is played on. Down is what counts; WALK changes nothing.
##
## ## What it costs, and what it is worth
##
## Three seconds in a crouch is longer than any guard needs, so it cannot be
## begun in a fight, and a cut already on its way still lands: he is only
## pretending. It lasts as long as down is held. Anything else -- the stick, the
## sword, letting go -- and he is up, in plain sight, wherever they are standing
## by then. It moves him nowhere, so the proof has nothing to learn from it.
##
## Not everybody is taken in: Foe.is_fooled().

## Seconds of holding still.
const AFTER := 3.0


## The state a prince crouching with no direction is in: CROUCH, or FEIGN once
## he has held down that long without moving.
static func posture(player: Player) -> Player.State:
	if not player.input.down:
		return Player.State.CROUCH
	if player.state == Player.State.FEIGN:
		return Player.State.FEIGN
	var still := player.state == Player.State.CROUCH and absf(player.velocity.x) < 1.0
	if still and player.state_time >= AFTER:
		return Player.State.FEIGN
	return Player.State.CROUCH


static func is_feigning(player: Player) -> bool:
	return player.state == Player.State.FEIGN
