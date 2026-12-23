class_name GiftRules
extends RefCounted
## What the gifts do in a fight (Gifts). The referee, the thrown blade and the count of
## kills each say what has just happened, and this answers for the ones he holds.
##
## With none held -- every mode but Endless, and Endless until the first door -- nothing
## here does anything, so a chapter is the fight it was proved and recorded as.
##
## A wound given here is a blow like another: it goes through the foe's own contract,
## so a shield still turns it, and never through FURY, which is for the prince's hand.

var _game: Game


func _init(game: Game) -> void:
	_game = game


## Once the prince is there to be given to.
func begin() -> void:
	_game.player.moves.blade.skips = 1 if _has(Gifts.SKIP) else 0


func _has(gift: StringName) -> bool:
	return _game.gifts.has(gift)


## How many different ways in a row are FURY (KillWays).
func row_for_fury() -> int:
	return KillWays.ROW - (1 if _has(Gifts.TEMPER) else 0)


## His cut was turned aside.
func parried(foe: Foe) -> void:
	if _has(Gifts.BITE):
		_wound(foe, KillWays.Way.RIPOSTE, _game.player.global_position.x)


## His own shot has come back and hit somebody, with this `outcome`.
func returned(foe: Foe, outcome: Foe.Outcome, from_x: float) -> Foe.Outcome:
	if outcome != Foe.Outcome.WOUNDED or not _has(Gifts.BITE):
		return outcome
	return foe.strike(Foe.Blow.SHOT, from_x)


## The dive kick's heel rocked him. Not the sweep: that is a foot, and a flat one.
func kicked(foe: Foe) -> void:
	if _has(Gifts.HEEL) and _game.player.state == Player.State.DIVE_KICK:
		_wound(foe, KillWays.Way.HEEL, _game.player.global_position.x)


func executed() -> void:
	if _has(Gifts.FEAST) and _game.player.heal(1):
		GameAudio.cue(&"relic", {"pitch": 0.8})


## The prince died. True when it is forgiven, and he keeps what he carries.
func died() -> bool:
	if _game.gifts.held().is_empty():
		return false
	if _game.gifts.death():
		_game.hud.show_lesson("A SECOND OPINION: NOT DEAD.", "ONCE A RUIN")
		return true
	_game.player.moves.blade.skips = 0
	_game.hud.show_lesson("YOUR GIFTS ARE GONE", "")
	return false


func _wound(foe: Foe, way: KillWays.Way, from_x: float) -> void:
	if not foe.is_alive():
		return
	var outcome := _game.ways.strike_as(way, foe, from_x)
	if outcome == Foe.Outcome.WOUNDED or outcome == Foe.Outcome.KILLED:
		GameAudio.cue(foe.wound_voice())
