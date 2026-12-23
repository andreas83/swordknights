class_name Goose
extends Foe
## A goose, behind a plain door, in a ruin that has one (PlainDoor). The hardest
## fight in the game, and nothing in the level says so.
##
## ## What makes it hard, and what keeps it fair
##
## It turns steel. Awake and facing him, its bill meets every blade and every
## heel (`Outcome.BLOCKED`), and a blow it has turned is answered at once. The
## only time it can be cut is after a mistake of its own: a bite or a rush that
## met nobody (RECOVER), a bill that met a parry (REEL), or its back. One cut an
## opening, because it flaps out of reach of the second. Seven of those.
## An attack that did what it was for leaves no opening at all.
##
## What it never does is surprise. It is harmless to touch, and each of its
## three attacks has a tell of the sentinel's 27 frames, through warn(), in a
## silhouette of its own:
##
## | Tell | The outline | Then | The answer |
## | --- | --- | --- | --- |
## | HISS | neck out flat along the floor | BITE: a lunge | parry it, or step back |
## | FAN | upright, wings open | BEAT: both sides at once | get out: no blade stops a wing |
## | EYE | neck straight up, head cocked | SNATCH: a rush, bill at the hilt | parry, jump or roll |
##
## They come in a fixed order (ORDER), so a second visit is worth something.
## With three hearts left it bites twice before it rests.
##
## ## The sword
##
## A SNATCH that lands costs no heart. It takes the sword out of his hand
## (FoeDanger.takes) and runs. He runs faster. A heel or a sweep makes it drop
## the thing and reel, which is the best opening there is; and if he cannot
## catch it the sword comes home by itself after PrinceBlade.TAKEN_TIME, because
## a lost sword must never cost the game.
##
## ## It is not killed
##
## Beaten, it sits down and thinks, and leaves through the ceiling. There is no
## blood on it (bleeds()). From then on it is a hat (Deeds.GOOSE).

## It lost a few feathers: for the art.
signal plucked(count: int)

enum State {
	WAIT, NOTICE, STALK, HISS, BITE, FAN, BEAT, EYE, SNATCH, CARRY,
	RECOVER, REEL, FLAP, YIELD,
}

const BODY := Vector2(13.0, 17.0)
const MAX_HEALTH := 7
## At this many hearts it bites twice.
const ANGRY_AT := 3
const STALK_SPEED := 64.0
const CARRY_SPEED := 74.0
const MAX_FALL := 360.0

const TELL_TIME := Patrol.WINDUP_TIME
const NOTICE_TIME := 0.7
const BITE_TIME := 0.15
const BITE_SPEED := 230.0
const BEAT_TIME := 0.2
const SNATCH_TIME := 0.42
const SNATCH_SPEED := 235.0
const RECOVER_TIME := 0.55
const REEL_TIME := Patrol.PARRIED_TIME
const FLAP_TIME := 0.4
const FLAP_SPEED := 120.0
const YIELD_TIME := 3.0

## How far off it notices him, and how near each attack wants him: the gap
## between the two bodies.
const NOTICE_GAP := 100.0
const REACH := {State.HISS: 26.0, State.FAN: 9.0, State.EYE: 78.0}
## How long it chases a gap it cannot close before it thinks of something else.
const PATIENCE := 1.6
const ORDER: Array[State] = [
	State.HISS, State.EYE, State.HISS, State.FAN, State.EYE, State.FAN,
]
const BILL := 11.0
const WINGS := 17.0

var facing := -1
var health := MAX_HEALTH
var state := State.WAIT
var state_time := 0.0
var on_screen := true
## The prince's sword while it has it, or null.
var loot: PrinceBlade

var _turn := 0
var _again := false
var _spent := false
var _chased := 0.0


## Its teeth are not its own. Nobody has asked whose.
func _init() -> void:
	worth = 8
	kneels = false


func _ready() -> void:
	super()
	motion_mode = CharacterBody2D.MOTION_MODE_GROUNDED
	up_direction = Vector2.UP
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = BODY
	shape.shape = rect
	shape.position = Vector2(0.0, -BODY.y * 0.5)
	add_child(shape)
	if get_node_or_null("Art") == null:
		var art := GooseArt.new()
		art.name = "Art"
		add_child(art)


## --- the contract -----------------------------------------------------------

func bounds() -> Rect2:
	return Rect2(global_position - Vector2(BODY.x * 0.5, BODY.y), BODY)


func is_alive() -> bool:
	return state != State.YIELD


func has_weight() -> bool:
	return false


func bleeds() -> bool:
	return false


