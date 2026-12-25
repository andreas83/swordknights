extends GutTest
## The rain (scripts/worlds/china/rain.gd, washed_floor.gd, washed_wall.gd, blot.gd,
## docs/journey.md, "What China settled").
##
## Held here: it rains on a beat, and says so for a second first; a wet line holds while it
## is dry and drops him when it rains, a wet wall the other way round, and it never closes
## on anybody; the dry time is long enough for the longest line of the level with time to
## spare, and every line has dry ground at both ends; the one who runs is out of reach
## while he lies there, comes after him, stays on his roof, and gets up in a guard's
## twenty-seven frames with a blow that a step away answers.

const GAME := preload("res://scenes/game.tscn")
const LEVEL := "res://levels/world_china_5.txt"
const TILE := 16.0
const ROOF := """;! sheet rain
;! mark R rain channel=w dry=1.0 wet=2.0
;! mark N washed channel=w
;! mark M washed_wall channel=w
;! mark X blot
; Roof
   R

                M
                M
                M
                M
                M
 @              M
#####NNNNNN###############
#####      ###############
"""


class Hand extends PlayerInput:
	var bits := 0

	func poll() -> void:
		apply_bits(bits)


var _hand: Hand


func after_each() -> void:
	Assist.reset()
	GameTheme.reset()


func _play(text: String) -> Game:
	GameTheme.use(&"china")
	var game := GAME.instantiate() as Game
	game.level_source = AsciiLevel.new()
	game.level_source.parse(text)
	add_child_autofree(game)
	_hand = Hand.new()
	game.player.input = _hand
	await wait_physics_frames(10)
	return game


func _until(rain: Rain, air: Rain.Air) -> void:
	for _i: int in 600:
		if rain.air == air:
			return
		await get_tree().physics_frame
	fail_test("it never came to that")


func _stand(game: Game, column: float) -> void:
	game.player.position = Vector2(column * TILE, 8.0 * TILE - 1.0)
	game.player.velocity = Vector2.ZERO


func _blot() -> Blot:
	for node: Node in get_tree().get_nodes_in_group(Foe.GROUP):
		if node is Blot and not node.is_queued_for_deletion():
			return node as Blot
	return null


func test_it_says_so_for_a_second() -> void:
	var game := await _play(ROOF)
	var rain := Rain.over(game.level)
	var frames := {Rain.Air.DRY: 0, Rain.Air.TOLD: 0, Rain.Air.WET: 0}
	await _until(rain, Rain.Air.WET)
	await _until(rain, Rain.Air.DRY)
	for _i: int in 240:
		frames[rain.air] += 1
		await get_tree().physics_frame
	assert_eq(frames[Rain.Air.TOLD], 60)
	assert_eq(frames[Rain.Air.DRY], 60)
	assert_eq(frames[Rain.Air.WET], 120)
	Assist.load_saved(UserData.at("user://test_china_rain_assist.cfg"))
	Assist.set_longer_warnings(true)
	assert_gt(rain.told_frames(), 60, "and longer for who asks for it")


func test_a_wet_line_holds_until_it_rains() -> void:
	var game := await _play(ROOF)
	var rain := Rain.over(game.level)
	_stand(game, 8.0)
	await _until(rain, Rain.Air.TOLD)
	await wait_physics_frames(55)
	assert_true(game.player.is_grounded(), "the first drops take nothing away")
	await wait_physics_frames(24)
	assert_gt(game.player.position.y, 8.0 * TILE + 2.0, "the rain does")
	_stand(game, 2.0)
	await _until(rain, Rain.Air.DRY)
	await wait_physics_frames(4)
	_stand(game, 8.0)
	await wait_physics_frames(20)
	assert_true(game.player.is_grounded(), "and it comes back")


