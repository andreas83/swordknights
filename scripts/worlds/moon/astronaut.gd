class_name Astronaut
extends Patrol
## Somebody who has been up here alone for too long, and jumps at the first person he sees.
##
## A guard waits until he is reached. This one crosses the distance: from as far as LEAP he
## crouches, for longer than any raise lasts because it asks for more than a step back, and
## then comes down in one long arc with the sword first, onto where the prince was when he
## left the ground. So the answer is to be somewhere else -- under him, or already past --
## or to turn the blade as it arrives; the arc is slow, and slow is what makes it hard to
## time. After it he is down on one knee, and that is the opening.
##
## Close up he is a guard like any other.

const HEARTS := 2
const CROUCH_TIME := 0.7
## How far off he starts it, and how much nearer he does not.
const LEAP := 104.0
const LEAP_FROM := 34.0
const LEAP_RISE := 120.0
const MAX_SPEED := 130.0
const KNEEL_TIME := 0.9
## Never up for longer than this, whatever he jumped off.
const LONGEST := 3.0

var leaping := false


func _init() -> void:
	health = HEARTS
	worth = 5


func windup_time() -> float:
	return warn(CROUCH_TIME if leaping else WINDUP_TIME)


## In the air the point is ahead of him and under him; on his feet it is a guard's cut.
func strike_rect() -> Rect2:
	if state != State.STRIKE or not leaping:
		return super()
	var front := global_position.x + BODY.x * 0.5 * facing
	return Rect2(front - (0.0 if facing > 0 else 12.0), global_position.y - 15.0, 12.0, 15.0)


func hit(from_x: float) -> bool:
	leaping = false
	return super(from_x)


func knock(from_x: float) -> bool:
	leaping = false
	return super(from_x)


func parried() -> bool:
	var turned := super()
	if turned:
		leaping = false
	return turned


func tick(delta: float, grounded: bool, pull: float = Tuning.GRAVITY) -> void:
	if state == State.STRIKE and leaping:
		state_time += delta
		velocity.y = minf(velocity.y + pull * delta, MAX_FALL)
		if (grounded and state_time > 0.15) or state_time > LONGEST:
			velocity.x = 0.0
			_enter(State.RECOVER)
			cue.emit(&"land_soft", {"pitch": 0.7})
		return
	if state == State.RECOVER and leaping:
		state_time += delta
		velocity = Vector2(0.0, minf(velocity.y + pull * delta, MAX_FALL))
		if state_time >= KNEEL_TIME:
			leaping = false
			_enter(State.WALK)
		return
	var before := state
	super(delta, grounded, pull)
	if leaping and before == State.WINDUP and state == State.STRIKE:
		_leave_the_ground(pull)


## Onto where he is now, by the time the arc is over.
func _leave_the_ground(pull: float) -> void:
	velocity.y = -LEAP_RISE
	var over := 2.0 * LEAP_RISE / pull
	var gap := gap_to(target_rect) if target_rect.size != Vector2.ZERO else LEAP_FROM
	velocity.x = facing * clampf(gap / over, 20.0, MAX_SPEED)


func _engage() -> bool:
	if super():
		leaping = false
		return true
	if target_rect.size == Vector2.ZERO:
		return false
	if absf(target_rect.end.y - global_position.y) > SAME_FLOOR:
		return false
	var gap := gap_to(target_rect)
	if gap < LEAP_FROM or gap > LEAP or not _there_is_floor(gap):
		return false
	leaping = true
	_enter(State.WINDUP)
	velocity.x = 0.0
	alerted.emit()
	cue.emit(&"cloth", {"pitch": 0.5})
	return true


## He is alone, not stupid: over a hole he stays where he is.
func _there_is_floor(gap: float) -> bool:
	if level == null:
		return true
	for step: int in range(1, ceili(gap / 16.0) + 1):
		var at := global_position + Vector2(facing * 16.0 * step, 4.0)
		if not level.is_solid_at(at):
			return false
	return true
