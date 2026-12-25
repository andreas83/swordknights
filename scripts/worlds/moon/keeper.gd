class_name Keeper
extends Patrol
## The Keeper of the last mirror: somebody who was posted up here, and nobody told him that it
## was over.
##
## Three parts. **The leap**: he fences like a guard and jumps like the others up here, and is
## open when he is down on his knee. **The blade**: he goes to one end of the court and throws it,
## and it goes round the Moon. Until he has it back his hands are empty and every blow counts,
## but it comes in again on the other side, and whoever is on his way to him has it behind him.
## **Two of them**, one to each side, and they meet in the middle; and he leaps while they
## are gone. A blade that is turned back finds him, and is a wound as well.
##
## A part that is won stays won (as with the Master: his post's memory), so a death puts them
## both back at the start of the part they were in. Every warning is a Foe.warn().
##
## He is a Patrol for his body and his stride, and so that PatrolArt can pose him: `state` is
## what he looks like, `act` is what he does.

signal phase_began(phase: Phase)

enum Phase { LEAP, BLADE, TWO }
enum Act { WAITS, FENCES, GOES, AIMS, EMPTY, CROUCHES, JUMPS, KNEELS }

const WOUNDS: Array[int] = [2, 2, 2]
const STRIDE := 38.0
const GO_TIME := 1.0
const AIM_TIME := 0.85
const CROUCH_TIME := 0.75
const JUMP_TIME := 0.95
const KNEEL_TIME := 1.5
const DOWN_TIME := 2.4
## Empty hands for no longer than this, however far it has to go.
const EMPTY_LONGEST := 7.0
const LEAPS_FROM := 60.0
const LEAPS_TO := 170.0
const COURT_EDGE := 2.0 * Tuning.TILE

var phase: Phase = Phase.LEAP
var act: Act = Act.WAITS
var act_time := 0.0
var wounds := 0
var court := Vector2(0.0, 320.0)

var _memory: Dictionary = {}
var _blades := 0
var _kneels_for := KNEEL_TIME
var _since_leap := 0.0


func _init() -> void:
	health = 99
	worth = 60
	kneels = false


func _ready() -> void:
	super()
	state = State.LOOK
	add_to_group(ExitDoor.HELD_SHUT)


func place(site: EntitySite) -> void:
	super(site)
	_memory = site.memory
	phase = clampi(int(_memory.get("phase", Phase.LEAP)), Phase.LEAP, Phase.TWO) as Phase
	if level == null or level.data == null:
		return
	var from := site.cell
	var to := site.cell
	while _is_court(from + Vector2i.LEFT):
		from.x -= 1
	while _is_court(to + Vector2i.RIGHT):
		to.x += 1
	court = Vector2(from.x, to.x + 1.0) * Tuning.TILE


func _is_court(cell: Vector2i) -> bool:
	var data := level.data
	return cell.x >= 0 and cell.x < data.cols and not data.is_solid(cell.x, cell.y) \
		and data.is_solid(cell.x, cell.y + 1)


## --- the contract ----------------------------------------------------------------------

func is_guard() -> bool:
	return false


func is_fooled() -> bool:
	return false


func is_engaged() -> bool:
	return is_alive() and act != Act.WAITS


func has_his_blade() -> bool:
	return _blades == 0


func aim_time() -> float:
	return warn(AIM_TIME)


func crouch_time() -> float:
	return warn(CROUCH_TIME)


func bounds() -> Rect2:
	# On his way to the end of the court nobody reaches him.
	return Rect2() if act == Act.GOES else super()


func is_open() -> bool:
	if act == Act.FENCES:
		return state in [State.RECOVER, State.STAGGER]
	return act in [Act.EMPTY, Act.KNEELS] or act == Act.CROUCHES and _blades > 0


func is_dangerous() -> bool:
	return not dangers().is_empty()


