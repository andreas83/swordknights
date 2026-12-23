extends GutTest
## Playing dead (PrinceFeign): three seconds of holding down, and the guards
## walk past, all but one, who prods him first. The King is not taken in.

const GAME_SCENE := "res://scenes/game.tscn"
const D := PlayerInput.BIT_DOWN
const W := PlayerInput.BIT_WALK
const R := PlayerInput.BIT_RIGHT

## A guard's whole beat with the prince in it, out of his sight to begin with.
const BEAT := """; Beat






############################
#                          #
#   @                p     #
############################
############################
"""


class ScriptedInput extends PlayerInput:
	var bits := 0

	func poll() -> void:
		apply_bits(bits)


var _game: Game
var _input: ScriptedInput
var _guard: Patrol


func before_each() -> void:
	var data := AsciiLevel.new()
	data.parse(BEAT)
	_game = (load(GAME_SCENE) as PackedScene).instantiate() as Game
	_game.level_source = data
	add_child_autofree(_game)
	_input = ScriptedInput.new()
	_game.player.input = _input
	for node: Node in _game.entities().get_children():
		if node is Patrol:
			_guard = node
	await wait_physics_frames(20)


func _lie_down(bits: int = D) -> void:
	_input.bits = bits
	await wait_physics_frames(roundi(PrinceFeign.AFTER * 60.0) + 3)


func test_it_takes_three_seconds_of_keeping_still() -> void:
	_input.bits = D
	await wait_physics_frames(170)
	assert_eq(_game.player.state, Player.State.CROUCH, "not yet")
	await wait_physics_frames(16)
	assert_eq(_game.player.state, Player.State.FEIGN)
	_input.bits = 0
	await wait_physics_frames(3)
	assert_eq(_game.player.state, Player.State.IDLE, "up when down is let go")


func test_walk_may_be_held_and_the_stick_gets_him_up() -> void:
	await _lie_down(D | W)
	assert_eq(_game.player.state, Player.State.FEIGN)
	_input.bits = D | R
	await wait_physics_frames(3)
	assert_eq(_game.player.state, Player.State.CRAWL)


func test_the_guard_prods_him_once_and_walks_past() -> void:
	await _lie_down()
	watch_signals(_guard)
	var prods := 0
	var was := _guard.state
	var side := signf(_guard.position.x - _game.player.position.x)
	var passes := 0
	for _frame: int in 60 * 40:
		await get_tree().physics_frame
		if _guard.state == Patrol.State.PROD and was != Patrol.State.PROD:
			prods += 1
		was = _guard.state
		var now := signf(_guard.position.x - _game.player.position.x)
		if now != 0.0 and now != side:
			side = now
			passes += 1
		if passes == 2:
			break
	assert_eq(passes, 2, "past him, and back again")
	assert_eq(prods, 1, "made sure once")
	assert_signal_not_emitted(_guard, "alerted")
	assert_eq(_game.player.health, Tuning.MAX_HEALTH)


func test_getting_up_under_the_prod_is_noticed() -> void:
	await _lie_down()
	for _frame: int in 60 * 20:
		await get_tree().physics_frame
		if _guard.state == Patrol.State.PROD:
			break
	assert_eq(_guard.state, Patrol.State.PROD)
	_input.bits = 0
	await wait_physics_frames(6)
	assert_eq(_guard.state, Patrol.State.WINDUP, "a raise like any other")


func test_a_cut_still_cuts_him() -> void:
	await _lie_down()
	_guard.position = _game.player.position + Vector2(18.0, 0.0)
	_guard.facing = -1
	_guard.call("_enter", Patrol.State.WINDUP)
	await wait_physics_frames(45)
	assert_lt(_game.player.health, Tuning.MAX_HEALTH, "he is only pretending")


func test_the_king_is_not_fooled() -> void:
	var king: Eclipse = autofree(Eclipse.new())
	assert_false(king.is_fooled())
	assert_true(_guard.is_fooled())