func test_a_wet_wall_is_a_way_while_it_rains_and_closes_on_nobody() -> void:
	var game := await _play(ROOF)
	var rain := Rain.over(game.level)
	var wall := Vector2(16.5, 7.5) * TILE
	_stand(game, 14.5)
	_hand.bits = PlayerInput.BIT_RIGHT
	await wait_physics_frames(30)
	assert_lt(game.player.position.x, 16.0 * TILE, "in the way")
	await _until(rain, Rain.Air.WET)
	await wait_physics_frames(18)
	assert_eq(game.level.kind_at_world(wall), Tiles.Kind.EMPTY)
	_hand.bits = 0
	_stand(game, 16.5)
	await _until(rain, Rain.Air.DRY)
	await wait_physics_frames(40)
	assert_eq(game.level.kind_at_world(wall), Tiles.Kind.EMPTY, "it waits for him")
	_stand(game, 19.0)
	await wait_physics_frames(3)
	assert_eq(game.level.kind_at_world(wall), Tiles.Kind.SOLID)


## Walked over at a run, from standing still, with half as much again to spare: and nobody is
## ever on wet ink for longer than one line of it.
func test_there_is_time_to_cross_the_longest_line() -> void:
	var data := AsciiLevel.from_file(LEVEL)
	var dry := 0.0
	var longest := 0
	var lines := 0
	for post: Dictionary in data.entities:
		if String(post["kind"]) == "rain":
			dry = float(post["params"]["dry"]) + Rain.TOLD_TIME
		if String(post["kind"]) != "washed":
			continue
		lines += 1
		var cells := Mechanism.mark_cells(post)
		longest = maxi(longest, cells.size())
		if cells.size() > 4:
			for side: Vector2i in [cells[0] + Vector2i.LEFT, cells[-1] + Vector2i.RIGHT]:
				assert_true(data.is_solid(side.x, side.y) or data.is_solid(side.x, side.y + 2),
					"%s has dry ground beside it" % side)
	assert_gt(lines, 8)
	assert_gt(dry, longest * TILE / Tuning.RUN_SPEED * 1.5 + 0.3, "%d cells" % longest)


func test_nobody_reaches_him_while_he_lies_there() -> void:
	var game := await _play(ROOF.replace(" @              M", " @          X   M"))
	var rain := Rain.over(game.level)
	var blot := _blot()
	_stand(game, 23.0)
	await _until(rain, Rain.Air.WET)
	await wait_physics_frames(30)
	assert_eq(blot.form, Blot.Form.LIES)
	assert_eq(blot.take_blow(Foe.Blow.SWORD, 0.0), Foe.Outcome.NONE)
	assert_false(blot.is_dangerous())
	assert_eq(blot.bounds().size, Vector2.ZERO, "nor steps on him")


func test_he_comes_after_him_and_gets_up_as_a_raise() -> void:
	var game := await _play(ROOF.replace(" @              M", " @             XM"))
	var rain := Rain.over(game.level)
	var blot := _blot()
	await _until(rain, Rain.Air.WET)
	var from := blot.position.x
	_stand(game, 15.4)
	await _until(rain, Rain.Air.DRY)
	assert_gt(blot.position.x, from + 20.0, "he has crept to him")
	assert_lt(blot.position.x, game.player.position.x, "and not past him")
	var told := 0
	while blot.form != Blot.Form.RISES:
		await get_tree().physics_frame
	while blot.form == Blot.Form.RISES:
		assert_false(blot.is_dangerous())
		told += 1
		await get_tree().physics_frame
	assert_almost_eq(told, 27, 1)
	assert_eq(blot.state, Patrol.State.STRIKE)
	assert_true(blot.is_dangerous())
	assert_eq(blot.facing, 1)


func test_who_stays_is_cut_and_who_steps_away_is_not() -> void:
	var lost: Array[int] = []
	for steps: bool in [false, true]:
		var game := await _play(ROOF.replace(" @              M", " @          X   M"))
		var rain := Rain.over(game.level)
		var whole := game.player.health
		await _until(rain, Rain.Air.WET)
		_stand(game, 14.6)
		await _until(rain, Rain.Air.DRY)
		_stand(game, 14.6)
		_blot().position.x = game.player.position.x - 14.0
		if steps:
			_stand(game, 19.0)
		await wait_physics_frames(45)
		lost.append(whole - game.player.health)
		game.queue_free()
		await wait_physics_frames(2)
	assert_eq(lost, [1, 0] as Array[int])