func dangers() -> Array[FoeDanger]:
	if not is_alive():
		return []
	if act == Act.FENCES and state == State.STRIKE:
		return super()
	if act == Act.JUMPS and act_time > 0.15:
		# With the blade, or with both boots.
		var front := global_position.x + BODY.x * 0.5 * facing
		var danger := FoeDanger.make(Rect2(front - (3.0 if facing > 0 else 11.0),
			global_position.y - 15.0, 14.0, 15.0), global_position.x)
		if has_his_blade():
			danger.parry = parried
		return [danger]
	return []


func parried() -> bool:
	if act == Act.JUMPS:
		_kneel(DOWN_TIME)
		staggered.emit()
		return true
	return act == Act.FENCES and super()


func take_blow(blow: Blow, from_x: float) -> Outcome:
	if not is_alive() or act == Act.GOES:
		return Outcome.NONE
	if act == Act.WAITS:
		_begin()
		return Outcome.BLOCKED
	if blow == Blow.SHOT:
		return Outcome.KILLED if hit(from_x) else Outcome.WOUNDED
	if is_open():
		if blow in [Blow.KICK, Blow.SWEEP]:
			return Outcome.STAGGERED
		return Outcome.KILLED if hit(from_x) else Outcome.WOUNDED
	if act == Act.FENCES:
		var from_front := signf(from_x - global_position.x) == float(facing)
		if blow in [Blow.KICK, Blow.SWEEP]:
			return Outcome.STAGGERED if knock(from_x) else Outcome.BLOCKED
		if blow in [Blow.PLUNGE, Blow.STOMP] or not from_front:
			return Outcome.KILLED if hit(from_x) else Outcome.WOUNDED
	cue.emit(&"sword_hit", {"pitch": 1.3, "volume_db": -4.0})
	return Outcome.BLOCKED


## A wound: he goes to the far end and it begins again; the last of a part is the part.
func hit(from_x: float) -> bool:
	if not is_alive():
		return false
	wounds += 1
	if wounds >= WOUNDS[phase]:
		wounds = 0
		if phase == Phase.TWO:
			health = 0
			velocity = Vector2(signf(global_position.x - from_x) * 50.0, -70.0)
			_enter(State.DYING)
			remove_from_group(ExitDoor.HELD_SHUT)
			_drop_the_blades()
			defeated.emit()
			return true
		phase = (phase + 1) as Phase
		_memory["phase"] = phase
	_drop_the_blades()
	_go_from(from_x)
	return false


## --- what he does ------------------------------------------------------------------------

func tick(delta: float, grounded: bool, pull: float = Tuning.GRAVITY) -> void:
	_since_leap += delta
	if not is_alive() or act == Act.FENCES:
		if is_alive():
			_follow(grounded)
		if not is_alive() or act == Act.FENCES:
			super(delta, grounded, pull)
			if state == State.WALK:
				velocity.x = facing * STRIDE
		return
	act_time += delta
	state_time += delta
	velocity.y = minf(velocity.y + pull * delta, MAX_FALL)
	if not act in [Act.GOES, Act.JUMPS]:
		velocity.x = 0.0
	match act:
		Act.WAITS:
			if target_rect.size != Vector2.ZERO and target_rect.end.y > global_position.y - 60.0 \
					and target_rect.position.x > court.x + 8.0 \
					and target_rect.end.x < court.y - COURT_EDGE \
					and absf(target_rect.end.y - global_position.y) < 8.0:
				_begin()
		Act.GOES:
			if act_time > 0.3 and grounded:
				_begin()
		Act.AIMS:
			_look_like(State.WINDUP, act_time / aim_time() * windup_time() * 0.98)
			if act_time >= aim_time():
				_throw()
		Act.EMPTY:
			_tick_empty()
		Act.CROUCHES:
			_look_like(State.WINDUP, act_time / crouch_time() * windup_time() * 0.98)
			if act_time >= crouch_time():
				_jump(pull)
		Act.JUMPS:
			_look_like(State.STRIKE, STRIKE_TIME * 0.6)
			if act_time > 0.2 and grounded:
				_kneel(KNEEL_TIME)
				cue.emit(&"land_soft", {"pitch": 0.7})
		Act.KNEELS:
			_look_like(State.RECOVER, 0.1)
			if act_time >= _kneels_for:
				_get_up()


