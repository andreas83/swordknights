extends GutTest
## The Comic's six pages (scripts/worlds/comic/comic_page.gd): what each of them owes the
## game.
##
## Held here: the torches a page lists, in place of a proof on the player's phone
## (ReachRoute.listed()), are all its torches, are proved, and are in the order the route
## meets them; a death costs no more of the way than it did before the pages grew; nobody
## can walk into a place without a way on; there are relics to look for and each can be got
## to; and the page has a design of its own.

## The longest way between two torches, in tiles of the proved route: what it was on the
## longest-winded page (the third) while the pages were two thirds as long.
const APART := 58.0
## Relics on a page: three while the pages were short, and one for every fifteen seconds or
## so since. The fourth is the quiet one.
const FEWEST := 4
const MOST := 5


func _pages() -> Array[String]:
	var out: Array[String] = []
	for entry: Dictionary in Campaign.entries_of(&"comic"):
		out.append(String(entry["file"]))
	assert_eq(out.size(), 6, "there are six pages")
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
		var before := float(route[level.spawn_point]) + 0.5
		for cell: Vector2i in listed:
			assert_lt(float(route.get(cell, INF)), before, "%s: %s is further on" % [file, cell])
			assert_lte(before - float(route.get(cell, INF)), APART + 0.5,
				"%s: a death before %s costs a longer way than it used to" % [file, cell])
			before = float(route.get(cell, INF))
		assert_lte(before, APART, "%s: and so does one before the mirror" % file)


func test_nobody_is_ever_stuck() -> void:
	for file: String in _pages():
		var survey := LevelReachability.survey(AsciiLevel.from_file(file))
		assert_true(bool(survey["ok"]), "%s: %s" % [file, survey.get("reason", "")])
		assert_eq((survey.get("stranded_states", {}) as Dictionary).size(), 0, file)


func test_there_are_relics_and_a_way_to_each() -> void:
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
		assert_between(relics, FEWEST, MOST, file)


func test_no_two_pages_are_laid_out_by_the_same_hand() -> void:
	var seen := {}
	for file: String in _pages():
		var page := ComicPage.for_level(AsciiLevel.from_file(file))
		var script := (page.get_script() as Script).resource_path
		assert_false(seen.has(script), "%s has a design of its own" % file)
		seen[script] = true
		page.free()


## On a ledge a word's height out of reach: a hop from the top of one onto a strip, a grab
## where it is stone (test_world_comic.gd).
func _is_for_a_word(level: AsciiLevel, relic: Vector2i) -> bool:
	var reach := Tuning.hop_tiles()
	if level.kind_at(relic.x, relic.y + 1) == Tiles.Kind.SOLID:
		reach = Tuning.grab_tiles()
	var floor_row := relic.y + 2
	while floor_row < level.rows and not level.is_solid(relic.x, floor_row):
		floor_row += 1
	return floor_row - relic.y - 1 <= reach + ComicWord.TALL


## A guard asks before he walks onto a floor that goes; nobody asks where he is put.
func test_nobody_is_put_on_a_floor_that_goes() -> void:
	var guards: Array[String] = ["patrol", "inker", "crier", "double", "sentinel"]
	var asked := 0
	for file: String in _pages():
		var level := AsciiLevel.from_file(file)
		var goes := {}
		for mark: Dictionary in level.entities:
			if String(mark["kind"]) in ["snipped", "crumbling", "plate_ink"]:
				for cell: Vector2i in Mechanism.mark_cells(mark):
					goes[cell] = true
		for mark: Dictionary in level.entities:
			if String(mark["kind"]) not in guards:
				continue
			asked += 1
			assert_false(goes.has((mark["cell"] as Vector2i) + Vector2i.DOWN),
				"%s: the %s at %s" % [file, mark["kind"], mark["cell"]])
	assert_gt(asked, 40, "there are guards")
