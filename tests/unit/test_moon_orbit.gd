extends GutTest
## What leaves on one side comes back on the other (scripts/worlds/moon/goes_round.gd), and the
## wall that is only a wall from one side (brittle.gd): when it comes, at what height, what
## it meets on the way, and what a death leaves of it.

const GAME := preload("res://scenes/game.tscn")
const ROOM := """;! realm moon
;! sheet last
;! channel a latch
;! mark G orbit channel=a%s
;! mark M brittle side=right channel=a
;! mark y astronaut


                          MM
                          MM
                          MM
                          MM
  D    @     G            MM  %s
#######################################
#######################################
"""


class Hand extends PlayerInput:
	var bits := 0

	func poll() -> void:
		apply_bits(bits)


var _hand: Hand


func after_each() -> void:
	Assist.reset()
	GameTheme.reset()
	Realm.leave()


func _play(more := "", foe := " ") -> Game:
	GameTheme.use(&"moon")
	var game := GAME.instantiate() as Game
	game.level_source = AsciiLevel.new()
	game.level_source.parse(ROOM % [more, foe])
	add_child_autofree(game)
	_hand = Hand.new()
	game.player.input = _hand
	await wait_physics_frames(5)
	return game


func _find(game: Game, script: GDScript) -> Node:
	for node: Node in game.entities().get_children():
		if is_instance_of(node, script) and not node.is_queued_for_deletion():
			return node
	return null


func _stone(game: Game) -> GoesRound:
	return _find(game, GoesRound) as GoesRound


func _wall(game: Game) -> Brittle:
	return _find(game, Brittle) as Brittle


## Strikes it from the side he is not sending it to.
func _strike(game: Game, side: int) -> GoesRound:
	var stone := _stone(game)
	game.player.position.x = stone.at.x - side * 17.0
	game.player.facing = side
	await wait_physics_frames(3)
	_hand.bits = PlayerInput.BIT_ATTACK
	await wait_until(func() -> bool: return stone.is_flying(), 1.0)
	assert_true(stone.is_flying(), "a blow sends it")
	_hand.bits = 0
	return stone


func _until(stone: GoesRound, goes: GoesRound.Goes) -> int:
	for i: int in 400:
		if stone.goes == goes:
			return i
		await get_tree().physics_frame
	fail_test("it never came to %s" % GoesRound.Goes.keys()[goes])
	return 400


func test_what_leaves_on_the_left_comes_in_on_the_right_and_is_told() -> void:
	var game := await _play()
	var stone := await _strike(game, -1)
	var height := stone.at.y
	await _until(stone, GoesRound.Goes.AWAY)
	assert_gt(stone.at.x, game.level.world_size().x, "it will come from the other side")
	assert_gte(await _until(stone, GoesRound.Goes.COMES), 58, "a second is the warning")
	assert_eq(stone.way, -1, "the way it went")
	assert_eq(stone.at.y, height, "at the height it left")
	assert_true(_wall(game).is_whole())
	await _until(stone, GoesRound.Goes.SPENT)
	assert_false(_wall(game).is_whole(), "from behind the wall is nothing")
	assert_false(game.level.is_solid_at(Vector2(26.5, 5.5) * 16.0))
	await _until(stone, GoesRound.Goes.STANDS)
	assert_eq(stone.at, stone.stand(), "and it lies ready again")


func test_from_in_front_the_wall_is_a_wall() -> void:
	var game := await _play()
	var stone := await _strike(game, 1)
	await _until(stone, GoesRound.Goes.SPENT)
	assert_true(_wall(game).is_whole())
	assert_true(game.level.is_solid_at(Vector2(26.5, 5.5) * 16.0))


func test_a_wall_that_is_gone_stays_gone_after_a_death() -> void:
	var game := await _play()
	var stone := await _strike(game, -1)
	await _until(stone, GoesRound.Goes.SPENT)
	game._respawn()
	await wait_physics_frames(4)
	assert_false(_wall(game).is_whole())
	assert_false(game.level.is_solid_at(Vector2(26.5, 5.5) * 16.0))
	assert_eq(_stone(game).goes, GoesRound.Goes.STANDS)


func test_it_takes_a_heart_of_who_stands_and_goes_over_who_is_down() -> void:
	var lost: Array[int] = []
	for down: bool in [false, true]:
		var game := await _play(" runs=right")
		var whole := game.player.health
		_hand.bits = PlayerInput.BIT_DOWN if down else 0
		var stone := _stone(game)
		await _until(stone, GoesRound.Goes.SPENT)
		lost.append(whole - game.player.health)
		game.queue_free()
		await wait_physics_frames(2)
	assert_eq(lost, [GoesRound.HEARTS, 0] as Array[int])


func test_one_that_runs_is_turned_by_a_blow_and_goes_round_the_other_way() -> void:
	var game := await _play(" runs=right")
	var stone := _stone(game)
	assert_eq(stone.goes, GoesRound.Goes.AWAY, "it is on its way since before he came")
	await _until(stone, GoesRound.Goes.COMES)
	game.player.facing = -1
	await wait_until(func() -> bool: return game.player.position.x - stone.at.x < 40.0, 3.0)
	_hand.bits = PlayerInput.BIT_ATTACK
	await wait_physics_frames(10)
	_hand.bits = 0
	assert_eq(stone.way, -1)
	assert_eq(game.player.health, game.player.max_health, "and it costs him nothing")
	await _until(stone, GoesRound.Goes.SPENT)
	assert_false(_wall(game).is_whole())


func test_somebody_behind_the_wall_is_in_its_way() -> void:
	var game := await _play("", "y")
	var foe := _find(game, Astronaut) as Foe
	assert_not_null(foe)
	var fell := [false]
	foe.defeated.connect(func() -> void: fell[0] = true)
	var stone := await _strike(game, -1)
	await _until(stone, GoesRound.Goes.SPENT)
	assert_true(fell[0])