func _follow(grounded: bool) -> void:
	if target_rect.size == Vector2.ZERO or not state in [State.WALK, State.LOOK]:
		return
	_turn_to_him()
	if state == State.LOOK and state_time > 0.12:
		_enter(State.WALK)
	var off := absf(target_rect.get_center().x - global_position.x)
	if grounded and off > LEAPS_FROM and off < LEAPS_TO and _since_leap > 1.6:
		_crouch()


func _tick_empty() -> void:
	_look_like(State.LOOK, 0.0)
	_turn_to_him()
	if _blades <= 0:
		_get_up()
	elif act_time > EMPTY_LONGEST:
		_drop_the_blades()
		_get_up()
	elif phase == Phase.TWO and act_time > 1.5 and _since_leap > 3.0:
		_crouch()


func _crouch() -> void:
	_turn_to_him()
	_do(Act.CROUCHES)
	velocity.x = 0.0
	alerted.emit()
	cue.emit(&"cloth", {"pitch": 0.5})


## Onto where he is now, and never off the court.
func _jump(pull: float) -> void:
	_since_leap = 0.0
	var to := clampf(target_rect.get_center().x if target_rect.size != Vector2.ZERO
		else global_position.x, court.x + 14.0, court.y - 14.0)
	_do(Act.JUMPS)
	velocity = Vector2((to - global_position.x) / JUMP_TIME, -pull * JUMP_TIME * 0.5)
	struck.emit()
	cue.emit(&"sword", {"pitch": 0.7})


func _throw() -> void:
	_do(Act.EMPTY)
	_since_leap = 0.0
	for side: int in ([facing, -facing] if phase == Phase.TWO else [facing]):
		var blade := KeeperBlade.make(global_position, side)
		_blades += 1
		blade.spent.connect(func() -> void: _blades = maxi(0, _blades - 1))
		launch(blade)
	struck.emit()
	cue.emit(&"sword", {"pitch": 0.6})


## What is still on its way belongs to nobody, and is gone.
func _drop_the_blades() -> void:
	_blades = 0
	if not is_inside_tree() or get_parent() == null:
		return
	for node: Node in get_parent().get_children():
		var blade := node as KeeperBlade
		if blade != null and not blade.is_spent() and not blade.reflected:
			blade.spend()


func _kneel(seconds: float) -> void:
	velocity.x = 0.0
	_kneels_for = seconds
	_do(Act.KNEELS)


func _get_up() -> void:
	if _blades > 0:
		_do(Act.EMPTY)
	else:
		_begin()


func _begin() -> void:
	phase_began.emit(phase)
	_turn_to_him()
	if phase == Phase.LEAP:
		act = Act.FENCES
		_enter(State.WALK)
		return
	_do(Act.AIMS)
	alerted.emit()
	cue.emit(&"cloth", {"pitch": 0.6})


## To the end of the court that is further from `from_x`, high over his head.
func _go_from(from_x: float) -> void:
	var goal := court.y - 34.0 if from_x < (court.x + court.y) * 0.5 else court.x + 34.0
	_do(Act.GOES)
	_look_like(State.LOOK, 0.0)
	velocity = Vector2((goal - global_position.x) / GO_TIME, -BodyGravity.of(self) * GO_TIME * 0.5)


func _do(next: Act) -> void:
	act = next
	act_time = 0.0


func _look_like(pose: State, at: float) -> void:
	state = pose
	state_time = at


func _turn_to_him() -> void:
	var off := target_rect.get_center().x - global_position.x
	if target_rect.size != Vector2.ZERO and off != 0.0:
		facing = int(signf(off))
