class_name KillWays
extends Node2D
## How each foe was killed, what that is worth, and what three different ways in a row
## are good for (docs/loop.md, "Different ways to kill").
##
## A way not used for the last two kills pays half as much again; the same way twice
## running pays a third less. Three different ones in a row are FURY: the next blow
## that wounds somebody finishes him, however many hearts he had left, and pays double.
##
## ## Said where it happened
##
## The word goes up over the body with the number under it, bright for a new way and
## dim for an old one, because a rule nobody sees is a random number. The row itself
## stands in the corner of the screen (Hud.update_row()), and with FURY on it the blade
## burns (PlayerArt.furious).
##
## ## What it may touch
##
## Only an execution changes a fight, and only for a foe that says it can be had that
## way (Foe.kneels): not the King, whose phases are the chapter, and not the goose.
## Those two pay what they are worth and are no part of the row. Nothing here moves
## the prince, and no level needs it.
##
## A death empties the row. So does an execution: it is spent, and starts from nothing.

## `foe` died as `way` and left `teeth`: for a world with words of its own.
signal told(foe: Foe, way: Way, teeth: int)

enum Way { CUT, AIR, PLUNGE, STOMP, SHOT, THROW, RIPOSTE, KICK, HEAD, FALL, EXECUTION, HEEL }

const WORDS := {
	Way.CUT: "CUT", Way.AIR: "AIR CUT", Way.PLUNGE: "PLUNGE", Way.STOMP: "TRAMPLED",
	Way.SHOT: "OWN MEDICINE", Way.THROW: "THROWN", Way.RIPOSTE: "RIPOSTE",
	Way.KICK: "KICK AND CUT", Way.HEAD: "WITH A HEAD", Way.FALL: "GRAVITY",
	Way.EXECUTION: "EXECUTED", Way.HEEL: "KICKED",
}
## The kills looked back on, and with this one the row that makes FURY.
const LOOKS_BACK := 2
const ROW := LOOKS_BACK + 1
const NEW_PAYS := 1.5
const AGAIN_PAYS := 0.67
const EXECUTION_PAYS := 2.0
## A cut this soon after a parry or a kick is the end of that, not a cut. Longer than
## any foe reels, because a guard has two hearts and the second blow has to count too.
const OPENING := 1.6

const FURY_LINE := "FURY. NO TWO DIED ALIKE."
const STRAW_LINE := "THE LAST STRAW."

## The top of the screen is the corner's, and under it a lesson's while there is one.
const UNDER_CORNER := 22.0
const UNDER_LESSON := 46.0

## How long the word stands, and how far it rises.
const WORD_TIME := 1.1
const WORD_RISE := 9.0
## So many at once; past it the oldest goes.
const MOST_WORDS := 4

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
## FURY is explained once a level, when the word of the kill that made it has gone:
## both are said over the same fight. Below zero while there is nothing to explain.
var _explain_in := -1.0
var _explained := false
## {at, word, note, colour, age}
var _words: Array[Dictionary] = []


static func install(game: Game, entities: Node) -> KillWays:
	var ways := KillWays.new()
	ways.name = "KillWays"
	ways._game = game
	game.add_child(ways)
	entities.child_entered_tree.connect(ways.watch)
	return ways


func _ready() -> void:
	z_index = Level.FOREGROUND_Z + 1
	add_to_group(MatchDusk.LIT)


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
	var thrown := _game.teeth.spill(foe, int(pays))
	told.emit(foe, way, thrown)
	_say(foe, way, thrown, fresh or way == Way.EXECUTION, again)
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
		_furious = true
		GameAudio.cue(&"relic", {"pitch": 0.5})
		if not _explained:
			_explain_in = WORD_TIME
	while _row.size() > ROW:
		_row.pop_front()
	_show()


## FURY without a row: a gift's (GiftRules).
func enrage() -> void:
	if _furious:
		return
	_furious = true
	GameAudio.cue(&"relic", {"pitch": 0.5})
	_game.hud.show_lesson(STRAW_LINE, "THE NEXT BLOW FINISHES ANYBODY")
	_show()


