class_name PenHand
extends Foe
## The Inker, in person: not the guard he draws himself as, but the hand that draws, come
## down over the edge of the last page (docs/journey.md, "What the Comic settled").
##
## ## Four things a hand like that can do to a page
##
## | Phase | What he does | What opens him | Wounds |
## | --- | --- | --- | --- |
## | PEN | stabs at the prince, and rules lines through him | the nib sticks in the paper | 3 |
## | PENCIL | draws men, who get up | he comes to rub out the word one of them left | 2 |
## | INK | stabs twice, and the ink runs both ways from the point | the second time, it sticks | 3 |
## | THE_END | writes it, in letters one can stand on | the full stop, up on top of them | 1 |
##
## The second is what the Comic has been about from its first page: whoever dies leaves a
## word, and a word is a place to stand. Here it is the one thing on the page that he has
## not drawn, and he cannot leave it alone.
##
## ## Fair, by the rules of everybody else
##
## Harmless to touch; dangerous in STAB, in RULE and where ink is running. Before a stab he
## hangs still over the place and shakes for the standard warning (aim_time()), and the
## place is marked on the floor; before a line the pen is set down for longer (rule_time());
## a run of ink swells where it starts for SWELL before it goes anywhere. The full stop is
## told twice as long as anything. A blow on him while he is not open rings off, and costs
## nothing. A point comes down on whoever is there, so nobody rolls under it.
##
## ## Won phases stay won
##
## As with the King (Eclipse): the phase he is in is in his post's memory, and a hand put
## back after a death begins with it.
##
## He holds the way out shut until the pen is broken. Nothing here draws (PenHandArt) and
## all of it is tick(), which needs no physics: `position` is the point of the nib.

## The page turns with it (LastPage).
signal phase_begun(phase: int)

enum Phase { PEN, PENCIL, INK, THE_END }
enum State {
	AWAIT, ## over the page, until somebody is on it
	BEGIN, ## a phase's first beat
	HOVER, ## above the prince, and with him
	AIM, ## a stab's tell
	STAB, ## coming down
	STUCK, ## in the paper: the opening, if `open`
	LIFT, ## going up again
	SET, ## a line's tell: the pen is on the floor
	RULE, ## the line
	SKETCH, ## drawing a man
	WATCH, ## until the men are down
	REACH, ## coming for a word
	RUB, ## rubbing it out: the opening
	RECOIL, ## after a wound
	WON, ## after a phase's last
	SIGN, ## writing THE END
	FALL, ## the pen has broken
}

const HAND := &"pen_hand"
const WOUNDS: Array[int] = [3, 2, 3, 1]
## What the narrator says as each begins, and what to do about it.
const LINES: Array[Array] = [
	["THE INKER. IN PERSON.", "CUT THE HAND WHILE THE PEN STICKS"],
	["HE DRAWS HIMSELF SOME HELP.", "A WORD IS A PLACE TO STAND. HE HATES THAT"],
	["AND NOW HE HAS SPILLED IT.", "JUMP THE INK"],
	["HE WOULD LIKE TO STOP HERE.", "ALL HE NEEDS IS A FULL STOP. BE THERE"],
]
const SAY_TIME := 4.5

## The nib's height over the floor, while he waits.
const HIGH := 64.0
## The pen and the fingers on it, up from the point.
const GRIP := Vector2(26.0, 46.0)
const EDGE := 14.0

const BEGIN_TIME := 1.6
const HOVER_TIME: Array[float] = [1.0, 0.0, 0.7, 2.4]
const HOVER_SPEED: Array[float] = [130.0, 110.0, 150.0, 170.0]
const STAB_TIME := 0.1
const POINT := Vector2(11.0, 34.0)
const STUCK_TIME := 1.15
## Stuck, and out again before anybody gets there.
const PRICK_TIME := 0.3
const STOP_TIME := 1.7
const LIFT_TIME := 0.3
## Stabs between two lines.
const STABS := 2

const SET_TIME := 0.7
const RULE_SPEED := 165.0
## How far off he sets the pen down, and how far past the prince he rules.
const RULE_FROM := 118.0
const RULE_POINT := Vector2(12.0, 13.0)

