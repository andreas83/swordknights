extends GutTest
## The hanging scroll (scripts/worlds/china/seal_stone.gd, painted_floor.gd, scroll_roller.gd,
## dry_floor.gd, hanging_sheet.gd, docs/journey.md, "What China settled").
##
## Held here: nothing is painted until its seal is stepped on; the brush comes from the seal's
## side and holds where it has been and nowhere else; the rod is stone until then and gone
## after; a respawn unpaints nothing; nobody drops back through the floor of a length; the
## frame stays on the picture while he goes from edge to edge; and in the part that is for
## resting nobody can fall to his death.

const GAME := preload("res://scenes/game.tscn")
const LEVEL := "res://levels/world_china_4.txt"
const TILE := 16.0
const ROOM := """;! sheet scroll
;! channel a latch
;! mark a seal channel=a
;! mark P painted channel=a
;! mark R roller channel=a up=4
;! mark U upward channel=a
; Room
########                ########
########                ########
########                ########
########RRRRRRRRRRRRRRRR########
########                ########
########                ########
########                ########
########                ########
########     PPPPPPPP   ########
########                ########
######## @=aa=          ########
########################UU######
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


func _painted(game: Game) -> PaintedFloor:
	for node: Node in game.entities().get_children():
		if node is PaintedFloor:
			return node as PaintedFloor
	return null


func _kinds(game: Game) -> Array[Tiles.Kind]:
	var out: Array[Tiles.Kind] = []
	for x: int in range(13, 21):
		out.append(game.level.kind_at_world(Vector2(x + 0.5, 8.5) * TILE))
	return out


func _step_on(game: Game) -> void:
	game.player.position = Vector2(12.0 * TILE, 10.0 * TILE - 1.0)
	game.player.velocity = Vector2.ZERO


func test_the_brush_comes_from_the_seal_and_holds_where_it_has_been() -> void:
	var game := await _play(ROOM)
	assert_eq(_kinds(game).count(Tiles.Kind.EMPTY), 8, "bare paper")
	await wait_physics_frames(60)
	assert_eq(_kinds(game).count(Tiles.Kind.EMPTY), 8, "for as long as nobody asks")
	_step_on(game)
	var half: Array[Tiles.Kind] = []
	for _i: int in 200:
		await get_tree().physics_frame
		if half.is_empty() and _kinds(game).count(Tiles.Kind.PLATFORM) == 4:
			half = _kinds(game)
	assert_eq(half.slice(0, 4).count(Tiles.Kind.PLATFORM), 4, "from the seal's side: %s" % [half])
	assert_eq(_kinds(game).count(Tiles.Kind.PLATFORM), 8, "and all of it in the end")
	game.player.position = Vector2(20.5 * TILE, 6.0 * TILE)
	await wait_physics_frames(60)
	assert_almost_eq(game.player.position.y, 8.0 * TILE, 1.0, "it holds him")


func test_nobody_gets_up_there_without_the_seals() -> void:
	var data := AsciiLevel.from_file(LEVEL)
	assert_true(bool(LevelReachability.verify(data)["ok"]))
	for post: Dictionary in data.entities:
		if String(post["kind"]) == "seal":
			# The stone still lies there and holds him; it is on no wire.
			(post["params"] as Dictionary)["channel"] = "nowhere"
	assert_false(bool(LevelReachability.verify(data)["ok"]))


## A gap no jump crosses, and a line over it that only the seal has painted.
func test_the_proof_waits_for_the_seal() -> void:
	for wire: String in ["a", "b"]:
		var data := AsciiLevel.new()
		data.parse(""";! channel a latch
;! channel b latch
;! mark a seal channel=%s
;! mark P painted channel=a
; Gap



 @ =aa=                 D
