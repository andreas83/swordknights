extends GutTest
## The age gate (scripts/core/player_age.gd, scripts/ui/age_note.gd): asked
## once, before the blood, and what is too much for the answer cannot be had --
## not from the first start's question, not from the settings page, and not from
## a save that already said BRUTAL.

const MENU := preload("res://scenes/menu.tscn")

var _path := UserData.at("user://test_age.cfg")
var _gore := UserData.at("user://test_age_gore.cfg")


func before_each() -> void:
	Gore.reset()
	PlayerAge.reset()


func after_each() -> void:
	Gore.reset()
	PlayerAge.reset()
	for action: String in ["jump", "move_up", "move_down", "move_left"]:
		Input.action_release(action)
	for path: String in [_path, _gore]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func test_the_lower_of_two_possible_ages_counts() -> void:
	for said: Array in [[2007, Gore.Amount.BRUTAL], [2008, Gore.Amount.STANDARD],
			[2009, Gore.Amount.STANDARD], [2010, Gore.Amount.OFF], [2026, Gore.Amount.OFF]]:
		assert_eq(PlayerAge.most_gore(said[0], 2026), said[1], "born %d, in 2026" % said[0])


func test_an_answer_is_kept_and_a_bad_one_is_asked_again() -> void:
	assert_false(PlayerAge.load_saved(_path), "no file")
	assert_true(PlayerAge.is_unasked())
	assert_true(Gore.is_off(), "nobody has said they may see any")
	assert_eq(PlayerAge.answer(1980), OK)
	assert_true(Gore.is_brutal())
	PlayerAge.reset()
	assert_true(PlayerAge.load_saved(_path), "read back")
	assert_false(PlayerAge.is_unasked())
	for bad: Variant in ["1980", 12, PlayerAge.this_year() + 1, true]:
		var file := ConfigFile.new()
		file.set_value(PlayerAge.SECTION, "born", bad)
		file.save(_path)
		assert_false(PlayerAge.load_saved(_path), "%s is no year" % str(bad))
		assert_true(PlayerAge.is_unasked() and Gore.is_off())


func test_a_saved_brutal_does_not_outrank_the_age() -> void:
	Gore.load_saved(_gore)
	Gore.choose(Gore.Amount.BRUTAL)
	Gore.load_saved(_gore)
	PlayerAge.load_saved(_path)
	PlayerAge.answer(PlayerAge.this_year() - 17)
	assert_eq(Gore.level(), Gore.Amount.STANDARD)
	Gore.choose(Gore.Amount.BRUTAL)
	assert_eq(Gore.level(), Gore.Amount.STANDARD, "nor can it be chosen")


func test_the_settings_step_only_through_what_is_allowed() -> void:
	Gore.load_saved(_gore)
	for most: int in Gore.Amount.values():
		Gore.allow(most as Gore.Amount)
		var seen := {}
		for _i: int in 6:
			Gore.choose(Gore.next(1))
			seen[Gore.level()] = true
		assert_eq(seen.size(), most + 1, "up to %s" % Gore.word(most as Gore.Amount))
		assert_true(seen.has(most))


func test_a_grown_player_is_asked_both_and_one_press_answers_one() -> void:
	var menu := await _first_start()
	var age := menu.get_node(^"AgeNote") as AgeNote
	var blood := menu.get_node(^"GoreNote") as GoreNote
	assert_true(age.visible and not blood.visible, "the age first, alone")
	await _press("jump")
	assert_true(age.visible, "a press before the year was touched is no answer")
	assert_true(PlayerAge.is_unasked())
	await _press("move_left")
	assert_eq(age.year(), PlayerAge.this_year() - 1, "left is a year back")
	for _i: int in 4:
		await _press("move_down")
	assert_eq(age.year(), PlayerAge.this_year() - 41, "down is ten")
	await _press("move_up")
	assert_eq(age.year(), PlayerAge.this_year() - 31, "and up ten on")
	await _press("jump")
	assert_false(age.visible, "answered")
	assert_true(blood.visible, "and the same press did not answer the next page")
	assert_eq(blood.pointed_at(), Gore.Amount.BRUTAL)


func test_the_young_are_not_asked_about_blood() -> void:
	var menu := await _first_start()
	var age := menu.get_node(^"AgeNote") as AgeNote
	age.step(-10)
	await _press("jump")
	assert_false(age.visible)
	assert_false((menu.get_node(^"GoreNote") as GoreNote).visible, "there is one answer")
	assert_false(Gore.is_unasked(), "and it was given for them")
	assert_true(Gore.is_off())


func test_the_nearly_grown_are_not_offered_brutal() -> void:
	var menu := await _first_start()
	(menu.get_node(^"AgeNote") as AgeNote).step(-17)
	await _press("jump")
	var blood := menu.get_node(^"GoreNote") as GoreNote
	assert_true(blood.visible)
	assert_eq(blood.offered(), [Gore.Amount.STANDARD, Gore.Amount.OFF] as Array[Gore.Amount])
	assert_eq(blood.pointed_at(), Gore.Amount.STANDARD)


func test_it_can_be_answered_by_thumb_alone() -> void:
	var menu := await _first_start()
	var age := menu.get_node(^"AgeNote") as AgeNote
	for i: int in [0, 0, 0, 1, 2, 2]:
		assert_true(age.tap(age.rect_of(i).get_center()))
	assert_eq(age.year(), PlayerAge.this_year() - 29)
	assert_true(age.tap(age.rect_of(AgeNote.STEPS.size()).get_center()), "the year is OK")
	assert_false(age.visible)
	assert_true(Gore.most() == Gore.Amount.BRUTAL)


func _first_start() -> MenuScene:
	Gore.load_saved(_gore)
	PlayerAge.load_saved(_path)
	var menu := MENU.instantiate() as MenuScene
	menu.quit_app = func() -> void: pass
	add_child_autofree(menu)
	await wait_process_frames(3)
	return menu


func _press(action: String) -> void:
	Input.action_press(action)
	await wait_process_frames(2)
	Input.action_release(action)
	await wait_process_frames(2)
