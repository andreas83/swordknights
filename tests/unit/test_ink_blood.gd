extends GutTest
## The figures blood makes in China (scripts/worlds/ink_blood.gd).
##
## The owner, 2026-12-25: "blood seems looks always the same." Held here: no figure comes
## twice running, however he kills; a row of the same kill shows several, and they are of
## different shapes and not one shape by several names; the same figure is not the same
## picture either; and none leaves more on the paper than a phone can carry.

const GAME := preload("res://scenes/game.tscn")


func after_each() -> void:
	GameTheme.reset()


func _reach(pieces: Array[Dictionary]) -> Rect2:
	var out := Rect2()
	for piece: Dictionary in pieces:
		if piece.has("at"):
			out = out.expand(piece["at"])
			continue
		for corner: Vector2 in piece["corners"] as PackedVector2Array:
			out = out.expand(corner)
	return out


func test_every_way_to_die_has_figures_and_none_comes_twice_running() -> void:
	for way: int in KillWays.Way.values():
		assert_true(InkBlood.BY_WAY.has(way), "way %d" % way)
		var ink := InkBlood.new(way + 1)
		var last := -1
		var seen := {}
		for _i: int in 30:
			var figure := ink.choose(way)
			assert_ne(figure, last)
			last = figure
			seen[figure] = true
		assert_eq(seen.size(), (InkBlood.BY_WAY[way] as Array).size(), "all of them come")
	assert_gte((InkBlood.BY_WAY[KillWays.Way.CUT] as Array).size(), 4, "the commonest has most")


func test_the_figures_go_different_ways() -> void:
	var ink := InkBlood.new(5)
	var mean := {}
	for figure: InkBlood.Figure in InkBlood.Figure.values() as Array[InkBlood.Figure]:
		var total := Rect2(0.0, 0.0, 0.0, 0.0)
		for _i: int in 12:
			var one := _reach(ink.paint(figure, 1.0, 1.0))
			total.position += one.position / 12.0
			total.size += one.size / 12.0
		mean[figure] = total
	var fountain: Rect2 = mean[InkBlood.Figure.FOUNTAIN]
	var flick: Rect2 = mean[InkBlood.Figure.FLICK]
	var splash: Rect2 = mean[InkBlood.Figure.SPLASH]
	var burst: Rect2 = mean[InkBlood.Figure.BURST]
	assert_gt(-fountain.position.y, fountain.end.x, "up more than along")
	assert_gt(flick.end.x, 100.0, "far")
	assert_gt(flick.end.x, -flick.position.y * 1.8, "and level")
	assert_lt(splash.position.x, -30.0, "to both sides")
	assert_lt(-splash.position.y, 55.0, "and low")
	assert_gt(burst.end.y, 20.0, "torn downward too")


func test_one_figure_is_not_one_picture() -> void:
	var ink := InkBlood.new(3)
	for figure: InkBlood.Figure in InkBlood.Figure.values() as Array[InkBlood.Figure]:
		var least := INF
		var most := -INF
		for _i: int in 10:
			var pieces := ink.paint(figure, 1.0, 1.0)
			var box := _reach(pieces)
			least = minf(least, box.get_center().angle_to_point(Vector2.ZERO) + box.size.x * 0.01)
			most = maxf(most, box.get_center().angle_to_point(Vector2.ZERO) + box.size.x * 0.01)
			assert_between(pieces.size(), 60, InkBlood.MOST)
			assert_lt(box.size.x, 230.0, "a fight can still be read beside it")
		assert_gt(most - least, 0.1, "figure %d" % figure)


func test_a_blow_to_the_left_goes_left() -> void:
	var box := _reach(InkBlood.new(4).paint(InkBlood.Figure.FLICK, -1.0, 1.0))
	assert_lt(box.position.x, -60.0)
	assert_lt(box.end.x, 10.0)


func test_china_hears_how_somebody_died() -> void:
	GameTheme.use(&"china")
	var game := GAME.instantiate() as Game
	game.level_source = AsciiLevel.from_file("res://levels/world_china.txt")
	add_child_autofree(game)
	game.player.input = PlayerInput.new()
	await wait_physics_frames(10)
	var blood := game.world.blood
	var foe: Patrol = null
	for node: Node in game.entities().get_children():
		if node is Patrol and foe == null:
			foe = node as Patrol
	for _i: int in 6:
		game.ways.told.emit(foe, KillWays.Way.STOMP, 0)
		assert_has(InkBlood.BY_WAY[KillWays.Way.STOMP], blood._ink._last)
	assert_eq(blood._paintings.size(), 6)
