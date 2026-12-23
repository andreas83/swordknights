extends GutTest
## The goose (scripts/entities/goose.gd), its door (plain_door.gd) and the room
## (scripts/levels/goose_room.gd): rare, optional, readable, and beatable by
## somebody who only watches it (tests/goose_player.gd).

const GAME_SCENE := "res://scenes/game.tscn"
const DeathWatch := preload("res://tests/death_watch.gd")
const GoosePlayer := preload("res://tests/goose_player.gd")
const S := Goose.State
## A ruin with a goose in it, and one without.
const SEED := 2
const PLAIN_SEED := 1

const ROOM := """; Goose Room




 @     d                                             D
########################################################
########################:::::::::::::::::###############
########################:::::::::::::::::###############
########################:::::::::::::::::###############
########################:d::::::::::Z::::###############
########################################################
"""


class Hand extends PlayerInput:
	var bits := 0

	func poll() -> void:
		apply_bits(bits)


var _game: Game
var _hand: Hand


func before_each() -> void:
	Assist.reset()
	_forget()


func after_each() -> void:
	Assist.reset()
	_forget()


func _forget() -> void:
	var path := UserData.at(Deeds.PATH)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)


func _play(level: AsciiLevel = null) -> void:
	if level == null:
		level = AsciiLevel.new()
		level.parse(ROOM)
		assert_eq(level.problems, PackedStringArray(), "the room parses clean")
	_game = (load(GAME_SCENE) as PackedScene).instantiate() as Game
	_game.level_source = level
	add_child_autofree(_game)
	_hand = Hand.new()
	_game.player.input = _hand
	await _frames(3)


func _frames(count: int) -> void:
	for _i: int in count:
		await get_tree().physics_frame


func _of(kind: Script) -> Array[Node]:
	return _game.entities().get_children().filter(func(node: Node) -> bool:
		return is_instance_of(node, kind) and not node.is_queued_for_deletion())


func _the_goose() -> Goose:
	var all := _of(Goose)
	return all[0] as Goose if not all.is_empty() else null


## [the one in the ruin, the one in the room].
func _doors() -> Array[Node]:
	var doors := _of(PlainDoor)
	doors.sort_custom(func(a: Node2D, b: Node2D) -> bool: return a.position.x < b.position.x)
	return doors


func _settle() -> void:
	while Flow.busy():
		await _frames(1)
	await _frames(2)


func _knock() -> void:
	await _settle()
	_hand.bits = 0
	await _frames(4)
	_hand.bits = PlayerInput.BIT_UP
	await _frames(PlainDoor.KNOCK_FRAMES + 2)
	_hand.bits = 0
	await _settle()


## A goose on no ground in particular, facing west, with him `gap` px off.
func _goose(gap: float = 20.0) -> Goose:
	var goose := Goose.new()
	goose.position = Vector2(200.0, 200.0)
	add_child_autofree(goose)
	goose.set_physics_process(false)
	var width := Tuning.BODY_WIDTH
	goose.target_rect = Rect2(200.0 - Goose.BODY.x * 0.5 - gap - width, 178.0, width, 22.0)
	return goose


func _tick(goose: Goose, count: int) -> void:
	for _i: int in count:
		goose.tick(1.0 / 60.0, true)


## --- the fight, one piece at a time ------------------------------------------

func test_it_turns_every_blade_until_it_has_made_a_mistake() -> void:
	var west := 180.0
	for state: Goose.State in [S.STALK, S.HISS, S.BITE, S.FAN, S.EYE, S.SNATCH, S.CARRY]:
		for blow: Foe.Blow in [Foe.Blow.SWORD, Foe.Blow.PLUNGE, Foe.Blow.THROWN]:
			var goose := _goose()
			goose.state = state
			assert_eq(goose.take_blow(blow, west), Foe.Outcome.BLOCKED,
				"%s in %s" % [Foe.Blow.find_key(blow), S.find_key(state)])
			assert_eq(goose.health, Goose.MAX_HEALTH)
	for state: Goose.State in [S.RECOVER, S.REEL]:
		var goose := _goose()
		goose.state = state
		assert_eq(goose.take_blow(Foe.Blow.SWORD, west), Foe.Outcome.WOUNDED)
		assert_eq(goose.take_blow(Foe.Blow.SWORD, west), Foe.Outcome.BLOCKED,
			"one cut an opening")