## Spent, or dead, or starting over.
func clear_row() -> void:
	_row.clear()
	_openings.clear()
	_furious = false
	_explain_in = -1.0
	if _game.hud.lesson_line() in [FURY_LINE, STRAW_LINE]:
		_game.hud.show_lesson("", "")
	_show()


func _show() -> void:
	_game.hud.update_row(_row.size(), _furious)
	var art := _game.player.get_node_or_null(^"PlayerArt") as PlayerArt
	if art != null:
		art.furious = _furious


## --- the words ----------------------------------------------------------------

func _say(foe: Foe, way: Way, thrown: int, bright: bool, again: bool) -> void:
	var note := "+%d" % thrown if thrown > 0 else ""
	if again:
		note = ("AGAIN  " + note).strip_edges()
	elif bright and way != Way.EXECUTION:
		note = ("NEW WAY  " + note).strip_edges()
	var colour := Palette.light_soft if bright else Palette.paper
	if again:
		colour = Palette.steel
	if _words.size() >= MOST_WORDS:
		_words.pop_front()
	_words.append({
		"at": foe.impact_point() - Vector2(0.0, 15.0), "word": WORDS[way], "note": note,
		"colour": colour, "age": 0.0,
	})
	queue_redraw()


## What is being said, newest last, for a test and for nobody else.
func words() -> Array[Dictionary]:
	return _words


func _physics_process(delta: float) -> void:
	if Flow.is_hitstopped() or _game.phase == Game.Phase.PAUSED:
		return
	_now += delta
	_explain(delta)
	if _words.is_empty():
		return
	for each: Dictionary in _words:
		each["age"] += delta
	while not _words.is_empty() and float(_words[0]["age"]) >= WORD_TIME:
		_words.pop_front()
	queue_redraw()


func _explain(delta: float) -> void:
	if _explain_in < 0.0:
		return
	_explain_in -= delta
	if _explain_in < 0.0:
		_explained = true
		_game.hud.show_lesson(FURY_LINE, "THE NEXT BLOW FINISHES ANYBODY")


## In the screen's units, not the level's: the camera stands closer than the corner of
## the screen does, and letters at its zoom are half as large again and soft.
func _draw() -> void:
	if _words.is_empty():
		return
	var to_screen := get_viewport().get_canvas_transform()
	var zoom := maxf(to_screen.get_scale().x, 0.01)
	var view := get_viewport_rect().size
	var top := UNDER_LESSON if _game.hud.lesson_showing() else UNDER_CORNER
	for each: Dictionary in _words:
		var age := float(each["age"]) / WORD_TIME
		var half := 4.0 + 0.5 * maxf(UiFont.width(each["word"], UiFont.Cut.TEXT),
			UiFont.width(each["note"], UiFont.Cut.MICRO))
		var at := to_screen * (each["at"] as Vector2)
		at.x = roundf(clampf(at.x, half + 2.0, view.x - half - 2.0))
		at.y = roundf(maxf(at.y - WORD_RISE * (1.0 - pow(1.0 - age, 3.0)), top))
		draw_set_transform(to_screen.affine_inverse() * at, 0.0, Vector2.ONE / zoom)
		_draw_word(each, half, clampf((1.0 - age) * 4.0, 0.0, 1.0))
	draw_set_transform(Vector2.ZERO)


## One of them, its first line's top at the origin. On a plate: they are said over lit
## windows, blood and flying teeth.
func _draw_word(each: Dictionary, half: float, alpha: float) -> void:
	var colour := Palette.with_alpha(each["colour"], alpha)
	var tall := 21.0 if each["note"] != "" else 13.0
	draw_rect(Rect2(-ceilf(half), -3.0, ceilf(half) * 2.0, tall),
		Palette.with_alpha(Palette.ink, 0.6 * alpha))
	UiFont.draw_text(self, each["word"], Vector2.ZERO, UiFont.Cut.TEXT, colour,
		UiFont.Align.CENTER, alpha)
	UiFont.draw_text(self, each["note"], Vector2(0.0, 10.0), UiFont.Cut.MICRO, colour,
		UiFont.Align.CENTER, alpha)
