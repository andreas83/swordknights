extends GutTest
## The Lake is the one world whose camera moves like a film's (scripts/worlds/lake/
## lake_look.gd), and the one that opens with a film (lake_opening.gd). What it must not do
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
	var opening := LakeOpening.start(game, null)
	watch_signals(opening)
	await wait_physics_frames(20)
	assert_eq(game.elapsed, before, "his clock does not run")
	var press := InputEventKey.new()
	press.keycode = KEY_SPACE
	press.pressed = true
	opening._input(press)
	assert_eq(opening.stage, LakeOpening.Stage.CLOSING)
	await wait_seconds(LakeOpening.HURRY + 0.3)
	assert_signal_emitted(opening, "done")
	assert_gt(game.elapsed, before, "and then it does")
	assert_true(game.player.is_alive())


func test_an_opening_that_is_left_leaves_nothing_standing_still() -> void:
	var game := _enter()
	var opening := LakeOpening.start(game, null)
	assert_eq(game.process_mode, Node.PROCESS_MODE_DISABLED)
	game.remove_child(opening)
	opening.free()
	assert_eq(game.process_mode, Node.PROCESS_MODE_INHERIT)


func test_a_film_that_never_plays_is_not_waited_for() -> void:
	var game := _enter()
	var opening := LakeOpening.start(game, null)
	opening._process(LakeOpening.LONGEST + 0.1)
	assert_eq(opening.stage, LakeOpening.Stage.CLOSING)


func test_nobody_who_cannot_see_it_is_shown_it() -> void:
	assert_null(LakeOpening.over(_enter()), "a run with no screen begins at once")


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
