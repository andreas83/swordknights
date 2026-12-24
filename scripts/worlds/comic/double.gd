class_name Double
extends Patrol
## The Double: a guard whose two inks have come apart. He is printed twice, a hand's width
## out, and so is everything he does.
##
## He raises and he cuts, and where any other guard stands there with his sword down, the
## other of him raises and cuts as well: the same length of warning, the same reach, and
## he turns to whoever has gone round him meanwhile. So the step back that is good against
## a guard is good against half of him, and whoever comes in on the first miss comes in
## under the second. A parry puts both of him off.

## The second time of the two.
var again := false


func _init() -> void:
	worth = 6


## Which of him it is that moves: the cyan one goes first.
func is_first() -> bool:
	return not again


func _enter(next: State) -> void:
	if next == State.RECOVER and not again:
		again = true
		if target_rect.size != Vector2.ZERO:
			facing = 1 if target_rect.get_center().x > global_position.x else -1
		super(State.WINDUP)
		alerted.emit()
		cue.emit(&"cloth", {"pitch": 0.95})
		return
	if next != State.WINDUP and next != State.STRIKE:
		again = false
	super(next)
