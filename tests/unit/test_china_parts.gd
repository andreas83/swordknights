extends GutTest
## China in its parts (levels/world_china_2.txt and on, docs/journey.md, "What China
## settled"): what all of them owe, whatever is on the paper.
##
## Held here: every part reads clean and is proved; every torch in it can be come back to;
## it has its rings, each within reach of a floor the proof stands on; each names a sheet
## of its own; and nobody can take the way out of a part whose mechanism is taken out of
## it, or the mechanism would be scenery.

const FIRST := "res://levels/world_china.txt"
## What there is to find in each, off the way.
const RINGS := 5
const NEEDED := {"river": "raft", "bamboo": "stem", "scroll": "painted",
	"rain": "washed", "snow": "master"}


func _parts() -> Array[AsciiLevel]:
	var out: Array[AsciiLevel] = []
	for part: Dictionary in Campaign.entries_of(&"china"):
		if String(part["file"]) != FIRST:
			out.append(AsciiLevel.from_file(String(part["file"])))
	assert_gt(out.size(), 0, "China has more than one part")
	return out


func _sheet(level: AsciiLevel) -> String:
	return String((level.directive("sheet").get("args", ["none"]) as Array)[0])


func _cells(level: AsciiLevel, kind: String) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for post: Dictionary in level.entities:
		if String(post["kind"]) == kind:
			out.append(post["cell"])
	return out


func test_every_part_is_proved_and_every_torch_in_it() -> void:
	for level: AsciiLevel in _parts():
		assert_eq(Array(level.problems), [], _sheet(level))
		assert_eq(Array(EntityRegistry.problems_in(level)), [], _sheet(level))
		assert_true(bool(LevelReachability.verify(level)["ok"]), "%s is proved" % _sheet(level))
		var torches := _cells(level, "torch")
		assert_gte(torches.size(), 2, "%s has torches" % _sheet(level))
		assert_eq(Game.checkpoint_cells(level).size(), torches.size(),
			"%s: every one can be come back to" % _sheet(level))


## A proof of every torch takes a phone seconds, so a part says in the level which there are
## (ReachRoute.listed()), and this says that it is true: all of them, and in the order he meets
## them.
func test_the_torches_a_part_lists_are_all_it_has_and_in_order() -> void:
	var levels := _parts()
	levels.append(AsciiLevel.from_file(FIRST))
	for level: AsciiLevel in levels:
		var listed := ReachRoute.listed(level)
		var left := listed.duplicate()
		left.sort()
		var torches := _cells(level, "torch")
		torches.sort()
		assert_eq(left, torches, level.name)
		assert_eq(Game.checkpoint_cells(level).size(), torches.size(), level.name)
		var route := ReachRoute.remaining(level)
		var before := INF
		for cell: Vector2i in listed:
			assert_lt(float(route.get(cell, INF)), before, "%s: %s is further on" % [level.name, cell])
			before = float(route.get(cell, INF))


func test_every_part_has_its_rings_and_somebody_can_reach() -> void:
	for level: AsciiLevel in _parts():
		var stood: Dictionary = LevelReachability.survey(level)["reached"]
		var rings := _cells(level, "relic")
		assert_eq(rings.size(), RINGS, _sheet(level))
		for ring: Vector2i in rings:
			var near := false
			for x: int in range(-1, 2):
				for y: int in range(0, 3):
					near = near or stood.has(ring + Vector2i(x, y))
			assert_true(near, "%s: the ring at %s" % [_sheet(level), ring])


## Snow lies still. It used to come down from boughs on whoever went under them, seventeen
## times in one level, and the owner did not take it for snow.
func test_nothing_falls_in_the_snow() -> void:
	var kinds := {}
	for level: AsciiLevel in _parts():
		if _sheet(level) == "snow":
			for post: Dictionary in level.entities:
				kinds[String(post["kind"])] = true
	assert_true(kinds.has("master"))
	assert_false(kinds.has("snow"))


func test_every_part_is_on_a_sheet_of_its_own() -> void:
	var seen := {}
	for level: AsciiLevel in _parts():
		assert_false(seen.has(_sheet(level)), _sheet(level))
		seen[_sheet(level)] = true
	assert_false(seen.has("none"), "and none on the first one's")


func test_nobody_gets_through_without_what_the_part_is_about() -> void:
	for level: AsciiLevel in _parts():
		var kind := String(NEEDED.get(_sheet(level), ""))
		assert_ne(kind, "", "%s says what it is about" % _sheet(level))
		var without: Array[Dictionary] = []
		for post: Dictionary in level.entities:
			if String(post["kind"]) != kind:
				without.append(post)
		assert_lt(without.size(), level.entities.size(), "%s has a %s" % [_sheet(level), kind])
		level.entities.assign(without)
		# The Master is not in the way of the proof: the door is shut while he lives (ExitDoor).
		if kind != "master":
			assert_false(bool(LevelReachability.verify(level)["ok"]),
				"%s without a %s" % [_sheet(level), kind])
