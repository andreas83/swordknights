class_name KillWays
extends Node
## How each foe was killed, what that is worth, and what three different ways in a row
## are good for (docs/loop.md, "Different ways to kill").
##
## A way not used for the last two kills pays half as much again; the same way twice
## running pays a third less. Three different ones in a row are FURY: the next blow
## that wounds somebody finishes him, however many hearts he had left, and pays double.
##
## ## Shown, never said
##
## No word goes up at a kill and none explains one: the owner wants none. What a kill
## paid flies out of the body as teeth and is counted in the corner of the screen. The
## row stands beside it as marks (Hud.update_row()), and with FURY all of them are lit
## and the blade burns (PlayerArt.furious). Only the Comic, whose picture is made of
## words, has some for this (ComicDesign), and it hears of it by the two signals.
##
## ## What it may touch
##
## Only an execution changes a fight, and only for a foe that says it can be had that
## way (Foe.kneels): not the King, whose phases are the chapter, and not the goose.
## Those two pay what they are worth and are no part of the row. Nothing here moves
## the prince, and no level needs it.
##
## A death empties the row. So does an execution: it is spent, and starts from nothing.

## `foe` died as `way` and left `teeth`.
signal told(foe: Foe, way: Way, teeth: int)
## FURY is there to be spent, or it is gone.
signal fury_changed(there: bool)

enum Way { CUT, AIR, PLUNGE, STOMP, SHOT, THROW, RIPOSTE, KICK, HEAD, FALL, EXECUTION, HEEL }

## The kills looked back on, and with this one the row that makes FURY.
const LOOKS_BACK := 2
const ROW := LOOKS_BACK + 1
const NEW_PAYS := 1.5
const AGAIN_PAYS := 0.67
const EXECUTION_PAYS := 2.0
## A cut this soon after a parry or a kick is the end of that, not a cut. Longer than
## any foe reels, because a guard has two hearts and the second blow has to count too.
const OPENING := 1.6

var _game: Game
## The last ways, oldest first; never more than ROW, all different when it is that long.
var _row: Array[Way] = []
var _furious := false
## The blow being landed is the one FURY was for (GameReferee).
var _executing := false
## What a wound that is not the prince's own blow is called (strike_as()), or -1.
var _named := -1
## Foe id -> {way, until}: what was done to it that a cut would finish.
var _openings: Dictionary = {}
var _now := 0.0


static func install(game: Game, entities: Node) -> KillWays:
	var ways := KillWays.new()
	ways.name = "KillWays"
	ways._game = game
	game.add_child(ways)
	entities.child_entered_tree.connect(ways.watch)
	return ways


func watch(node: Node) -> void:
	var foe := node as Foe
	if foe != null:
		foe.defeated.connect(judge.bind(foe))


func is_furious() -> bool:
	return _furious


func row() -> Array[Way]:
	return _row


## A parry, a kick or a head has rocked `foe`: a cut that follows is `way`.
func opened(foe: Foe, way: Way) -> void:
	_openings[foe.get_instance_id()] = {"way": way, "until": _now + OPENING}


## --- the execution ------------------------------------------------------------

## The prince's blow on `foe`, through its contract, and the end of it if this is the
## one FURY was for. A blow that is turned or only rocks him spends nothing.
func land(foe: Foe, blow: Foe.Blow, from_x: float) -> Foe.Outcome:
	if not _furious or not foe.kneels:
		return _to_the_end(foe, foe.strike(blow, from_x), from_x)
	var loses := foe.loses
	if loses == Severed.Part.NONE:
		foe.loses = Severed.Part.HEAD
	_executing = true
	var outcome := foe.strike(blow, from_x)
	if outcome == Foe.Outcome.WOUNDED and foe.finish(from_x):
		outcome = Foe.Outcome.KILLED
	_executing = false
	if outcome == Foe.Outcome.KILLED:
		_game.rules.executed()
		GameAudio.cue(&"land_hard", {"pitch": 0.8, "volume_db": -4.0})
		_game.impact(foe.impact_point(), Flow.PLUNGE_FRAMES, 2.8, 1.0)
	else:
		foe.loses = loses
	return outcome


## A blade's wound that a gift gives (GiftRules), counted as `way` if it kills.
func strike_as(way: Way, foe: Foe, from_x: float) -> Foe.Outcome:
	_named = way
	var outcome := _to_the_end(foe, foe.strike(Foe.Blow.SWORD, from_x), from_x)
	_named = -1
	return outcome


## A wound that a curse makes the last one: the same way to die, only sooner.
func _to_the_end(foe: Foe, outcome: Foe.Outcome, from_x: float) -> Foe.Outcome:
	if outcome == Foe.Outcome.WOUNDED and foe.kneels and _game.rules.every_hit_kills() \
			and foe.finish(from_x):
		return Foe.Outcome.KILLED
	return outcome


## --- the count ----------------------------------------------------------------

## `foe` is dead: what of, what that pays, and whether it makes a row.
func judge(foe: Foe) -> void:
	var way := _way_of(foe)
	_openings.erase(foe.get_instance_id())
	if not foe.kneels:
		told.emit(foe, way, _game.teeth.spill(foe, foe.worth))
		return
	var again: bool = not _row.is_empty() and _row.back() == way
	var fresh: bool = not _row.is_empty() and not _row.slice(-LOOKS_BACK).has(way)
	var pays := float(foe.worth)
	if way == Way.EXECUTION:
		pays *= EXECUTION_PAYS
	elif fresh:
		pays = ceilf(pays * NEW_PAYS)
	elif again:
		pays = maxf(1.0, floorf(pays * AGAIN_PAYS))
	told.emit(foe, way, _game.teeth.spill(foe, int(pays)))
	if way == Way.EXECUTION:
		clear_row()
	else:
		_add(way)


func _way_of(foe: Foe) -> Way:
	if _named >= 0:
		return _named as Way
	if _executing:
		return Way.EXECUTION
	if foe.global_position.y > _game.level.world_size().y:
		return Way.FALL
	match foe.struck_by:
		Foe.Blow.PLUNGE:
			return Way.PLUNGE
		Foe.Blow.STOMP:
			return Way.STOMP
		Foe.Blow.SHOT:
			return Way.SHOT
		Foe.Blow.THROWN:
			return Way.THROW
	var opening: Dictionary = _openings.get(foe.get_instance_id(), {})
	if not opening.is_empty() and _now <= float(opening["until"]):
		return opening["way"]
	return Way.CUT if _game.player.is_grounded() else Way.AIR


## The row is the longest run of different ways that ends with this kill.
func _add(way: Way) -> void:
	_row = _row.slice(_row.rfind(way) + 1)
	_row.append(way)
	if _row.size() >= _game.rules.row_for_fury() and not _furious:
		_burn()
	while _row.size() > ROW:
		_row.pop_front()
	_show()


## FURY without a row: a gift's (GiftRules).
func enrage() -> void:
	if _furious:
		return
	_burn()
	_show()


func _burn() -> void:
	_furious = true
	GameAudio.cue(&"relic", {"pitch": 0.5})
	fury_changed.emit(true)


## Spent, or dead, or starting over.
func clear_row() -> void:
	_row.clear()
	_openings.clear()
	_furious = false
	fury_changed.emit(false)
	_show()


func _show() -> void:
	_game.hud.update_row(_row.size(), _furious)
	var art := _game.player.get_node_or_null(^"PlayerArt") as PlayerArt
	if art != null:
		art.furious = _furious


func _physics_process(delta: float) -> void:
	if Flow.is_hitstopped() or _game.phase == Game.Phase.PAUSED:
		return
	_now += delta
