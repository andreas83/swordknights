class_name DuelTemper
extends RefCounted
## What sort of person the computer is, level by level: what it does with somebody
## who is down, what it does when it is held down itself, and how it takes being
## run at.
##
## EASY is a coward: it steps back from whoever comes at it, and from a fighter on
## the floor it keeps its distance. Held down, it pulls at everything once and
## hopes. MEDIUM is a fencer: it does the thing when it lies in front of it. HARD
## shows off. Somebody without a sword it does not simply cut down: it kicks them
## over first. It leaves its own lying to sweep, and never lets anybody get up
## again if it can help it.
##
## Beside DuelBrain, which chooses among these and everything else, for the reason
## DuelRead is: length, and two different subjects. By the brain's own rule it
## reads a DuelView and nothing else. The dice are the brain's, so that all of them
## fall in one order and a match replays from its seed.
##
## WHAT IT CAN KNOW OF THE GLINT. The executioner is seen `reaction` frames late,
## like everything. The glint starts up the blade twelve frames before it stands at
## the point and stands there for five, so MEDIUM (13) sees it start just in time to
## press, HARD (8) has time to follow it, and EASY (20) cannot get there by looking
## at all: its one way out is a blind press. That is the order the levels should be
## in, and it comes from the eyes; the rates below only thin it out.

##   execute  chance, once for each fighter who goes down, to do it to them
##   keep_off chance instead to back away from them
##   escape   chance to press in the window, once the glint has been seen
##   panic    chance to press blindly, once, while held down
##   kick     chance, once for each time they lose their sword, to jump at them
##            feet first and do it to them on the floor instead of just thrusting
##   hunt     chance, with no sword and them near, to sweep rather than fetch one
##   stop     chance, per approach, to thrust at one who runs in as they arrive
##   nerve    chance, per approach, to stand its ground
##   pommel   chance per second, at the range for it, to throw the pommel. Rare: it
##            is there so that somebody who has had it in the face goes looking
##   ducks    chance, once for each they throw, to be under it
const TEMPERS: Array[Dictionary] = [
	{
		"execute": 0.0, "keep_off": 0.8, "escape": 0.0, "panic": 0.26, "kick": 0.0,
		"hunt": 0.0, "stop": 0.0, "nerve": 0.5,
		"pommel": 0.0, "ducks": 0.1,
	},
	{
		"execute": 0.6, "keep_off": 0.0, "escape": 0.2, "panic": 0.0, "kick": 0.25,
		"hunt": 0.25, "stop": 0.35, "nerve": 1.0,
		"pommel": 0.12, "ducks": 0.4,
	},
	{
		"execute": 1.0, "keep_off": 0.0, "escape": 0.45, "panic": 0.0, "kick": 0.9,
		"hunt": 0.85, "stop": 0.8, "nerve": 1.0,
		"pommel": 0.25, "ducks": 0.75,
	},
]

const DT := DuelRules.DT
## Faster than this toward it, in px a second, is a run at it and not footwork.
const RUSH := 60.0
## An approach is over when they are this far off again.
const APART := 90.0
## Where an empty hand would rather sweep than fetch, and one waits under a jump.
const NEAR := 64.0
## The kick: the distances it is jumped for from and come down at, and how long
## JUMP is held for it.
const KICK_FROM := 62.0
const KICK_AT := 28.0
const KICK_HOLD := 4
## The pommel: from out of a thrust's reach to where the thrust after it still gets
## there in time.
const POMMEL_NEAR := 40.0
const POMMEL_FAR := 62.0

enum Mind { OPEN, DO_IT, KEEP_OFF, LEAVE }

var _t: Dictionary = TEMPERS[1]
var _rng: RandomNumberGenerator

## Made up once for each fighter who goes down, and each time it is held itself.
var _mind := Mind.OPEN
var _stance := DuelTuning.Stance.MID
var _held := false
## The frame of the execution it will press on, or 0 for none.
var _press := 0
var _judged := false
## Made up once for each approach: stand, strike as they arrive, or give ground.
var _met := false
var _will_stop := false
var _gives_way := false
## Made up once for each time the hand is empty.
var _empty := false
var _hunts := false
## And for each time theirs is.
var _scorned := false
var _will_kick := false
## And for each pommel seen coming off.
var _unscrewing := false
var _will_duck := false


func _init(level: int, rng: RandomNumberGenerator) -> void:
	_t = TEMPERS[clampi(level, 0, TEMPERS.size() - 1)]
	_rng = rng


## --- held down ------------------------------------------------------------------

## The one press there is while SEIZED, on the frame for it. Its own body it knows
## as of now, and the two count the same frames; what is done to it, it sees late.
func pulls_free(view: DuelView) -> bool:
	if view.me.state != Fighter.State.SEIZED:
		_held = false
		return false
	var next := view.me.state_frame + 1
	if not _held:
		_held = true
		_judged = false
		_press = 0
		if _chance(float(_t["panic"])):
			_press = next + _rng.randi_range(0, 25)
	var them := view.them
	if not _judged and them.state == Fighter.State.EXECUTE:
		var opens := view.tuning.escape_opens(them.stance)
		if them.state_frame >= opens - view.tuning.glint_run:
			_judged = true
			if _chance(float(_t["escape"])):
				_press = maxi(next, opens + _rng.randi_range(0, 2))
	return next == _press


## --- somebody is down ---------------------------------------------------------------

