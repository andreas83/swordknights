extends GutTest
## The Comic's third page (scripts/worlds/comic/tower_page.gd): what is said out of a
## window, and what is shouted down a corridor.
##
## Held here: a balloon carries him up, shakes for the length of a warning, bursts and is
## said again where it was; a sword bursts it, and a guard on it is done for if it was
## high enough; the Crier's breath is the game's warning, his word goes over a crouch and
## back from a parry, and what it leaves on a wall is a step that fades.

const GAME := preload("res://scenes/game.tscn")
const TILE := 16.0
const HEAD := """;! page tower
;! panel x=0-29 y=0-13 look=noir
;! mark u balloon says=UP
;! mark C crier
"""
const SHAFT := HEAD + """; Room
#                            #
#                            #
#                            #
#                            #
#                            #
#         uuu                #
#         uuu                #
#         uuu                #
#         uuu                #
#  @      uuu                #
##############################
##############################
"""
const CORRIDOR := HEAD + """; Room
#                            #
#                            #
#                            #
#                            #
#                            #
#                            #
#                            #
#   #                        #
#   #                        #
#   #  @    C                #
##############################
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
	await wait_physics_frames(10)
	return game


func _first(game: Game, type: Variant) -> Node:
	for node: Node in game.entities().get_children():
		if is_instance_of(node, type) and not node.is_queued_for_deletion():
			return node
	return null


func _words(game: Game) -> Array[Node]:
	return game.world.get_children().filter(func(node: Node) -> bool: return node is ComicWord)


## --- the balloon ----------------------------------------------------------------

func test_it_carries_him_up_and_does_not_last() -> void:
	var game := await _play(SHAFT)
	var balloon := _first(game, SpeechBalloon) as SpeechBalloon
	game.player.position = Vector2(11.5 * TILE, 9.0 * TILE)
	game.player.velocity = Vector2.ZERO
	await wait_until(func() -> bool: return balloon.stand == SpeechBalloon.Stand.HANGING, 4.0)
	assert_almost_eq(game.player.position.y, 5.0 * TILE, 2.0, "up, and he with it")
	assert_eq(game.level.kind_at_cell(Vector2i(11, 5)), Tiles.Kind.PLATFORM, "a floor at rest")
	await wait_until(func() -> bool: return balloon.stand == SpeechBalloon.Stand.SHUDDERING, 4.0)
	var from := Engine.get_physics_frames()
	await wait_until(func() -> bool: return balloon.stand == SpeechBalloon.Stand.BURST, 2.0)
	assert_between(Engine.get_physics_frames() - from, 25, 30, "told as everything is told")
	assert_eq(game.level.kind_at_cell(Vector2i(11, 5)), Tiles.Kind.EMPTY)
	await wait_physics_frames(80)
	assert_almost_eq(game.player.position.y, 10.0 * TILE, 1.0, "and he is down again")
	assert_eq(balloon.home(), balloon.top, "which is said where the last was")


func test_a_sword_bursts_it_under_a_guard() -> void:
	for up: bool in [true, false]:
		var game := await _play(SHAFT)
		var balloon := _first(game, SpeechBalloon) as SpeechBalloon
		var guard := Patrol.new()
		guard.level = game.level
		game.entities().add_child(guard)
		guard.set_physics_process(false)
		if up:
			balloon._rest(false)
			balloon._move_to(5.0 * TILE)
			balloon._enter(SpeechBalloon.Stand.HANGING)
			balloon._rest(true)
		guard.position = Vector2(11.5 * TILE, balloon.top)
		var cut := Contact.new()
		cut.blade = Rect2(10.0 * TILE, balloon.top + 4.0, 10.0, 4.0)
		balloon.meet(cut)
		assert_eq(balloon.stand, SpeechBalloon.Stand.BURST)
		assert_eq(guard.is_alive(), not up, "dead of the drop, if there was one")
		game.queue_free()
		await wait_physics_frames(2)


## --- the Crier -------------------------------------------------------------------

func test_he_breathes_in_for_as_long_as_a_raise() -> void:
	var game := await _play(CORRIDOR)
	var crier := _first(game, Crier) as Crier
	var at := {}
	crier.alerted.connect(func() -> void: at["breath"] = Engine.get_physics_frames())
	crier.launched.connect(func(_word: FoeProjectile) -> void:
		if at.has("breath"):
			at["word"] = Engine.get_physics_frames())
	_hand.bits = PlayerInput.BIT_DOWN
	await wait_until(func() -> bool: return at.has("word"), 8.0)
	assert_between(int(at.get("word", 0)) - int(at.get("breath", 0)), 26, 28)
	assert_false(crier.is_dangerous(), "he is not: his word is")


func test_a_word_goes_over_a_crouch_and_hits_who_stands() -> void:
	var word := ShoutedWord.new()
	word.position = Vector2(100.0, 200.0 - Crier.MOUTH)
	word.velocity = Vector2.LEFT * ShoutedWord.SPEED
	add_child_autofree(word)
	var threat := word.danger()
	assert_false(threat.rect.intersects(Rect2(95.0, 200.0 - Tuning.CROUCH_HEIGHT, 9.0,
		Tuning.CROUCH_HEIGHT)), "ducked")
	assert_true(threat.rect.intersects(Rect2(95.0, 200.0 - Tuning.BODY_HEIGHT, 9.0,
		Tuning.BODY_HEIGHT)), "not ducked")
	assert_true(bool(threat.parry.call()), "sent back")
	assert_gt(word.velocity.x, 0.0)
	assert_null(word.danger(), "and no danger to him any more")


func test_what_it_hits_wears_it_and_it_is_a_step() -> void:
	var game := await _play(CORRIDOR)
	_hand.bits = PlayerInput.BIT_DOWN
	await wait_until(func() -> bool: return not _words(game).is_empty(), 6.0)
	assert_eq(_words(game).size(), 1)
	if _words(game).is_empty():
		return
	var word := _words(game)[0] as ComicWord
	(_first(game, Crier) as Crier).queue_free()
	assert_eq(word.cells[0], Vector2i(5, 8), "against the wall, two high")
	assert_eq(game.level.kind_at_cell(word.cells[0]), Tiles.Kind.PLATFORM)
	var cell := word.cells[0]
	await wait_seconds(ComicDesign.SHOUT_STAYS - 1.0)
	assert_eq(game.level.kind_at_cell(cell), Tiles.Kind.PLATFORM, "for a while")
	await wait_seconds(1.6)
	assert_eq(game.level.kind_at_cell(cell), Tiles.Kind.EMPTY, "and it has faded")
