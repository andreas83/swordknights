extends GutTest
## The Master (scripts/worlds/china/master.gd, docs/journey.md, "What China settled").
##
## Held here: he sits until somebody comes, and no door opens while he is up; every one of
## his blows is told for a guard's twenty-seven frames at least, and longer for who asks; he
## turns every cut from the front and is open where his part says so; the wind pushes and
## its strokes hit whoever stands, and neither does anything to whoever is down; in the ground
## nobody reaches him, and he comes up where he said; the last stroke is not stepped away from
## but turned; four parts are seven wounds; and a part that is won stays won after a death.

const GAME := preload("res://scenes/game.tscn")
const TILE := 16.0
const FLOOR := 7.0 * TILE
const COURT := """;! sheet snow
;! mark T master
; Court





##                          ##
## @          T          D  ##
##############################
"""


class Hand extends PlayerInput:
	var bits := 0

	func poll() -> void:
		apply_bits(bits)


var _hand: Hand


func after_each() -> void:
	Assist.reset()
	GameTheme.reset()


func _play() -> Game:
	GameTheme.use(&"china")
	var game := GAME.instantiate() as Game
	game.level_source = AsciiLevel.new()
	game.level_source.parse(COURT)
	add_child_autofree(game)
	_hand = Hand.new()
	game.player.input = _hand
	await wait_physics_frames(3)
	return game


func _master() -> Master:
	for node: Node in get_tree().get_nodes_in_group(Foe.GROUP):
		if node is Master and not node.is_queued_for_deletion():
			return node as Master
	return null


func _stand(game: Game, x: float) -> void:
	game.player.position = Vector2(x, FLOOR - 0.5)
	game.player.velocity = Vector2.ZERO


## In front of him, in the part and the act that are asked about.
func _at(phase: Master.Phase, act: Master.Act, x: float = 15.0 * TILE) -> Master:
	var master := _master()
	master.phase = phase
	master.position = Vector2(x, FLOOR - 0.1)
	master.velocity = Vector2.ZERO
	master.state = Patrol.State.LOOK
	master._do(act)
	return master


func _until(master: Master, act: Master.Act, most: int = 400) -> int:
	for i: int in most:
		if master.act == act:
			return i
		await get_tree().physics_frame
	fail_test("he never came to %s" % Master.Act.keys()[act])
	return most


func test_he_sits_until_somebody_comes_and_holds_the_door() -> void:
	var game := await _play()
	var master := _master()
	assert_true(master.is_in_group(ExitDoor.HELD_SHUT))
	assert_false(master.is_guard())
	_stand(game, 2.5 * TILE)
	await wait_physics_frames(60)
	assert_eq(master.act, Master.Act.SITS)
	assert_false(master.is_dangerous())
	assert_eq(master.strike(Foe.Blow.SWORD, 0.0), Foe.Outcome.BLOCKED)
	assert_eq(master.act, Master.Act.FENCES, "and then he gets up")


func test_every_blow_is_told_in_time() -> void:
	for longer: bool in [false, true]:
		if longer:
			Assist.load_saved(UserData.at("user://test_china_master_assist.cfg"))
			Assist.set_longer_warnings(true)
		var least := 27 if not longer else 31
		var game := await _play()
		game.player.health = 50
		_stand(game, 5.0 * TILE)
		var master := _at(Master.Phase.WIND, Master.Act.GATHERS)
		assert_gte(await _until(master, Master.Act.BLOWS), least, "the wind")
		_at(Master.Phase.INK, Master.Act.MARKS)
		assert_gte(await _until(master, Master.Act.RISES), least, "the ink")
		_at(Master.Phase.LAST, Master.Act.DRAWS)
		assert_gte(await _until(master, Master.Act.DASHES), least * 2 - 1, "the last stroke")
		game.queue_free()
		await wait_physics_frames(2)


func test_he_turns_a_cut_and_is_open_when_he_is_out_of_breath() -> void:
	await _play()
	var master := _at(Master.Phase.WIND, Master.Act.WINDED)
	assert_eq(master.strike(Foe.Blow.SWORD, 0.0), Foe.Outcome.WOUNDED)
	assert_eq(master.act, Master.Act.LEAPS, "and leaves it at that")
	assert_eq(master.strike(Foe.Blow.SWORD, 0.0), Foe.Outcome.NONE, "nobody reaches him there")
	_at(Master.Phase.WIND, Master.Act.BLOWS)
	assert_eq(master.strike(Foe.Blow.SWORD, 0.0), Foe.Outcome.BLOCKED)
	_at(Master.Phase.BLADE, Master.Act.FENCES)
	master.facing = -1
	assert_eq(master.strike(Foe.Blow.SWORD, 0.0), Foe.Outcome.BLOCKED)
	assert_eq(master.strike(Foe.Blow.KICK, 0.0), Foe.Outcome.STAGGERED)
	assert_eq(master.strike(Foe.Blow.SWORD, 0.0), Foe.Outcome.WOUNDED, "a kick, and then a cut")


