class_name Blot
extends Patrol
## A swordsman whose ink has not dried. While it is dry he is a guard. When it rains he runs
## out into a puddle that nothing can hurt and that hurts nobody, and creeps along the roof
## to where somebody stands; and when it stops he gets up there, blade first.
##
## Getting up takes the twenty-seven frames every raise takes, and is one: the blade is over
## the puddle from the first of them. So the rain is the time to think about where to be
## when it ends, and whoever takes a step away meets a guard who has just cut the air.

enum Form { STANDS, RUNS, LIES, RISES }

const RUN_TIME := 0.3
const CREEP := 34.0
## He does not come up inside somebody: this far in front of him, about.
const STAND_OFF := 12.0
const SEES := 9.0 * Tuning.TILE

var form: Form = Form.STANDS
var form_time := 0.0


func _init() -> void:
	worth = 4


func is_puddle() -> bool:
	return form in [Form.RUNS, Form.LIES]


## 1 on his feet, 0 flat.
func height() -> float:
	match form:
		Form.RUNS:
			return 1.0 - clampf(form_time / RUN_TIME, 0.0, 1.0)
		Form.LIES:
			return 0.0
		Form.RISES:
			return clampf(form_time / windup_time() * 1.6, 0.0, 1.0)
	return 1.0


func bounds() -> Rect2:
	return Rect2() if is_puddle() else super()


func is_engaged() -> bool:
	return form == Form.RISES or (form == Form.STANDS and super())


func has_weight() -> bool:
	return not is_puddle()


func take_blow(blow: Blow, from_x: float) -> Outcome:
	if is_puddle():
		return Outcome.NONE
	form = Form.STANDS
	return super(blow, from_x)


func tick(delta: float, grounded: bool, pull: float = Tuning.GRAVITY) -> void:
	if is_alive():
		_weather(grounded)
	if form == Form.STANDS:
		super(delta, grounded, pull)
		return
	form_time += delta
	velocity = Vector2(0.0, minf(velocity.y + pull * delta, MAX_FALL))
	match form:
		Form.RUNS:
			if form_time >= RUN_TIME:
				_become(Form.LIES)
		Form.LIES:
			velocity.x = _creep(grounded)
		Form.RISES:
			if form_time >= windup_time():
				_become(Form.STANDS)
				_enter(State.STRIKE)
				struck.emit()
				cue.emit(&"sword", {"pitch": 0.78})


func _weather(grounded: bool) -> void:
	var rain := Rain.over(level)
	var wet := rain != null and rain.air == Rain.Air.WET
	if wet and form == Form.STANDS and grounded:
		_enter(State.LOOK)
		_become(Form.RUNS)
	elif not wet and is_puddle():
		_become(Form.RISES)
		_turn_to_him()
		alerted.emit()
		cue.emit(&"cloth", {"pitch": 0.7})


func _become(next: Form) -> void:
	form = next
	form_time = 0.0


func _turn_to_him() -> void:
	var off := target_rect.get_center().x - global_position.x
	if target_rect.size != Vector2.ZERO and off != 0.0:
		facing = int(signf(off))


## Toward him along the floor he is on, and never over the end of it.
func _creep(grounded: bool) -> float:
	if target_rect.size == Vector2.ZERO:
		return 0.0
	var off := target_rect.get_center().x - global_position.x
	if absf(off) < STAND_OFF or absf(off) > SEES \
			or absf(target_rect.end.y - global_position.y) > SAME_FLOOR * 4.0:
		return 0.0
	_turn_to_him()
	return 0.0 if _beat_ends(grounded) else facing * CREEP
