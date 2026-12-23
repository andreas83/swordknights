extends GutTest
## Heads are useful (LooseHeads, Severed.fly_again(), Plate): one is kicked by
## walking into it, holds a plate for two seconds and rocks the guard it meets
## -- and does none of it until it has been kicked, nor ever latches a wire.

const GAME_SCENE := "res://scenes/game.tscn"
const R := PlayerInput.BIT_RIGHT

## Channel 3 is momentary, so what is on is what is pressed. The guard is far off.
const ROOM := """%s; Head Room






################3###########
                !
  @             !         D
########o###################
########3###################
"""
const GUARDED := """; Guarded






############################
              #
  @         p #           D
############################
############################
"""


class ScriptedInput extends PlayerInput:
	var bits := 0

	func poll() -> void:
		apply_bits(bits)


var _game: Game
var _input: ScriptedInput


func before_each() -> void:
	Gore.use(Gore.Amount.BRUTAL)


func after_each() -> void:
	Gore.reset()


func _play(text: String) -> void:
	var data := AsciiLevel.new()
	data.parse(text)
	assert_eq(data.problems, PackedStringArray(), "the level is well formed")
	_game = (load(GAME_SCENE) as PackedScene).instantiate() as Game
	_game.level_source = data
	add_child_autofree(_game)
	_input = ScriptedInput.new()
	_game.player.input = _input
	await wait_physics_frames(20)


## A head dropped at `x`, left until it lies still and can be kicked.
func _head_at(x: float) -> Severed:
	var remains := _game.blood.remains()
	var head := remains.throw(Node2D.new(), Severed.Part.HEAD,
		Vector2(x, _floor()), 1.0, 1, Vector2i.ZERO, _game.blood.get("_frames"), Vector2.ZERO)
	await wait_physics_frames(60)
	assert_true(head.lies_still(), "it has come to lie")
	return head


func _floor() -> float:
	return _game.player.position.y


func _plate() -> Plate:
	for node: Node in _game.entities().get_children():
		if node is Plate:
			return node
	return null


func _guard() -> Patrol:
	for node: Node in _game.entities().get_children():
		if node is Patrol:
			return node
	return null


func test_walking_into_a_head_kicks_it_and_standing_by_it_does_not() -> void:
	await _play(ROOM % "")
	var start := _game.player.position.x
	var head: Severed = await _head_at(start + 5.0)
	var lay := head.position.x
	await wait_physics_frames(30)
	assert_eq(head.position.x, lay, "it lies where it lay beside a standing prince")
	_input.bits = R
	await wait_physics_frames(40)
	_input.bits = 0
	assert_gt(head.position.x, lay + 24.0, "and goes when he runs into it")
	assert_true(head.dry)
	assert_gt(_game.blood.stain_count(), 0, "what it left on the floor stays there")
	assert_eq(head.marks().size(), 0, "and it leaves no more")


func test_a_kicked_head_holds_a_plate_for_two_seconds() -> void:
	await _play(ROOM % "")
	var plate := _plate()
	var head: Severed = await _head_at(8.5 * 16.0)
	assert_false(plate.pressed, "a head nobody kicked is no weight at all")
	_game.get("_heads").call("boot", head, Vector2(0.0, -40.0))
	var held := 0
	for _frame: int in 240:
		await get_tree().physics_frame
		held += int(plate.pressed)
	assert_between(held, 118, 121, "two seconds, and up it comes")
	_game.get("_heads").call("boot", head, Vector2(0.0, -40.0))
	await wait_physics_frames(30)
	assert_true(plate.pressed, "another kick is another two seconds")


func test_a_head_never_latches_a_wire() -> void:
	await _play(ROOM % ";! channel 3 latch\n")
	var head: Severed = await _head_at(8.5 * 16.0)
	_game.get("_heads").call("boot", head, Vector2(0.0, -40.0))
	for _frame: int in 60:
		await get_tree().physics_frame
		assert_false(_plate().pressed)
	assert_true(head.rests_on(_plate().top(), _plate().left(), _plate().right()),
		"though it lies on the plate")


func test_a_kicked_head_rocks_a_guard_once_and_wounds_nobody() -> void:
	await _play(GUARDED)
	var guard := _guard()
	var head: Severed = await _head_at(guard.position.x - 50.0)
	watch_signals(guard)
	_game.get("_heads").call("boot", head, Vector2(220.0, -60.0))
	await wait_physics_frames(50)
	assert_signal_emit_count(guard, "staggered", 1)
	assert_eq(guard.health, Patrol.MAX_HEALTH)
	assert_false(head.live, "and it is only a head again")


func test_a_head_nobody_kicked_rocks_nobody() -> void:
	await _play(GUARDED)
	var guard := _guard()
	watch_signals(guard)
	_game.blood.remains().throw(Node2D.new(), Severed.Part.HEAD,
		Vector2(guard.position.x - 30.0, _floor()), 1.0, 1, Vector2i.ZERO,
		_game.blood.get("_frames"))
	await wait_physics_frames(90)
	assert_signal_not_emitted(guard, "staggered")


func test_a_head_falls_when_the_floor_goes() -> void:
	await _play(ROOM % "")
	var head: Severed = await _head_at(5.5 * 16.0)
	var lay := head.position.y
	var floor_row := int(_floor() / 16.0)
	_game.level.set_overlay(Vector2i(5, floor_row), Tiles.Kind.EMPTY, self)
	await wait_physics_frames(40)
	assert_gt(head.position.y, lay + 10.0)
