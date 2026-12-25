extends GutTest
## Stones as large as houses (scripts/worlds/moon/house_stone.gd): one blow, one slow arc, one
## place to come down in; what is under it, who is on it, and what a death leaves of it.

const GAME := preload("res://scenes/game.tscn")
const ROOM := """;! realm moon
;! sheet far
;! channel a latch
;! mark M house to=24,7 channel=a%s
;! mark y astronaut







      MMM
      MMM
 @    MMM                             D
#######################################
#######################################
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


func _stone(game: Game) -> HouseStone:
	for node: Node in game.entities().get_children():
		if node is HouseStone and not node.is_queued_for_deletion():
			return node as HouseStone
	return null


func _strike(game: Game) -> HouseStone:
	var stone := _stone(game)
	game.player.position.x = stone.body().position.x - 9.0
	game.player.facing = 1
	await wait_physics_frames(3)
	_hand.bits = PlayerInput.BIT_ATTACK
	await wait_until(func() -> bool: return stone.lies != HouseStone.Lies.HERE, 1.0)
	_hand.bits = 0
	return stone


func test_one_blow_sends_it_and_it_takes_its_time() -> void:
	var game := await _play(ROOM % "")
	var stone := await _strike(game)
	assert_eq(stone.lies, HouseStone.Lies.FLIES)
	assert_false(game.level.is_solid_at(Vector2(7.5, 8.5) * 16.0), "gone from where it was")
	var frames := 0
	var top := stone.top_left.y
	while stone.lies == HouseStone.Lies.FLIES and frames < 400:
		await get_tree().physics_frame
		frames += 1
		top = minf(top, stone.top_left.y)
	assert_between(frames, 120, 190)
	assert_lt(top, 7.0 * 16.0 - 40.0, "in an arc")
	assert_eq(stone.body().position, Vector2(24.0, 7.0) * 16.0)
	assert_true(game.level.is_solid_at(Vector2(25.5, 8.5) * 16.0), "and stone over there")


func test_who_lives_there_is_under_it() -> void:
	var game := await _play((ROOM % "").replace("M                             D",
		"M                 y           D"))
	var him := Weight.foes(game)[0]
	him.set_physics_process(false)
	var stone := await _strike(game)
	await wait_until(func() -> bool: return stone.lies == HouseStone.Lies.THERE, 4.0)
	assert_false(is_instance_valid(him) and him.is_alive())


func test_him_it_puts_aside() -> void:
	var game := await _play(ROOM % "")
	var stone := await _strike(game)
	game.player.position = Vector2(26.0 * 16.0, 10.0 * 16.0)
	await wait_until(func() -> bool: return stone.lies == HouseStone.Lies.THERE, 6.0)
	assert_eq(game.player.health, game.player.max_health - 1, "for one heart")
	assert_false(stone.body().intersects(game.player.body_rect()))
	assert_true(game.player.is_alive())


func test_a_death_leaves_it_where_it_is() -> void:
	var game := await _play(ROOM % "")
	var stone := await _strike(game)
	await wait_until(func() -> bool: return stone.lies == HouseStone.Lies.THERE, 4.0)
	assert_true(game._bus.is_on(&"a"))
	var again := HouseStone.new()
	add_child_autofree(again)
	again.level = game.level
	again.bus = game._bus
	again.channel = &"a"
	again.cells = [Vector2i(6, 7), Vector2i(7, 7)]
	again.params = {"to": "24,7"}
	again._setup()
	assert_eq(again.lies, HouseStone.Lies.THERE)


func test_the_one_that_is_ridden_takes_him_and_comes_back() -> void:
	var game := await _play(ROOM % " ride=1")
	var stone := _stone(game)
	game.player.position = Vector2(stone.body().get_center().x, stone.top_left.y - 26.0)
	await wait_physics_frames(2)
	_hand.bits = PlayerInput.BIT_DOWN | PlayerInput.BIT_ATTACK
	await wait_until(func() -> bool: return stone.lies == HouseStone.Lies.FLIES, 2.0)
	_hand.bits = 0
	await wait_until(func() -> bool: return stone.lies == HouseStone.Lies.THERE, 4.0)
	assert_almost_eq(game.player.position.x, stone.body().get_center().x, 6.0)
	assert_almost_eq(game.player.position.y, stone.top_left.y, 2.0, "on top of it, over there")
	assert_eq(game.player.health, game.player.max_health)
	game.player.position = Vector2(34.0 * 16.0, 10.0 * 16.0)
	await wait_until(func() -> bool: return stone.lies == HouseStone.Lies.HERE, 6.0)
	assert_eq(stone.body().position, Vector2(6.0, 7.0) * 16.0)
