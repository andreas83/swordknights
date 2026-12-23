extends PlayerInput
## Somebody who has met the goose before: plays Goose from what its silhouette
## says and nothing else -- its state, how long it has been in it, and where it
## stands. Never its next move.
##
## Set as a prince's input, so it is asked once per physics frame, before he
## moves. `lazy` leaves the parry out, which is how the fight is lost.

var game: Game
var goose: Goose
var lazy := false

var _before := 0


func poll() -> void:
	var bits := 0
	if is_instance_valid(goose) and goose.is_alive() and game.player.is_alive():
		bits = _think()
	# A press is an edge: never the sword two frames running.
	if _before & BIT_ATTACK:
		bits &= ~BIT_ATTACK
	_before = bits
	apply_bits(bits)


func _think() -> int:
	var him := game.player
	var blade := him.moves.blade
	if blade.is_loose():
		var off := blade.position.x - him.position.x
		if absf(off) < 6.0:
			return BIT_DOWN
		return BIT_RIGHT if off > 0.0 else BIT_LEFT
	var away := goose.global_position.x - him.position.x
	var toward := BIT_RIGHT if away > 0.0 else BIT_LEFT
	var back := BIT_LEFT if away > 0.0 else BIT_RIGHT
	var gap := absf(away) - (Goose.BODY.x + Tuning.BODY_WIDTH) * 0.5
	var facing := int(signf(away)) == him.facing
	match goose.state:
		Goose.State.HISS, Goose.State.EYE:
			if not facing:
				return toward | BIT_WALK
			if not lazy and goose.tell_time() - goose.state_time < 0.05:
				return BIT_UP | BIT_ATTACK
		Goose.State.FAN:
			return back
		Goose.State.RECOVER, Goose.State.REEL:
			if gap > 9.0 or not facing:
				return toward
			return BIT_ATTACK
		Goose.State.CARRY:
			return toward if gap > 9.0 or not facing else BIT_ATTACK
	return 0 if facing else toward | BIT_WALK
