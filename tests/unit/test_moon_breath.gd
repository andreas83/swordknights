extends GutTest
## Cracks the Moon breathes through (scripts/worlds/moon/breath.gd): they tell before they
## blow, and then they take along whoever is over them, him and everybody else.

const GAME := preload("res://scenes/game.tscn")
const HEAD := """;! realm moon
;! sheet shaft
;! mark M breath way=%s
;! mark y astronaut







"""
const ROOM := HEAD + """          MMM
          MMM
          MMM
 @        MMM              D
############################
############################
"""


class Hand extends PlayerInput:
	var bits := 0

	func poll() -> void:
		apply_bits(bits)


var _hand: Hand


func after_each() -> void:
	GameTheme.reset()
	Realm.leave()


func _play(text: String) -> Game:
	GameTheme.use(&"moon")
	var game := GAME.instantiate() as Game
	game.level_source = AsciiLevel.new()
	game.level_source.parse(text)
	add_child_autofree(game)
	_hand = Hand.new()
	game.player.input = _hand
	await wait_physics_frames(20)
	return game


func _breath(game: Game) -> Breath:
	for node: Node in game.entities().get_children():
		if node is Breath:
			return node as Breath
	return null


## In the middle of it, on the floor, with the breath about to be `air`.
func _stand_in_it(game: Game, air: Breath.Air) -> Breath:
	var breath := _breath(game)
	game.player.position.x = breath.area().get_center().x
	await wait_until(func() -> bool: return breath.air != air, 6.0)
	await wait_until(func() -> bool: return breath.air == air, 6.0)
	return breath


func test_it_tells_for_a_second_and_lifts_nobody_yet() -> void:
	var game := await _play(ROOM % "up")
	var breath := await _stand_in_it(game, Breath.Air.TOLD)
	var from := game.player.position.y
	var frames := 0
	while breath.air == Breath.Air.TOLD:
		assert_almost_eq(game.player.position.y, from, 0.6)
		await get_tree().physics_frame
		frames += 1
	assert_between(frames, 57, 62)
	assert_eq(breath.air, Breath.Air.OUT)


func test_it_takes_him_up_and_lets_him_down() -> void:
	var game := await _play(ROOM % "up")
	var from := game.player.position.y
	var breath := await _stand_in_it(game, Breath.Air.OUT)
	await wait_seconds(1.0)
	assert_lt(game.player.position.y, from - 55.0, "higher than a jump, with no key pressed")
	assert_almost_eq(game.player.position.y, breath.area().position.y, 6.0, "to the end of it")
	await wait_until(func() -> bool: return breath.air == Breath.Air.REST, 4.0)
	await wait_seconds(1.6)
	assert_almost_eq(game.player.position.y, from, 1.0)
	assert_eq(game.player.health, game.player.max_health)


func test_he_walks_out_of_it_to_either_side() -> void:
	var game := await _play(ROOM % "up")
	var breath := await _stand_in_it(game, Breath.Air.OUT)
	await wait_seconds(0.5)
	_hand.bits = PlayerInput.BIT_RIGHT
	await wait_seconds(0.6)
	assert_gt(game.player.position.x, breath.area().end.x)


func test_it_takes_whoever_is_on_guard_there() -> void:
	var game := await _play((ROOM % "up").replace("@        MMM ", "@        MMMy"))
	var him := Weight.foes(game)[0]
	var breath := _breath(game)
	await wait_until(func() -> bool: return breath.air == Breath.Air.OUT, 6.0)
	him.global_position.x = breath.area().get_center().x
	var from := him.global_position.y
	await wait_seconds(0.5)
	assert_lt(him.global_position.y, from - 30.0)


func test_from_the_side_it_carries_him_across() -> void:
	var game := await _play(ROOM % "right")
	var breath := _breath(game)
	await _stand_in_it(game, Breath.Air.OUT)
	game.player.position.x = breath.area().position.x + 6.0
	var from := game.player.position.x
	await wait_seconds(0.4)
	assert_gt(game.player.position.x, from + 20.0)


func test_from_the_roof_it_holds_him_down() -> void:
	var game := await _play(ROOM % "down")
	await _stand_in_it(game, Breath.Air.OUT)
	var from := game.player.position.y
	_hand.bits = PlayerInput.BIT_JUMP
	var top := from
	for _frame: int in 40:
		await get_tree().physics_frame
		top = minf(top, game.player.position.y)
	assert_gt(top, from - 24.0, "a jump comes to nothing")
	_hand.bits = 0
	await _stand_in_it(game, Breath.Air.OUT)
	game.player.position.y = from - 40.0
	await wait_physics_frames(25)
	assert_almost_eq(game.player.position.y, from, 1.0, "and who is in the air is not for long")


func test_the_assist_makes_the_warning_longer() -> void:
	var usual := Breath.period()
	Assist.set_longer_warnings(true)
	assert_gt(Breath.period(), usual)
	Assist.set_longer_warnings(false)
