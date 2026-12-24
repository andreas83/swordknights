class_name Master
extends Patrol
## The Master of the temple in the snow, who ends China: everything the way here taught, asked
## once more by the one who taught it.
##
## Four parts, and each is a lesson that was given on the way. **The blade**: he turns
## every cut from the front, as the monk did, and is open to a kick, from above, from
## behind, and for as long as his own blade is down. **The wind**: he goes to one end of the
## court, gathers it, and it comes with three strokes of ink on it; whoever keeps down is
## neither moved nor hit, and then he is out of breath, and has to be reached. **The ink**: he
## goes into the ground and comes up under whoever stands still. **The last stroke**: one,
## across the whole court, told for twice as long as anything else here. It is not to be
## stepped away from. It is turned aside, or it comes again.
##
## A part that is won stays won, as with the King (scripts/entities/eclipse.gd): it is written
## to his post's memory, and a death puts them both back at the start of the part they were in.
## Every warning is a Foe.warn() and none is under twenty-seven frames.
##
## He is a Patrol for his body, his stride and his blade, and so that PatrolArt can pose him:
## `state` is what he looks like, `act` is what he does.

## He has taken his place in front of somebody: the fight, or its next part, begins.
signal phase_began(phase: Phase)

enum Phase { BLADE, WIND, INK, LAST }
enum Act { SITS, FENCES, LEAPS, GATHERS, BLOWS, WINDED, SINKS, UNDER, MARKS, RISES, DRAWS,
	DASHES, STANDS, KNEELS }

const WOUNDS: Array[int] = [2, 2, 2, 1]
const STRIDE := 42.0
const LEAP_TIME := 0.62
## The wind: how long he gathers it, how long it blows, and when the strokes come.
const GATHER_TIME := 0.8
const BLOW_TIME := 2.3
const STROKES: Array[float] = [0.3, 0.7, 1.1]
const PUSH := 74.0
const WINDED_TIME := 2.6
## The ink.
const SINK_TIME := 0.3
const UNDER_TIME := 1.0
## Under who is far away, he takes longer; but not for ever.
const UNDER_LONGEST := 2.4
const UNDER_REACH := 8.0
const UNDER_SPEED := 130.0
const RISE_LIVE := 0.2
const RISE_SPEED := -215.0
const SPENT_TIME := 0.95
const COLUMN := Vector2(20.0, 38.0)
## The last stroke.
const DRAW_TIME := 0.9
const DASH_SPEED := 400.0
const DASH_BLADE := 20.0
const STAND_TIME := 0.8
const KNEEL_TIME := 2.6
## Open after the last stroke is turned, he is hit once. That is the end of it.
const COURT_EDGE := 2.0 * Tuning.TILE

var phase: Phase = Phase.BLADE
var act: Act = Act.SITS
var act_time := 0.0
## Wounds he has taken in this part.
var wounds := 0
## Blades he has turned, and strokes of his own he has let go of in this breath.
var turned_aside := 0
## The floor he fights on: the x of its two ends.
var court := Vector2(0.0, 320.0)

var _memory: Dictionary = {}
var _let_go := 0
var _rises_left := 0
var _goal := 0.0


func _init() -> void:
	health = 99
	worth = 40
	kneels = false


func _ready() -> void:
	super()
	state = State.LOOK
	add_to_group(ExitDoor.HELD_SHUT)


func place(site: EntitySite) -> void:
	super(site)
	_memory = site.memory
	phase = clampi(int(_memory.get("phase", Phase.BLADE)), Phase.BLADE, Phase.LAST) as Phase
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
	return is_alive() and act != Act.SITS


## In the ground, or in the air on his way to somewhere: nobody reaches him.
func is_away() -> bool:
	return act in [Act.SINKS, Act.UNDER, Act.MARKS, Act.LEAPS]


func bounds() -> Rect2:
	return Rect2() if is_away() else super()


## Whether a blade from the front wounds him now.
func is_open() -> bool:
	if act == Act.FENCES:
		return state in [State.RECOVER, State.STAGGER]
	return act in [Act.WINDED, Act.KNEELS]


func is_dangerous() -> bool:
	return not dangers().is_empty()


