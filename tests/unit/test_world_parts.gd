extends GutTest
## A world of the Adventure that is played in several parts: opened from the page of
## worlds, played through part by part, and kept in the same save without costing anybody
## the clear they had when it was one level (scripts/campaign/campaign.gd).

const SELECT := preload("res://scenes/chapter_select.tscn")
const LEVEL := "res://levels/world_comic.txt"
const PARTS := {
	&"comic": [["One", "First", LEVEL], ["Two", "Second", LEVEL], ["Three", "Third", LEVEL]],
}

## Where the Comic is among the worlds.
const COMIC := 1
const LAKE := 4

var _path := ""
var _played: Array[int] = []
var _left := 0


func before_each() -> void:
	_path = UserData.at("user://test_world_parts.cfg")
	DirAccess.remove_absolute(_path)
	_played.clear()
	_left = 0
	Campaign.use_parts_for_test(PARTS)
	Campaign.journey = Campaign.LONG_WAY


func after_each() -> void:
	Campaign.reset()
	DirAccess.remove_absolute(_path)


func _page() -> ChapterSelect:
	var page := SELECT.instantiate() as ChapterSelect
	page.store_path = _path
	page.play = func(at: int) -> void: _played.append(at)
	page.leave = func() -> void: _left += 1
	add_child_autofree(page)
	return page


## On the Comic, the second of the worlds.
func _page_at_the_comic() -> ChapterSelect:
	var page := _page()
	page.move(COMIC - page.index())
	return page


func _clear(ids: Array[String], edition: int = Campaign.EDITIONS[&"comic"]) -> void:
	var file := ConfigFile.new()
	file.load(_path)
	for id: String in ids:
		file.set_value(id, "cleared", true)
		file.set_value(id, "best_time", 30.0)
		file.set_value(id, "edition", edition)
		file.set_value(id, "relics", 2)
		file.set_value(id, "relics_total", 3)
	file.save(_path)


func test_the_parts_are_entries_drawn_as_their_world() -> void:
	var parts := Campaign.entries_of(&"comic")
	assert_eq(parts.size(), 3)
	assert_eq(String(parts[0]["id"]), "comic", "the first keeps the world's own record")
	assert_eq(String(parts[1]["id"]), "comic_2")
	assert_eq(String(parts[2]["numeral"]), "III")
	for part: Dictionary in parts:
		assert_eq(StringName(part["design"]), &"comic")
		assert_eq(String(part["year"]), "2006")


func test_a_world_of_parts_is_opened_and_left_on_the_same_page() -> void:
	var page := _page_at_the_comic()
	page.confirm()
	assert_eq(_played.size(), 0, "nothing is played yet")
	assert_eq(Campaign.journey, &"comic")
	assert_eq(Campaign.title(), "The Comic")
	page.move(1)
	page.confirm()
	assert_eq(_played, [1] as Array[int], "a part is played")
	page.back()
	assert_eq(_left, 0, "back leads to the worlds and not to the title")
	assert_eq(Campaign.journey, Campaign.LONG_WAY)
	assert_eq(page.index(), COMIC, "with the cursor on the world he was in")
	page.back()
	assert_eq(_left, 1)


func test_a_world_of_one_level_is_played_at_once() -> void:
	var page := _page()
	page.move(LAKE - page.index())
	assert_eq(page.title_of(page.index()), "THE LAKE")
	page.confirm()
	assert_eq(_played, [page.index()] as Array[int])


func test_who_cleared_the_one_level_has_cleared_the_first_part() -> void:
	_clear(["comic"])
	var page := _page()
	assert_eq(page.value_of(COMIC), "NEW", "the world is not done")
	assert_eq(page.caption(COMIC)[1][0], "1 OF 3 PARTS CLEARED")
	assert_eq(page.index(), COMIC, "carrying on is where he has begun")
	page.confirm()
	assert_eq(page.index(), 1, "and carrying on is the second part")


func test_a_world_is_cleared_when_all_of_it_is() -> void:
	_clear(["comic", "comic_2", "comic_3"])
	var page := _page()
	assert_eq(page.index(), 0, "carrying on is the first world that is not")
	assert_eq(page.value_of(COMIC), "1:30.0", "the times add up")
	assert_string_contains(page.caption(COMIC)[1][0], "RELICS 6/9")


func test_a_time_from_levels_since_built_anew_is_let_go() -> void:
	_clear(["comic", "comic_2", "comic_3"], 1)
	var page := _page()
	assert_eq(page.value_of(COMIC), "--", "still cleared, with no time to beat")
	assert_string_contains(page.caption(COMIC)[1][0], "RELICS 6/9")
	Campaign.journey = &"comic"
	var inside := CampaignProgress.open(_path)
	assert_true(inside.is_cleared("comic_2"))
	assert_true(inside.record_clear(1, 95.0, 1, 3, 0, 0)["time"], "a longer time is the best")
	assert_eq(inside.save(), OK)
	var again := CampaignProgress.open(_path)
	assert_eq(again.record_of("comic_2")["best_time"], 95.0, "and is kept from now on")
	Campaign.journey = Campaign.LONG_WAY
	assert_eq(again.standing_of(COMIC)["best_time"], CampaignProgress.NO_TIME,
		"no sum while a part has none")


func test_saving_in_one_world_keeps_the_others() -> void:
	_clear(["moon", "comic"])
	Campaign.journey = &"comic"
	var inside := CampaignProgress.open(_path)
	inside.record_clear(1, 20.0, 1, 3, 0, 0)
	assert_eq(inside.save(), OK)
	Campaign.journey = Campaign.LONG_WAY
	var outside := CampaignProgress.open(_path)
	assert_true(outside.is_cleared("moon"), "the Moon's clear is still there")
	assert_eq(outside.parts_cleared(COMIC), 2)


func test_a_torch_inside_is_offered_inside() -> void:
	Campaign.journey = &"comic"
	var inside := CampaignProgress.open(_path)
	inside.set_torch(0, Vector2i(3, 4), PackedStringArray(), 5.0)
	inside.save()
	Campaign.journey = Campaign.LONG_WAY
	var page := _page()
	assert_false(page.has_torch(COMIC), "not on the page of worlds")
	assert_eq(page.index(), COMIC, "though the cursor is on its world")
	page.confirm()
	assert_true(page.has_torch(0), "but on the part it was reached in")
