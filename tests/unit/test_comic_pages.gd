extends GutTest
## The Comic's pages after the first (scripts/worlds/comic/comic_page.gd): what each of
## them owes the game.
##
## Held here: the torches a page lists, in place of a proof on the player's phone
## (ReachRoute.listed()), are all its torches, are proved, and are in the order the route
## meets them; nobody can walk into a place without a way on; there are three relics and
## each can be got to; and the page has a design of its own and says its number.

const FIRST := "res://levels/world_comic.txt"


func _pages() -> Array[String]:
	var out: Array[String] = []
	for entry: Dictionary in Campaign.entries_of(&"comic"):
		if String(entry["file"]) != FIRST:
			out.append(String(entry["file"]))
	assert_gt(out.size(), 0, "there are pages")
	return out


func test_the_torches_a_page_lists_are_proved() -> void:
	for file: String in _pages():
		var level := AsciiLevel.from_file(file)
		var torches: Array[Vector2i] = []
		for mark: Dictionary in level.entities:
			if String(mark["kind"]) == "torch":
				torches.append(mark["cell"])
		var listed := ReachRoute.listed(level)
		var left := listed.duplicate()
		left.sort()
		torches.sort()
		assert_eq(left, torches, "%s lists every torch it has" % file)
		assert_gt(torches.size(), 1, "%s has torches" % file)
		assert_eq(Game.checkpoint_cells(level).size(), torches.size(), "%s proves them" % file)
		var route := ReachRoute.remaining(level)
		var before := INF
		for cell: Vector2i in listed:
			assert_lt(float(route.get(cell, INF)), before, "%s: %s is further on" % [file, cell])
			before = float(route.get(cell, INF))


func test_nobody_is_ever_stuck() -> void:
	for file: String in _pages():
		var survey := LevelReachability.survey(AsciiLevel.from_file(file))
		assert_true(bool(survey["ok"]), "%s: %s" % [file, survey.get("reason", "")])
		assert_eq((survey.get("stranded_states", {}) as Dictionary).size(), 0, file)


func test_three_relics_and_a_way_to_each() -> void:
	for file: String in _pages():
		var level := AsciiLevel.from_file(file)
		var relics := 0
		for mark: Dictionary in level.entities:
			if String(mark["kind"]) != "relic":
				continue
			relics += 1
			# He stands at it, or right under it: a head and a hop.
			var near: Array[Vector2i] = []
			for down: int in 3:
				var cell := (mark["cell"] as Vector2i) + Vector2i(0, down)
				if level.is_solid(cell.x, cell.y):
					break
				near.append(cell)
			assert_true(bool(LevelReachability.reaches(level, near)["ok"])
				or _is_for_a_word(level, mark["cell"]),
				"%s: the relic at %s" % [file, mark["cell"]])
		assert_eq(relics, 3, file)


func test_no_two_pages_are_laid_out_by_the_same_hand() -> void:
	var seen := {}
	for file: String in _pages():
		var page := ComicPage.for_level(AsciiLevel.from_file(file))
		var script := (page.get_script() as Script).resource_path
		assert_false(seen.has(script), "%s has a design of its own" % file)
		seen[script] = true
		page.free()


## On a ledge one hop and a word's height over the floor (test_world_comic.gd).
func _is_for_a_word(level: AsciiLevel, relic: Vector2i) -> bool:
	if level.kind_at(relic.x, relic.y + 1) != Tiles.Kind.PLATFORM:
		return false
	var floor_row := relic.y + 2
	while not level.is_solid(relic.x, floor_row):
		floor_row += 1
	return floor_row - relic.y - 1 <= Tuning.hop_tiles() + ComicWord.TALL
