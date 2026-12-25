extends GutTest
## The Adventure is one journey (docs/journey.md): a row of the title screen, a page of
## worlds, and The Last Light the first of them (scripts/campaign/campaign.gd).
##
## Held here: the title screen has one row for it, and that opens the worlds wherever the
## last chapter was left; The Last Light opens into its chapters, which still open one by
## one and end in the dawn, and from the dawn the way leads to the worlds; the two save
## files of the builds that had two journeys are read as they are, either one alone too,
## and neither is written over the other; and carrying on finds what was played last,
## whichever world it is in.

const SELECT := preload("res://scenes/chapter_select.tscn")
const CAMPAIGN := preload("res://scenes/campaign_game.tscn")
const CHAPTERS: Array[String] = ["sun_terrace", "long_arcade", "aqueduct", "mirror_tower",
	"sun_well", "eclipse"]
## progress.cfg as 0.6.0 wrote it: two chapters cleared, the third left at a torch.
const OLD_LIGHT := """[campaign]

unlocked=3

[sun_terrace]

cleared=true
best_time=62.4
relics=4
relics_total=6
secrets=1
secrets_total=3

[long_arcade]

cleared=true
best_time=100.0
relics=2
relics_total=5
secrets=0
secrets_total=2

[aqueduct]

torch=Vector2i(41, 9)
torch_latched=PackedStringArray("1")
torch_time=95.2
"""
## long_way_home.cfg as 0.6.0 wrote it: the Comic's first part and the Moon cleared.
const OLD_WORLDS := """[campaign]

unlocked=7

[comic]

cleared=true
best_time=80.0
relics=3
relics_total=4
secrets=0
secrets_total=0

[moon]
edition=2

cleared=true
best_time=70.5
relics=1
relics_total=2
secrets=0
secrets_total=0
"""

var _light := UserData.at(CampaignProgress.PATH)
var _worlds := UserData.at(Campaign.LONG_WAY_PATH)
var _played: Array[int] = []


func before_each() -> void:
	_forget()
	_played.clear()
	Campaign.journey = Campaign.LONG_WAY


func after_each() -> void:
	Campaign.reset()
	GameTheme.reset()
	_forget()


func _forget() -> void:
	for path: String in [_light, _worlds]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