const SKETCH_TIME := 1.5
const SKETCH_FROM := 104.0
## Men he draws, the first time and after.
const MEN: Array[int] = [1, 2]
## A word pops up a moment after whoever it is for.
const WORD_TIME := 0.5
const REACH_TIME := 0.55
const RUB_TIME := 2.6

const SWELL := 0.3
const RUN_SPEED := 112.0
const RUN_FAR := 124.0
const RUN_POINT := Vector2(11.0, 10.0)

const LETTER_EVERY := 0.5
const RECOIL_TIME := 0.8
const WON_TIME := 1.3
const FALL_TIME := 3.4

var phase := Phase.PEN
var state := State.AWAIT
var state_time := 0.0
var wounds := 0
## A blow would wound him.
var open := false
## Where he comes down, or is ruling to.
var mark := Vector2.ZERO
## Ink on the run: {x, way, gone, age}.
var runs: Array[Dictionary] = []
var floor_y := 0.0
var west := -200.0
var east := 200.0

var _memory: Dictionary = {}
var _from := Vector2.ZERO
var _count := 0
var _stuck_for := STUCK_TIME
var _men: Array[Sketch] = []
var _to_draw := 0
var _drawn := 0
var _word: ComicWord
var _said_for := 0.0


func _init() -> void:
	worth = 20
	kneels = false


func _ready() -> void:
	super()
	add_to_group(HAND)
	add_to_group(ExitDoor.HELD_SHUT)
	if get_node_or_null(^"Art") == null:
		var art := PenHandArt.new()
		art.name = "Art"
		add_child(art)


## His page is from wall to wall of the floor his mark is on.
func place(site: EntitySite) -> void:
	super(site)
	_memory = site.memory
	floor_y = site.at.y
	var data := site.level.data
	var left := site.cell.x
	while left > 0 and not data.is_solid(left - 1, site.cell.y):
		left -= 1
	var right := site.cell.x
	while right < data.cols - 1 and not data.is_solid(right + 1, site.cell.y):
		right += 1
	west = left * Level.TILE
	east = (right + 1) * Level.TILE
	position = Vector2(site.at.x, floor_y - HIGH)
	phase = clampi(int(_memory.get("phase", Phase.PEN)), 0, Phase.THE_END) as Phase


## --- the contract -------------------------------------------------------------

func bounds() -> Rect2:
	return Rect2(global_position - Vector2(GRIP.x * 0.5, GRIP.y), GRIP)


func is_alive() -> bool:
	return state != State.FALL


func is_guard() -> bool:
	return false


func has_weight() -> bool:
	return false


func bleeds() -> bool:
	return false


func is_engaged() -> bool:
	return is_alive() and state != State.AWAIT


func is_dangerous() -> bool:
	return is_alive() and (state == State.STAB or state == State.RULE or not runs.is_empty())


func dangers() -> Array[FoeDanger]:
	var out: Array[FoeDanger] = []
	if state == State.STAB:
		out.append(_danger(global_position, POINT))
	elif state == State.RULE:
		out.append(_danger(global_position, RULE_POINT))
	for run: Dictionary in runs:
		if float(run["age"]) >= warn(SWELL):
			out.append(_danger(Vector2(run["x"], floor_y), RUN_POINT))
	return out


static func _danger(foot: Vector2, size: Vector2) -> FoeDanger:
	var danger := FoeDanger.make(Rect2(foot - Vector2(size.x * 0.5, size.y), size), foot.x)
	danger.rollable = false
	return danger


func aim_time() -> float:
	return warn(Patrol.WINDUP_TIME * (2.0 if is_the_stop() else 1.0))


func rule_time() -> float:
	return warn(SET_TIME)


## The one stab that is the end of it.
func is_the_stop() -> bool:
	return phase == Phase.THE_END and mark.y < floor_y - 40.0


