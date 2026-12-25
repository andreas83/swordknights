extends GutTest
## The edge of the light on the Moon (scripts/worlds/moon/evening.gd, daylit.gd): it goes
## slower than he runs and faster than he walks, a floor is there while it is lit, and who is
## left behind on rock in the dark gets another day.

const GAME := preload("res://scenes/game.tscn")
const ROOM := """;! realm moon
;! sheet evening
;! mark N daylit
;! mark e evening is=%s to=44





 @     e                                      D
########NNNNNNNNNNNNN###NNNNNNNNNNNNNNNNNNNN#####
########             ###                    #####
"""


class Hand extends PlayerInput:
	var bits := 0

	func poll() -> void:
		apply_bits(bits)


var _hand: Hand


func after_each() -> void:
	GameTheme.reset()
	Realm.leave()


func _play(which: String) -> Game:
	GameTheme.use(&"moon")
	var game := GAME.instantiate() as Game
	game.level_source = AsciiLevel.new()
	game.level_source.parse(ROOM % which)
	add_child_autofree(game)
	_hand = Hand.new()
	game.player.input = _hand
	await wait_physics_frames(20)
	return game


func _evening(game: Game) -> Evening:
	for node: Node in game.entities().get_children():
		if node is Evening:
			return node as Evening
	return null


func _is_floor(game: Game, column: int) -> bool:
	return game.level.kind_at_world(Vector2((column + 0.5) * 16.0, _top(game) + 4.0)) \
		== Tiles.Kind.PLATFORM


func _top(game: Game) -> float:
	return (game.level.data.spawn_point.y + 1) * 16.0


func test_he_outruns_it_and_does_not_outwalk_it() -> void:
	assert_lt(Evening.PACE, Tuning.RUN_SPEED * 0.85, "with time for a step and a jump")
	assert_gt(Evening.PACE, Tuning.WALK_SPEED * 1.25)


func test_the_night_waits_for_him_and_then_does_not() -> void:
	var game := await _play("night")
	await wait_seconds(1.0)
	assert_false(_evening(game).under_way, "he is still on the shore")
	assert_true(_is_floor(game, 9))
	game.player.position = Vector2(9.0 * 16.0, _top(game) - 1.0)
	var frames := 0
	while game.player.position.y < _top(game) + 20.0 and frames < 400:
		await get_tree().physics_frame
		frames += 1
	assert_between(frames, 70, 130, "a second and a half to see it come")
	assert_false(_is_floor(game, 9))
	assert_true(_is_floor(game, 30), "and it is still day further on")


func test_who_runs_keeps_ahead_of_the_night() -> void:
	var game := await _play("night")
	_hand.bits = PlayerInput.BIT_RIGHT
	await wait_until(func() -> bool: return game.player.position.x > 45.0 * 16.0, 12.0)
	assert_gt(game.player.position.x, 45.0 * 16.0)
	assert_almost_eq(game.player.position.y, _top(game), 1.0)


func test_who_runs_overtakes_the_morning() -> void:
	var game := await _play("morning")
	assert_true(_is_floor(game, 9), "the first steps are lit from the shore")
	assert_false(_is_floor(game, 30))
	_hand.bits = PlayerInput.BIT_RIGHT
	await wait_until(func() -> bool: return game.player.position.y > _top(game) + 20.0, 12.0)
	assert_gt(game.player.position.y, _top(game) + 20.0, "there was nothing there yet")


func test_the_day_is_a_strip() -> void:
	var game := await _play("day")
	game.player.position = Vector2(9.0 * 16.0, _top(game) - 1.0)
	await wait_physics_frames(3)
	var day := _evening(game).day
	assert_almost_eq(day.y - day.x, Evening.NIGHT_BEHIND + Evening.MORNING_AHEAD, 2.0)
	await wait_physics_frames(30)
	assert_gt(_evening(game).day.x, day.x + 25.0, "and it goes")


func test_left_on_rock_in_the_dark_he_gets_another_day() -> void:
	var game := await _play("night")
	var evening := _evening(game)
	game.player.position = Vector2(22.5 * 16.0, _top(game) - 1.0)
	await wait_until(func() -> bool: return not evening.is_lit(game.player.position.x), 4.0)
	assert_false(_is_floor(game, 23 - 4))
	assert_true(game.player.is_alive())
	await wait_seconds(Evening.TURNS_AFTER + 0.3)
	assert_true(evening.is_lit(game.player.position.x))
	assert_true(_is_floor(game, 26), "and the way on is there again")


func test_without_an_evening_nothing_lights_them() -> void:
	var level := AsciiLevel.new()
	level.parse((ROOM % "night").replace(";! mark e evening is=night to=44\n", "")
		.replace("e   ", "    "))
	assert_eq(Array(level.problems), [])
	assert_false(bool(LevelReachability.verify(level)["ok"]))
