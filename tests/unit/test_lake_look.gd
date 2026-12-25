extends GutTest
## The Lake is the one world whose camera moves like a film's (scripts/worlds/lake/
## lake_look.gd), and the one that opens with a film (lake_reel.gd). What it must not do
## for that is hide a foe, lose him, or keep the game waiting.

const GAME := preload("res://scenes/game.tscn")
const STEP := 1.0 / 60.0
const WIDE := 320.0
## What somebody needs behind him to raise a sword where it can be seen.
const SWORD := 24.0
const ROOM := """; Room



 @         p          D
##########################
##########################
"""

var _look: LakeLook


func before_each() -> void:
	_look = LakeLook.new()


func after_each() -> void:
	GameTheme.reset()


func _run(seconds: float, x: float, foe: float = INF) -> void:
	for _i: int in roundi(seconds / STEP):
		_look.step(STEP, x, foe, WIDE)


func _enter() -> Game:
	GameTheme.use(&"lake")
	var data := AsciiLevel.new()
	data.parse(ROOM)
	var game := GAME.instantiate() as Game
	game.level_source = data
	add_child_autofree(game)
	return game


func _cells(from: int, to: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for x: int in range(from, to):
		cells.append(Vector2i(x, 5))
	return cells


func test_it_comes_near_to_a_fight_and_goes_back_after_it() -> void:
	_run(1.0, 0.0)
	assert_eq(_look.zoom, LakeLook.HOME)
	_run(3.0, 0.0, 40.0)
	assert_almost_eq(_look.zoom, LakeLook.NEAR, 0.01)
	assert_almost_eq(_look.aside, 20.0, 0.1, "on the middle of the two")
	_run(LakeLook.LINGER * 0.8, 0.0)
	assert_almost_eq(_look.zoom, LakeLook.NEAR, 0.01, "and stays a moment")
	_run(5.0, 0.0)
	assert_eq(_look.zoom, LakeLook.HOME)
	assert_almost_eq(_look.aside, 0.0, 0.1)


## A foe acts only while he is shown (CameraView), and a player reads only what is.
func test_whoever_he_fights_is_in_the_picture_on_every_screen() -> void:
	for wide: float in [180.0 * 4.0 / 3.0, 320.0, 400.0]:
		for apart: float in [10.0, -40.0, 77.0, -77.0]:
			_look = LakeLook.new()
			for _i: int in 240:
				_look.step(STEP, 0.0, apart, wide)
			var half := wide / _look.zoom * 0.5
			assert_lt(absf(apart - _look.aside) + SWORD, half, "the foe, %s on %s" % [apart, wide])
			assert_lt(absf(_look.aside) + SWORD, half, "and he, %s on %s" % [apart, wide])


func test_the_last_man_down_is_looked_at_and_one_of_several_is_not() -> void:
	_run(3.0, 0.0, 30.0)
	_look.killed(true)
	_run(0.6, 0.0, 30.0)
	assert_lt(_look.zoom, LakeLook.NEAR + 0.01)
	_look.killed(false)
	_run(0.6, 0.0)
	assert_gt(_look.zoom, LakeLook.NEAR + 0.05)


func test_it_goes_far_back_on_the_long_ice_and_on_no_puddle() -> void:
	_look.setup(_cells(10, 13) + _cells(100, 109) + _cells(115, 127))
	assert_eq(_look._sheets.size(), 2, "ice with a rock in it is one ice")
	_run(6.0, 11.5 * 16.0)
	assert_eq(_look.zoom, LakeLook.HOME, "three plates are not a lake")
	_run(6.0, 112.0 * 16.0)
	assert_eq(_look.zoom, LakeLook.FAR)
	assert_eq(_look.rise(18.0), LakeLook.ICE_RISE, "level with the water")
	_run(3.0, 112.0 * 16.0, 30.0)
	assert_almost_eq(_look.zoom, LakeLook.NEAR, 0.01, "a fight on the rock is a fight")
	_run(9.0, 200.0 * 16.0)
	assert_eq(_look.zoom, LakeLook.HOME)


func test_the_game_takes_the_camera_where_the_look_is() -> void:
	var game := _enter()
	await wait_physics_frames(3)
	game.player.position.x = 9.0 * 16.0
	await wait_physics_frames(60)
	var look := (game.world as LakeDesign).look
	assert_gt(look.zoom, LakeLook.HOME + 0.1, "somebody stands two steps off")
	assert_eq(game.camera.zoom, Vector2.ONE * look.zoom)
	assert_eq(game.camera.aside, look.aside)
	assert_lt((game.world as LakeDesign).place.front, 0.6, "no branch hangs over a fight")


func test_the_game_stands_still_behind_the_opening_and_any_press_ends_it() -> void:
	var game := _enter()
	await wait_physics_frames(3)
	var before := game.elapsed
	var opening := LakeReel.start(game, LakeReel.Film.OPENING, null)
	watch_signals(opening)
	await wait_physics_frames(20)
	assert_eq(game.elapsed, before, "his clock does not run")
	var press := InputEventKey.new()
	press.keycode = KEY_SPACE
	press.pressed = true
	opening._input(press)
	assert_eq(opening.stage, LakeReel.Stage.CLOSING)
	await wait_seconds(LakeReel.HURRY + 0.3)
	assert_signal_emitted(opening, "done")
	assert_gt(game.elapsed, before, "and then it does")
	assert_true(game.player.is_alive())


func test_an_opening_that_is_left_leaves_nothing_standing_still() -> void:
	var game := _enter()
	var opening := LakeReel.start(game, LakeReel.Film.OPENING, null)
	assert_eq(game.process_mode, Node.PROCESS_MODE_DISABLED)
	game.remove_child(opening)
	opening.free()
	assert_eq(game.process_mode, Node.PROCESS_MODE_INHERIT)


func test_a_film_that_never_plays_is_not_waited_for() -> void:
	var game := _enter()
	var opening := LakeReel.start(game, LakeReel.Film.OPENING, null)
	opening._process(LakeReel.LONGEST + 0.1)
	assert_eq(opening.stage, LakeReel.Stage.CLOSING)


func test_nobody_who_cannot_see_it_is_shown_it() -> void:
	assert_null(LakeReel.over(_enter(), LakeReel.Film.OPENING), "a run with no screen begins at once")


## The camera goes round him as he goes, and is square to the level when it matters.
func test_it_goes_round_him_and_back_before_anybody_is_there() -> void:
	var swing := LakeLook.SWINGS[-1]
	var x := (swing.x + swing.y) * 0.5 * 16.0
	assert_almost_eq(LakeLook.round_at(x), deg_to_rad(swing.z), 0.001)
	for i: int in 240:
		_look.swing(STEP, x, INF)
	assert_almost_eq(_look.turn, deg_to_rad(swing.z), 0.02, "and it stays, if he does")
	var seconds := 0.0
	while _look.turn != 0.0 and seconds < 5.0:
		_look.swing(STEP, x, 120.0)
		seconds += STEP
	# From LakeDesign.COMING off, at a run, to where a sword reaches.
	assert_lt(seconds, 1.7, "somebody is coming")
	assert_eq(LakeLook.round_at((swing.y + 1.0) * 16.0), 0.0)


func test_what_is_ahead_of_him_is_never_cut_off() -> void:
	var last := 0.0
	for swing: Vector3 in LakeLook.SWINGS:
		assert_gt(swing.z, 0.0, "from in front of him, the way ahead would be")
		assert_gt(swing.x, last)
		assert_gt(swing.y, swing.x)
		last = swing.y


func test_it_goes_round_the_last_man_down() -> void:
	_look.killed(false)
	for i: int in 40:
		_look.swing(STEP, 165.0 * 16.0, INF)
	assert_lt(_look.turn, deg_to_rad(-8.0))
	_look.killed(true)
	for i: int in 120:
		_look.swing(STEP, 165.0 * 16.0, 40.0)
	assert_eq(_look.turn, 0.0, "but not while there is another")


func test_words_do_not_turn() -> void:
	var game := _enter()
	await wait_physics_frames(3)
	var place := (game.world as LakeDesign).place
	assert_false(place._swing.visible, "it costs nothing while it stands square")
	place.turn = 0.3
	place._process(STEP)
	assert_true(place._swing.visible)
	assert_lt((place.get_node(^"Swing") as CanvasLayer).layer, 1)
	assert_gte((game.hud.get_parent() as CanvasLayer).layer, 1)


## A film that cuts into a run finds a finger down, and hides whatever comes.
func test_a_film_in_the_middle_lets_go_of_his_hands() -> void:
	var game := _enter()
	await wait_physics_frames(3)
	var controls := TouchControls.of(game)
	assert_not_null(controls)
	controls._held[0] = "move_right"
	Input.action_press("move_right")
	var reel := LakeReel.start(game, LakeReel.Film.ICE, null)
	assert_false(Input.is_action_pressed("move_right"), "nobody runs on behind the film")
	var press := InputEventKey.new()
	press.keycode = KEY_SPACE
	press.pressed = true
	reel._input(press)
	assert_eq(reel.stage, LakeReel.Stage.FILM, "that thumb was on its way before the cut")
	reel._process(LakeReel.GRACE + 0.1)
	reel._input(press)
	assert_eq(reel.stage, LakeReel.Stage.CLOSING)


func test_a_film_cuts_in_only_where_nobody_can_reach_him() -> void:
	GameTheme.use(&"lake")
	var game := GAME.instantiate() as Game
	game.level_source = AsciiLevel.from_file("res://levels/world_lake.txt")
	add_child_autofree(game)
	await wait_physics_frames(3)
	var lake := game.world as LakeDesign
	var foes: Array[Foe] = []
	for node: Node in get_tree().get_nodes_in_group(Foe.GROUP):
		if node is Foe and (node as Foe).level == game.level:
			foes.append(node as Foe)
	for _i: int in 180:
		if not Flow.busy():
			break
		await wait_physics_frames(1)
	assert_false(Flow.busy(), "the wipe he came in by is over")
	for shore: Vector2i in LakeDesign.BEFORE_THE_ICE:
		assert_true(game.level_source.is_solid(shore.y, 16))
		assert_false(game.level_source.is_solid(shore.y + 1, 16), "the ice begins behind it")
	var on_the_rock := _floor_of(game, LakeDesign.BEFORE_THE_ICE[1].y)
	await _put(game, on_the_rock)
	assert_does_not_have(lake._shown, LakeReel.Film.ICE, "somebody guards the rock")
	for foe: Foe in foes:
		if absf(foe.global_position.x - on_the_rock.x) < 100.0:
			foe.remove_from_group(Foe.GROUP)
	assert_eq(lake.film_due(), -1, "a fight is seen to its end")
	lake._quiet = LakeDesign.QUIET
	lake._shown.clear()
	assert_eq(lake.film_due(), LakeReel.Film.ICE)
	lake._show(LakeReel.Film.ICE)
	assert_eq(lake.film_due(), -1, "once")
	await _put(game, _floor_of(game, LakeDesign.AFTER_THE_ICE.x))
	lake._quiet = LakeDesign.QUIET
	lake._shown.clear()
	assert_eq(lake.film_due(), LakeReel.Film.SHOULDER, "two are waiting, and are not here yet")
	for foe: Foe in foes:
		foe.remove_from_group(Foe.GROUP)
	assert_eq(lake.film_due(), -1, "and with nobody waiting there is nothing to see")


func _put(game: Game, at: Vector2) -> void:
	game.player.put_at(at)
	game.player.velocity = Vector2.ZERO
	await wait_physics_frames(12)


func _floor_of(game: Game, column: int) -> Vector2:
	var row := 0
	while not game.level_source.is_solid(column, row):
		row += 1
	return Vector2((column + 0.5) * 16.0, row * 16.0)


func test_the_way_out_is_the_last_film() -> void:
	var game := _enter()
	await wait_physics_frames(3)
	var lake := game.world as LakeDesign
	assert_false(lake._shown.has(LakeReel.Film.GLASS))
	game.level_completed.emit(1.0, 0, 0)
	assert_true(lake._shown.has(LakeReel.Film.GLASS))


## Every sound is one the game has, and none is asked for after the mist has closed.
func test_what_a_film_says_can_be_heard() -> void:
	for which: int in LakeReel.FILMS:
		var film: Dictionary = LakeReel.FILMS[which]
		var ends := float(film["closes"]) + float(film["closing"])
		for at: float in film["heard"]:
			assert_lt(at, ends)
			assert_true(Voices.resolve(String(film["heard"][at][0])) != "",
				String(film["heard"][at][0]))


## A camera has weight: whatever the goal does, neither where it is nor how fast it goes jumps.
func test_it_starts_slowly_and_stops_slowly() -> void:
	var look := LakeLook.new()
	look.setup([] as Array[Vector2i])
	var before := look.zoom
	var speed := 0.0
	var most := 0.0
	var nearest := 0.0
	for i: int in 600:
		var foe := 40.0 if i > 60 and i < 240 else INF
		look.step(1.0 / 60.0, 100.0, foe, 320.0)
		var now := look.zoom - before
		most = maxf(most, absf(now - speed))
		speed = now
		before = look.zoom
		nearest = maxf(nearest, look.zoom)
	assert_gt(nearest, LakeLook.NEAR - 0.1, "it did go near")
	assert_almost_eq(look.zoom, LakeLook.HOME, 0.01, "and came back")
	assert_lt(most, 0.004, "the most its pace changed by in a frame")
