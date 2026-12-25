extends GutTest
## The Comic, 2006 (scripts/worlds/comic/, docs/journey.md): what this world does that
## no other does.
##
## Held here: a word stands where somebody fell, holds feet from above, stops nobody from
## the side, needs a floor and room, and is gone when the level starts over and not when
## he comes back from a torch; a relic hangs where only a word reaches; a panel on its
## edge is a wall until it is leant on and a bridge after, for good; the Inker's reach
## grows with his wounds and never faster than his warning; and every cell of floor is in
## a panel.

const DeathWatch := preload("res://tests/death_watch.gd")
const GAME := preload("res://scenes/game.tscn")
const LEVEL := "res://levels/world_comic.txt"
const TILE := 16.0
const ROOM := """;! panel x=0-29 y=0-7 look=dawn HERE
;! mark T tipping
; Room



      p
                   T
                   T
 @                 T     D
####################     #####
####################     #####
"""


class Hand extends PlayerInput:
	var bits := 0

	func poll() -> void:
		apply_bits(bits)


var _hand: Hand


func after_each() -> void:
	GameTheme.reset()


func _play(text: String) -> Game:
	GameTheme.use(&"comic")
	var game := GAME.instantiate() as Game
	game.level_source = _read(text)
	add_child_autofree(game)
	_hand = Hand.new()
	game.player.input = _hand
	await wait_physics_frames(20)
	return game


func _read(text: String) -> AsciiLevel:
	var level := AsciiLevel.new()
	level.parse(text)
	return level


func _comic(game: Game) -> ComicDesign:
	return game.world as ComicDesign


func _guard(game: Game) -> Patrol:
	for node: Node in get_tree().get_nodes_in_group(Foe.GROUP):
		if node is Patrol and (node as Patrol).level == game.level:
			return node as Patrol
	return null


## --- words -------------------------------------------------------------------

func test_a_kill_leaves_a_word_to_stand_on() -> void:
	var game := await _play(ROOM)
	var guard := _guard(game)
	guard.health = 1
	guard.take_blow(Foe.Blow.SWORD, guard.position.x - 10.0)
	await wait_seconds(0.4)
	var words := _comic(game).words
	assert_eq(words.size(), 1, "one word for one kill")
	if words.is_empty():
		return
	var cell := words[0].cells[words[0].cells.size() / 2]
	assert_eq(cell.y, 5, "two tiles high on the floor of row 7")
	assert_eq(game.level.kind_at_cell(cell), Tiles.Kind.PLATFORM)
	assert_false(game.level.is_solid_at(Vector2(cell) * TILE + Vector2(8.0, 8.0)),
		"it is no wall")
	game.player.position = Vector2((cell.x + 0.5) * TILE, cell.y * TILE - 20.0)
	game.player.velocity = Vector2.ZERO
	await wait_physics_frames(50)
	assert_almost_eq(game.player.position.y, cell.y * TILE, 1.0, "he stands on it")


func test_a_word_outlives_him_and_not_the_level() -> void:
	var game := await _play(ROOM)
	var word := ComicWord.write(_comic(game), "SPLUTCH", Vector2(10.0 * TILE, 7.0 * TILE))
	assert_not_null(word)
	_comic(game).words.append(word)
	var cell := word.cells[0]
	DeathWatch.expect_deaths(1)
	game.player.kill()
	await wait_seconds(1.6)
	assert_eq(game.level.kind_at_cell(cell), Tiles.Kind.PLATFORM, "still there after a death")
	_comic(game).on_restart()
	assert_eq(game.level.kind_at_cell(cell), Tiles.Kind.EMPTY, "a new run is a clean page")
	assert_eq(_comic(game).words.size(), 0)


func test_no_word_over_a_gutter_or_in_a_wall() -> void:
	var game := await _play(ROOM)
	assert_null(ComicWord.write(_comic(game), "SPLUTCH", Vector2(22.5 * TILE, 5.0 * TILE)),
		"nothing under it")
	var first := ComicWord.write(_comic(game), "SPLUTCH", Vector2(8.0 * TILE, 7.0 * TILE))
	var second := ComicWord.write(_comic(game), "SPLUTCH", Vector2(8.0 * TILE, 7.0 * TILE))
	assert_not_null(first)
	if second != null:
		for cell: Vector2i in second.cells:
			assert_does_not_have(first.cells, cell, "two words never share a cell")


