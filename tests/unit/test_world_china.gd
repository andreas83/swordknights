extends GutTest
## China, 2014 (scripts/worlds/china/, docs/journey.md): what this world does that no
## other does.
##
## Held here: the wind is seen for a second before it is felt, pushes nobody in still air,
## nobody outside its columns and nobody who holds down, leaves no speed behind, and is
## still for longer than the longest bridge under it takes to run; the monk turns every
## blade from the front and throws whoever held it, without a heart, and is beaten by a
## kick and a cut, from above and from behind; his opening shuts again after a wound; there
## is no display, and a lost heart is on the prince; a bridge drops behind him in pieces
## the proof can jump.

const GAME := preload("res://scenes/game.tscn")
const LEVEL := "res://levels/world_china.txt"
const TILE := 16.0
const ROOM := """;! mark W gust way=left still=1.0
;! mark M monk
; Room
       WWWWWWWWWWWWWWWW


 @             M              D
################################
"""


class Hand extends PlayerInput:
	var bits := 0

	func poll() -> void:
		apply_bits(bits)


var _hand: Hand


func after_each() -> void:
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


func _empty() -> String:
	return ROOM.replace("M         ", "          ")


func _gust(game: Game) -> Gust:
	return (game.world as ChinaDesign).gusts[0]


func _monk(game: Game) -> Monk:
	for node: Node in get_tree().get_nodes_in_group(Foe.GROUP):
		if node is Monk and (node as Monk).level == game.level:
			return node as Monk
	return null


## How far he is carried while the wind is in `air`, from column `column`.
func _carried(game: Game, air: Gust.Air, column: float, bits: int = 0) -> float:
	var gust := _gust(game)
	_hand.bits = bits
	game.player.position = Vector2(column * TILE, 4.0 * TILE)
	game.player.velocity = Vector2.ZERO
	await wait_physics_frames(6)
	gust._turn(air)
	gust._clock = 0.1
	var from := game.player.position.x
	await wait_physics_frames(30)
	assert_eq(gust.air, air, "the wind did not change under the test")
	return game.player.position.x - from


## --- the wind ------------------------------------------------------------------

func test_the_wind_carries_him_only_while_it_blows() -> void:
	var game := await _play(_empty())
	assert_eq(await _carried(game, Gust.Air.STILL, 14.0), 0.0, "still air is still")
	assert_eq(await _carried(game, Gust.Air.TELL, 14.0), 0.0, "a warning is only a warning")
	var blown := await _carried(game, Gust.Air.BLOW, 14.0)
	assert_lt(blown, -5.0, "and then it blows, to the left")
	assert_almost_eq(game.player.velocity.x, 0.0, 0.01, "and leaves no speed in him")


func test_the_wind_has_edges_and_down_holds() -> void:
	var game := await _play(_empty())
	assert_eq(await _carried(game, Gust.Air.BLOW, 27.0), 0.0, "not outside its columns")
	assert_eq(await _carried(game, Gust.Air.BLOW, 14.0, PlayerInput.BIT_DOWN), 0.0,
		"and not a man who holds on")


func test_the_wind_is_seen_before_it_is_felt() -> void:
	var game := await _play(_empty())
	var gust := _gust(game)
	gust._turn(Gust.Air.TELL)
	await wait_physics_frames(40)
	assert_gt(gust.strength(), 0.1)
	game.player.position.x = 14.0 * TILE
	await wait_process_frames(20)
	assert_lt((game.world as ChinaDesign).scroll.lean, -0.05, "the grass lies down first")
	assert_gte(Gust.TELL_TIME, Patrol.WINDUP_TIME * 2.0)


## The promise that lets the proof ignore it.
func test_the_calm_is_longer_than_any_bridge_under_a_wind() -> void:
	var data := AsciiLevel.from_file(LEVEL)
	var crossed := 0
	var lessons := 0
	for mark: Dictionary in data.entities:
		if String(mark["kind"]) != "gust":
			continue
		var cells := Mechanism.mark_cells(mark)
		var first := cells[0].x
		var last := cells[-1].x
		var still := float((mark["params"] as Dictionary).get("still", Gust.STILL_TIME))
		var longest := 0
		var run := 0
		for x: int in range(first, last + 1):
			var floor_here := false
			for y: int in data.rows:
				floor_here = floor_here or data.is_solid(x, y)
			run = 0 if floor_here else run + 1
			longest = maxi(longest, run)
		var needed := longest * TILE / Tuning.RUN_SPEED
		assert_gt(still + Gust.TELL_TIME, needed * 1.3, "wind over column %d: %.1f s to cross"
			% [first, needed])
		crossed += int(longest > 0)
		lessons += int(longest == 0 and crossed == 0)
	assert_gt(crossed, 3, "there is something to cross under it")
	assert_eq(lessons, 1, "but the first of them blows over solid ground")


## --- the monk -------------------------------------------------------------------

func test_a_blade_at_his_front_throws_whoever_holds_it() -> void:
	var game := await _play(ROOM)
	var monk := _monk(game)
	var health := game.player.health
	game.player.position = Vector2(monk.position.x - 17.0, monk.position.y)
	await wait_physics_frames(4)
	var from := game.player.position.x
	_hand.bits = PlayerInput.BIT_ATTACK
	await wait_physics_frames(2)
	_hand.bits = 0
	await wait_physics_frames(50)
	assert_eq(monk.health, Monk.HEARTS, "nothing came of it")
	assert_eq(monk.turned_aside, 1)
	assert_lt(game.player.position.x, from - TILE, "but he is on his back over there")
	assert_eq(game.player.health, health, "with all his hearts")


