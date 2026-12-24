extends GutTest
## Endless in three places: the page where one is chosen (scripts/ui/endless_select.gd), what
## a run there wears and is called, and the record each keeps (EndlessRecord).

const SELECT := preload("res://scenes/endless_select.tscn")
const ENDLESS := preload("res://scenes/generated_game.tscn")

var _path := ""
var _played: Array[StringName] = []
var _left := 0


func before_each() -> void:
	_path = UserData.at("user://test_endless_places.cfg")
	DirAccess.remove_absolute(_path)
	EndlessPlace.chosen = EndlessPlace.RUINS
	_played.clear()
	_left = 0


func after_each() -> void:
	EndlessPlace.chosen = EndlessPlace.RUINS
	DirAccess.remove_absolute(_path)
	GameTheme.reset()


func _page() -> EndlessSelect:
	var page := SELECT.instantiate() as EndlessSelect
	page.record_path = _path
	page.play = func(place: StringName) -> void: _played.append(place)
	page.leave = func() -> void: _left += 1
	add_child_autofree(page)
	return page


func _run(place: StringName) -> GeneratedGame:
	var run := ENDLESS.instantiate() as GeneratedGame
	run.place = place
	run.seed_override = 11
	run.record_path = _path
	run.leave = func() -> void: _left += 1
	add_child_autofree(run)
	return run


func test_the_title_screen_leads_here() -> void:
	var found := 0
	for mode: Dictionary in ModeRegistry.modes():
		if String(mode["id"]) == "endless":
			found += 1
			assert_eq(String(mode["scene"]), SELECT.resource_path)
	assert_eq(found, 1)


func test_each_place_has_a_picture_and_can_be_played() -> void:
	var page := _page()
	for at: int in EndlessPlace.count():
		assert_eq(page.index(), at)
		var place := EndlessPlace.at(at)
		assert_ne(MenuPictures.path(String(place["picture"])), "", String(place["title"]))
		assert_true(MenuPictures.FOCUS.has(String(place["picture"])))
		page.confirm()
		assert_eq(_played[-1], StringName(place["id"]))
		assert_eq(EndlessPlace.chosen, StringName(place["id"]))
		page.move(1)
	assert_eq(page.index(), 0, "and round again")
	page.back()
	assert_eq(_left, 1)


func test_it_opens_on_the_place_played_last() -> void:
	EndlessPlace.chosen = &"comic"
	assert_eq(_page().index(), 2)


func test_a_tap_chooses_and_the_next_one_plays() -> void:
	var page := _page()
	await wait_process_frames(3)
	assert_true(page.tap(page.rect_of(1).get_center()))
	assert_eq(page.index(), 1)
	assert_eq(_played.size(), 0)
	await wait_process_frames(3)
	assert_true(page.tap(page.rect_of(1).get_center()))
	assert_eq(_played, [&"china"] as Array[StringName])
	assert_false(page.tap(Vector2(-5.0, -5.0)))


func test_the_pictures_fill_the_band() -> void:
	var room := Rect2(4.0, 20.0, 300.0, 98.0)
	var rects := EndlessSelect.lay_out(room, [0.0, 1.0, 0.0] as Array[float])
	assert_almost_eq(rects[2].end.x, room.end.x, 0.01)
	assert_gt(rects[1].size.x, rects[0].size.x)


## A file from when there were only ruins.
func test_an_old_record_is_the_ruins() -> void:
	var file := ConfigFile.new()
	file.set_value("endless", "best", 6)
	file.set_value("endless", "seed", 4711)
	file.save(_path)
	assert_eq(EndlessRecord.open(_path).best, 6)
	assert_eq(EndlessRecord.open(_path, &"china").best, 0)
	var page := _page()
	assert_eq(page.standing(0)[0], "BEST 6 RUINS  ·  SEED 4711")
	assert_eq(page.standing(1)[0], "NO RECORD YET")


func test_a_record_in_one_place_keeps_the_others() -> void:
	assert_true(EndlessRecord.open(_path).escaped(4, 1))
	assert_true(EndlessRecord.open(_path, &"china").escaped(1, 2))
	assert_true(EndlessRecord.open(_path, &"comic").escaped(3, 3))
	assert_false(EndlessRecord.open(_path, &"comic").escaped(2, 5))
	assert_eq(EndlessRecord.open(_path).best, 4)
	assert_eq(EndlessRecord.open(_path, &"china").best, 1)
	assert_eq(EndlessRecord.open(_path, &"comic").best_seed, 3)
	assert_eq(_page().standing(1)[1], "BEST 1 PART")


func test_a_run_wears_its_world_and_takes_it_off() -> void:
	var home := GameTheme.current
	for place: StringName in [&"china", &"comic"]:
		var run := _run(place)
		await wait_physics_frames(3)
		assert_eq(GameTheme.current, place)
		assert_true(run.game().world is ChinaDesign if place == &"china"
			else run.game().world is ComicDesign, "drawn by the world's own design")
		assert_null(run.game().world.gerald, "nobody waits at the end")
		assert_eq(run.game().restart_label, "RESTART PART" if place == &"china"
			else "RESTART PAGE")
		assert_eq(run.current_difficulty(), WorldGenerator.START)
		run.game()._complete()
		assert_eq(EndlessRecord.open(_path, place).best, 1)
		await wait_until(func() -> bool: return not Flow.busy(), 2.0)
		run.game()._quit()
		await wait_until(func() -> bool: return GameTheme.current == home, 3.0)
		assert_eq(GameTheme.current, home, "off again behind the wipe")
		await wait_until(func() -> bool: return not Flow.busy(), 3.0)
		run.queue_free()
		await wait_physics_frames(2)
	assert_eq(_left, 2)
	assert_eq(EndlessRecord.open(_path).best, 0, "and the ruins have nothing of it")


func test_the_ruins_are_played_in_the_players_own_theme() -> void:
	var home := GameTheme.current
	var run := _run(&"")
	await wait_physics_frames(2)
	assert_eq(run.place, EndlessPlace.RUINS)
	assert_eq(GameTheme.current, home)
	assert_null(run.game().world)
	assert_eq(run.game().restart_label, "RESTART RUIN")
	assert_eq(run.current_difficulty(), 0.4)


func test_a_page_says_which_it_is_and_one_of_the_six_says_that() -> void:
	var made := WorldGenerator.build("plates", 5, 0.4, 7)
	assert_eq(WorldGrammar.number_of(made["level"]), 7)
	var by_hand := AsciiLevel.from_file("res://levels/world_comic_5.txt")
	assert_eq(WorldGrammar.number_of(by_hand), 0)
