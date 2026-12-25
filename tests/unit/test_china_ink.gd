extends GutTest
## What moves on China's paper and is not in the game (scripts/worlds/china/china_sheet.gd,
## wet_ink.gd, ink_motes.gd).
##
## Held here, for every part: a kill and a landing are answered, and the answer goes away
## again; however much is thrown up, there is an end to it; all of it is a handful of
## draw calls; and there is nothing in it to stand on or run into, so a sheet can be made
## richer without anybody's jump being asked about it.

const GAME := preload("res://scenes/game.tscn")
const PARTS: Array[String] = ["", "_2", "_3", "_4", "_5", "_6"]


func after_each() -> void:
	GameTheme.reset()


func _open(part: String) -> Game:
	GameTheme.use(&"china")
	var game := GAME.instantiate() as Game
	game.level_path = "res://levels/world_china%s.txt" % part
	add_child_autofree(game)
	await wait_physics_frames(8)
	return game


func test_every_sheet_answers_a_kill_and_is_quiet_again() -> void:
	for part: String in PARTS:
		var game := await _open(part)
		var sheet := (game.world as ChinaDesign).scroll
		var here := game.player.position + Vector2(30.0, 0.0)
		await wait_seconds(1.2)
		assert_eq(sheet.motes.count(), 0, "%s: nothing is in the air" % part)
		sheet.startle(here)
		assert_gt(sheet.motes.count(), 0, "%s: something is" % part)
		assert_almost_eq(sheet._shock.x, here.x, 0.01, "%s: and it goes through the grass" % part)
		for i: int in 30:
			sheet.startle(here)
			sheet.land(here, 1.0)
		assert_lte(sheet.motes.count(), InkMotes.MOST, "%s: there is an end to it" % part)
		assert_lte(sheet.motes.get_child_count(), 0)
		await wait_seconds(2.6)
		assert_eq(sheet.motes.count(), 0, "%s: and it has come down" % part)
		game.queue_free()
		await wait_physics_frames(2)


func test_a_landing_is_answered_by_how_hard_it_was() -> void:
	for part: String in PARTS:
		var game := await _open(part)
		var sheet := (game.world as ChinaDesign).scroll
		await wait_seconds(1.2)
		sheet.land(game.player.position, 0.1)
		var soft := sheet._shock.w
		sheet.land(game.player.position, 1.0)
		assert_gt(sheet._shock.w, soft, part)
		assert_gt(sheet.motes.count(), 0, "%s: and something jumps" % part)
		game.queue_free()
		await wait_physics_frames(2)


func test_there_is_nothing_in_it_to_run_into() -> void:
	for part: String in PARTS:
		var game := await _open(part)
		var sheet := (game.world as ChinaDesign).scroll
		assert_eq(sheet.find_children("*", "CollisionObject2D", true, false).size(), 0, part)
		game.queue_free()
		await wait_physics_frames(2)


func test_wet_ink_is_wiped_whole() -> void:
	var ink := WetInk.new()
	add_child_autofree(ink)
	ink.leaf(Vector2.ZERO, Vector2(4.0, 0.0), 2.0, Color.BLACK)
	ink.bird(Vector2.ZERO, 5.0, 1.0, 1.0, Color.BLACK)
	ink.wash(Vector2.ZERO, Vector2(1.0, 0.0), Vector2.ONE, Vector2(0.0, 1.0), Color.BLACK,
		Color.TRANSPARENT)
	assert_eq(ink.shapes(), 6)
	assert_eq(ink._colours[-1], Color.TRANSPARENT, "it runs out")
	assert_eq(ink._colours[-2], Color.TRANSPARENT)
	assert_eq(ink._colours[-3], Color.BLACK)
	ink.wipe()
	assert_eq(ink.shapes(), 0)
	assert_eq(ink._points.size(), 0)
	assert_eq(ink._indices.size(), 0)
