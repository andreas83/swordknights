extends GutTest
## China in its parts (levels/world_china_2.txt and on, docs/journey.md, "What China
## settled"): what all of them owe, whatever is on the paper.
##
## Held here: every part reads clean and is proved; every torch in it can be come back to;
## it has its rings, each within reach of a floor the proof stands on; each names a sheet
## of its own; and nobody can take the way out of a part whose mechanism is taken out of
## it, or the mechanism would be scenery.

const FIRST := "res://levels/world_china.txt"
## What there is to find, off the way: one more where a part is longer.
const RINGS := {"river": 5, "bamboo": 5, "scroll": 3, "rain": 3, "snow": 3}
const NEEDED := {"river": "raft", "bamboo": "stem", "scroll": "painted",
	"rain": "washed", "snow": "snow"}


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


func test_every_part_has_its_rings_and_somebody_can_reach() -> void:
	for level: AsciiLevel in _parts():
		var stood: Dictionary = LevelReachability.survey(level)["reached"]
		var rings := _cells(level, "relic")
		assert_eq(rings.size(), int(RINGS[_sheet(level)]), _sheet(level))
		for ring: Vector2i in rings:
			var near := false
			for x: int in range(-1, 2):
				for y: int in range(0, 3):
					near = near or stood.has(ring + Vector2i(x, y))
			assert_true(near, "%s: the ring at %s" % [_sheet(level), ring])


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
		assert_false(bool(LevelReachability.verify(level)["ok"]),
			"%s without a %s" % [_sheet(level), kind])
