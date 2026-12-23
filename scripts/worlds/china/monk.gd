class_name Monk
extends Patrol
## The monk: somebody who never strikes first, and never strikes.
##
## A blade that comes at his front is turned, and whoever held it is on his back two tiles
## away. He takes no heart for it. So everything a player has learned against a guard --
## wait for the raise, parry, cut -- waits for a raise that does not come, and the answer is
## in the feet: a dive kick breaks his stand (KICKED_TIME) and then he bleeds like anybody.
## The plunge comes from where he is not looking, and so does a cut from behind, for as long
## as he needs to turn.
##
## He stands where he was put. Nobody can walk through him; anybody can jump over him, and
## he will not run after them.

const HEARTS := 2
const TURN_TIME := 0.5
## Thrown: about two tiles, on his back.
const THROW_PUSH := Vector2(170.0, -110.0)
const THROW_STAGGER := 0.34
const THROW_REACH := 30.0
## Walked into: a hand on the chest.
const HAND_PUSH := Vector2(80.0, 0.0)
const HAND_STAGGER := 0.12
## How close somebody has to be for him to turn to them.
const NOTICE := 5.0 * Tuning.TILE

## He turned a blade, this many blades so far.
var turned_aside := 0

## Frames left in which the throw is a danger: set for two, because this foe's tick comes
## between the frame a blade is refereed on and the next (Bastion).
var _throw := 0


func _init() -> void:
	health = HEARTS
	worth = 5


func _ready() -> void:
	super()
	state = State.LOOK


## Off his stand: kicked, and only that. A wound puts him back on it.
func is_open() -> bool:
	return state == State.STAGGER and stagger_length > STAGGER_TIME


func is_dangerous() -> bool:
	return is_alive() and not is_open()


## He stands there. It is not a fight until somebody starts one.
func is_engaged() -> bool:
	return is_alive() and target_rect.size != Vector2.ZERO \
		and absf(target_rect.get_center().x - global_position.x) < NOTICE \
		and absf(target_rect.end.y - global_position.y) < SAME_FLOOR * 3.0


func dangers() -> Array[FoeDanger]:
	var out: Array[FoeDanger] = []
	if not is_dangerous() or state == State.STAGGER:
		return out
	var front := global_position.x + BODY.x * 0.5 * facing
	if _throw > 0:
		out.append(_push(Rect2(front if facing > 0 else front - THROW_REACH,
			global_position.y - BODY.y, THROW_REACH, BODY.y), THROW_PUSH, THROW_STAGGER))
	else:
		out.append(_push(Rect2(front - 2.0, global_position.y - BODY.y + 6.0, 4.0, BODY.y - 6.0),
			HAND_PUSH, HAND_STAGGER))
	return out


func _push(rect: Rect2, push: Vector2, stagger: float) -> FoeDanger:
	var out := FoeDanger.make(rect, global_position.x, 0)
	out.push = push
	out.stagger = stagger
	out.evadable = false
	return out


func take_blow(blow: Blow, from_x: float) -> Outcome:
	if not is_alive():
		return Outcome.NONE
	var from_front := signf(from_x - global_position.x) == float(facing)
	if blow in [Blow.SWORD, Blow.THROWN, Blow.SHOT] and from_front and not is_open():
		turned_aside += 1
		_enter(State.RECOVER)
		cue.emit(&"sword_hit", {"pitch": 1.5, "volume_db": -4.0})
		if blow == Blow.SWORD:
			_throw = 2
		return Outcome.BLOCKED
	return super(blow, from_x)


## Stands, turns, and gets up again. Nothing else.
func tick(delta: float, _grounded: bool, pull: float = Tuning.GRAVITY) -> void:
	state_time += delta
	_throw = maxi(0, _throw - 1)
	velocity.y = minf(velocity.y + pull * delta, MAX_FALL)
	match state:
		State.STAGGER:
			velocity.x *= 0.88
			if state_time >= stagger_length:
				_enter(State.LOOK)
		State.RECOVER:
			velocity.x = 0.0
			if state_time >= THROW_STAGGER:
				_enter(State.LOOK)
		State.DYING:
			velocity.x *= 0.86
		_:
			velocity.x = 0.0
			if not _is_behind_him():
				state_time = 0.0
			elif state_time >= TURN_TIME:
				facing = -facing
				_enter(State.LOOK)


func _is_behind_him() -> bool:
	if target_rect.size == Vector2.ZERO:
		return false
	var off := target_rect.get_center().x - global_position.x
	return absf(off) < NOTICE and absf(off) > 2.0 and signf(off) != float(facing)