## The level's promise: what hangs over the third and the seventh panel is out of reach
## from the floor and a ledge grab from the top of a word.
func test_two_relics_are_for_whoever_places_a_word() -> void:
	var data := AsciiLevel.from_file(LEVEL)
	var for_words := 0
	for mark: Dictionary in data.entities:
		if String(mark["kind"]) != "relic":
			continue
		var cell: Vector2i = mark["cell"]
		var floor_row := cell.y + 1
		var ledge := floor_row
		while floor_row < data.rows and not (data.is_solid(cell.x, floor_row)
				and not data.is_solid(cell.x, floor_row - 1) and floor_row > ledge):
			floor_row += 1
		var up := floor_row - ledge
		# A caption is a floor from below: the way up to one is the captions under it.
		if data.is_solid(cell.x, ledge) and up > Tuning.grab_tiles() \
				and up <= Tuning.grab_tiles() + ComicWord.TALL:
			for_words += 1
	assert_eq(for_words, 2)


## The eighth beat: its upper edge is a step, and what is beyond it is lost to whoever
## leaned on it, though the way on is not.
func test_one_panel_is_worth_more_standing() -> void:
	var data := AsciiLevel.from_file(LEVEL)
	var panel := {}
	var beyond: Array[Vector2i] = []
	for mark: Dictionary in data.entities:
		if String(mark["kind"]) != "tipping":
			continue
		var cells := Mechanism.mark_cells(mark)
		var top := cells[0]
		for cell: Vector2i in cells:
			top.y = mini(top.y, cell.y)
		for relic: Dictionary in data.entities:
			var off: Vector2i = (relic["cell"] as Vector2i) - top
			if String(relic["kind"]) == "relic" and off.x > 0 and off.x < 7 and absi(off.y) < 3:
				panel = mark
				beyond.assign([relic["cell"]])
	assert_false(panel.is_empty(), "a panel with a relic past its upper edge")
	if panel.is_empty():
		return
	assert_true(bool(LevelReachability.reaches(data, beyond)["ok"]), "over it, while it stands")
	var down := data.copy()
	for cell: Vector2i in TippingPanel.bridge(Mechanism.mark_cells(panel)):
		down.set_kind(cell.x, cell.y, Tiles.Kind.SOLID)
	down.entities = down.entities.filter(func(mark: Dictionary) -> bool:
		return mark["cell"] != panel["cell"])
	assert_false(bool(LevelReachability.reaches(down, beyond)["ok"]), "and not when it lies")
	assert_true(bool(LevelReachability.verify(down)["ok"]), "but on it goes")


## --- the panel on its edge ------------------------------------------------------

func test_a_panel_is_a_wall_until_it_is_leant_on() -> void:
	var game := await _play(ROOM.replace("      p\n", "\n"))
	assert_true(game.level.is_solid_at(Vector2(19.5, 6.5) * TILE), "it stands")
	assert_false(game.level.is_solid_at(Vector2(20.5, 7.5) * TILE), "and nothing is across")
	_hand.bits = PlayerInput.BIT_RIGHT
	await wait_until(func() -> bool:
		return game.level.is_solid_at(Vector2(20.5, 7.5) * TILE), 8.0)
	_hand.bits = 0
	assert_false(game.level.is_solid_at(Vector2(19.5, 6.5) * TILE), "it went over")
	for x: int in [20, 21, 22]:
		assert_true(game.level.is_solid_at(Vector2(x + 0.5, 7.5) * TILE), "and lies across")
	game.player.position = Vector2(21.5 * TILE, 6.0 * TILE)
	game.player.velocity = Vector2.ZERO
	await wait_physics_frames(50)
	assert_almost_eq(game.player.position.y, 7.0 * TILE, 1.0, "it bears him")


func test_the_proof_knows_the_panel() -> void:
	# Taller than a ledge grab, so that the only way is over the edge of it.
	var tall := ROOM.replace("; Room\n\n\n\n      p\n",
		"; Room\n" + "                   T\n".repeat(4))
	var bridged := tall.replace("     #####", "       #####").replace("     D", "        D")
	assert_true(bool(LevelReachability.verify(_read(bridged))["ok"]),
		"over it there is a way")
	var stone := bridged.replace(";! mark T tipping\n", "").replace("T", "#")
	assert_false(bool(LevelReachability.verify(_read(stone))["ok"]),
		"and past the same thing in stone there is none")