func test_its_back_is_open_while_it_is_busy_with_the_front() -> void:
	var goose := _goose()
	goose.state = S.HISS
	assert_eq(goose.take_blow(Foe.Blow.SWORD, 220.0), Foe.Outcome.WOUNDED)


func test_a_blade_it_turned_is_answered_with_a_warning_and_not_a_bite() -> void:
	var goose := _goose()
	goose.state = S.STALK
	goose.take_blow(Foe.Blow.SWORD, 180.0)
	assert_eq(goose.state, S.HISS)
	assert_false(goose.is_dangerous())


## Every attack, however it is come by: its own tell first, at full length.
func test_nothing_it_does_comes_without_its_tell() -> void:
	var before := {S.BITE: S.HISS, S.BEAT: S.FAN, S.SNATCH: S.EYE}
	var goose := _goose(8.0)
	goose.health = Goose.ANGRY_AT
	goose.state = S.STALK
	var last := goose.state
	var told := 0
	var seen := {}
	for _i: int in 60 * 30:
		if goose.state != last:
			if before.has(goose.state):
				assert_eq(last, before[goose.state], "%s" % S.find_key(goose.state))
				assert_gte(told, 27, "%s was told" % S.find_key(goose.state))
				seen[goose.state] = true
			last = goose.state
			told = 0
		assert_true(not goose.is_dangerous() or before.has(goose.state))
		goose.position.x = 200.0
		_tick(goose, 1)
		told += 1
	assert_eq(seen.size(), 3, "all three were seen")


func test_the_answers() -> void:
	var goose := _goose()
	goose._enter(S.BITE)
	assert_true(goose.dangers()[0].can_be_parried())
	assert_eq(goose.dangers()[0].damage, 1)
	assert_true(goose.dangers()[0].parried())
	assert_eq(goose.state, S.REEL)
	goose._enter(S.BEAT)
	assert_false(goose.dangers()[0].can_be_parried(), "no blade stops a wing")
	assert_true(goose.dangers()[0].rect.intersects(Rect2(212.0, 178.0, 9.0, 22.0)), "behind it")
	assert_true(goose.dangers()[0].rect.intersects(Rect2(180.0, 178.0, 9.0, 22.0)), "before it")
	goose._enter(S.SNATCH)
	assert_true(goose.dangers()[0].can_be_parried())
	assert_eq(goose.dangers()[0].damage, 0, "it wants the sword, not him")
	assert_true(goose.dangers()[0].takes.is_valid())


func test_an_attack_that_landed_is_no_mistake() -> void:
	for state: Goose.State in [S.BITE, S.BEAT]:
		for dealt: bool in [true, false]:
			var goose := _goose()
			goose._enter(state)
			if dealt:
				goose.dangers()[0].landed(true)
				assert_false(goose.is_dangerous(), "once")
			_tick(goose, 13)
			assert_eq(goose.is_open(), not dealt, S.find_key(state))


func test_with_little_left_it_bites_twice_and_no_more() -> void:
	var goose := _goose()
	goose.health = Goose.ANGRY_AT
	goose._enter(S.BITE)
	_tick(goose, 10)
	assert_eq(goose.state, S.HISS)
	_tick(goose, 28)
	assert_eq(goose.state, S.BITE)
	_tick(goose, 10)
	assert_eq(goose.state, S.RECOVER)


## --- the sword -----------------------------------------------------------------

