extends GutTest
## The Comic's second page (scripts/worlds/comic/cutout_page.gd): scissors and what they
## cut.
##
## Held here: only a sword sets the scissors off; a piece is stone for the whole of its
## warning and not after; one that falls lies where the level says, as floor; whoever
## stood on it or under it goes the way of a fall or of a weight; the prince under one
## loses a heart and is never inside it; and a cut is still cut after a death.

const DeathWatch := preload("res://tests/death_watch.gd")
const GAME := preload("res://scenes/game.tscn")
const TILE := 16.0
const HEAD := """;! page cutout
;! channel a latch
;! arrow x=0-29 y=0-9 way=right at=1,2
;! panel x=0-29 y=0-9 look=ad_red HERE
;! mark C scissors channel=a
"""
const WALL := HEAD + """;! mark a cut_piece channel=a
; Room


                  #
                  #
          a       #
          a       #
          a       #
 @    C   a       #   D
####################     #####
####################     #####
"""
const LID := HEAD + """;! mark a cut_piece channel=a falls=4
; Room


          aaaa    #
                  #
                  #
                  #
                  #
 @    C     p     #   D
####################     #####
####################     #####
"""
const FLOOR := HEAD + """;! mark a cut_piece channel=a falls=out
; Room


                  #
                  #
                  #
                  #
                  #
 @    C     p     #   D
##########aaaaa###############
##########aaaaa###############


##############################
"""


class Hand extends PlayerInput:
	var bits := 0

	func poll() -> void:
		apply_bits(bits)


var _hand: Hand


func after_each() -> void:
	GameTheme.reset()


func _play(text: String) -> Game:
	GameTheme.use(&"comic")
	var game := GAME.instantiate() as Game
	var level := AsciiLevel.new()
	level.parse(text)
	assert_eq(Array(level.problems), [])
	game.level_source = level
	add_child_autofree(game)
	_hand = Hand.new()
	game.player.input = _hand
	await wait_physics_frames(20)
	return game


func _piece(game: Game) -> CutPiece:
	for node: Node in game.entities().get_children():
		if node is CutPiece and not node.is_queued_for_deletion():
			return node as CutPiece
	return null


func _guard(game: Game) -> Foe:
	for node: Node in game.entities().get_children():
		if node is Patrol:
			return node as Foe
	return null


func _cut(game: Game) -> void:
	game.player.position = Vector2(6.0 * TILE - 4.0, 8.0 * TILE)
	game.player.facing = 1
	_hand.bits = PlayerInput.BIT_ATTACK
	await wait_physics_frames(2)
	_hand.bits = 0


func test_standing_there_does_not_cut() -> void:
	var game := await _play(WALL)
	game.player.position = Vector2(6.5 * TILE, 8.0 * TILE)
	await wait_physics_frames(60)
	assert_eq(_piece(game).stand, CutPiece.Stand.PRINTED, "the page is cut on purpose")


func test_it_is_stone_for_the_whole_warning_and_a_hole_after() -> void:
	var game := await _play(WALL)
	var piece := _piece(game)
	var cell := Vector2i(10, 6)
	assert_eq(game.level.kind_at_cell(cell), Tiles.Kind.SOLID)
	await _cut(game)
	var waited := 0
	while piece.stand == CutPiece.Stand.PRINTED and waited < 40:
		await wait_physics_frames(1)
		waited += 1
	assert_eq(piece.stand, CutPiece.Stand.SNIPPED, "the sword set them off")
	var from := Engine.get_physics_frames()
	var told := 0
	while piece.stand == CutPiece.Stand.SNIPPED and told < 90:
		assert_eq(game.level.kind_at_cell(cell), Tiles.Kind.SOLID, "stone until it is cut")
		await wait_physics_frames(1)
		told = Engine.get_physics_frames() - from
	assert_between(told, 25, 29, "the warning is the game's own")
	assert_eq(game.level.kind_at_cell(cell), Tiles.Kind.EMPTY, "and then a hole")


func test_what_falls_lies_there_and_a_guard_was_under_it() -> void:
	var game := await _play(LID)
	var guard := _guard(game)
	guard.set_physics_process(false)
	await _cut(game)
	await wait_physics_frames(110)
	assert_false(is_instance_valid(guard) and guard.is_alive(), "it was on his head")
	for x: int in range(10, 14):
		assert_eq(game.level.kind_at_cell(Vector2i(x, 2)), Tiles.Kind.EMPTY)
		assert_eq(game.level.kind_at_cell(Vector2i(x, 6)), Tiles.Kind.SOLID, "down, and a step")


func test_a_guard_goes_with_the_floor() -> void:
	var game := await _play(FLOOR)
	var guard := _guard(game)
	guard.set_physics_process(false)
	await _cut(game)
	await wait_physics_frames(60)
	assert_false(is_instance_valid(guard) and guard.is_alive())
	assert_eq(game.level.kind_at_cell(Vector2i(12, 8)), Tiles.Kind.EMPTY)


func test_it_rests_on_his_head_and_never_round_him() -> void:
	var game := await _play(LID)
	await _cut(game)
	await wait_until(func() -> bool:
		return _piece(game).stand == CutPiece.Stand.SNIPPED, 1.0)
	_guard(game).queue_free()
	game.player.position = Vector2(12.0 * TILE, 8.0 * TILE)
	var hearts := game.player.health
	for _frame: int in 100:
		await wait_physics_frames(1)
		# A frame's worth of his hop, no more.
		assert_false(_piece(game).box_now().grow(-4.0).intersects(game.player.body_rect()),
			"not in it")
	assert_eq(game.player.health, hearts - 1, "one heart, once")
	assert_eq(_piece(game).stand, CutPiece.Stand.FALLING, "it waits")
	game.player.position = Vector2(4.0 * TILE, 8.0 * TILE)
	await wait_physics_frames(60)
	assert_eq(_piece(game).stand, CutPiece.Stand.DOWN, "and comes down when he has gone")


func test_a_cut_outlives_him() -> void:
	var game := await _play(LID)
	await _cut(game)
	await wait_physics_frames(110)
	DeathWatch.expect_deaths(1)
	game.player.kill()
	await wait_seconds(1.6)
	assert_eq(_piece(game).stand, CutPiece.Stand.DOWN, "it lies where it fell")
	assert_eq(game.level.kind_at_cell(Vector2i(11, 6)), Tiles.Kind.SOLID)
	assert_eq(game.level.kind_at_cell(Vector2i(11, 2)), Tiles.Kind.EMPTY)
