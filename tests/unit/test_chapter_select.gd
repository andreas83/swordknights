extends GutTest
## The chapter select (scripts/ui/chapter_select.gd), on a campaign of its
## own: two chapters built, a third not, and a finale.
##
## Held here: the cursor starts where the progress says; a locked place says LOCKED and
## one still being built TO COME, and jump on either plays nothing; a cleared one has
## its bests in its caption; a tap chooses and a tap on the chosen one plays; every
## picture is as wide as a thumb and what is said under it fits; sword goes back.
## The two ways into a place left at a torch are test_campaign_torch.gd's.

var _path := UserData.at("user://test_chapter_select.cfg")
const SCENE := "res://scenes/chapter_select.tscn"

var _entries: Array[Dictionary] = [
	{"id": "alpha", "numeral": "I", "title": "The Alpha", "epigraph": "First light",
		"time": "afternoon", "file": "res://levels/level_01.txt", "finale": false},
	{"id": "beta", "numeral": "II", "title": "The Beta", "epigraph": "Second light",
		"time": "golden", "file": "res://levels/level_01.txt", "finale": false},
	{"id": "gamma", "numeral": "III", "title": "The Gamma", "epigraph": "",
		"time": "dusk", "file": "", "finale": false},
	{"id": "omega", "numeral": "", "title": "The Omega", "epigraph": "",
		"time": "night", "file": "", "finale": true},
]

var _played: Array[int] = []
var _left := 0


func before_each() -> void:
	Campaign.use_for_test(_entries)
	_remove()
	_played.clear()
	_left = 0


func after_each() -> void:
	Campaign.reset()
	_remove()


func _remove() -> void:
	if FileAccess.file_exists(_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_path))


func _page() -> ChapterSelect:
	var page := (load(SCENE) as PackedScene).instantiate() as ChapterSelect
	page.store_path = _path
	page.play = func(index: int) -> void: _played.append(index)
	page.leave = func() -> void: _left += 1
	add_child_autofree(page)
	return page


func _clear_alpha(seconds: float) -> void:
	var progress := CampaignProgress.open(_path)
	progress.record_clear(0, seconds, 4, 6, 1, 3)
	progress.save()


func test_the_cursor_starts_where_the_progress_says() -> void:
	var page := _page()
	assert_eq(page.index(), 0, "a fresh campaign starts at chapter I")
	page.confirm()
	assert_eq(_played, [0] as Array[int], "jump plays it")
	assert_eq(Campaign.selected, 0)
	assert_false(Campaign.resume, "from its start, since no torch was reached")


func test_a_cleared_chapter_shows_its_bests_and_the_cursor_moves_on() -> void:
	_clear_alpha(62.4)
	var page := _page()
	assert_eq(page.index(), 1, "on to chapter II")
	assert_eq(page.value_of(0), "1:02.4", "chapter I shows its best time")
	var lines := page.caption(0)
	assert_eq(lines[0][0], "LATE AFTERNOON  ·  FIRST LIGHT", "the hour and the epigraph")
	assert_eq(lines[1][0], "BEST 1:02.4  ·  RELICS 4/6  ·  SECRETS 1/3", "the bests in full")
	assert_eq(page.value_of(1), "NEW", "chapter II is open and unplayed")
	page.confirm()
	assert_eq(_played, [1] as Array[int], "jump plays chapter II")


func test_locked_and_unbuilt_places_say_so_and_play_nothing() -> void:
	var page := _page()
	assert_eq(page.value_of(1), "LOCKED")
	assert_eq(page.caption(1)[1][0], "CLEAR THE ALPHA TO OPEN IT")
	assert_eq(page.value_of(2), "TO COME")
	assert_eq(page.caption(2)[1][0], "STILL BEING BUILT")
	assert_eq(page.value_of(3), "TO COME", "the finale too")
	for at: int in [1, 2, 3]:
		page.move(1)
		assert_eq(page.index(), at, "the cursor visits it")
		assert_false(page.is_open(at), "%d cannot be played" % at)
		page.confirm()
	assert_eq(_played, [] as Array[int], "and jump on it plays nothing")


func test_a_tap_chooses_and_a_second_tap_plays() -> void:
	_clear_alpha(62.4)
	var page := _page()
	await wait_process_frames(2)
	assert_true(page.tap(page.rect_of(0).get_center()), "the tap landed on chapter I")
	assert_eq(page.index(), 0, "and chose it")
	assert_eq(_played, [] as Array[int], "without playing it")
	await wait_process_frames(2)
	assert_true(page.tap(page.rect_of(0).get_center()))
	assert_eq(_played, [0] as Array[int], "the second tap plays it")
	assert_false(page.tap(Vector2(-50.0, -50.0)), "a tap off the wall is not a place")


## Nine millimetres are about 24 units on a phone (docs/ui.md). The chapters and the worlds, because
## the longer list has the narrower pictures.
func test_every_place_is_a_thumb_wide_and_on_the_screen() -> void:
	Campaign.reset()
	for journey: StringName in [Campaign.LAST_LIGHT, Campaign.LONG_WAY]:
		Campaign.journey = journey
		var page := _page()
		for wide: float in [240.0, 320.0, 420.0]:
			page.set_anchors_preset(Control.PRESET_TOP_LEFT)
			page.size = Vector2(wide, 180.0)
			for at: int in Campaign.count():
				page.move(1)
				page.queue_redraw()
				await wait_process_frames(2)
				var end := 0.0
				for entry: int in Campaign.count():
					var rect := page.rect_of(entry)
					var which := "%s %d of %d at %d" % [journey, entry, at, int(wide)]
					assert_gte(rect.size.x, 24.0, "%s is a thumb wide" % which)
					assert_gte(rect.size.y, 24.0, "%s is a thumb tall" % which)
					assert_gte(rect.position.x, end - 0.01, "%s is beside the last" % which)
					end = rect.end.x
				assert_lte(end, wide + 0.01, "%s fits %d" % [journey, int(wide)])
				assert_gt(page.rect_of(page.index()).size.x, wide * 0.25,
					"the chosen one is the wide one")
		page.free()
	Campaign.journey = Campaign.LAST_LIGHT


## The name in the display cut and the last phrasing of each line, clear of SWORD.
func test_what_is_said_of_a_place_fits_beside_the_thumbs() -> void:
	Campaign.reset()
	for journey: StringName in [Campaign.LAST_LIGHT, Campaign.LONG_WAY]:
		Campaign.journey = journey
		var page := _page()
		var room := 320.0 - UiPage.SWORD_REACH.x - UiPage.INSET
		for at: int in Campaign.count():
			assert_lte(UiType.width(page.title_of(at), UiFont.Cut.DISPLAY), room,
				page.title_of(at))
			for line: PackedStringArray in page.caption(at):
				assert_lte(UiType.width(line[-1], UiFont.Cut.MICRO), room, line[-1])
		page.free()
	Campaign.journey = Campaign.LAST_LIGHT


func test_sword_goes_back() -> void:
	var page := _page()
	page.back()
	assert_eq(_left, 0, "from the chapters to the worlds")
	assert_eq(Campaign.journey, Campaign.LONG_WAY)
	page.back()
	assert_eq(_left, 1, "and from the worlds to the title screen")


func test_times_read_like_a_clock() -> void:
	assert_eq(ChapterSelect.format_time(62.44), "1:02.4")
	assert_eq(ChapterSelect.format_time(5.0), "0:05.0")
	assert_eq(ChapterSelect.format_time(3599.96), "60:00.0", "rounding carries")
	assert_eq(ChapterSelect.format_time(CampaignProgress.NO_TIME), "--")
