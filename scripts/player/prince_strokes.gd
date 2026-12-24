class_name PrinceStrokes
extends RefCounted
## Which stroke a press of SWORD is: the choice, and the clock it is drawn by.
##
## Every one of them is the same swing to the fight -- State.ATTACK or AIR_SLASH, the same
## rect, the same frames -- so this decides nothing that can be won or lost, and nothing in
## the state machine reads it. StrokePoses holds what they look like.
##
## The rule is the fencer's: the next stroke starts where the last one stopped. A cut ends
## low, so what follows comes up; that ends high, so what follows comes down or goes round.
## Pressed again within CHAIN of the last one's end, it is the next in the phrase; after
## that he is back in guard and opens again, by turns with the edge and with the point. And
## what he was doing counts before either: a run, a crouch, a roll, a parry that turned
## something, somebody at his feet or over his head.
##
## Everything is counted and nothing is drawn by lot, so a replay fences the same bout.

## Seconds after a stroke in which another belongs to it.
const CHAIN := 0.4
## Seconds after a roll or a backstep in which a stroke still comes out of it.
const OUT_OF := 0.2
## How far in front of him somebody has to be to be who he is striking at.
const NOTICE := 44.0
## Lower than this he is cut down at; with his feet higher than this, up at.
const SMALL := 13.0
const OVERHEAD := 12.0

## What follows what, by turns where there are two.
const NEXT := {
	StrokePoses.Kind.CUT: [StrokePoses.Kind.BACKHAND, StrokePoses.Kind.TURN],
	StrokePoses.Kind.BACKHAND: [StrokePoses.Kind.TURN, StrokePoses.Kind.CUT],
	StrokePoses.Kind.TURN: [StrokePoses.Kind.CUT, StrokePoses.Kind.THRUST],
	StrokePoses.Kind.THRUST: [StrokePoses.Kind.CUT, StrokePoses.Kind.TURN],
	StrokePoses.Kind.PASS: [StrokePoses.Kind.CUT, StrokePoses.Kind.TURN],
	StrokePoses.Kind.LOW: [StrokePoses.Kind.LOW_BACK],
	StrokePoses.Kind.LOW_BACK: [StrokePoses.Kind.LOW],
	StrokePoses.Kind.RIPOSTE: [StrokePoses.Kind.BACKHAND, StrokePoses.Kind.TURN],
	StrokePoses.Kind.RISE: [StrokePoses.Kind.CUT, StrokePoses.Kind.TURN],
	StrokePoses.Kind.CHOP: [StrokePoses.Kind.BACKHAND],
	StrokePoses.Kind.AIR_WHEEL: [StrokePoses.Kind.AIR_CLEAVE],
	StrokePoses.Kind.AIR_CLEAVE: [StrokePoses.Kind.AIR_RISE],
	StrokePoses.Kind.AIR_RISE: [StrokePoses.Kind.AIR_CLEAVE],
}

var kind := StrokePoses.Kind.CUT
## How many so far: a new number is a new stroke to whoever draws it.
var count := 0
## Seconds since the stroke began, running on after it is over.
var clock := INF

var _player: Player
var _phrases := 0
var _came_from := Player.State.IDLE
var _since := INF


func _init(player: Player) -> void:
	_player = player


func step(delta: float) -> void:
	clock += delta
	_since += delta


## Nothing in the air, on his mind or in his arm.
func forget() -> void:
	clock = INF
	_since = INF
	_phrases = 0


## He goes from one state into another (Player._enter()).
func entering(next: Player.State) -> void:
	var now := _player.state
	if next == Player.State.ATTACK or next == Player.State.AIR_SLASH:
		kind = _choose(now, next == Player.State.AIR_SLASH)
		count += 1
		clock = 0.0
	elif now == Player.State.ROLL or now == Player.State.BACKSTEP:
		_came_from = now
		_since = 0.0
	if next == Player.State.HURT or next == Player.State.DEAD:
		clock = INF


## The kind to draw a body in `state` with: one pinned in the air without a stroke of the
## air wheels, which is what the air slash always was.
func shown(state: Player.State) -> StrokePoses.Kind:
	if state == Player.State.AIR_SLASH and not kind in StrokePoses.AIR:
		return StrokePoses.Kind.AIR_WHEEL
	return kind


func _choose(now: Player.State, aloft: bool) -> StrokePoses.Kind:
	var follows := clock <= Tuning.ATTACK_TIME + _player.sword.recover + CHAIN
	var where := _somebody()
	if aloft:
		if follows and kind in StrokePoses.AIR:
			return _next()
		if where < 0:
			return StrokePoses.Kind.AIR_RISE
		var running := absf(_player.velocity.x) >= Tuning.RUN_SPEED * Acrobatics.FLIP_FROM
		return StrokePoses.Kind.AIR_WHEEL if running else StrokePoses.Kind.AIR_CLEAVE
	if _player.body_rect().size.y < Tuning.BODY_HEIGHT:
		return _next() if follows and kind in StrokePoses.LOWS else StrokePoses.Kind.LOW
	if now == Player.State.PARRY:
		return StrokePoses.Kind.RIPOSTE
	if where != 0:
		return StrokePoses.Kind.CHOP if where > 0 else StrokePoses.Kind.RISE
	if _since <= OUT_OF:
		_since = INF
		return StrokePoses.Kind.RISE if _came_from == Player.State.ROLL \
			else StrokePoses.Kind.THRUST
	if follows:
		if kind in StrokePoses.LOWS:
			return StrokePoses.Kind.RISE
		return StrokePoses.Kind.BACKHAND if kind in StrokePoses.AIR else _next()
	if absf(_player.velocity.x) >= Tuning.RUN_SPEED * Acrobatics.FLIP_FROM:
		return StrokePoses.Kind.PASS
	_phrases += 1
	return StrokePoses.Kind.CUT if _phrases % 2 == 1 else StrokePoses.Kind.THRUST


func _next() -> StrokePoses.Kind:
	var choices: Array = NEXT[kind]
	@warning_ignore("integer_division")
	return choices[(count - 1) / 2 % choices.size()]


## Whoever is nearest in front: 1 at his feet, -1 over his head, 0 eye to eye or nobody.
func _somebody() -> int:
	if not _player.is_inside_tree():
		return 0
	var nearest := NOTICE
	var where := 0
	for node: Node in _player.get_tree().get_nodes_in_group(Foe.GROUP):
		var foe := node as Foe
		if foe == null or not foe.is_alive() or foe.level != _player.level:
			continue
		var body := foe.bounds()
		var ahead := (body.get_center().x - _player.position.x) * _player.facing
		if ahead < -4.0 or ahead > nearest or absf(body.end.y - _player.position.y) > NOTICE:
			continue
		nearest = ahead
		where = 0
		if body.end.y < _player.position.y - OVERHEAD:
			where = -1
		elif body.position.y > _player.position.y - SMALL:
			where = 1
	return where
