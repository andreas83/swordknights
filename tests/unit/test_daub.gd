extends GutTest
## Blood that has dried costs nothing more (scripts/worlds/daub.gd, world_blood.gd).
##
## The owner's phone stuttered at every kill in China: each one left five hundred draw calls
## on the paper for good, and all of them were drawn again while the next one's drops flew.

const GAME := preload("res://scenes/game.tscn")


func after_each() -> void:
	GameTheme.reset()


func _blood(world: StringName) -> WorldBlood:
	GameTheme.use(world)
	var game := GAME.instantiate() as Game
	game.level_source = AsciiLevel.from_file("res://levels/world_%s.txt" % world)
	add_child_autofree(game)
	game.player.input = PlayerInput.new()
	await wait_physics_frames(20)
	return game.world.find_children("Blood", "", true, false)[0] as WorldBlood


func _kill(blood: WorldBlood) -> void:
	blood.burst(blood.design.game.player.position + Vector2(-10.0, -14.0), 1.0, 1.0)


func test_a_shape_is_kept_until_it_is_forgotten() -> void:
	var daub := Daub.new()
	add_child_autofree(daub)
	for i: int in 5:
		daub.dab(Vector2(i * 10.0, 0.0), Vector2.ONE, Color.WHITE)
	daub.forget(2)
	assert_eq(daub.shapes(), 3)
	assert_eq(daub._points.size(), 3 * Daub.ROUND)
	assert_eq(daub._points[0], Vector2(21.0, 0.0), "the oldest went")
	var highest := 0
	for index: int in daub._indices:
		highest = maxi(highest, index)
	assert_eq(highest, daub._points.size() - 1, "and the rest still point at their own corners")
	assert_eq(daub._index_ends[-1], daub._indices.size())
	daub.forget(9)
	assert_eq(daub.shapes(), 0)


func test_the_ink_of_one_kill_is_not_drawn_again_for_the_next() -> void:
	var blood := await _blood(&"china")
	_kill(blood)
	await wait_physics_frames(90)
	var first: Daub = blood._paintings[0]["daub"]
	assert_gt(first.shapes(), 100, "a kill's strokes")
	assert_eq(first._shown, first.shapes(), "and all of them have been laid down")
	var again := [0]
	first.draw.connect(func() -> void: again[0] += 1)
	var second := [0]
	_kill(blood)
	(blood._paintings[1]["daub"] as Daub).draw.connect(func() -> void: second[0] += 1)
	await wait_physics_frames(60)
	assert_gt(second[0], 3, "the new ones grow")
	assert_eq(again[0], 0, "the old ones are dry")


func test_what_is_kept_has_an_end_and_a_restart_takes_it() -> void:
	for world: StringName in [&"china", &"comic"] as Array[StringName]:
		var blood := await _blood(world)
		for _turn: int in WorldBlood.MAX_PAINTINGS + 4:
			_kill(blood)
			await wait_physics_frames(45)
		assert_lte(blood._paintings.size(), WorldBlood.MAX_PAINTINGS)
		assert_between(blood._marks.shapes(), 20, WorldBlood.MAX_MARKS * 2, String(world))
		blood.clear()
		await wait_physics_frames(2)
		assert_eq(blood.count(), 0)
		assert_eq(blood.get_child_count(), 1, "nothing is left but the empty floor")