func test_he_is_beaten_with_the_feet_from_above_and_from_behind() -> void:
	var game := await _play(ROOM)
	var monk := _monk(game)
	var front := monk.position.x + 10.0 * monk.facing
	var back := monk.position.x - 10.0 * monk.facing
	assert_eq(monk.take_blow(Foe.Blow.SWORD, front), Foe.Outcome.BLOCKED)
	assert_eq(monk.take_blow(Foe.Blow.THROWN, front), Foe.Outcome.BLOCKED)
	assert_eq(monk.take_blow(Foe.Blow.KICK, front), Foe.Outcome.STAGGERED, "off his stand")
	assert_true(monk.is_open())
	assert_eq(monk.take_blow(Foe.Blow.SWORD, front), Foe.Outcome.WOUNDED)
	assert_eq(monk.take_blow(Foe.Blow.SWORD, front), Foe.Outcome.BLOCKED,
		"one wound for one kick")
	assert_eq(monk.take_blow(Foe.Blow.SWORD, back), Foe.Outcome.KILLED, "his back is a back")


func test_he_never_costs_a_heart_and_never_walks() -> void:
	var game := await _play(ROOM)
	var monk := _monk(game)
	var stand := monk.position.x
	game.player.position = Vector2(stand - 24.0, monk.position.y)
	for _frame: int in 120:
		await get_tree().physics_frame
		for danger: FoeDanger in monk.dangers():
			assert_eq(danger.damage, 0)
			if danger.damage != 0:
				return
	assert_almost_eq(monk.position.x, stand, 0.5)
	game.player.position.x = stand + 30.0
	await wait_seconds(Monk.TURN_TIME + 0.3)
	assert_eq(monk.facing, 1, "he turns to whoever came round him")


## --- the paper --------------------------------------------------------------------

func test_there_is_no_display_and_a_lost_heart_is_on_him() -> void:
	var game := await _play(_empty())
	assert_eq(game.hud.skin.get_script(), ChinaHud)
	var costume := (game.player.get_node(^"PlayerArt") as PlayerArt).costume as WorldCostume
	assert_eq(costume.wounds, 0)
	game.player.damage(1, game.player.position.x - 10.0)
	await wait_process_frames(3)
	assert_eq(costume.wounds, 1)


func test_no_piece_of_a_bridge_is_longer_than_a_jump() -> void:
	var data := AsciiLevel.from_file(LEVEL)
	var pieces := 0
	for mark: Dictionary in data.entities:
		if String(mark["kind"]) == "crumbling":
			pieces += 1
			assert_lte(Mechanism.mark_cells(mark).size(), Tuning.gap_tiles())
	assert_gt(pieces, 12)


## The way under the second bridge: whoever goes down with the planks lands on a needle, and
## is never on the wrong side with nothing to do but jump into the ravine, however many
## planks have gone and whichever needle it is.
func test_whoever_goes_through_the_second_bridge_has_a_way_up() -> void:
	var whole := AsciiLevel.from_file(LEVEL)
	var pieces: Array[Dictionary] = []
	for mark: Dictionary in whole.entities:
		if String(mark["kind"]) == "crumbling":
			if Mechanism.mark_cells(mark).any(func(cell: Vector2i) -> bool:
				return whole.is_solid(cell.x, cell.y + 4)):
				pieces.append(mark)
	assert_eq(pieces.size(), 4, "twelve planks with rock under them")
	pieces.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return (a["cell"] as Vector2i).x < (b["cell"] as Vector2i).x)
	var asked := 0
	for gone: int in range(1, pieces.size() + 1):
		var data := AsciiLevel.from_file(LEVEL)
		for i: int in gone:
			data.entities.assign(data.entities.filter(func(mark: Dictionary) -> bool:
				return mark["cell"] != pieces[i]["cell"]))
			for cell: Vector2i in Mechanism.mark_cells(pieces[i]):
				var at := cell
				while at.y < data.rows - 1 and not data.is_solid(at.x, at.y + 1):
					at.y += 1
				if at.y > cell.y + 5:
					continue
				asked += 1
				assert_true(bool(LevelReachability.verify_from(data, at)["ok"]),
					"from %s with %d pieces gone" % [at, gone])
	assert_gt(asked, 15)


## The mountains move because he does, and less: not for a fight, and not for standing still.
## (The owner, of 0.8.0: things in the background moved too fast, too often.)
func test_the_camera_keeps_its_distance_and_stays_with_him() -> void:
	var game := await _play(ROOM)
	await wait_seconds(4.0)
	var stood := game.camera.get_screen_center_position()
	await wait_seconds(2.5)
	assert_almost_eq(game.camera.get_screen_center_position().x, stood.x, 0.5)
	assert_eq(game.camera.aside, 0.0)
	game.player.position.x = _monk(game).position.x - 50.0
	for _i: int in 60:
		await get_tree().physics_frame
		assert_eq(game.camera.zoom, Vector2.ONE * ChinaLook.ZOOM)


## The birds are over the mountains: they go past slower than the ground does, frightened or not.
func test_birds_go_past_slower_than_the_ground() -> void:
	var game := await _play(ROOM)
	var sheet := (game.world as ChinaDesign).scroll as ChinaScroll
	await wait_process_frames(2)
	sheet.set_process(false)
	var bird := sheet._flock[4]
	for frightened: bool in [false, true]:
		var eye := game.world.shown(0.0).get_center()
		bird["at"] = eye
		bird["scared"] = 1.0 if frightened else 0.0
		sheet._eye = eye - Vector2(20.0, 0.0)
		sheet._process(20.0 / Tuning.RUN_SPEED)
		var past: float = eye.x - (bird["at"] as Vector2).x + 20.0
		assert_between(past, 0.0, 10.0, "he went 20, frightened: %s" % frightened)
