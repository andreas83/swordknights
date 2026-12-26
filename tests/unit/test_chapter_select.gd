extends GutTest
## The page the journey is entered by (scripts/ui/chapter_select.gd): first on a campaign of
## its own, two chapters built, a third not, and a finale; then on the real worlds.
##
## Held here: the cursor starts where the progress says; a locked place says LOCKED and
## one still being built TO COME, and jump on either plays nothing; a cleared one has
## its bests in its caption. Along is the world and up and down is the level, on the keys and
## under a finger; however a world is switched to, nothing is played by it, and a swipe that
## begins on the chosen level is no tap on it; every world comes back on the level it was
## left on; only worlds that can be played are there. Everything can be hit with a thumb and
## what is written fits. The two ways into a place left at a torch are
## test_campaign_torch.gd's.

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


## --- worlds along, levels down --------------------------------------------------

func test_only_what_can_be_played_is_on_the_page() -> void:
	var page := _journey()
	assert_gte(Campaign.worlds().size(), 5, "every world built so far")
	for world: StringName in Campaign.worlds():
		assert_eq(page.world(), world)
		assert_gt(Campaign.count(), 0, "%s has levels" % world)
		for at: int in Campaign.count():
			assert_true(Campaign.is_built(at), "%s, %s" % [world, page.title_of(at)])
		page.turn_world(1)
	assert_eq(page.world(), Campaign.worlds()[0], "and round again")


func test_switching_a_world_plays_nothing_however_often() -> void:
	var page := _journey()
	await wait_process_frames(2)
	var last := Campaign.worlds().size() - 1
	for at: int in [2, 2, 2, last, last, 0, 0]:
		await _finger(page, page.tab_of(at).get_center())
		assert_eq(page.world(), Campaign.worlds()[at])
	assert_eq(_played, [] as Array[int])


func test_a_swipe_that_begins_on_the_chosen_level_switches_the_world() -> void:
	var page := _journey()
	await wait_process_frames(2)
	var from := page.rect_of(page.index()).get_center()
	await _finger(page, from, from + Vector2(-60.0, 8.0))
	assert_eq(page.world(), Campaign.worlds()[1], "to the left is the next")
	await _finger(page, from, from + Vector2(60.0, 8.0))
	assert_eq(page.world(), Campaign.worlds()[0], "to the right the one before")
	await _finger(page, from, from + Vector2(-14.0, 0.0))
	assert_eq(page.world(), Campaign.worlds()[0], "a short one is thought better of")
	assert_eq(_played, [] as Array[int], "and none of them played what it began on")
	await _finger(page, from, from + Vector2(2.0, 3.0))
	assert_eq(_played, [0] as Array[int], "where a thumb that wobbles does")


func test_a_drag_down_goes_through_the_levels_and_stops_at_the_end() -> void:
	var page := _journey(&"china")
	await wait_process_frames(2)
	var from := page.rect_of(0).get_center()
	var tall := page.rect_of(0).size.y
	await _finger(page, from, from + Vector2(5.0, tall * 2.2))
	assert_eq(page.index(), 2)
	await _finger(page, from, from + Vector2(0.0, tall * 5.5))
	assert_eq(page.index(), Campaign.count() - 1)
	assert_eq(page.world(), &"china")
	assert_eq(_played, [] as Array[int])


func test_a_finger_on_a_thumb_button_is_no_swipe() -> void:
	var page := _journey()
	await wait_process_frames(2)
	var jump: Vector2 = TouchControls.of(page)._buttons[0]["at"]
	await _finger(page, jump, jump - Vector2(120.0, 0.0))
	assert_eq(page.world(), Campaign.worlds()[0])


## A finger that swipes must not hold the stick's directions as well.
func test_the_page_has_no_stick() -> void:
	var page := _journey()
	await wait_process_frames(2)
	var controls := TouchControls.of(page)
	for at: Vector2 in [Vector2(40.0, 90.0), Vector2(110.0, 90.0)]:
		if at.x < 50.0:
			var touch := InputEventScreenTouch.new()
			touch.pressed = true
			touch.position = at
			controls._input(touch)
		else:
			var drag := InputEventScreenDrag.new()
			drag.position = at
			controls._input(drag)
	assert_false(Input.is_action_pressed("move_right"))
	controls._release_all()


