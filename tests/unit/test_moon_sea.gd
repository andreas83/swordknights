extends GutTest
## Dust that flows (scripts/worlds/moon/dust_sea.gd): who moves stays on it, who stands goes
## under after a while he has seen coming, and an astronaut who has leapt at somebody does too.

const GAME := preload("res://scenes/game.tscn")
## The dust, and the floor under it.
const TOP := 64.0
const UNDER := 128.0
const ROOM := """;! realm moon
;! sheet sea
;! mark N dust
;! mark y astronaut



 @                         D
#####NNNNNNNNNNNNNNN########
#####               ########
#####               ########
#####               ########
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


func _play(text: String = ROOM) -> Game:
	GameTheme.use(&"moon")
	var game := GAME.instantiate() as Game
	game.level_source = AsciiLevel.new()
	game.level_source.parse(text)
	add_child_autofree(game)
	_hand = Hand.new()
	game.player.input = _hand
	await wait_physics_frames(20)
	return game


func _sea(game: Game) -> DustSea:
	for node: Node in game.entities().get_children():
		if node is DustSea:
			return node as DustSea
	return null


func _put(game: Game, column: float) -> void:
	game.player.position = Vector2(column * 16.0, TOP - 1.0)
	await wait_physics_frames(6)


func test_who_runs_over_it_gets_over_it() -> void:
	var game := await _play()
	_hand.bits = PlayerInput.BIT_RIGHT
	await wait_until(func() -> bool: return game.player.position.x > 21.0 * 16.0, 6.0)
	assert_almost_eq(game.player.position.y, TOP, 1.0)


func test_who_stands_on_it_goes_under_and_not_at_once() -> void:
	var game := await _play()
	var sea := _sea(game)
	await _put(game, 10.0)
	await wait_physics_frames(50)
	assert_between(sea.depth, 6.0, 14.0, "he sees it")
	assert_true(game.player.is_grounded())
	assert_almost_eq(game.player.position.y, TOP + sea.depth, 1.5, "and is in it so deep")
	await wait_until(func() -> bool: return game.player.position.y > UNDER - 2.0, 4.0)
	await wait_physics_frames(12)
	assert_almost_eq(game.player.position.y, UNDER, 1.0, "on the floor under it")


func test_a_few_steps_bring_him_up_again() -> void:
	var game := await _play()
	var sea := _sea(game)
	await _put(game, 8.0)
	await wait_physics_frames(55)
	assert_gt(sea.depth, 6.0)
	_hand.bits = PlayerInput.BIT_RIGHT
	await wait_physics_frames(30)
	assert_eq(sea.depth, 0.0)
	assert_almost_eq(game.player.position.y, TOP, 1.0)


func test_he_can_jump_out_of_it() -> void:
	var game := await _play()
	await _put(game, 10.0)
	await wait_physics_frames(50)
	_hand.bits = PlayerInput.BIT_JUMP
	await wait_physics_frames(25)
	assert_lt(game.player.position.y, TOP - 16.0)


func test_it_is_whole_again_for_the_next() -> void:
	var game := await _play()
	var sea := _sea(game)
	await _put(game, 10.0)
	await wait_until(func() -> bool: return game.player.position.y > UNDER - 2.0, 4.0)
	await wait_physics_frames(DustSea.LET_GO + 2)
	assert_eq(sea.depth, 0.0)
	assert_eq(sea.current_kind(), Tiles.Kind.PLATFORM)


func test_who_leaps_out_onto_it_goes_under() -> void:
	var game := await _play(ROOM.replace(" @                         D",
		" @                     y   D"))
	var him: Astronaut = null
	for foe: Foe in Weight.foes(game):
		him = foe as Astronaut
	him.global_position = Vector2(10.0 * 16.0, TOP - 1.0)
	him._enter(Patrol.State.RECOVER)
	await wait_until(func() -> bool: return him.global_position.y > UNDER - 6.0, 4.0)
	await wait_physics_frames(12)
	assert_almost_eq(him.global_position.y, UNDER, 2.0)
	assert_true(him.is_alive(), "under it he is still himself")


func test_whoever_lives_here_does_not_walk_out_on_it() -> void:
	var game := await _play(ROOM.replace(" @                         D",
		" @                     y   D"))
	var him := Weight.foes(game)[0] as Astronaut
	for _frame: int in 400:
		await get_tree().physics_frame
		if him.global_position.x < 19.5 * 16.0:
			break
	assert_gt(him.global_position.x, 19.5 * 16.0)
