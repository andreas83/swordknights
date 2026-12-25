extends GutTest
## Snow that comes down (scripts/worlds/china/snow_load.gd, docs/journey.md, "What China
## settled").
##
## Held here: it shivers for as long as a blade is raised before it falls, waits longer for
## who asks for longer warnings, and stays up over somebody who lives here; who stays under
## it loses a heart and who steps back does not; a guard under it is wounded and a monk is
## off his stand; and what has come down is a step, for good, until he falls.

const GAME := preload("res://scenes/game.tscn")
const LEVEL := "res://levels/world_china_6.txt"
const TILE := 16.0
const YARD := """;! sheet snow
;! mark N snow
;! mark M monk
; Yard
          NNN
         =====



 @         X
##############################
"""


class Hand extends PlayerInput:
	var bits := 0

	func poll() -> void:
		apply_bits(bits)


func after_each() -> void:
	Assist.reset()
	GameTheme.reset()


func _play(who: String = " ") -> Game:
	GameTheme.use(&"china")
	var game := GAME.instantiate() as Game
	game.level_source = AsciiLevel.new()
	game.level_source.parse(YARD.replace("X", who))
	add_child_autofree(game)
	game.player.input = Hand.new()
	await wait_physics_frames(10)
	return game


func _snow(game: Game) -> SnowLoad:
	for node: Node in game.entities().get_children():
		if node is SnowLoad and not node.is_queued_for_deletion():
			return node as SnowLoad
	return null


func _stand(game: Game, column: float) -> void:
	game.player.position = Vector2(column * TILE, 6.0 * TILE - 1.0)
	game.player.velocity = Vector2.ZERO


## Frames it shivers, from the first he is under it.
func _told(game: Game) -> int:
	_stand(game, 11.5)
	var frames := 0
	for _i: int in 200:
		await get_tree().physics_frame
		if _snow(game).lies == SnowLoad.Lies.TOLD:
			frames += 1
		elif _snow(game).lies == SnowLoad.Lies.FALLS:
			break
	return frames


func test_it_shivers_for_as_long_as_a_raise() -> void:
	var game := await _play()
	await wait_physics_frames(40)
	assert_eq(_snow(game).lies, SnowLoad.Lies.UP, "nobody is under it")
	assert_almost_eq(await _told(game), 27, 1)


func test_it_waits_longer_for_who_asks() -> void:
	Assist.load_saved(UserData.at("user://test_china_snow_assist.cfg"))
	Assist.set_longer_warnings(true)
	var game := await _play()
	assert_gt(await _told(game), 30)


func test_who_stays_is_hit_and_who_steps_back_is_not() -> void:
	var lost: Array[int] = []
	for back: bool in [false, true]:
		var game := await _play()
		var whole := game.player.health
		_stand(game, 11.5)
		await wait_physics_frames(6)
		if back:
			_stand(game, 7.0)
		await wait_physics_frames(70)
		assert_eq(_snow(game).lies, SnowLoad.Lies.DOWN)
		lost.append(whole - game.player.health)
	assert_eq(lost, [1, 0] as Array[int])


func test_it_wounds_a_guard_and_takes_a_monk_off_his_stand() -> void:
	for who: String in ["p", "M"]:
		var game := await _play(who)
		var foe := get_tree().get_first_node_in_group(Foe.GROUP) as Patrol
		await wait_physics_frames(30)
		assert_eq(_snow(game).lies, SnowLoad.Lies.UP, "it holds over whoever lives here")
		foe.position.x = 11.5 * TILE
		var hearts := foe.health
		_stand(game, 10.4)
		await wait_physics_frames(3)
		_stand(game, 3.0)
		for _i: int in 60:
			if _snow(game).lies == SnowLoad.Lies.DOWN:
				break
			foe.position.x = 11.5 * TILE
			await get_tree().physics_frame
		assert_lt(foe.health, hearts, who)
		if foe is Monk:
			assert_true((foe as Monk).is_open(), "and a cut goes in")
		game.queue_free()
		await wait_physics_frames(2)


func test_what_came_down_is_a_step_until_he_falls() -> void:
	var game := await _play()
	var heap := Vector2(11.5, 5.5) * TILE
	assert_eq(game.level.kind_at_world(heap), Tiles.Kind.EMPTY)
	_stand(game, 11.5)
	await wait_physics_frames(3)
	_stand(game, 7.0)
	await wait_physics_frames(80)
	assert_eq(game.level.kind_at_world(heap), Tiles.Kind.PLATFORM)
	assert_eq(game.level.kind_at_world(Vector2(11.5, 1.5) * TILE), Tiles.Kind.PLATFORM,
		"and the bough is still a bough")
	game.player.position = Vector2(11.5 * TILE, 4.5 * TILE)
	await wait_physics_frames(30)
	assert_almost_eq(game.player.position.y, 5.0 * TILE, 1.5)
	game._respawn()
	await wait_physics_frames(4)
	assert_eq(_snow(game).lies, SnowLoad.Lies.UP)
	assert_eq(game.level.kind_at_world(heap), Tiles.Kind.EMPTY)


## Each wall's own load (levels/world_china_6.txt): the first wall, both storeys of the second,
## the rock in the ravine, and the last. With any one of them gone nobody gets by.
func test_every_wall_needs_what_lies_over_its_foot() -> void:
	var needed: Array[int] = []
	var loads: Array[Vector2i] = []
	for mark: Dictionary in AsciiLevel.from_file(LEVEL).entities:
		if String(mark["kind"]) == "snow":
			loads.append(mark["cell"])
	assert_lte(loads.size(), ReachModel.MAX_CHANNELS, "the proof has a wire for each")
	for gone: Vector2i in loads:
		var data := AsciiLevel.from_file(LEVEL)
		data.entities.assign(data.entities.filter(func(mark: Dictionary) -> bool:
			return String(mark["kind"]) != "snow" or mark["cell"] != gone))
		if not bool(LevelReachability.verify(data)["ok"]):
			needed.append(gone.x)
	assert_eq(needed.size(), 5, "at %s" % [needed])


## Presentation: he leaves prints on the ground, so many and no more, and none in the air; and
## a kill frightens whatever sits there.
func test_the_snow_keeps_his_prints_for_a_while() -> void:
	var game := await _play()
	var out := ((game.world as ChinaDesign).scroll as SnowSheet)._out_there
	var before := out.prints()
	for i: int in 60:
		out.sheet.design.game.player.position.x = (2.0 + (i % 2) * 2.0) * TILE
		out.step(0.01, Rect2(0.0, 0.0, 320.0, 180.0))
	assert_gt(out.prints(), before)
	assert_lte(out.prints(), SnowLife.PRINTS)
	out.step(SnowLife.FILLS_IN + 1.0, Rect2(0.0, 0.0, 320.0, 180.0))
	assert_lte(out.prints(), 1, "it has snowed since")
	out._hares.append({"at": game.player.position + Vector2(100.0, 0.0), "gone": 0.0, "way": 1.0})
	(game.world as ChinaDesign).scroll.startle(game.player.position)
	assert_gt(float(out._hares[-1]["gone"]), 0.0)