#######PPPPPPPPPPPP########
#######            ########
""" % wire)
		assert_eq(bool(LevelReachability.verify(data)["ok"]), wire == "a", wire)


func test_every_line_starts_on_the_side_of_its_seal() -> void:
	GameTheme.use(&"china")
	var game := GAME.instantiate() as Game
	game.level_source = AsciiLevel.from_file(LEVEL)
	add_child_autofree(game)
	await wait_physics_frames(3)
	var from_right := 0
	for node: Node in game.entities().get_children():
		var line := node as PaintedFloor
		if line == null:
			continue
		var stone := line._seal()
		var first := absi(line._order[0].x - stone.x)
		assert_lte(first, absi(line._order[-1].x - stone.x), "at %s" % line.cells[0])
		from_right += int(line._order[0] != line.cells[0])
	assert_gt(from_right, 0, "and some of them from the right")


func test_what_is_not_painted_yet_holds_nobody() -> void:
	var game := await _play(ROOM)
	game.player.position = Vector2(20.5 * TILE, 6.0 * TILE)
	await wait_physics_frames(60)
	assert_almost_eq(game.player.position.y, 11.0 * TILE, 1.0)


func test_the_rod_is_stone_until_then() -> void:
	var game := await _play(ROOM)
	var at := Vector2(12.5, 3.5) * TILE
	assert_eq(game.level.kind_at_world(at), Tiles.Kind.SOLID)
	_step_on(game)
	await wait_physics_frames(20)
	assert_eq(game.level.kind_at_world(at), Tiles.Kind.EMPTY)


func test_a_respawn_unpaints_nothing() -> void:
	var game := await _play(ROOM)
	_step_on(game)
	await wait_physics_frames(200)
	game.call(&"_respawn")
	await wait_physics_frames(5)
	assert_eq(_kinds(game).count(Tiles.Kind.PLATFORM), 8)
	assert_true(_painted(game).is_finished())


func test_nobody_drops_back_through_the_floor_of_a_length() -> void:
	var room := ROOM.replace("######################UU######", "")
	room = ROOM.replace("########################UU######", "###############UUUU#############") \
		.replace("################################\n", "########                ########\n"
			+ "################################\n")
	var game := await _play(room)
	game.player.position = Vector2(17.0 * TILE, 11.0 * TILE - 1.0)
	await wait_physics_frames(10)
	_hand.bits = PlayerInput.BIT_DOWN
	await wait_physics_frames(5)
	_hand.bits = PlayerInput.BIT_DOWN | PlayerInput.BIT_JUMP
	await wait_physics_frames(30)
	assert_almost_eq(game.player.position.y, 11.0 * TILE, 1.0)
	game.player.position = Vector2(17.0 * TILE, 12.9 * TILE)
	game.player.velocity = Vector2(0.0, -230.0)
	_hand.bits = 0
	await wait_physics_frames(1)
	var over := 999.0
	for _i: int in 40:
		await get_tree().physics_frame
		over = minf(over, game.player.position.y)
	assert_lt(over, 11.9 * TILE, "but from under it he comes up")


func test_the_frame_stays_on_the_picture() -> void:
	var game := await _play(ROOM)
	var at: Array[float] = []
	for column: float in [9.0, 23.0]:
		game.player.position = Vector2(column * TILE, 11.0 * TILE - 1.0)
		await wait_physics_frames(90)
		at.append(game.camera.get_screen_center_position().x)
	assert_almost_eq(at[0], 16.0 * TILE, 2.0, "in the middle of it")
	assert_almost_eq(at[1], at[0], 2.0, "wherever he stands")


## From everywhere the proof stands, and three cells to either side of it, there is something
## within seven rows below: a jump is a little over two, and ten kill.
func test_nobody_can_fall_to_his_death_here() -> void:
	var data := AsciiLevel.from_file(LEVEL)
	var floors := {}
	for post: Dictionary in data.entities:
		if String(post["kind"]) in ["painted", "seal", "upward"]:
			for cell: Vector2i in Mechanism.mark_cells(post):
				floors[cell] = true
	var stood: Dictionary = LevelReachability.survey(data)["reached"]
	assert_gt(stood.size(), 200)
	for cell: Vector2i in stood:
		for x: int in range(maxi(8, cell.x - 3), mini(24, cell.x + 4)):
			var y := cell.y + 1
			while not (floors.has(Vector2i(x, y)) or data.kind_at(x, y) in [Tiles.Kind.SOLID,
					Tiles.Kind.PLATFORM]) and y < data.rows:
				y += 1
			assert_lte(y - cell.y - 1, 7, "from %s at column %d" % [cell, x])


## Beat 6: what that seal paints begins below it. Whoever stands on it and will not go down
## again has nowhere to go; and before it is pressed, there is nothing on the far side.
func test_one_seal_paints_the_way_on_below_itself() -> void:
	var data := AsciiLevel.from_file(LEVEL)
	var seal := Vector2i.ZERO
	var lines: Array[Vector2i] = []
	for post: Dictionary in data.entities:
		if Mechanism.mark_channel(post) != "w":
			continue
		if String(post["kind"]) == "seal":
			seal = post["cell"]
		elif String(post["kind"]) == "painted":
			lines.append(post["cell"])
	assert_eq(lines.size(), 2)
	lines.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y > b.y)
	assert_gt(lines[0].y, seal.y, "the first of them is lower")
	assert_lt(lines[0].x, seal.x)
	assert_lt(lines[1].x, lines[0].x, "and the next further off")
	for post: Dictionary in data.entities:
		if String(post["kind"]) == "painted" and post["cell"] == lines[0]:
			(post["params"] as Dictionary)["channel"] = "nowhere"
	assert_false(bool(LevelReachability.verify(data)["ok"]), "nobody jumps across from there")


## Presentation: a kill sends the cranes up, and a landing swings what hangs on the silk.
func test_the_picture_takes_notice() -> void:
	var game := await _play(ROOM)
	var sheet := (game.world as ChinaDesign).scroll as HangingSheet
	await wait_process_frames(2)
	var hung := absf(sheet._swing)
	assert_eq(sheet._up, 0.0)
	sheet.land(game.player.position, 1.0)
	await wait_seconds(0.2)
	assert_gt(absf(sheet._swing), hung + 0.05)
	sheet.startle(game.player.position)
	assert_gt(sheet._up, 0.0)
