extends GutTest
## A world of the Adventure that is played in several parts: chosen on the page of worlds,
## played through part by part, and kept in the same save without costing anybody
## the clear they had when it was one level (scripts/campaign/campaign.gd).

const SELECT := preload("res://scenes/chapter_select.tscn")
const LEVEL := "res://levels/world_comic.txt"
const PARTS := {
	&"comic": [["One", "First", LEVEL], ["Two", "Second", LEVEL], ["Three", "Third", LEVEL]],
}

## Where the Comic is among the worlds.
const COMIC := 1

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


## What the worlds come to, side by side.
func _whole() -> CampaignProgress:
	Campaign.journey = Campaign.LONG_WAY
	return CampaignProgress.open(_path)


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


func test_the_parts_are_there_as_soon_as_the_world_is_chosen() -> void:
	var page := _page()
	page.turn_world(COMIC)
	assert_eq(_played.size(), 0, "nothing is played yet")
	assert_eq(Campaign.journey, &"comic")
	assert_eq(page.title_of(2), "THREE")
	assert_eq(Campaign.title(), "The Comic")
	page.move(1)
	page.confirm()
	assert_eq(_played, [1] as Array[int], "a part is played")
	page.back()
	assert_eq(_left, 1)


func test_a_world_of_one_level_is_a_list_of_one() -> void:
	Campaign.journey = &"lake"
	var page := _page()
	assert_eq(Campaign.count(), 1)
	assert_eq(page.title_of(0), "THE LAKE")
	page.move(1)
	assert_eq(page.index(), 0)
	page.confirm()
	assert_eq(_played, [0] as Array[int])
	assert_eq(Campaign.path_of(&"lake"), Campaign.path_of(Campaign.LONG_WAY),
		"in the file its record always stood in")


func test_who_cleared_the_one_level_has_cleared_the_first_part() -> void:
	_clear(["comic"])
	assert_false(_whole().standing_of(COMIC)["cleared"], "the world is not done")
	assert_eq(_whole().parts_cleared(COMIC), 1)
	var page := _page()
	assert_eq(page.world(), &"comic", "carrying on is where he has begun")
	assert_eq(page.index(), 1, "and carrying on is the second part")


func test_a_world_is_cleared_when_all_of_it_is() -> void:
	_clear(["comic", "comic_2", "comic_3"])
	var standing := _whole().standing_of(COMIC)
	assert_true(standing["cleared"])
	assert_almost_eq(float(standing["best_time"]), 90.0, 0.01, "the times add up")
	assert_eq([standing["relics"], standing["relics_total"]], [6, 9])
	assert_eq(_page().world(), Campaign.LAST_LIGHT, "carrying on is the first that is not")


func test_a_time_from_levels_since_built_anew_is_let_go() -> void:
	_clear(["comic", "comic_2", "comic_3"], 1)
	assert_true(_whole().standing_of(COMIC)["cleared"])
	assert_eq(_whole().standing_of(COMIC)["relics"], 6)
	Campaign.journey = &"comic"
	assert_eq(_page().value_of(0), "--", "still cleared, with no time to beat")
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
	assert_eq(page.world(), &"comic", "the page opens on its world")
	assert_true(page.has_torch(0), "and on the part it was reached in")
	page.step(1)
	assert_eq(page.index(), 0, "down is the other way in first")
	assert_false(page.is_resuming())
	page.step(1)
	assert_eq(page.index(), 1, "and then the next part")
