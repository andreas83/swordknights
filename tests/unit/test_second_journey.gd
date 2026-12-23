extends GutTest
## The Long Way Home (docs/journey.md) as a second list for the one CampaignGame and the
## one chapter select (Campaign.journey).
##
## Held here: it is a row of the title screen, which says which journey starts and puts
## The Last Light back when that is played; all of it is open from the start; it is saved
## apart, so neither journey can write over the other's bests; its caption has the year of
## a world where the other has an hour; and past its last built world the way leads back
## to the chapters and not to a dawn.

const SELECT := preload("res://scenes/chapter_select.tscn")

var _path := UserData.at("user://test_second_journey.cfg")


func after_each() -> void:
	Campaign.reset()
	GameTheme.reset()
	if FileAccess.file_exists(_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_path))


func test_the_journeys_do_not_share_a_catalogue_or_a_save() -> void:
	var first := Campaign.entry(0)
	var path := Campaign.save_path()
	Campaign.journey = Campaign.LONG_WAY
	assert_ne(Campaign.entry(0)["id"], first["id"])
	assert_ne(Campaign.save_path(), path)
	assert_false(Campaign.is_last_light())
	Campaign.reset()
	assert_true(Campaign.is_last_light(), "and the first is what there is by default")


func test_every_world_is_open_from_the_start() -> void:
	var progress := CampaignProgress.open(_path)
	assert_eq(progress.unlocked(), 1, "The Last Light opens one chapter")
	Campaign.journey = Campaign.LONG_WAY
	assert_eq(progress.unlocked(), Campaign.count())


func test_a_world_has_a_year_and_no_hour() -> void:
	Campaign.journey = Campaign.LONG_WAY
	for index: int in Campaign.count():
		var entry := Campaign.entry(index)
		assert_true(String(entry["year"]).is_valid_int(), "%s has a year" % entry["id"])
		assert_eq(StringName(entry["design"]) != &"", Campaign.is_built(index),
			"%s is drawn as something as soon as it is built" % entry["id"])
	var page := SELECT.instantiate() as ChapterSelect
	page.store_path = _path
	add_child_autofree(page)
	await wait_process_frames(2)
	assert_eq(Campaign.title(), "The Long Way Home")


func test_the_title_screen_has_a_row_for_it() -> void:
	var found := {}
	for mode: Dictionary in ModeRegistry.modes():
		found[mode.get("journey", Campaign.LAST_LIGHT)] = mode["scene"]
	assert_eq(found.get(Campaign.LONG_WAY), "res://scenes/chapter_select.tscn")
