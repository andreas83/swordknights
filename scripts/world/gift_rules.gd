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

## What a hit costs him with HUSH, in teeth he carries.
const HUSH_PRICE := 5
## How much more a kill pays with a curse that says so.
const CURSE_PAYS := 2

var _game: Game
## A torch has been asked to keep teeth it will not keep: said once a ruin.
var _refused := false


func _init(game: Game) -> void:
	_game = game


## Once the prince is there to be given to.
func begin() -> void:
	_game.player.moves.blade.skips = 1 if _has(Gifts.SKIP) else 0
	if _has(Gifts.CROWN) or _has(Gifts.EDGE):
		_game.player.max_health = 1
		_game.player.health = 1


func _has(gift: StringName) -> bool:
	return _game.gifts.has(gift)


## How many different ways in a row are FURY (KillWays).
func row_for_fury() -> int:
	return KillWays.ROW - (1 if _has(Gifts.TEMPER) else 0)


## Every wound is the last one (KillWays), his own too: he has one heart (begin()).
func every_hit_kills() -> bool:
	return _has(Gifts.EDGE)


## How many times over a kill pays (Teeth.spill()).
func pays() -> int:
	return CURSE_PAYS if _has(Gifts.CROWN) or _has(Gifts.PURSE) else 1


## Whether teeth lying about come to him (Teeth).
func draws_teeth() -> bool:
	return _has(Gifts.SWEET)


## Whether a torch makes teeth safe. The door always does.
func torch_banks() -> bool:
	if not _has(Gifts.PURSE):
		return true
	if not _refused:
		_refused = true
		_game.hud.show_lesson("THE PURSE STAYS SHUT.", "SAFE AT THE DOOR ONLY")
	return false


## What a hit of `hearts` takes from him (Game.harm()): nothing when he can pay for it.
## Asked only of a hit that will land.
func cost_of(hearts: int) -> int:
	if _has(Gifts.HUSH) and _game.teeth.carried >= HUSH_PRICE:
		_game.teeth.pay(HUSH_PRICE)
		return 0
	return hearts


## He has been hurt, and had `before` hearts.
func hurt(before: int) -> void:
	if _has(Gifts.STRAW) and before > 1 and _game.player.health == 1:
		_game.ways.enrage()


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
	_game.player.max_health = Tuning.MAX_HEALTH
	_game.hud.show_lesson("YOUR GIFTS ARE GONE", "")
	return false


func _wound(foe: Foe, way: KillWays.Way, from_x: float) -> void:
	if not foe.is_alive():
		return
	var outcome := _game.ways.strike_as(way, foe, from_x)
	if outcome == Foe.Outcome.WOUNDED or outcome == Foe.Outcome.KILLED:
		GameAudio.cue(foe.wound_voice())
