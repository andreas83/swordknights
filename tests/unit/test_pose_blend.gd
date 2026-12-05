extends GutTest
## The figure eases between poses on a state change instead of snapping
## (scripts/player/pose_blend.gd, used by PlayerArt).
##
## The blend is visual only, so it is checked on what is drawn: the pose the art
## keeps as the one it drew last frame. A blend that never starts looks like a
## snap, and one that never ends leaves the figure short of its state, so both
## ends are asserted, and so is the exception -- a hit must still snap, because
## it has to read on the frame it lands.

const PLAYER_SCENE := preload("res://scenes/player.tscn")


func _player_in_tree() -> Player:
	var player := PLAYER_SCENE.instantiate() as Player
	add_child_autofree(player)
	player.set_physics_process(false)
	player.position = Vector2(160.0, 120.0)
	return player


func test_eased_is_the_source_at_zero_and_the_target_at_one() -> void:
	var from := {"lean": 0.5, "stride": -2.0, "blade": INF, "name": "a"}
	var to := {"lean": 3.1, "stride": 2.0, "blade": 2.4, "name": "b"}
	var start := PoseBlend.eased(from, to, 0.0)
	var end := PoseBlend.eased(from, to, 1.0)
	assert_almost_eq(float(start["lean"]), 0.5, 0.0001, "lean starts at the source")
	assert_almost_eq(float(end["lean"]), 3.1, 0.0001, "lean ends at the target")
	assert_almost_eq(float(start["stride"]), -2.0, 0.0001, "stride starts at the source")
	assert_almost_eq(float(end["stride"]), 2.0, 0.0001, "stride ends at the target")
	assert_eq(end["name"], "b", "a non-number takes the target")


func test_eased_takes_the_target_for_a_hidden_blade() -> void:
	# INF hides the sword: it cannot be lerped, and a blade that grows out of
	# nothing would look like a sword drawn in. It takes the target outright.
	var mid := PoseBlend.eased({"blade": INF}, {"blade": 2.4}, 0.5)
	assert_eq(mid["blade"], 2.4, "a hidden blade is not interpolated")


func test_a_state_change_eases_from_the_last_drawn_pose() -> void:
	var player := _player_in_tree()
	var art := player.get_node(^"PlayerArt") as PlayerArt
	player.state = Player.State.IDLE
	await wait_process_frames(3)
	var idle_drawn: Dictionary = art._blend.drawn.duplicate()
	assert_false(idle_drawn.is_empty(), "the idle pose was drawn")

	player.state = Player.State.RUN
	await wait_process_frames(1)
	assert_lt(art._blend.elapsed, PoseBlend.TIME, "a run that just began is still blending")
	assert_eq(art._blend.source, idle_drawn, "the blend starts from the idle pose on screen")
	var target: Dictionary = art._posture()
	var mid := float(art._blend.drawn["lean"])
	var lo := minf(float(idle_drawn["lean"]), float(target["lean"]))
	var hi := maxf(float(idle_drawn["lean"]), float(target["lean"]))
	assert_gt(mid, lo - 0.0001, "the first blended frame is not behind the idle pose")
	assert_lt(mid, hi + 0.0001, "the first blended frame is not past the run pose")
	assert_ne(mid, float(target["lean"]), "the first blended frame is not yet the run pose")


func test_the_blend_finishes_on_the_target() -> void:
	var player := _player_in_tree()
	var art := player.get_node(^"PlayerArt") as PlayerArt
	player.state = Player.State.IDLE
	await wait_process_frames(3)
	player.state = Player.State.RUN
	# Long enough for TIME to pass whatever the frame rate.
	await wait_seconds(PoseBlend.TIME + 0.05, "let the blend run out")
	assert_eq(art._blend.elapsed, PoseBlend.TIME, "the blend has finished")
	assert_almost_eq(float(art._blend.drawn["lean"]), 3.1, 0.0001,
		"a finished blend draws the run's own lean")


func test_a_hit_snaps_rather_than_blends() -> void:
	var player := _player_in_tree()
	var art := player.get_node(^"PlayerArt") as PlayerArt
	player.state = Player.State.RUN
	await wait_process_frames(3)
	player.state = Player.State.HURT
	await wait_process_frames(1)
	assert_eq(art._blend.elapsed, PoseBlend.TIME, "hurt does not blend in")
	assert_eq(art._blend.source, {}, "hurt keeps no blend source")