func dangers() -> Array[FoeDanger]:
	var out: Array[FoeDanger] = []
	if not is_alive():
		return out
	var feet := global_position
	match act:
		Act.FENCES:
			if state == State.STRIKE:
				return super()
		Act.RISES:
			if act_time < RISE_LIVE:
				var column := FoeDanger.make(Rect2(feet.x - COLUMN.x * 0.5, feet.y - COLUMN.y,
					COLUMN.x, COLUMN.y), feet.x)
				column.evadable = false
				column.rollable = false
				out.append(column)
		Act.DASHES:
			var front := feet.x + BODY.x * 0.5 * facing
			var stroke := FoeDanger.make(Rect2(front if facing > 0 else front - DASH_BLADE,
				feet.y - CUT_HIGH, DASH_BLADE, CUT_HIGH - CUT_LOW), feet.x)
			stroke.evadable = false
			stroke.rollable = false
			stroke.parry = parried
			out.append(stroke)
	return out


func parried() -> bool:
	if act == Act.DASHES:
		_do(Act.KNEELS)
		velocity.x = 0.0
		staggered.emit()
		return true
	return act == Act.FENCES and super()


func take_blow(blow: Blow, from_x: float) -> Outcome:
	if not is_alive() or is_away():
		return Outcome.NONE
	if act == Act.SITS:
		_begin()
		return Outcome.BLOCKED
	if blow == Blow.SHOT and act in [Act.GATHERS, Act.BLOWS]:
		# His own stroke, back at him: it takes his breath.
		_do(Act.WINDED)
		return Outcome.STAGGERED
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
	turned_aside += 1
	cue.emit(&"sword_hit", {"pitch": 1.5, "volume_db": -4.0})
	return Outcome.BLOCKED


## A wound: he leaves it at that and goes to the far end; the last of a part is the part.
func hit(from_x: float) -> bool:
	if not is_alive():
		return false
	wounds += 1
	if wounds < WOUNDS[phase]:
		_leap_from(from_x)
		return false
	wounds = 0
	if phase == Phase.LAST:
		health = 0
		velocity = Vector2(signf(global_position.x - from_x) * 60.0, -60.0)
		_enter(State.DYING)
		remove_from_group(ExitDoor.HELD_SHUT)
		defeated.emit()
		return true
	phase = (phase + 1) as Phase
	_memory["phase"] = phase
	_leap_from(from_x)
	return false


## The wind he makes at anybody in the court, on top of what every foe is asked.
func meet(contact: Contact) -> void:
	super(contact)
	if act != Act.BLOWS or not contact.alive or not contact.blown.is_valid():
		return
	if contact.feet.x > court.x and contact.feet.x < court.y:
		contact.blown.call(facing * PUSH * wind() / 60.0)


## How hard it blows, 0 to 1, for the snow as well.
func wind() -> float:
	match act:
		Act.GATHERS:
			return 0.3 * clampf(act_time / warn(GATHER_TIME), 0.0, 1.0)
		Act.BLOWS:
			return minf(1.0, minf(act_time * 8.0, (BLOW_TIME - act_time) * 5.0))
	return 0.0


## --- what he does ---------------------------------------------------------------------------

func tick(delta: float, grounded: bool, pull: float = Tuning.GRAVITY) -> void:
	if not is_alive() or act == Act.FENCES:
		if is_alive():
			_follow()
		super(delta, grounded, pull)
		if state == State.WALK:
			velocity.x = facing * STRIDE
		return
	act_time += delta
	state_time += delta
	velocity.y = minf(velocity.y + pull * delta, MAX_FALL)
	if act != Act.LEAPS:
		velocity.x = 0.0
	if act == Act.SITS:
		if target_rect.size != Vector2.ZERO and target_rect.position.x > court.x + COURT_EDGE \
				and target_rect.end.y > global_position.y - 60.0:
			_begin()
		return
	if phase == Phase.INK and act != Act.LEAPS:
		_tick_ink(grounded)
	else:
		_tick_standing(grounded)


## He goes for whoever is there, and never walks his beat.
func _follow() -> void:
	if target_rect.size == Vector2.ZERO or not state in [State.WALK, State.LOOK]:
		return
	_turn_to_him()
	if state == State.LOOK and state_time > 0.12:
		_enter(State.WALK)


