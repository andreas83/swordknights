extends GutTest
## The Moon, 3000 (scripts/worlds/moon/, docs/journey.md): what this world does that no
## other does. Its gravity is held by tests/unit/test_realm.gd.
##
## Held here: the picture is white and black and nothing else; what builds itself is whole
## before he can reach it, and is stone the whole time; the astronaut crosses open ground in
## one arc, warns for longer than a guard, does not jump into a hole, and kneels after it;
## the voice says how many hearts are left, and nothing of a kill; and Gerald
## goes home or stays, and which is kept.

const GAME := preload("res://scenes/game.tscn")
const LEVEL := "res://levels/world_moon.txt"
const TILE := 16.0
const PLAIN: Array[String] = ["THIS IS THE MOON.", "YOU WEIGH LESS HERE."]
const ROOM := """;! realm moon
;! sheet plain ends=1
;! mark y astronaut
; Room



 @          y              D
##############################
##############################
"""


class Hand extends PlayerInput:
	var bits := 0

	func poll() -> void:
		apply_bits(bits)


var _hand: Hand


func before_each() -> void:
	_forget()


func _forget() -> void:
	if FileAccess.file_exists(UserData.at(Deeds.PATH)):
		DirAccess.remove_absolute(UserData.at(Deeds.PATH))


func after_each() -> void:
	_forget()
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


func _astronaut(game: Game) -> Astronaut:
	for node: Node in get_tree().get_nodes_in_group(Foe.GROUP):
		if node is Astronaut and (node as Astronaut).level == game.level:
			return node as Astronaut
	return null


func _moon(game: Game) -> MoonDesign:
	return game.world as MoonDesign


## --- the picture -----------------------------------------------------------------

func test_there_are_two_tones_and_no_third() -> void:
	for tone: Color in Palette.ramp_from_json(
			FileAccess.get_file_as_string("res://themes/moon/ramp.json")).values():
		assert_true(tone == Color.WHITE or tone == Color.BLACK, tone.to_html(false))
	var game := await _play(ROOM)
	var last := _moon(game).get_node_or_null(^"OneBit") as CanvasItem
	assert_not_null(last, "and a last pass that sees to it")
	assert_gt(last.z_index, 100)


func test_what_builds_itself_is_whole_before_he_is_there() -> void:
	var game := await _play(ROOM)
	var ground := _moon(game).ground
	var here := game.player.position
	# A jump and a step: as near as he can get in the time it takes to see it.
	var reach := (Tuning.gap_tiles() - 1) * TILE
	assert_eq(ground.arrived(here + Vector2(reach, 0.0)), 1.0)
	assert_eq(ground.arrived(here + Vector2(MoonGround.LOOSE_AT + 1.0, 0.0)), 0.0)
	var data := AsciiLevel.from_file(LEVEL)
	assert_true(data.is_solid(123, 10), "and stone it is, from the start")


## --- the astronaut ----------------------------------------------------------------

func test_he_comes_from_far_in_one_arc_and_kneels() -> void:
	var game := await _play(ROOM)
	var him := _astronaut(game)
	him.facing = -1
	him.position.x = game.player.position.x + 80.0
	him._enter(Patrol.State.WALK)
	await wait_until(func() -> bool: return him.state == Patrol.State.WINDUP, 2.0)
	assert_true(him.leaping, "too far for a cut, near enough for a jump")
	assert_gt(him.windup_time(), Patrol.WINDUP_TIME, "and a longer warning for it")
	var from := him.position
	var top := from.y
	for _frame: int in 240:
		await get_tree().physics_frame
		top = minf(top, him.position.y)
		if him.state == Patrol.State.RECOVER:
			break
	assert_lt(top, from.y - TILE, "through the air")
	assert_lt(him.position.x, from.x - 45.0, "all the way")
	assert_eq(him.state, Patrol.State.RECOVER)
	await wait_seconds(0.4)
	assert_eq(him.state, Patrol.State.RECOVER, "and down on one knee for a while")


func test_he_does_not_jump_into_a_hole() -> void:
	var game := await _play(ROOM.replace("##############################",
		"########   ###################"))
	var him := _astronaut(game)
	him.facing = -1
	him.target_rect = Rect2(him.position.x - 90.0, him.position.y - 22.0, 9.0, 22.0)
	assert_false(him._engage())
	assert_false(him.leaping)


func test_a_wound_ends_the_leap() -> void:
	var game := await _play(ROOM)
	var him := _astronaut(game)
	him.leaping = true
	him.take_blow(Foe.Blow.KICK, him.position.x - 10.0)
	assert_false(him.leaping)


