class_name Lurker
extends Patrol
## The one in the leaves: he clings to a stem over the way, and comes down blade first on
## whoever walks under him.
##
## He is told like everybody: twenty-seven frames in which leaves fall out of the crown he is
## in and his blade comes out below it, before he lets go. He falls straight down. Whoever
## stops lets him land in front of them with his sword in the ground, and that is his opening,
## longer than any raise of his would leave; whoever runs on is met by him. After that he is
## a guard like any other.
##
## `;! mark X lurker` on the cell he clings to, with nothing solid between it and the way.

enum Hang { CLING, TELL, FALL, STUCK, DOWN }

## How far ahead of being under him he starts to come down: what somebody running covers in
## the tell and the fall.
const NOTICE := 62.0
const DEEPEST := 9.0 * Tuning.TILE
const FALL_SPEED := 330.0
const STUCK_TIME := 0.75
const BLADE := 15.0

var hang: Hang = Hang.CLING
var hang_time := 0.0


func _init() -> void:
	worth = 4


## The blade under him, while he falls.
func strike_rect() -> Rect2:
	if hang == Hang.FALL:
		return Rect2(global_position.x - 5.0, global_position.y - 6.0, 10.0, 6.0 + BLADE)
	return super() if hang == Hang.DOWN else Rect2()


func is_dangerous() -> bool:
	return hang == Hang.FALL or (hang == Hang.DOWN and super())


func is_engaged() -> bool:
	return hang in [Hang.TELL, Hang.FALL, Hang.STUCK] or (hang == Hang.DOWN and super())


func dangers() -> Array[FoeDanger]:
	var out := super()
	if hang == Hang.FALL:
		out[0].rollable = false
	return out


## Turned aside in the air he lands on his back, reeling like any guard.
func parried() -> bool:
	if hang == Hang.FALL:
		_let_down()
		state = State.STRIKE
	return super()


## Few reach him up there. A blow that does brings him down.
func take_blow(blow: Blow, from_x: float) -> Outcome:
	_let_down()
	return super(blow, from_x)


func _let_down() -> void:
	hang = Hang.DOWN


func tick(delta: float, grounded: bool, pull: float = Tuning.GRAVITY) -> void:
	if hang == Hang.DOWN:
		super(delta, grounded, pull)
		return
	hang_time += delta
	velocity = Vector2.ZERO
	match hang:
		Hang.CLING:
			if _is_under_him():
				_go(Hang.TELL)
				alerted.emit()
				cue.emit(&"cloth", {"pitch": 0.7})
		Hang.TELL:
			if hang_time >= windup_time():
				_go(Hang.FALL)
				struck.emit()
				cue.emit(&"sword", {"pitch": 0.7})
		Hang.FALL:
			velocity.y = FALL_SPEED
			if grounded:
				_go(Hang.STUCK)
				cue.emit(&"land_hard", {"volume_db": -6.0})
		Hang.STUCK:
			velocity.y = 20.0
			if hang_time >= STUCK_TIME:
				_let_down()
				var off := target_rect.get_center().x - global_position.x
				if target_rect.size != Vector2.ZERO and off != 0.0:
					facing = int(signf(off))
				_enter(State.WALK)


func _go(next: Hang) -> void:
	hang = next
	hang_time = 0.0


func _is_under_him() -> bool:
	if target_rect.size == Vector2.ZERO:
		return false
	var off := target_rect.get_center() - global_position
	return absf(off.x) < NOTICE and off.y > Tuning.TILE and off.y < DEEPEST