## Nobody stands on a hand, and nobody's feet hurt one.
func take_blow(blow: Blow, _from_x: float) -> Outcome:
	if not is_alive() or blow == Blow.STOMP:
		return Outcome.NONE
	if not open or blow == Blow.KICK or blow == Blow.SWEEP:
		return Outcome.BLOCKED
	return Outcome.KILLED if _wound() else Outcome.WOUNDED


func _wound() -> bool:
	wounds += 1
	open = false
	if state == State.RUB and is_instance_valid(_word):
		_word.erase()
	if wounds < WOUNDS[phase]:
		_enter(State.RECOIL)
		return false
	if phase == Phase.THE_END:
		runs.clear()
		_enter(State.FALL)
		cue.emit(&"shatter", {"pitch": 0.7})
		said.emit("", "")
		defeated.emit()
		return true
	_memory["phase"] = phase + 1
	_enter(State.WON)
	cue.emit(&"disarm", {"pitch": 0.6})
	return false


## --- the clock ----------------------------------------------------------------

func _physics_process(delta: float) -> void:
	tick(delta)


func tick(delta: float) -> void:
	state_time += delta
	if _said_for > 0.0:
		_said_for -= delta
		if _said_for <= 0.0:
			said.emit("", "")
	_run(delta)
	match state:
		State.AWAIT:
			if _is_on_the_page():
				_enter(State.BEGIN)
				_say()
				phase_begun.emit(phase)
		State.BEGIN:
			_drift(position.x, delta)
			if state_time >= BEGIN_TIME:
				_enter(_first())
		State.HOVER:
			_hover(delta)
		State.AIM:
			if state_time >= aim_time():
				_from = position
				_enter(State.STAB)
				cue.emit(&"sword", {"pitch": 0.6})
		State.STAB:
			position = _from.lerp(mark, minf(1.0, state_time / STAB_TIME))
			if state_time >= STAB_TIME:
				_stick()
		State.STUCK:
			if state_time >= _stuck_for:
				open = false
				_enter(State.LIFT)
		State.LIFT:
			position.y = lerpf(mark.y, _height(), minf(1.0, state_time / LIFT_TIME))
			if state_time >= LIFT_TIME:
				_enter(State.HOVER)
		State.SET, State.RULE:
			_rule(delta)
		State.SKETCH:
			_sketch()
		State.WATCH:
			_watch(delta)
		State.REACH, State.RUB:
			_rub()
		State.RECOIL, State.WON:
			_recoil(delta)
		State.SIGN:
			_sign(delta)
		State.FALL:
			position.y -= 10.0 * delta if state_time < 1.6 else 90.0 * delta
			if state_time >= FALL_TIME:
				remove_from_group(ExitDoor.HELD_SHUT)
				queue_free()


func _enter(next: State) -> void:
	state = next
	state_time = 0.0


func _say() -> void:
	said.emit(LINES[phase][0], LINES[phase][1])
	_said_for = SAY_TIME


func _is_on_the_page() -> bool:
	return target_rect.size != Vector2.ZERO and target_rect.position.x >= west - 2.0 \
		and target_rect.end.x <= east + 2.0


func _him() -> float:
	return clampf(target_rect.get_center().x, west + EDGE, east - EDGE)


## What a phase begins with.
func _first() -> State:
	_count = 0
	# A new picture, and nothing is written in it yet.
	for word: ComicWord in _words():
		word.erase()
	match phase:
		Phase.PENCIL:
			_to_draw = MEN[mini(wounds, MEN.size() - 1)]
			return State.WATCH
		Phase.THE_END:
			return State.SIGN
	return State.HOVER


## Where he waits: over the floor, or over whatever the prince has climbed.
func _height() -> float:
	if phase == Phase.THE_END and target_rect.size != Vector2.ZERO:
		return minf(floor_y, target_rect.end.y) - HIGH
	return floor_y - HIGH


func _drift(to_x: float, delta: float) -> void:
	position.x = move_toward(position.x, to_x, HOVER_SPEED[phase] * delta)
	position.y = move_toward(position.y, _height(), 150.0 * delta)


## The first stone under `x`, from where he is.
func _ground_at(x: float) -> float:
	if level == null:
		return floor_y
	var y := position.y
	while y < floor_y and level.kind_at_world(Vector2(x, y)) != Tiles.Kind.SOLID:
		y += 4.0
	return minf(floor_y, floorf(y / Level.TILE) * Level.TILE)


