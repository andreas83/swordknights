extends GutTest
## The Keeper (scripts/worlds/moon/keeper.gd, docs/journey.md, "Its six parts, on the Moon").
##
## Held here: he waits until somebody comes, and no door opens while he is up; the leap and the
## throw are told in time, and longer for who asks; he comes down where he said; his blade goes
## out on one side and comes in on the other, over whoever is down; until he has it back he is
## open, and with it he is not; turned back it wounds him; six wounds; a part that is won stays
## won.

const GAME := preload("res://scenes/game.tscn")
const TILE := 16.0
const FLOOR := 7.0 * TILE
const COURT := """;! realm moon
;! sheet last
;! mark k keeper







  D    @                    k
####################################
####################################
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


func _play() -> Game:
	GameTheme.use(&"moon")
	var game := GAME.instantiate() as Game
	game.level_source = AsciiLevel.new()
	game.level_source.parse(COURT)
	add_child_autofree(game)
	_hand = Hand.new()
	game.player.input = _hand
	await wait_physics_frames(3)
	return game


func _keeper() -> Keeper:
	for node: Node in get_tree().get_nodes_in_group(Foe.GROUP):
		if node is Keeper and not node.is_queued_for_deletion():
			return node as Keeper
	return null


func _blades(game: Game) -> Array[KeeperBlade]:
	var out: Array[KeeperBlade] = []
	for node: Node in game.entities().get_children():
		var blade := node as KeeperBlade
		if blade != null and not blade.is_spent() and not blade.is_queued_for_deletion():
			out.append(blade)
	return out


func _stand(game: Game, x: float) -> void:
	game.player.position.x = x
	game.player.velocity = Vector2.ZERO


func _at(phase: Keeper.Phase, act: Keeper.Act, x: float = 26.0 * TILE) -> Keeper:
	var keeper := _keeper()
	keeper.phase = phase
	keeper.position.x = x
	keeper.velocity = Vector2.ZERO
	keeper.state = Patrol.State.LOOK
	keeper._do(act)
	return keeper


func _until(keeper: Keeper, act: Keeper.Act, most: int = 900) -> int:
	for i: int in most:
		if keeper.act == act:
			return i
		await get_tree().physics_frame
	fail_test("he never came to %s" % Keeper.Act.keys()[act])
	return most


func test_he_waits_until_somebody_comes_and_holds_the_door() -> void:
	var game := await _play()
	var keeper := _keeper()
	assert_true(keeper.is_in_group(ExitDoor.HELD_SHUT))
	assert_false(keeper.is_guard())
	assert_false(keeper.is_dangerous())
	await wait_physics_frames(10)
	assert_ne(keeper.act, Keeper.Act.WAITS, "somebody is on his floor")
	assert_eq(keeper.court, Vector2(0.0, 36.0 * TILE))
	_stand(game, 2.5 * TILE)
	await wait_physics_frames(20)
	assert_eq(game.phase, Game.Phase.PLAYING, "the door is shut")


func test_the_leap_and_the_throw_are_told_in_time() -> void:
	for longer: bool in [false, true]:
		if longer:
			Assist.load_saved(UserData.at("user://test_moon_keeper_assist.cfg"))
			Assist.set_longer_warnings(true)
		var least := 44 if not longer else 50
		var game := await _play()
		game.player.health = 50
		var keeper := _at(Keeper.Phase.LEAP, Keeper.Act.CROUCHES)
		assert_gte(await _until(keeper, Keeper.Act.JUMPS), least, "the leap")
		_at(Keeper.Phase.BLADE, Keeper.Act.AIMS)
		assert_gte(await _until(keeper, Keeper.Act.EMPTY), least + 6, "the throw")
		game.queue_free()
		await wait_physics_frames(2)


func test_he_comes_down_where_he_was_seen_to_jump_to() -> void:
	var game := await _play()
	_stand(game, 16.0 * TILE)
	var keeper := _at(Keeper.Phase.LEAP, Keeper.Act.CROUCHES)
	await _until(keeper, Keeper.Act.JUMPS)
	_stand(game, 10.0 * TILE)
	var whole := game.player.health
	await _until(keeper, Keeper.Act.KNEELS)
	assert_almost_eq(keeper.position.x, 16.0 * TILE, 12.0, "and he does not follow")
	assert_eq(game.player.health, whole)
	assert_true(keeper.is_open())
	assert_eq(keeper.strike(Foe.Blow.SWORD, 0.0), Foe.Outcome.WOUNDED)
	assert_eq(keeper.act, Keeper.Act.GOES)
	assert_eq(keeper.strike(Foe.Blow.SWORD, 0.0), Foe.Outcome.NONE, "nobody reaches him there")


func test_the_blade_goes_out_on_one_side_and_comes_in_on_the_other() -> void:
	var game := await _play()
	_hand.bits = PlayerInput.BIT_DOWN
	_stand(game, 12.0 * TILE)
	var keeper := _at(Keeper.Phase.BLADE, Keeper.Act.AIMS)
	assert_eq(keeper.strike(Foe.Blow.SWORD, 0.0), Foe.Outcome.BLOCKED, "with it he is not open")
	await _until(keeper, Keeper.Act.EMPTY)
	assert_true(keeper.is_open(), "his hands are empty")
	assert_false(keeper.has_his_blade())
	await wait_physics_frames(2)
	var blade := _blades(game)[0]
	assert_eq(blade.way(), -1)
	await wait_until(func() -> bool: return blade.is_away(), 4.0)
	assert_gt(blade.position.x, game.level.world_size().x, "it will be behind him")
	assert_null(blade.danger())
	var away := 0
	while blade.is_away():
		away += 1
		await get_tree().physics_frame
	assert_gte(away, 58)
	await _until(keeper, Keeper.Act.AIMS)
	assert_true(keeper.has_his_blade())
	assert_eq(game.player.health, game.player.max_health, "it went over him")


func test_whoever_stands_is_met_by_it() -> void:
	var game := await _play()
	_stand(game, 12.0 * TILE)
	var keeper := _at(Keeper.Phase.BLADE, Keeper.Act.AIMS)
	await _until(keeper, Keeper.Act.EMPTY)
	await wait_physics_frames(90)
	assert_lt(game.player.health, game.player.max_health)


func test_two_go_out_one_to_each_side() -> void:
	var game := await _play()
	_hand.bits = PlayerInput.BIT_DOWN
	var keeper := _at(Keeper.Phase.TWO, Keeper.Act.AIMS)
	await _until(keeper, Keeper.Act.EMPTY)
	await wait_physics_frames(2)
	var ways: Array[int] = []
	for blade: KeeperBlade in _blades(game):
		ways.append(blade.way())
	ways.sort()
	assert_eq(ways, [-1, 1] as Array[int])


func test_a_blade_that_is_turned_back_wounds_him() -> void:
	var game := await _play()
	_hand.bits = PlayerInput.BIT_DOWN
	var keeper := _at(Keeper.Phase.BLADE, Keeper.Act.AIMS)
	await _until(keeper, Keeper.Act.EMPTY)
	await wait_physics_frames(20)
	_blades(game)[0].reflect()
	await wait_until(func() -> bool: return keeper.wounds > 0, 3.0)
	assert_eq(keeper.wounds, 1)
	_at(Keeper.Phase.TWO, Keeper.Act.JUMPS).wounds = 0
	assert_eq(keeper.strike(Foe.Blow.SWORD, 0.0), Foe.Outcome.BLOCKED)
	assert_eq(keeper.strike(Foe.Blow.SHOT, 0.0), Foe.Outcome.WOUNDED, "in the middle of a leap")


func test_three_parts_are_six_wounds_and_open_the_door() -> void:
	await _play()
	var keeper := _keeper()
	var cuts := 0
	while keeper.is_alive() and cuts < 20:
		_at(keeper.phase, Keeper.Act.KNEELS)
		keeper.strike(Foe.Blow.SWORD, 0.0)
		cuts += 1
	assert_eq(cuts, 6)
	assert_false(keeper.is_in_group(ExitDoor.HELD_SHUT), "and the door is open")


func test_a_part_that_is_won_stays_won_and_no_blade_is_left_of_it() -> void:
	var game := await _play()
	_hand.bits = PlayerInput.BIT_DOWN
	var keeper := _at(Keeper.Phase.BLADE, Keeper.Act.AIMS)
	keeper.wounds = 1
	await _until(keeper, Keeper.Act.EMPTY)
	keeper.strike(Foe.Blow.SWORD, 0.0)
	await wait_physics_frames(2)
	assert_eq(_blades(game).size(), 0, "what was on its way is gone")
	game._respawn()
	await wait_physics_frames(1)
	assert_eq(_keeper().phase, Keeper.Phase.TWO)
	assert_eq(_keeper().wounds, 0)
