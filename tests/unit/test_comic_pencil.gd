extends GutTest
## The Comic's fourth page (scripts/worlds/comic/pencil_page.gd): what is only pencil, and
## what the ink makes of it.
##
## Held here: pencil holds nobody and a well makes it hold, one tile after another; it
## never comes up round him; a guard in pencil is nobody until his ground is there, can be
## cut while he is waking, and then is a guard; the colour follows the ink and goes when
## the level starts over; and there is nothing on the page to fall to one's death into.

const DeathWatch := preload("res://tests/death_watch.gd")
const GAME := preload("res://scenes/game.tscn")
const LEVEL := "res://levels/world_comic_4.txt"
const TILE := 16.0
const ROOM := """;! page pencil
;! channel a latch
;! mark C inkwell channel=a
;! mark a pencil channel=a from=10,6
;! mark X sketch
; Room





 @     C       X    p     D
##########aaaaaaaa############
##########        ############
##########        ############
##############################
"""


class Hand extends PlayerInput:
	var bits := 0

	func poll() -> void:
		apply_bits(bits)


var _hand: Hand


func after_each() -> void:
	GameTheme.reset()


func _play() -> Game:
	GameTheme.use(&"comic")
	var game := GAME.instantiate() as Game
	var level := AsciiLevel.new()
	level.parse(ROOM)
	assert_eq(Array(level.problems), [])
	game.level_source = level
	add_child_autofree(game)
	_hand = Hand.new()
	game.player.input = _hand
	await wait_physics_frames(10)
	return game


func _first(game: Game, type: Variant) -> Node:
	for node: Node in game.entities().get_children():
		if is_instance_of(node, type) and not node.is_queued_for_deletion():
			return node
	return null


func _tip(game: Game) -> void:
	var touch := Contact.new()
	touch.body = (_first(game, InkWell) as InkWell).box()
	(_first(game, InkWell) as InkWell).meet(touch)


func test_the_ink_runs_and_the_floor_comes_behind_it() -> void:
	var game := await _play()
	var line := _first(game, PencilLine) as PencilLine
	for x: int in range(10, 18):
		assert_eq(game.level.kind_at_cell(Vector2i(x, 6)), Tiles.Kind.EMPTY, "only pencil")
	_tip(game)
	await wait_until(func() -> bool: return line.done >= 3, 2.0)
	assert_eq(game.level.kind_at_cell(Vector2i(11, 6)), Tiles.Kind.SOLID, "here already")
	assert_eq(game.level.kind_at_cell(Vector2i(17, 6)), Tiles.Kind.EMPTY, "and not there yet")
	var reach := float(Tuning.TILE) / (PencilLine.STEP / 60.0)
	assert_gt(reach, Tuning.RUN_SPEED, "ahead of him at a run")
	await wait_until(func() -> bool: return not line.is_running(), 2.0)
	game.player.position = Vector2(14.5 * TILE, 5.0 * TILE)
	await wait_physics_frames(30)
	assert_almost_eq(game.player.position.y, 6.0 * TILE, 1.0, "it bears him")


func test_it_never_comes_up_round_him() -> void:
	var game := await _play()
	var line := _first(game, PencilLine) as PencilLine
	var here := Contact.new()
	here.body = Rect2(12.0 * TILE + 3.0, 6.0 * TILE + 2.0, 9.0, 22.0)
	line.set_physics_process(false)
	_tip(game)
	for _frame: int in 120:
		line.meet(here)
		line._physics_process(1.0 / 60.0)
	assert_eq(game.level.kind_at_cell(Vector2i(12, 6)), Tiles.Kind.EMPTY, "it waits for him")
	line.meet(Contact.new())
	line._physics_process(1.0 / 60.0)
	assert_eq(game.level.kind_at_cell(Vector2i(12, 6)), Tiles.Kind.SOLID, "and then it runs on")


func test_a_guard_in_pencil_is_nobody_yet() -> void:
	var game := await _play()
	var sketch := _first(game, Sketch) as Sketch
	var post := sketch.position
	await wait_physics_frames(40)
	assert_eq(sketch.position, post, "he hangs where he was drawn")
	assert_eq(sketch.bounds(), Rect2(), "and there is nothing to hit")
	assert_false(sketch.is_dangerous())
	_tip(game)
	await wait_until(func() -> bool: return sketch.waking > 0.0, 3.0)
	assert_false(sketch.inked, "ink to the knees")
	assert_ne(sketch.bounds(), Rect2(), "and he can be hit")
	var from := Engine.get_physics_frames()
	await wait_until(func() -> bool: return sketch.inked, 3.0)
	assert_gt(Engine.get_physics_frames() - from, 45, "longer than any warning")
	await wait_physics_frames(30)
	assert_ne(sketch.position.x, post.x, "and he walks")


func test_the_colour_follows_the_ink_and_goes_with_the_run() -> void:
	var game := await _play()
	var page := (game.world as ComicDesign).page as PencilPage
	assert_false(page.is_painted(Vector2i(14, 5)))
	_tip(game)
	await wait_seconds(3.0)
	assert_true(page.is_painted(Vector2i(14, 5)), "where the ink was")
	assert_false(page.is_painted(Vector2i(29, 1)), "and not where it was not")
	DeathWatch.expect_deaths(1)
	game.player.kill()
	await wait_seconds(1.6)
	assert_true(page.is_painted(Vector2i(14, 5)), "a death takes nothing off the page")
	game.world.on_restart()
	assert_false(page.is_painted(Vector2i(14, 5)), "a new run does")


func test_nobody_falls_to_his_death_here() -> void:
	var data := AsciiLevel.from_file(LEVEL)
	for x: int in data.cols:
		assert_true(data.is_solid(x, data.rows - 1), "a floor under column %d" % x)
		for y: int in data.rows:
			assert_does_not_have([Tiles.Kind.SPIKES, Tiles.Kind.WATER], data.kind_at(x, y))


## The fifth beat: the bottle on the shelf may stand where it is. Then the two on the
## bridge stay pencil and he walks under them, and all it costs him is what is up there.
func test_one_bottle_may_be_left_alone() -> void:
	var asked := 0
	for shut: String in ["h", "i", "j"]:
		var level := AsciiLevel.from_file("res://levels/world_comic_4.txt")
		var before := level.entities.size()
		level.entities = level.entities.filter(func(mark: Dictionary) -> bool:
			return String(mark["kind"]) != "inkwell" \
				or String((mark["params"] as Dictionary).get("channel", "")) != shut)
		assert_eq(level.entities.size(), before - 1, "there is a bottle on wire %s" % shut)
		var through := bool(LevelReachability.verify(level)["ok"])
		assert_eq(through, shut != "h", "and the page without it")
		asked += 1
	assert_eq(asked, 3)