## A goose is not taken in by a man lying down.
func is_fooled() -> bool:
	return false


func is_engaged() -> bool:
	return is_alive() and state != State.WAIT


func is_dangerous() -> bool:
	return not _spent and state in [State.BITE, State.BEAT, State.SNATCH]


## Whether a blade gets through: only after a mistake of its own.
func is_open() -> bool:
	return state == State.RECOVER or state == State.REEL


func dangers() -> Array[FoeDanger]:
	var out: Array[FoeDanger] = []
	if not is_dangerous():
		return out
	var danger: FoeDanger
	if state == State.BEAT:
		danger = FoeDanger.make(bounds().grow_individual(WINGS, 4.0, WINGS, 0.0),
			global_position.x)
		# Both wings, floor to shoulder: there is no under, only out.
		danger.rollable = false
	else:
		danger = FoeDanger.make(_bill_rect(), global_position.x)
		danger.parry = _turned
	if state == State.SNATCH:
		danger.damage = 0
		danger.push = Vector2(70.0, -60.0)
		danger.stagger = 0.25
		danger.takes = _take
	danger.on_landed = func(_dealt: bool) -> void: _spent = true
	out.append(danger)
	return out


func _bill_rect() -> Rect2:
	var front := global_position.x + facing * BODY.x * 0.5
	return Rect2(front if facing > 0 else front - BILL, global_position.y - 15.0, BILL, 11.0)


func take_blow(blow: Blow, from_x: float) -> Outcome:
	if not is_alive():
		return Outcome.NONE
	if blow == Blow.KICK or blow == Blow.SWEEP:
		return super(blow, from_x)
	var behind := signf(from_x - global_position.x) == -float(facing) \
		and state not in [State.WAIT, State.NOTICE, State.FLAP]
	if is_open() or behind:
		return super(blow, from_x)
	cue.emit(&"honk", {"pitch": 1.25, "volume_db": -6.0})
	if state == State.STALK or state == State.WAIT or state == State.NOTICE:
		_face(from_x)
		_enter(State.HISS)
	return Outcome.BLOCKED


## Its hands are full, so it has nothing to turn a heel with.
func knock(from_x: float) -> bool:
	if state != State.CARRY:
		return false
	if _has_loot():
		loot.direction = facing
		loot.knock_down()
	loot = null
	_face(from_x)
	velocity = Vector2(-facing * 60.0, -70.0)
	plucked.emit(3)
	_enter(State.REEL)
	cue.emit(&"honk", {"pitch": 0.85})
	return true


func hit(from_x: float) -> bool:
	if not is_alive():
		return false
	health -= 1
	_let_go()
	plucked.emit(4 if health > 0 else 12)
	_face(from_x)
	if health <= 0:
		velocity = Vector2.ZERO
		_enter(State.YIELD)
		if Deeds.record(Deeds.GOOSE):
			said.emit("THE GOOSE HAS DECIDED TO LIKE YOU", "IT WILL BE IN THE WARDROBE")
		defeated.emit()
		return true
	velocity = Vector2(-facing * FLAP_SPEED, -130.0)
	_enter(State.FLAP)
	return false


func wound_voice() -> StringName:
	return &"honk"


## The tell before each of the three, through the assist.
func tell_time() -> float:
	return warn(TELL_TIME)


## --- the step -----------------------------------------------------------------

func _physics_process(delta: float) -> void:
	on_screen = _in_view()
	tick(delta, is_on_floor(), BodyGravity.of(self))
	if state == State.YIELD and state_time > YIELD_TIME * 0.45:
		# Up, and out, through whatever is there.
		position += Vector2(facing * 14.0, -70.0) * delta
		if state_time >= YIELD_TIME:
			queue_free()
		return
	move_and_slide()