func _tick_standing(grounded: bool) -> void:
	match act:
		Act.LEAPS:
			if act_time > 0.2 and grounded:
				_begin()
		Act.GATHERS:
			_look_like(State.WINDUP, act_time / warn(GATHER_TIME) * windup_time() * 0.98)
			if act_time >= warn(GATHER_TIME):
				_do(Act.BLOWS)
				_let_go = 0
				cue.emit(&"cloth", {"pitch": 0.35, "volume_db": -2.0})
		Act.BLOWS:
			_look_like(State.STRIKE, STRIKE_TIME * 0.7)
			if _let_go < STROKES.size() and act_time >= STROKES[_let_go]:
				_let_go += 1
				launch(InkStroke.make(global_position, facing))
				cue.emit(&"sword", {"pitch": 0.9, "volume_db": -6.0})
			if act_time >= BLOW_TIME:
				_do(Act.WINDED)
		Act.WINDED:
			_look_like(State.RECOVER, 0.1)
			if act_time >= WINDED_TIME:
				_leap_from(target_rect.get_center().x)
		Act.DRAWS:
			_look_like(State.WINDUP, act_time / warn(DRAW_TIME) * windup_time() * 0.98)
			if act_time >= warn(DRAW_TIME):
				_do(Act.DASHES)
				struck.emit()
				cue.emit(&"sword", {"pitch": 0.6})
		Act.DASHES:
			velocity.x = facing * DASH_SPEED
			_look_like(State.STRIKE, STRIKE_TIME * 0.6)
			var end := court.y - 20.0 if facing > 0 else court.x + 20.0
			if (end - global_position.x) * facing <= 0.0:
				_do(Act.STANDS)
		Act.STANDS:
			_look_like(State.LOOK, 0.0)
			if act_time >= STAND_TIME:
				_turn_to_him()
				_do(Act.DRAWS)
				alerted.emit()
		Act.KNEELS:
			_look_like(State.RECOVER, 0.1)
			if act_time >= KNEEL_TIME:
				_do(Act.STANDS)


func _tick_ink(grounded: bool) -> void:
	match act:
		Act.SINKS:
			if act_time >= SINK_TIME:
				_do(Act.UNDER)
		Act.UNDER:
			var off := target_rect.get_center().x - global_position.x
			if target_rect.size == Vector2.ZERO:
				off = 0.0
			velocity.x = clampf(off * 12.0, -UNDER_SPEED, UNDER_SPEED)
			if act_time >= UNDER_TIME and (absf(off) < UNDER_REACH or act_time >= UNDER_LONGEST):
				_do(Act.MARKS)
				alerted.emit()
				cue.emit(&"cloth", {"pitch": 0.7})
		Act.MARKS:
			if act_time >= windup_time():
				_do(Act.RISES)
				_turn_to_him()
				velocity.y = RISE_SPEED
				struck.emit()
				cue.emit(&"sword", {"pitch": 0.78})
		Act.RISES:
			_look_like(State.STRIKE, STRIKE_TIME * 0.7)
			if act_time > RISE_LIVE and grounded:
				_rises_left -= 1
				_do(Act.SINKS if _rises_left > 0 else Act.WINDED)
		Act.WINDED:
			_look_like(State.RECOVER, 0.1)
			if act_time >= SPENT_TIME:
				_start_the_ink()


## Into the part he is in, from wherever he has just landed.
func _begin() -> void:
	phase_began.emit(phase)
	_turn_to_him()
	match phase:
		Phase.BLADE:
			act = Act.FENCES
			_enter(State.WALK)
		Phase.WIND:
			_do(Act.GATHERS)
			alerted.emit()
			cue.emit(&"cloth", {"pitch": 0.5, "volume_db": -6.0})
		Phase.INK:
			_start_the_ink()
		Phase.LAST:
			_do(Act.STANDS)


## Once, and after the first wound twice in a row before he is out of breath.
func _start_the_ink() -> void:
	_rises_left = 1 + wounds
	_do(Act.SINKS)


## To the end of the court that is further from `from_x`.
func _leap_from(from_x: float) -> void:
	_goal = court.y - 34.0 if from_x < (court.x + court.y) * 0.5 else court.x + 34.0
	_do(Act.LEAPS)
	_look_like(State.LOOK, 0.0)
	velocity = Vector2((_goal - global_position.x) / LEAP_TIME,
		-Tuning.GRAVITY * LEAP_TIME * 0.5)


func _do(next: Act) -> void:
	act = next
	act_time = 0.0


## The pose, for PatrolArt; nothing here is decided by it.
func _look_like(pose: State, at: float) -> void:
	state = pose
	state_time = at


func _turn_to_him() -> void:
	var off := target_rect.get_center().x - global_position.x
	if target_rect.size != Vector2.ZERO and off != 0.0:
		facing = int(signf(off))