func test_the_wind_takes_who_stands_and_not_who_is_down() -> void:
	var moved: Array[bool] = []
	var lost: Array[bool] = []
	for down: bool in [false, true]:
		var game := await _play()
		var whole := game.player.health
		_hand.bits = PlayerInput.BIT_DOWN if down else 0
		_stand(game, 12.0 * TILE)
		var master := _at(Master.Phase.WIND, Master.Act.GATHERS, 24.0 * TILE)
		await wait_physics_frames(20)
		var from := game.player.position.x
		await _until(master, Master.Act.WINDED)
		await wait_physics_frames(60)
		moved.append(absf(game.player.position.x - from) > 12.0)
		lost.append(game.player.health < whole)
		game.queue_free()
		await wait_physics_frames(2)
	assert_eq(moved, [true, false] as Array[bool])
	assert_eq(lost, [true, false] as Array[bool])


func test_he_comes_up_where_he_said() -> void:
	var game := await _play()
	_stand(game, 9.0 * TILE)
	var master := _at(Master.Phase.INK, Master.Act.SINKS)
	await _until(master, Master.Act.UNDER)
	assert_eq(master.strike(Foe.Blow.PLUNGE, 0.0), Foe.Outcome.NONE)
	assert_eq(master.bounds().size, Vector2.ZERO)
	await _until(master, Master.Act.MARKS)
	var at := master.position.x
	assert_almost_eq(at, game.player.position.x, 9.0)
	assert_false(master.is_dangerous())
	_stand(game, at + 30.0)
	var whole := game.player.health
	await _until(master, Master.Act.RISES)
	assert_almost_eq(master.position.x, at, 1.0, "he does not follow any more")
	assert_true(master.is_dangerous())
	await _until(master, Master.Act.WINDED)
	assert_eq(game.player.health, whole)
	assert_true(master.is_open())


func test_the_last_stroke_is_turned_or_comes_again() -> void:
	var game := await _play()
	game.player.health = 50
	_stand(game, 5.0 * TILE)
	var master := _at(Master.Phase.LAST, Master.Act.DRAWS)
	await _until(master, Master.Act.DASHES)
	var stroke := master.dangers()[0]
	assert_false(stroke.evadable or stroke.rollable, "a step is not enough")
	await _until(master, Master.Act.STANDS)
	await _until(master, Master.Act.DRAWS)
	await _until(master, Master.Act.DASHES)
	assert_true(master.parried())
	assert_eq(master.act, Master.Act.KNEELS)
	assert_eq(master.strike(Foe.Blow.SWORD, 0.0), Foe.Outcome.KILLED)
	assert_false(master.is_in_group(ExitDoor.HELD_SHUT), "and the door is open")


func test_four_parts_are_seven_wounds() -> void:
	await _play()
	var master := _master()
	var cuts := 0
	while master.is_alive() and cuts < 20:
		_at(master.phase, Master.Act.KNEELS)
		master.strike(Foe.Blow.SWORD, 0.0)
		cuts += 1
	assert_eq(cuts, 7)


func test_nobody_talks_while_he_is_up() -> void:
	var game := await _play()
	var gerald: WorldGerald = null
	for node: Node in game.find_children("*", "", true, false):
		if node is WorldGerald:
			gerald = node as WorldGerald
	assert_not_null(gerald)
	_stand(game, gerald.global_position.x - 40.0)
	_at(Master.Phase.LAST, Master.Act.KNEELS, 5.0 * TILE)
	await wait_physics_frames(20)
	assert_eq(gerald.line(), "")
	_master().strike(Foe.Blow.SWORD, 0.0)
	await wait_physics_frames(20)
	assert_ne(gerald.line(), "")


func test_a_part_that_is_won_stays_won() -> void:
	var game := await _play()
	for _cut: int in 3:
		_at(_master().phase, Master.Act.WINDED)
		_master().strike(Foe.Blow.SWORD, 0.0)
	assert_eq(_master().phase, Master.Phase.WIND)
	game._respawn()
	await wait_physics_frames(4)
	assert_eq(_master().phase, Master.Phase.WIND, "the wind again, and not the blade")
	assert_eq(_master().wounds, 0, "from its beginning")
	assert_eq(_master().act, Master.Act.SITS)