## One frame of decision, with `grounded` handed in so that a test needs no
## physics world.
func tick(delta: float, grounded: bool, pull: float = Tuning.GRAVITY) -> void:
	state_time += delta
	velocity.y = minf(velocity.y + pull * delta, MAX_FALL)
	match state:
		State.WAIT:
			velocity.x = 0.0
			if on_screen and _sees_him() and _gap() <= NOTICE_GAP:
				_face(target_rect.get_center().x)
				_enter(State.NOTICE)
				cue.emit(&"honk", {})
		State.NOTICE:
			if state_time >= NOTICE_TIME:
				_enter(State.STALK)
		State.STALK:
			_stalk(delta, grounded)
		State.HISS, State.FAN, State.EYE:
			velocity.x = 0.0
			if state_time >= tell_time():
				_strike()
		State.BITE:
			velocity.x = facing * BITE_SPEED
			if state_time >= BITE_TIME:
				_after_bite()
		State.BEAT:
			velocity.x = 0.0
			if state_time >= BEAT_TIME:
				_enter(State.STALK if _spent else State.RECOVER)
		State.SNATCH:
			velocity.x = facing * SNATCH_SPEED
			if _has_loot():
				_enter(State.CARRY)
			elif state_time >= SNATCH_TIME or _wall_ahead():
				_enter(State.RECOVER)
		State.CARRY:
			_carry()
		State.RECOVER:
			velocity.x = move_toward(velocity.x, 0.0, 900.0 * delta)
			if state_time >= RECOVER_TIME:
				_enter(State.STALK)
		State.REEL:
			velocity.x = move_toward(velocity.x, 0.0, 300.0 * delta)
			if state_time >= REEL_TIME:
				_enter(State.STALK)
		State.FLAP:
			if state_time >= FLAP_TIME and grounded:
				_enter(State.STALK)


## Walks him down until he is as near as the next attack wants him.
func _stalk(delta: float, grounded: bool) -> void:
	velocity.x = 0.0
	if not _sees_him():
		return
	_face(target_rect.get_center().x)
	_chased += delta
	var next := ORDER[_turn % ORDER.size()]
	if (next == State.EYE and not target_armed) or _chased > PATIENCE:
		_turn += 1
		_chased = 0.0
		return
	if grounded and _gap() <= float(REACH[next]):
		_turn += 1
		_enter(next)
		cue.emit(&"hiss" if next == State.HISS else &"honk",
			{"pitch": 0.8 if next == State.FAN else 1.5, "volume_db": -4.0}
			if next != State.HISS else {})
	elif not _wall_ahead():
		velocity.x = facing * STALK_SPEED


func _strike() -> void:
	match state:
		State.HISS:
			_enter(State.BITE)
			cue.emit(&"sword", {"pitch": 1.5, "volume_db": -5.0})
		State.FAN:
			_enter(State.BEAT)
			cue.emit(&"cloth", {"pitch": 0.7})
		State.EYE:
			_enter(State.SNATCH)
			cue.emit(&"step_run", {"pitch": 1.6})


## With little left to lose it goes again, once, with the whole tell again.
func _after_bite() -> void:
	velocity.x = 0.0
	if health <= ANGRY_AT and not _again and not _spent and _sees_him():
		_again = true
		_face(target_rect.get_center().x)
		_enter(State.HISS)
		cue.emit(&"hiss", {"pitch": 1.2})
		return
	_again = false
	_enter(State.STALK if _spent else State.RECOVER)


## Away from him, and at a wall back past him: there is nowhere else to go.
func _carry() -> void:
	if not _has_loot():
		loot = null
		_enter(State.STALK)
		return
	if _wall_ahead():
		facing = -facing
	elif _sees_him() and _gap() > 40.0:
		facing = -int(signf(target_rect.get_center().x - global_position.x))
	velocity.x = facing * CARRY_SPEED
	loot.position = global_position + Vector2(facing * 9.0, -16.0)
	loot.direction = facing


func _take(blade: PrinceBlade) -> void:
	loot = blade
	loot.take()
	# The first thing it does with it is leave.
	facing = -facing
	cue.emit(&"honk", {"pitch": 1.4})


func _has_loot() -> bool:
	return loot != null and loot.is_taken()


func _let_go() -> void:
	if _has_loot():
		loot.knock_down()
	loot = null


func _turned() -> bool:
	velocity.x = -facing * 70.0
	_again = false
	_enter(State.REEL)
	return true


## --- what it can see ----------------------------------------------------------

func _sees_him() -> bool:
	return target_rect.has_area() \
		and absf(target_rect.end.y - global_position.y) <= 4.0 * Level.TILE


## The gap between the two bodies, 0 when they overlap.
func _gap() -> float:
	return maxf(0.0, absf(target_rect.get_center().x - global_position.x)
		- (target_rect.size.x + BODY.x) * 0.5)


func _wall_ahead() -> bool:
	return level != null and level.looks_solid_at(
		global_position + Vector2(facing * (BODY.x * 0.5 + 3.0), -6.0))


func _face(x: float) -> void:
	var toward := int(signf(x - global_position.x))
	if toward != 0:
		facing = toward


func _in_view() -> bool:
	var viewport := get_viewport()
	if viewport == null:
		return true
	var view := viewport.get_canvas_transform().affine_inverse() * viewport.get_visible_rect()
	return view.intersects(bounds())


func _enter(next: State) -> void:
	state = next
	state_time = 0.0
	_spent = false
	_chased = 0.0