## --- the pen ------------------------------------------------------------------

func _hover(delta: float) -> void:
	if not _is_on_the_page():
		state_time = 0.0
		_drift((west + east) * 0.5, delta)
		return
	_drift(_him(), delta)
	var waits := HOVER_TIME[phase]
	if phase == Phase.INK and _count % 3 == 1:
		waits = 0.15
	if phase == Phase.THE_END and target_rect.end.y < floor_y - 60.0:
		waits = 0.5
	if state_time < waits or absf(position.x - _him()) > 10.0:
		return
	if phase != Phase.THE_END and _count % (STABS + 1) == STABS:
		_count += 1
		var way := -1.0 if _him() > (west + east) * 0.5 else 1.0
		_from = position
		mark = Vector2(clampf(_him() + way * RULE_FROM, west + EDGE, east - EDGE), floor_y)
		_enter(State.SET)
		cue.emit(&"cloth", {"pitch": 0.6})
		return
	_count += 1
	mark = Vector2(position.x, _ground_at(position.x))
	_enter(State.AIM)
	cue.emit(&"cloth", {"pitch": 0.7})


func _stick() -> void:
	position = mark
	_enter(State.STUCK)
	impact.emit(mark, 2, 2.6, 0.7)
	cue.emit(&"land_hard", {"pitch": 1.3})
	open = true
	_stuck_for = STUCK_TIME
	match phase:
		Phase.INK:
			for way: int in [-1, 1]:
				runs.append({"x": mark.x + 7.0 * way, "way": way, "gone": 0.0, "age": 0.0})
			open = _count % 3 == 2
		Phase.THE_END:
			open = is_the_stop()
			_stuck_for = STOP_TIME
	if not open:
		_stuck_for = PRICK_TIME


## Down first, at some distance; then along, past him and out at the other side.
func _rule(delta: float) -> void:
	if state == State.SET:
		position = _from.lerp(mark, smoothstep(0.0, 0.4, state_time))
		if state_time < rule_time():
			return
		var way := 1.0 if _him() > mark.x else -1.0
		mark = Vector2(clampf(mark.x + way * RULE_FROM * 2.0, west + EDGE, east - EDGE), floor_y)
		_enter(State.RULE)
		cue.emit(&"sword", {"pitch": 0.5})
		return
	position.x = move_toward(position.x, mark.x, RULE_SPEED * delta)
	if is_equal_approx(position.x, mark.x):
		_enter(State.LIFT)


func _run(delta: float) -> void:
	for run: Dictionary in runs:
		run["age"] += delta
		if float(run["age"]) >= warn(SWELL):
			run["x"] += RUN_SPEED * delta * int(run["way"])
			run["gone"] += RUN_SPEED * delta
	runs = runs.filter(func(run: Dictionary) -> bool:
		return float(run["gone"]) < RUN_FAR \
			and absf(float(run["x"]) - (west + east) * 0.5) < (east - west) * 0.5 - 5.0)


## --- the pencil ---------------------------------------------------------------

func _sketch() -> void:
	var man: Sketch = _men.back()
	var done := minf(1.0, state_time / SKETCH_TIME)
	man.drawn = done
	position = man.position + Vector2(5.0 * sin(state_time * 19.0),
		-21.0 * (1.0 - done) + 2.0 * cos(state_time * 23.0))
	if done < 1.0:
		return
	man.held = false
	_to_draw -= 1
	_drawn += 1
	mark = position
	_enter(State.WATCH)


func _draw_a_man() -> void:
	var way := -1.0 if _him() > (west + east) * 0.5 else 1.0
	if _to_draw % 2 == 0:
		way = -way
	var x := clampf(_him() + way * SKETCH_FROM, west + 2.0 * EDGE, east - 2.0 * EDGE)
	if absf(x - _him()) < SKETCH_FROM * 0.5:
		x = clampf(_him() - way * SKETCH_FROM, west + 2.0 * EDGE, east - 2.0 * EDGE)
	var man := Sketch.new()
	man.inked = false
	man.held = true
	man.position = Vector2(x, floor_y)
	man.facing = 1 if _him() > x else -1
	_men.append(man)
	summon(man)
	_enter(State.SKETCH)
	cue.emit(&"cloth", {"pitch": 1.5})