func test_he_stays_on_his_roof() -> void:
	var game := await _play(ROOF.replace("#####NNNNNN####", "#####      ####")
		.replace(" @              M", " @          X   M"))
	var rain := Rain.over(game.level)
	await _until(rain, Rain.Air.WET)
	game.player.position = Vector2(4.5 * TILE, 8.0 * TILE - 1.0)
	await wait_physics_frames(110)
	assert_gt(_blot().position.x, 11.0 * TILE - 1.0)
	assert_almost_eq(_blot().position.y, 8.0 * TILE, 1.5)


func test_a_guard_knows_better_than_to_stand_on_it() -> void:
	var game := await _play(ROOF.replace(" @              M", " @          p   M")
		.replace("dry=1.0", "dry=9.0"))
	var guard := get_tree().get_first_node_in_group(Foe.GROUP) as Patrol
	var least := 999.0
	for _i: int in 260:
		await get_tree().physics_frame
		least = minf(least, guard.position.x)
	assert_eq(Rain.over(game.level).air, Rain.Air.DRY)
	assert_between(least, 11.0 * TILE, 12.5 * TILE, "he turns where the tile ends")


## Each of them by itself: with that one in stone and the others running, nobody gets by.
func test_every_wet_wall_is_in_the_way() -> void:
	var whole := FileAccess.get_file_as_string(LEVEL)
	var columns := {}
	for mark: Dictionary in AsciiLevel.from_file(LEVEL).entities:
		if String(mark["kind"]) == "washed_wall":
			columns[(mark["cell"] as Vector2i).x] = true
	assert_gt(columns.size(), 6)
	for column: int in columns:
		var lines := whole.split("\n")
		for i: int in lines.size():
			if not lines[i].begins_with(";") and column < lines[i].length() \
					and lines[i][column] == "M":
				lines[i] = lines[i].substr(0, column) + "#" + lines[i].substr(column + 1)
		var data := AsciiLevel.new()
		data.parse("\n".join(lines))
		assert_eq(Array(data.problems), [])
		assert_false(bool(LevelReachability.verify(data)["ok"]), "the one at %d" % column)


## The line with a beam under it (beat 2): whoever comes down with the ink has a way back.
func test_who_falls_through_the_second_line_gets_up_again() -> void:
	var data := AsciiLevel.from_file(LEVEL)
	var beams := 0
	for mark: Dictionary in data.entities:
		var ring: Vector2i = mark["cell"]
		if String(mark["kind"]) != "relic" or data.kind_at(ring.x, ring.y + 1) \
				!= Tiles.Kind.PLATFORM or data.is_solid(ring.x, ring.y - 6):
			continue
		var over := false
		for line: Dictionary in data.entities:
			over = over or (String(line["kind"]) == "washed"
				and Mechanism.mark_cells(line).has(ring + Vector2i(0, -2)))
		if over:
			beams += 1
			assert_true(bool(LevelReachability.verify_from(data, ring)["ok"]))
	assert_eq(beams, 1)


## Presentation: there is dying on the roof, and a light under it goes out; and a cat does not
## wait for him.
func test_the_house_takes_notice() -> void:
	GameTheme.use(&"china")
	var game := GAME.instantiate() as Game
	game.level_path = LEVEL
	add_child_autofree(game)
	await wait_physics_frames(5)
	var below := ((game.world as ChinaDesign).scroll as RainSheet)._life_up_here
	var lit := func() -> int:
		return below.windows.filter(func(window: Dictionary) -> bool:
			return float(window["dark"]) <= 0.0).size()
	var were: int = lit.call()
	(game.world as ChinaDesign).scroll.startle(game.player.position)
	assert_eq(lit.call(), were - 1)
	var cat: Dictionary = below._cats[-1]
	assert_eq(cat["gone"], 0.0)
	game.player.position = (cat["at"] as Vector2) - Vector2(30.0, 1.0)
	await wait_process_frames(3)
	assert_gt(float(cat["gone"]), 0.0)
	assert_eq(cat["way"], 1.0, "away from him")