func test_left_and_right_are_worlds_and_up_and_down_are_levels() -> void:
	var page := _journey(&"comic")
	await _press("move_down")
	assert_eq(page.index(), 1)
	assert_eq(page.world(), &"comic")
	await _press("move_right")
	assert_eq(page.world(), &"china")
	assert_eq(page.index(), 0)
	await _press("move_left")
	assert_eq(page.world(), &"comic")
	assert_eq(page.index(), 1, "on the level it was left on")
	await _press("move_up")
	assert_eq(page.index(), 0)
	assert_eq(_played, [] as Array[int])


func test_sword_goes_back_to_the_title_from_any_world() -> void:
	var page := _journey(&"china")
	page.back()
	assert_eq(_left, 1)


## A tab is wide and a row is tall enough for a thumb, none on another, and none under a
## button.
func test_everything_can_be_hit_and_is_on_the_screen() -> void:
	var page := _journey()
	var controls := TouchControls.of(page)
	(controls.get_node(^"Surface") as Control).visible = true
	for wide: float in [240.0, 320.0, 420.0]:
		page.set_anchors_preset(Control.PRESET_TOP_LEFT)
		page.size = Vector2(wide, 180.0)
		for world: StringName in Campaign.worlds():
			page.turn_world(1)
			await wait_process_frames(2)
			var end := 0.0
			for at: int in Campaign.worlds().size():
				var tab := page.tab_of(at)
				assert_gte(tab.size.x, 32.0)
				assert_gte(tab.size.y, 32.0)
				assert_gte(tab.position.x, end)
				end = tab.end.x
				assert_lte(UiType.width(page.name_of_world(at, tab.size.x), UiFont.Cut.MICRO),
					tab.size.x, "%s is written in %d" % [Campaign.worlds()[at], int(wide)])
			assert_lte(end, wide - 46.0, "clear of the sound and pause buttons")
			var foot := page.tab_of(0).end.y
			for at: int in Campaign.count():
				var row := page.rect_of(at)
				assert_gte(row.size.y, 21.0, "%s, row %d" % [page.world(), at])
				assert_gte(row.position.y, foot - 0.01)
				foot = row.end.y
				assert_lte(UiType.width(page.title_of(at), UiFont.Cut.MICRO), row.size.x - 50.0)
			assert_lte(foot, 180.0, "the whole list is on the screen")


## The last phrasing of each line in the picture's plate, on the narrowest page.
func test_what_is_said_of_a_place_fits_its_picture() -> void:
	for world: StringName in Campaign.worlds():
		var page := _journey(world)
		var room := ChapterSelect.stage(Vector2(320.0, 180.0), true).size.x - 14.0
		for at: int in Campaign.count():
			for line: PackedStringArray in page.caption(at):
				assert_lte(UiType.width(line[-1], UiFont.Cut.MICRO), room, line[-1])
		page.free()


func _journey(world: StringName = Campaign.LAST_LIGHT) -> ChapterSelect:
	Campaign.reset()
	Campaign.journey = world
	return _page()


## A finger that comes down at `from` and is lifted at `to`.
func _finger(page: ChapterSelect, from: Vector2, to: Vector2 = Vector2.INF) -> void:
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	touch.position = from
	page._input(touch)
	if to != Vector2.INF:
		for step: int in 4:
			var drag := InputEventScreenDrag.new()
			drag.position = from.lerp(to, (step + 1.0) / 4.0)
			page._input(drag)
	var lifted := InputEventScreenTouch.new()
	lifted.position = to if to != Vector2.INF else from
	page._input(lifted)
	await wait_process_frames(2)


func _press(action: String) -> void:
	Input.action_press(action)
	await wait_process_frames(2)
	Input.action_release(action)
	await wait_process_frames(2)


func test_times_read_like_a_clock() -> void:
	assert_eq(ChapterSelect.format_time(62.44), "1:02.4")
	assert_eq(ChapterSelect.format_time(5.0), "0:05.0")
	assert_eq(ChapterSelect.format_time(3599.96), "60:00.0", "rounding carries")
	assert_eq(ChapterSelect.format_time(CampaignProgress.NO_TIME), "--")