func test_it_takes_the_sword_and_a_heel_makes_it_let_go() -> void:
	await _play()
	var goose := _the_goose()
	goose.set_physics_process(false)
	_game.player.put_at(goose.position + Vector2(-20.0, 0.0))
	_game.player.facing = -1
	goose._enter(S.SNATCH)
	await _frames(3)
	var blade := _game.player.moves.blade
	assert_true(blade.is_taken(), "taken")
	assert_eq(_game.player.health, Tuning.MAX_HEALTH, "and no heart")
	assert_false(_game.player.moves.armed())
	goose.tick(1.0 / 60.0, true)
	assert_eq(goose.state, S.CARRY)
	goose.tick(1.0 / 60.0, true)
	assert_lt(blade.position.distance_to(goose.position), 24.0, "it has it with it")
	assert_eq(goose.take_blow(Foe.Blow.KICK, _game.player.position.x), Foe.Outcome.STAGGERED)
	assert_true(blade.is_loose())
	assert_eq(goose.state, S.REEL)


func test_a_stolen_sword_comes_home_even_if_nobody_brings_it() -> void:
	var blade := PrinceBlade.new()
	blade.take()
	blade.position = Vector2(300.0, 0.0)
	var frames := 0
	while not blade.is_held() and frames < 60 * 20:
		blade.step(1.0 / 60.0, null, Vector2.ZERO)
		frames += 1
	assert_true(blade.is_held())
	assert_gte(frames, int(PrinceBlade.TAKEN_TIME * 60.0))
	assert_lt(frames, int(PrinceBlade.TAKEN_TIME * 60.0) + 120)


## --- the door ---------------------------------------------------------------------

func test_in_and_out_and_it_is_quiet_in_there() -> void:
	await _play()
	var doors := _doors()
	assert_false((doors[0] as PlainDoor).is_inner())
	assert_true((doors[1] as PlainDoor).is_inner())
	_game.player.put_at(doors[0].position)
	await _knock()
	assert_almost_eq(_game.player.position.x, (doors[1] as Node2D).position.x, 2.0, "in")
	assert_true(bool(doors[1].get("_inside")), "and the music is told")
	assert_lt(Mix.mood_db(Mix.MOOD_SILENCE), -40.0, "to stop")
	await _knock()
	assert_almost_eq(_game.player.position.x, (doors[0] as Node2D).position.x, 2.0, "out")
	assert_false(bool(doors[1].get("_inside")))


func test_holding_up_does_not_walk_him_out_again_and_a_parry_is_no_knock() -> void:
	await _play()
	var doors := _doors()
	_game.player.put_at(doors[0].position)
	await _frames(4)
	_hand.bits = PlayerInput.BIT_UP
	var trips := 0
	var inside := false
	for _i: int in 150:
		await _frames(1)
		if inside != (_game.player.position.x > 300.0):
			inside = not inside
			trips += 1
	assert_eq(trips, 1, "in, and that is all")
	_hand.bits = 0
	await _frames(3)
	_hand.bits = PlayerInput.BIT_UP | PlayerInput.BIT_ATTACK
	await _frames(PlainDoor.KNOCK_FRAMES - 2)
	_hand.bits = 0
	await _frames(40)
	assert_almost_eq(_game.player.position.x, (doors[1] as Node2D).position.x, 2.0)


func test_who_dies_in_there_comes_back_to_the_doorstep_and_only_once() -> void:
	DeathWatch.expect_deaths(2)
	await _play()
	var doors := _doors()
	_game.player.put_at(doors[0].position)
	await _knock()
	for expected: Vector2 in [(doors[0] as Node2D).position, _game.checkpoint]:
		_game.player.kill()
		await _frames(2)
		while _game.phase != Game.Phase.PLAYING or Flow.busy():
			await _frames(1)
		assert_almost_eq(_game.player.position.x, expected.x, 2.0)
	assert_eq(_the_goose().health, Goose.MAX_HEALTH)