## Over them, until they are down; then for the word; and when there is none, once more.
func _watch(delta: float) -> void:
	_men.assign(_men.filter(func(man: Variant) -> bool:
		return is_instance_valid(man) and (man as Sketch).is_alive()))
	_drift((west + east) * 0.5 if _men.is_empty() else _men[0].position.x, delta)
	if _to_draw > 0 and _words().is_empty():
		if state_time > 0.4 and _is_on_the_page():
			_draw_a_man()
		return
	if not _men.is_empty():
		state_time = 0.0
		return
	if state_time < WORD_TIME:
		return
	var words := _words()
	if words.is_empty():
		_to_draw = MEN[mini(wounds, MEN.size() - 1)]
		return
	words.sort_custom(func(a: ComicWord, b: ComicWord) -> bool:
		return absf(a.middle().x - position.x) < absf(b.middle().x - position.x))
	_word = words[0]
	_from = position
	_enter(State.REACH)


## The words on his page.
func _words() -> Array[ComicWord]:
	var out: Array[ComicWord] = []
	if not is_inside_tree():
		return out
	for node: Node in get_tree().get_nodes_in_group(ComicWord.WORDS):
		var word := node as ComicWord
		if word != null and word.middle().x > west and word.middle().x < east \
				and absf(word.middle().y - floor_y) < 40.0:
			out.append(word)
	return out


func _rub() -> void:
	if not is_instance_valid(_word) or not _word.is_inside_tree():
		open = false
		mark = position
		_enter(State.WATCH)
		return
	var on := _word.middle()
	if state == State.REACH:
		position = _from.lerp(on, smoothstep(0.0, 1.0, state_time / REACH_TIME))
		if state_time >= REACH_TIME:
			open = true
			_enter(State.RUB)
		return
	position = on + Vector2(12.0 * sin(state_time * 9.0), 0.0)
	_word.rubbed = state_time / RUB_TIME
	if int(state_time * 9.0 / PI) != int((state_time - 1.0 / 60.0) * 9.0 / PI):
		cue.emit(&"step_run", {"pitch": 0.6, "volume_db": -6.0})
	if state_time >= RUB_TIME:
		_word.erase()
		open = false
		_enter(State.WATCH)


## --- the last word ------------------------------------------------------------

func _letters() -> Array[BigLetter]:
	var out: Array[BigLetter] = []
	if is_inside_tree():
		for node: Node in get_tree().get_nodes_in_group(BigLetter.THE_END):
			var letter := node as BigLetter
			if letter != null and letter.level == level:
				out.append(letter)
	out.sort_custom(func(a: BigLetter, b: BigLetter) -> bool: return a.turn() < b.turn())
	return out


func _sign(delta: float) -> void:
	var letters := _letters()
	var next := int(state_time / LETTER_EVERY)
	var all := true
	for i: int in letters.size():
		if i <= next:
			letters[i].write()
			if i == next:
				_drift(letters[i].box().get_center().x + 6.0 * sin(state_time * 20.0), delta)
		all = all and letters[i].is_standing()
	if all:
		_enter(State.HOVER)


func _recoil(delta: float) -> void:
	position.y = move_toward(position.y, _height() - 14.0, 260.0 * delta)
	position.x += 1.4 * sin(state_time * 60.0)
	if state == State.RECOIL and state_time >= RECOIL_TIME:
		if phase == Phase.PENCIL:
			_to_draw = MEN[mini(wounds, MEN.size() - 1)]
			_enter(State.WATCH)
		else:
			_enter(State.HOVER)
	elif state == State.WON and state_time >= WON_TIME:
		phase = (phase + 1) as Phase
		wounds = 0
		runs.clear()
		_enter(State.BEGIN)
		_say()
		phase_begun.emit(phase)
