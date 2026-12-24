extends GutTest
## How somebody at the Lake walks (LakeGait): a foot that is on the ground stays where it was
## put. That is the whole difference between a man walking and a man skating, and nothing else
## in the game would notice if it were lost.

const GAME := preload("res://scenes/game.tscn")
## What tools/lake/studio/film.py makes of the rig's step: the body's legs are longer.
const LONGER := 1.12
const FLOOR := """; Floor




 @                                          D
############################################
############################################
"""


func after_each() -> void:
	GameTheme.reset()


func _enter() -> Game:
	GameTheme.use(&"lake")
	var game := GAME.instantiate() as Game
	var data := AsciiLevel.new()
	data.parse(FLOOR)
	game.level_source = data
	add_child_autofree(game)
	return game


func test_a_foot_on_the_ground_stays_where_it_was_put() -> void:
	for kind: LakeGait.Kind in LakeGait.Kind.values():
		var put := INF
		var most := 0.0
		for i: int in 200:
			var at := i / 200.0
			if at >= LakeGait.STANDS[kind]:
				break
			var there := at * LakeGait.STRIDE[kind] + LakeGait.foot(kind, at).x * LONGER
			if put == INF:
				put = there
			most = maxf(most, absf(there - put))
			assert_eq(LakeGait.foot(kind, at).y, 0.0)
		assert_lt(most, 0.5, "%s: units it slid" % LakeGait.Kind.find_key(kind))


func test_a_walker_always_has_a_foot_down_and_a_runner_does_not() -> void:
	for kind: LakeGait.Kind in LakeGait.Kind.values():
		var in_the_air := 0
		for i: int in 100:
			var here := LakeGait.foot(kind, i / 100.0).y
			var other := LakeGait.foot(kind, fposmod(i / 100.0 + 0.5, 1.0)).y
			in_the_air += int(here < 0.0 and other < 0.0)
		if kind == LakeGait.Kind.RUN:
			assert_between(in_the_air, 20, 45)
		else:
			assert_eq(in_the_air, 0, LakeGait.Kind.find_key(kind))


func test_a_step_ends_where_the_next_begins() -> void:
	for kind: LakeGait.Kind in LakeGait.Kind.values():
		for i: int in 100:
			var now := LakeGait.foot(kind, i / 100.0)
			var next := LakeGait.foot(kind, fposmod((i + 1) / 100.0, 1.0))
			assert_lt(now.distance_to(next), 0.9, "%s at %d" % [LakeGait.Kind.find_key(kind), i])


func test_a_step_is_the_same_whichever_way_he_goes() -> void:
	assert_almost_eq(LakeGait.phase(LakeGait.Kind.RUN, 7.0, 1.0),
		LakeGait.phase(LakeGait.Kind.RUN, -7.0, -1.0), 0.0001)


## In the game, on the pictures themselves: over a second of running every part of the step is
## shown, and the picture changes as often as there are pictures for it.
func test_he_runs_through_all_of_his_step() -> void:
	var game := _enter()
	await wait_physics_frames(10)
	var player := game.player
	var art := player.get_node(^"PlayerArt") as PlayerArt
	var costume := art.costume as LakePrince
	player.set_physics_process(false)
	player.state = Player.State.RUN
	player.state_time = 1.0
	player.velocity = Vector2(Tuning.RUN_SPEED, 0.0)
	var shown := {}
	for i: int in 30:
		player.position.x += LakeGait.STRIDE[LakeGait.Kind.RUN] / 30.0
		await wait_process_frames(1)
		if costume.film.clips[costume.index] == "run":
			shown[costume.index] = true
	assert_gt(shown.size(), 14, "pictures of one step")


func test_sparks_are_threads_here_and_squares_elsewhere() -> void:
	var game := _enter()
	await wait_physics_frames(3)
	var art := game.player.get_node(^"PlayerArt") as PlayerArt
	var on := Node2D.new()
	add_child_autofree(on)
	var said: Array[bool] = []
	on.draw.connect(func() -> void:
		for costume: Costume in [art.costume, StickCostume.new()]:
			said.append(costume.draw_grain(on, Vector2.ZERO, Vector2.RIGHT * 50.0, 1.0, 0.2,
				PlayerFx.Kind.SPARK)))
	on.queue_redraw()
	await wait_process_frames(3)
	assert_eq(said.slice(0, 2), [true, false] as Array[bool])