## What to do about them, or false to go on as if they were standing.
func finish(view: DuelView, want: DuelBrain.Want) -> bool:
	var me := view.me
	var them := view.them
	if not them.alive or them.state != Fighter.State.DOWNED:
		_mind = Mind.OPEN
		return false
	if _mind == Mind.OPEN:
		_mind = Mind.LEAVE
		if _chance(float(_t["execute"])):
			_mind = Mind.DO_IT
			_stance = _rng.randi_range(DuelTuning.Stance.HIGH, DuelTuning.Stance.LOW)
		elif _chance(float(_t["keep_off"])):
			_mind = Mind.KEEP_OFF
	var dx := them.position.x - me.position.x
	var toward := (1 if dx > 0.0 else -1) if dx != 0.0 else me.facing
	if _mind == Mind.KEEP_OFF and view.leader != view.seat and absf(dx) < APART:
		if not DuelFeet.safe_step(view.strip, view.tuning, me, -toward):
			return false
		want.dir = -toward
		return true
	if _mind != Mind.DO_IT or not me.grounded or not (me.armed or them.armed):
		return false
	var left := view.tuning.downed_frames - (them.state_frame + view.age - 1)
	var short := absf(dx) - (view.tuning.execute_reach - 4.0)
	if absf(them.position.y - me.position.y) > DuelExecution.LEVEL - 1.0 \
			or float(left - 3) * view.tuning.run_speed * DT < short:
		return false
	if short > 0.0:
		want.dir = toward
		return true
	want.stance = _stance
	want.throw = true
	return true


## With an empty hand and them this near: at their legs, whatever lies about.
func hunts(view: DuelView, d: float) -> bool:
	if view.me.armed:
		_empty = false
		return false
	if not _empty:
		_empty = true
		_hunts = _chance(float(_t["hunt"]))
	return _hunts and d < NEAR and view.them.alive and view.leader != view.seat


## Up, and down on them feet first. Returns true while that is what it is doing.
func kicks(view: DuelView, want: DuelBrain.Want, d: float, toward: int) -> bool:
	if view.them.armed or not view.them.alive or not view.me.armed:
		_scorned = false
		return false
	if not _scorned:
		_scorned = true
		_will_kick = _chance(float(_t["kick"]))
	if not _will_kick or d > KICK_FROM:
		return false
	var me := view.me
	want.dir = toward
	if me.grounded:
		# A dive cannot be steered, and it carries on past them.
		var past := me.position.x + float(toward) * (d + KICK_AT)
		if DuelFeet.gap_between(view.strip, me, past):
			return false
		# Too near to come down on, it is a thrust after all.
		if d <= KICK_AT:
			return false
		want.jump = KICK_HOLD
		return true
	want.dive = me.velocity.y > 0.0 and d < KICK_AT + 6.0
	return true


## --- the pommel (DuelTricks) ----------------------------------------------------------

## Whether now is a moment for it.
func unscrews(view: DuelView, d: float) -> bool:
	var me := view.me
	var them := view.them
	if not me.pommel or not me.armed or not me.grounded or d < POMMEL_NEAR or d > POMMEL_FAR \
			or not them.armed or not them.is_free() or them.posture == DuelTuning.DUCKED \
			or absf(them.position.y - me.position.y) > DuelExecution.LEVEL:
		return false
	return _chance(float(_t["pommel"]) * DT)


## They are unscrewing it, and it is not near enough to make them regret that: under
## it until it has gone by.
func ducks_it(view: DuelView, d: float, reach: float) -> bool:
	var them := view.them
	if not them.alive or them.state != Fighter.State.POMMEL:
		_unscrewing = false
		return false
	if not _unscrewing:
		_unscrewing = true
		_will_duck = _chance(float(_t["ducks"]))
	var tuning := view.tuning
	var now := them.state_frame + view.age - 1
	var last := tuning.pommel_release + ceili(tuning.pommel_range / (tuning.pommel_speed * DT))
	var arrives := float(tuning.pommel_release - now) * tuning.run_speed * DT
	return _will_duck and now <= last and d > reach + maxf(0.0, arrives)


## --- somebody comes running -----------------------------------------------------------

## Whether they are running at it. Each approach is judged once, when it is seen.
func rushed(view: DuelView, d: float) -> bool:
	var dx := view.me.position.x - view.them.position.x
	var comes := view.them.velocity.x * signf(dx) > RUSH
	if not comes or d > APART:
		if d > APART or not view.them.alive:
			_met = false
		return false
	if not _met:
		_met = true
		_will_stop = _chance(float(_t["stop"]))
		_gives_way = not _chance(float(_t["nerve"]))
	return true


## Now is the frame to thrust at one who is running in: they cover the last of the
## distance themselves, while the blade is out.
func stops_them(view: DuelView, d: float, reach: float) -> bool:
	var mine := maxf(0.0, view.me.velocity.x * signf(view.them.position.x - view.me.position.x))
	# Its own run ends with the thrust, a frame later; theirs does not.
	var theirs := absf(view.them.velocity.x) * float(view.tuning.thrust_active - 1)
	return _will_stop and d <= reach + (theirs + mine * 3.0) * DT


## They are coming down on it, or are about to be if they do what they did before
## (`again`), and it knows better than to thrust at that.
func waits_under(view: DuelView, d: float, again: bool) -> bool:
	return _will_stop and d < NEAR and (again or not view.them.grounded)


## On the way home, whether one who is running at it is met with the blade.
func meets(view: DuelView, d: float) -> bool:
	return rushed(view, d) and _will_stop


func gives_way() -> bool:
	return _gives_way


func _chance(p: float) -> bool:
	return _rng.randf() < p