## --- the voice --------------------------------------------------------------------

func test_the_voice_says_how_many_are_left_and_is_not_talked_over() -> void:
	var game := await _play(ROOM)
	var voice := _moon(game).voice
	assert_eq(voice.said, PLAIN, "it says where he is")
	game.player.damage(1, game.player.position.x - 10.0)
	assert_string_contains(voice.said[0], "TWO")
	voice.found(1, 3)
	assert_string_contains(voice.said[0], "TWO", "a relic waits")
	game.player.invulnerable = 0.0
	game.player.damage(1, game.player.position.x - 10.0)
	assert_string_contains(voice.said[0], "ONE")
	voice.died()
	assert_false(voice.is_talking(), "and nothing when he is dead")


func test_the_voice_counts_the_relics_once_they_are_counted() -> void:
	var game := await _play(ROOM.replace("y  ", "*  "))
	assert_eq(game.relics_total, 1)
	for node: Node in game.entities().get_children():
		if node is Relic:
			(node as Relic).collected.emit()
	await wait_process_frames(2)
	assert_eq(_moon(game).voice.said, ["RELIC 1 OF 1."] as Array[String])


func test_the_voice_is_drawn_to_the_end_of_the_sentence() -> void:
	var game := await _play(ROOM.replace("y  ", "   "))
	# The title card draws the display too, for as long as it is up.
	game.hud._title_time = 999.0
	game.player.input.clear()
	await wait_process_frames(5)
	assert_false(game.hud.title_showing())
	var drawn := [0]
	game.hud.draw.connect(func() -> void: drawn[0] += 1)
	_moon(game).voice.say(PLAIN, 9)
	await wait_process_frames(30)
	assert_gt(drawn[0], 25, "nothing else happens on that screen, and it goes on typing")


## --- Gerald -----------------------------------------------------------------------

func test_he_is_sent_home_or_he_stays() -> void:
	var game := await _play(ROOM.replace("y  ", "   "))
	var gerald := game.world.gerald as MoonGerald
	assert_not_null(gerald)
	gerald._lines.clear()
	gerald._lines.append("WELL.")
	game.player.position = gerald.global_position - Vector2(11.0, 0.0)
	await wait_seconds(WorldGerald.LINE_TIME + 0.5)
	assert_false(gerald.has_gone(), "he does not roll on by himself")
	assert_false(Deeds.has(Deeds.GERALD_EARTH))
	gerald._send_home()
	assert_true(Deeds.has(Deeds.GERALD_EARTH))
	game.level_completed.emit(1.0, 0, 0)
	assert_false(Deeds.has(Deeds.GERALD_ORBIT), "one ending at a time")


func test_through_the_mirror_without_a_blow_he_stays() -> void:
	var game := await _play(ROOM.replace("y  ", "   "))
	game.level_completed.emit(1.0, 0, 0)
	assert_true(Deeds.has(Deeds.GERALD_ORBIT))
	assert_false(Deeds.has(Deeds.GERALD_EARTH))


func test_a_blade_reaches_him() -> void:
	var game := await _play(ROOM.replace("y  ", "   "))
	var gerald := game.world.gerald as MoonGerald
	game.player.position = gerald.global_position - Vector2(11.0, 0.0)
	game.player.facing = 1
	await wait_physics_frames(4)
	_hand.bits = PlayerInput.BIT_ATTACK
	await wait_until(func() -> bool: return gerald.gone_home, 1.0)
	assert_true(gerald.gone_home)


func test_what_he_says_can_be_read_at_the_edge_of_the_picture() -> void:
	var game := await _play(ROOM)
	var world := game.world
	var view := world.shown(-4.0)
	var who := Node2D.new()
	world.add_child(who)
	who.global_position = Vector2(view.position.x + 10.0, view.get_center().y)
	assert_almost_eq(who.global_position.x + world.in_view(who, 0.0, 50.0),
		view.position.x + 50.0, 0.01, "whole at the left edge")
	who.global_position.x = view.end.x - 10.0
	assert_almost_eq(who.global_position.x + world.in_view(who, 0.0, 50.0),
		view.end.x - 50.0, 0.01, "and at the right")
	who.global_position.x = view.get_center().x
	assert_almost_eq(world.in_view(who, 3.0, 50.0), 3.0, 0.01, "over him everywhere else")
	who.global_position.x = view.end.x + 40.0
	assert_eq(world.in_view(who, 3.0, 50.0), 3.0, "nobody's words without him")