## --- the ruin ---------------------------------------------------------------------

func test_a_ruin_without_one_is_the_ruin_it_was_and_one_with_it_has_only_more() -> void:
	var plain := LevelGenerator.build(PLAIN_SEED, 170, 0.4, true)
	assert_false(String(plain["text"]).contains("goose"))
	assert_eq(String(plain["text"]).sha256_text(), PLAIN_TEXT, "byte for byte")
	var short := LevelGenerator.build(SEED, 170, 0.4)
	assert_eq(_marks(short["level"], "goose").size(), 0, "only Endless has them")


## The text of seed 1's ruin as it was built before there were geese.
const PLAIN_TEXT := "ecbceb2616a5686558c6c5d4b6b4e177aeda0f2fbed0349216d14f8b56ab12f3"


func test_the_room_is_never_on_the_way() -> void:
	var met := 0
	for i: int in range(1, 60):
		if not GooseRoom.rolls(LevelGenerator.sub_seed(i, 0)):
			continue
		var level: AsciiLevel = LevelGenerator.build(i, 170, 0.4, true)["level"]
		var doors := _marks(level, "plain_door")
		if doors.is_empty():
			continue
		met += 1
		assert_eq(doors.size(), 2)
		assert_eq(_marks(level, "goose").size(), 1)
		assert_eq(level.problems.size(), 0)
		doors.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.x < b.x)
		assert_true(bool(LevelReachability.verify(level)["ok"]), "seed %d without the room" % i)
		assert_true(GooseRoom.is_sound(level), "seed %d from the doorstep" % i)
		assert_false(bool(LevelReachability.verify_from(level, doors[1])["ok"]),
			"seed %d: nothing but the door leads out of the room" % i)
		var exit := _marks(level, "exit")[0]
		for relic: Vector2i in _marks(level, "relic"):
			assert_lt(relic.x, exit.x + 8, "nothing to collect in there")
		for cell: Vector2i in [doors[0], doors[1], _marks(level, "goose")[0]]:
			assert_true(level.is_solid(cell.x, cell.y + 1), "seed %d %s has a floor" % [i, cell])
	assert_between(met, 2, 14, "rare, and there")


func _marks(level: AsciiLevel, kind: String) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for mark: Dictionary in level.entities:
		if String(mark["kind"]) == kind:
			out.append(mark["cell"])
	return out


## --- the fight, whole ----------------------------------------------------------

## In the real room of a real ruin, through the door, with three hearts.
func test_somebody_who_watches_it_wins_and_somebody_who_does_not_loses() -> void:
	DeathWatch.expect_deaths(1)
	for lazy: bool in [false, true]:
		await _play(LevelGenerator.build(SEED, 170, 0.4, true)["level"])
		_game.player.put_at((_doors()[0] as Node2D).position)
		await _knock()
		var bot := GoosePlayer.new()
		bot.game = _game
		bot.goose = _the_goose()
		_hand.bits = PlayerInput.BIT_RIGHT
		while bot.goose.state == S.WAIT:
			await _frames(1)
		_game.player.input = bot
		var fell := [false]
		bot.goose.defeated.connect(func() -> void: fell[0] = true)
		bot.lazy = lazy
		var left := 60 * 90
		while left > 0 and not fell[0] and _game.player.is_alive():
			await _frames(1)
			left -= 1
		assert_eq(fell[0], not lazy, "lazy: %s" % lazy)
		gut.p("%.1f s, %d hearts left" % [90.0 - left / 60.0, _game.player.health])
		if not lazy:
			assert_true(Deeds.has(Deeds.GOOSE), "it is a hat now")
			assert_eq(_game.blood.kills, 0, "and nobody bled")
			await _frames(int(Goose.YIELD_TIME * 60.0) + 5)
			assert_null(_the_goose(), "it has left")
		_game.queue_free()
		await _frames(2)