func _write(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


## The page as the title screen opens it, on the two real files.
func _page() -> ChapterSelect:
	var page := SELECT.instantiate() as ChapterSelect
	page.play = func(at: int) -> void: _played.append(at)
	page.leave = func() -> void: pass
	add_child_autofree(page)
	return page


## Plays entry `at` of `list` as far as its first frame, and leaves.
func _go_into(list: StringName, at: int) -> void:
	Campaign.journey = list
	Campaign.selected = at
	var campaign := CAMPAIGN.instantiate() as CampaignGame
	campaign.leave = func() -> void: pass
	add_child(campaign)
	await wait_physics_frames(2)
	campaign.free()
	Campaign.journey = Campaign.LONG_WAY


func _place_of(id: String) -> int:
	for index: int in Campaign.count():
		if String(Campaign.entry(index)["id"]) == id:
			return index
	return -1


## --- the shape -----------------------------------------------------------------

func test_the_title_screen_has_one_row_for_it() -> void:
	var rows := ModeRegistry.modes().filter(func(mode: Dictionary) -> bool:
		return mode["scene"] == "res://scenes/chapter_select.tscn")
	assert_eq(rows.size(), 1)
	assert_eq(String(rows[0]["id"]), "adventure")
	assert_eq(String(rows[0]["subtitle"]), "The Long Way Home")
	var menu := (load("res://scenes/menu.tscn") as PackedScene).instantiate() as MenuScene
	add_child_autofree(menu)
	assert_eq(menu._find_places()["adventure"],
		["last_light", "comic", "china", "lake", "moon"] as Array[String],
		"with every built world on the wall")


func test_the_worlds_are_in_the_order_of_the_story() -> void:
	assert_eq(String(Campaign.entry(0)["id"]), "last_light")
	assert_eq(Campaign.title(), "The Long Way Home")
	for index: int in Campaign.count():
		var entry := Campaign.entry(index)
		assert_eq(String(entry["numeral"]), Campaign.NUMERALS[index], "%s" % entry["id"])
		if index == 0:
			assert_false(entry.has("year"), "The Last Light says its hour")
			continue
		assert_true(String(entry["year"]).is_valid_int(), "%s has a year" % entry["id"])
		assert_eq(StringName(entry["design"]) != &"", Campaign.is_built(index),
			"%s is drawn as something as soon as it is built" % entry["id"])


func test_the_last_light_opens_into_its_chapters() -> void:
	var page := _page()
	assert_eq(page.index(), 0, "a first start is on The Last Light")
	page.confirm()
	assert_eq(_played.size(), 0, "nothing is played yet")
	assert_true(Campaign.is_last_light())
	assert_eq(Campaign.title(), "The Last Light")
	var ids: Array[String] = []
	for entry: Dictionary in Campaign.entries():
		ids.append(String(entry["id"]))
	assert_eq(ids, CHAPTERS, "no id has changed")
	page.confirm()
	assert_eq(_played, [0] as Array[int])
	page.back()
	assert_eq(Campaign.journey, Campaign.LONG_WAY, "and back leads to the worlds")
	assert_eq(page.index(), 0)


func test_the_worlds_are_open_and_the_chapters_open_one_by_one() -> void:
	var page := _page()
	assert_eq(page.progress().unlocked(), Campaign.count(), "every world")
	page.confirm()
	assert_eq(page.progress().unlocked(), 1, "one chapter")
	assert_eq(page.value_of(1), "LOCKED")


## --- the saves of the builds with two journeys ------------------------------------

func test_both_old_saves_are_read() -> void:
	_write(_light, OLD_LIGHT)
	_write(_worlds, OLD_WORLDS)
	var page := _page()
	assert_eq(page.caption(0)[1][0], "2 OF 6 PARTS CLEARED")
	assert_eq(page.caption(_place_of("comic"))[1][0], "1 OF 6 PARTS CLEARED")
	assert_eq(page.caption(_place_of("moon"))[1][0],
		"1 OF %d PARTS CLEARED" % Campaign.parts_of(&"moon").size())
	assert_eq(page.index(), 0, "the run left at a torch comes first")
	page.confirm()
	assert_eq(page.value_of(0), "1:02.4")
	assert_eq(page.value_of(1), "1:40.0")
	assert_eq(page.index(), 2)
	assert_true(page.is_resuming(), "at the Aqueduct's torch")
	assert_eq(page.value_of(3), "LOCKED")


func test_the_first_journey_s_save_alone_is_read() -> void:
	_write(_light, OLD_LIGHT)
	var page := _page()
	assert_eq(page.index(), 0)
	page.confirm()
	assert_eq(page.index(), 2)
	assert_true(page.is_resuming())


func test_the_second_journey_s_save_alone_is_read() -> void:
	_write(_worlds, OLD_WORLDS)
	var page := _page()
	assert_eq(page.index(), _place_of("comic"), "a world begun before one never entered")
	assert_eq(page.value_of(0), "NEW", "and its seven open worlds open no chapter")
	page.move(-page.index())
	page.confirm()
	assert_eq(page.progress().unlocked(), 1)


func test_playing_either_leaves_the_other_s_records_alone() -> void:
	_write(_light, OLD_LIGHT)
	_write(_worlds, OLD_WORLDS)
	await _go_into(Campaign.LAST_LIGHT, 0)
	await _go_into(&"comic", 1)
	var light := CampaignProgress.open(_light)
	for id: String in ["sun_terrace", "long_arcade"]:
		assert_true(light.is_cleared(id), id)
	assert_eq(light.record_of("sun_terrace")["best_time"], 62.4)
	var worlds := CampaignProgress.open(_worlds)
	assert_true(worlds.is_cleared("comic"))
	assert_eq(worlds.record_of("moon")["best_time"], 70.5)
	assert_false(worlds.is_cleared("sun_terrace"), "nothing has moved")


func test_a_save_that_cannot_be_read_is_not_written_over_from_the_other_side() -> void:
	const BROKEN := "[campaign\nunlocked="
	_write(_worlds, BROKEN)
	await _go_into(Campaign.LAST_LIGHT, 0)
	assert_engine_error_count(1, "the file is found broken")
	assert_eq(FileAccess.get_file_as_string(_worlds), BROKEN)


## --- carrying on -----------------------------------------------------------------

func test_carrying_on_is_where_he_was_last() -> void:
	_write(_light, OLD_LIGHT)
	await _go_into(&"china", 2)
	var page := _page()
	assert_eq(page.index(), _place_of("china"), "in China, and not at the Aqueduct's torch")
	page.confirm()
	assert_eq(page.index(), 2, "in the part he was in")
	page.free()
	await _go_into(Campaign.LAST_LIGHT, 2)
	page = _page()
	assert_eq(page.index(), 0, "and back in The Last Light once he has been there")


func test_carrying_on_leaves_what_is_done() -> void:
	_write(_worlds, OLD_WORLDS.replace("moon", "lake")
		.replace("unlocked=7", "unlocked=7\nlast=\"lake\""))
	assert_eq(_page().index(), _place_of("comic"), "the Lake is done, the Comic is begun")


func test_a_cleared_world_left_at_a_torch_is_gone_on_with() -> void:
	_write(_worlds, OLD_WORLDS.replace("moon", "lake")
		.replace("unlocked=7", "unlocked=7\nlast=\"lake\"")
		+ "torch=Vector2i(9, 9)\ntorch_time=4.0\n")
	var page := _page()
	assert_eq(page.index(), _place_of("lake"))
	assert_true(page.is_resuming())


## The Moon was one level when this was written: its clear, its relics and its ending are the
## first part's now, and he goes on with the second.
func test_who_had_done_the_moon_loses_nothing_of_it() -> void:
	_write(_worlds, OLD_WORLDS.replace("unlocked=7", "unlocked=7\nlast=\"moon\"")
		+ "torch=Vector2i(9, 9)\ntorch_time=4.0\n")
	Deeds.record(Deeds.GERALD_EARTH)
	var page := _page()
	assert_eq(page.index(), _place_of("moon"), "carrying on is where he was")
	page.confirm()
	assert_eq(page.index(), 0, "at the torch of the part he had taken up again")
	assert_true(page.is_resuming())
	assert_eq(page.value_of(0), "1:10.5", "with the time he had")
	assert_eq(page.value_of(1), "NEW")
	await _go_into(&"moon", 1)
	var kept := CampaignProgress.open(_worlds).record_of("moon")
	assert_eq(kept["best_time"], 70.5)
	assert_eq(kept["relics"], 1)
	assert_true(Deeds.has(Deeds.GERALD_EARTH), "and the ending he saw")


func test_the_dawn_leads_to_the_worlds() -> void:
	Campaign.journey = Campaign.LAST_LIGHT
	Campaign.selected = Campaign.count() - 1
	var left := [0]
	var campaign := CAMPAIGN.instantiate() as CampaignGame
	campaign.leave = func() -> void: left[0] += 1
	add_child_autofree(campaign)
	await wait_physics_frames(2)
	campaign.game().advance.call()
	assert_not_null(campaign.dawn(), "the dawn comes after the last chapter")
	campaign.ending().done.emit()
	assert_eq(left[0], 1)
	assert_eq(Campaign.journey, Campaign.LONG_WAY)