## --- the Inker --------------------------------------------------------------------

func test_the_inker_s_reach_grows_and_so_does_his_warning() -> void:
	var game := await _play(ROOM.replace("; Room", ";! mark P inker\n; Room").replace("p", "P"))
	var inker := _guard(game) as Inker
	assert_not_null(inker)
	if inker == null:
		return
	var reach := inker.reach()
	var raise := inker.windup_time()
	for wound: int in 2:
		inker.take_blow(Foe.Blow.SWORD, inker.position.x - 10.0)
		assert_true(inker.is_drawing(), "he draws the next one")
		assert_gt(inker.reach(), reach, "which reaches further")
		assert_gt(inker.windup_time(), raise, "and is slower up")
		reach = inker.reach()
		raise = inker.windup_time()
		inker.state = Patrol.State.WALK
	inker.take_blow(Foe.Blow.SWORD, inker.position.x - 10.0)
	assert_false(inker.is_alive(), "and three is what he has")


## --- the page ---------------------------------------------------------------------

func test_every_floor_is_in_a_panel_and_every_gutter_is_not() -> void:
	var data := AsciiLevel.from_file(LEVEL)
	var frames: Array[Rect2i] = []
	for directive: Dictionary in data.directives:
		if String(directive["name"]) != "panel":
			continue
		var x := String(directive["params"]["x"]).split("-")
		var y := String(directive["params"]["y"]).split("-")
		var box := Rect2i(int(x[0]), int(y[0]), int(x[1]) - int(x[0]) + 1,
			int(y[1]) - int(y[0]) + 1)
		for other: Rect2i in frames:
			assert_false(other.intersects(box), "no panel lies over another")
		frames.append(box)
	assert_gt(frames.size(), 5)
	var strays: Array[Vector2i] = []
	for row: int in data.rows:
		for col: int in data.cols:
			var cell := Vector2i(col, row)
			if data.is_solid(col, row) \
					and not frames.any(func(box: Rect2i) -> bool: return box.has_point(cell)):
				strays.append(cell)
	assert_eq(strays, [] as Array[Vector2i])


func test_a_combo_is_kills_close_together() -> void:
	var game := await _play(ROOM)
	var guard := _guard(game)
	var comic := _comic(game)
	comic.on_kill(guard, KillWays.Way.CUT, 1)
	assert_eq(comic.combo, 1)
	assert_eq(comic.star_left, 0.0, "one is not a combo")
	comic.on_kill(guard, KillWays.Way.CUT, 1)
	assert_eq(comic.combo, 2)
	assert_gt(comic.star_left, 0.0)
	comic._since_kill = ComicDesign.COMBO_TIME + 1.0
	comic.on_kill(guard, KillWays.Way.CUT, 1)
	assert_eq(comic.combo, 1, "and it starts again after a while")


func test_every_way_to_die_has_a_word() -> void:
	for way: int in KillWays.Way.values():
		assert_true(ComicDesign.WORDS.has(way), "%s" % KillWays.Way.keys()[way])


func test_the_narrator_explains_fury_once_and_after_the_word() -> void:
	var game := await _play(ROOM)
	game.ways.enrage()
	await wait_physics_frames(10)
	assert_false(game.hud.lesson_showing(), "after the word of the kill, not over it")
	await wait_physics_frames(80)
	assert_eq(game.hud.lesson_line(), ComicDesign.FURY_LINE)
	game.ways.clear_row()
	assert_eq(game.hud.lesson_line(), "", "spent, so there is nothing to explain")
	game.ways.enrage()
	await wait_physics_frames(90)
	assert_eq(game.hud.lesson_line(), "", "and it is said once")


func test_the_mirror_is_reached_past_gerald() -> void:
	var game := await _play(ROOM.replace("      p\n", "\n").replace("     #####", "##########"))
	var gerald := game.world.gerald
	assert_eq(gerald.line(), "", "he keeps quiet until somebody is there")
	game.player.position = gerald.global_position - Vector2(40.0, 2.0)
	await wait_seconds(0.3)
	assert_ne(gerald.line(), "")
	for line: String in game.world.geralds_lines():
		assert_lte(line.length(), 34, line)
