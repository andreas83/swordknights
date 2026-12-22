extends GutTest
## How much blood is the player's to say (scripts/core/gore.gd): BRUTAL until
## they say otherwise, asked once on the first start, changed on the settings
## page, and obeyed by both files that draw a wound.
##
## OFF is the promise worth the most here. It is made to somebody who does not
## want to see this, so it is held against everything that spills: a duel's
## kill, a foe's, the prince's wound and his death.

const MENU := preload("res://scenes/menu.tscn")
const GAME := preload("res://scenes/game.tscn")
const STRIP := "res://levels/duel_zones.txt"

var _path := UserData.at("user://test_gore.cfg")


func before_each() -> void:
	Gore.reset()


func after_each() -> void:
	Gore.reset()
	for action: String in ["jump", "attack", "move_down"]:
		Input.action_release(action)
	if FileAccess.file_exists(_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_path))


## --- the choice --------------------------------------------------------------

func test_brutal_until_told_otherwise_and_the_answer_is_kept() -> void:
	assert_eq(Gore.level(), Gore.Amount.BRUTAL, "the default, with nothing loaded")
	assert_false(Gore.is_unasked(), "and nothing to ask until a boot has looked")
	assert_false(Gore.load_saved(_path), "no file")
	assert_true(Gore.is_unasked(), "so the first start asks")
	assert_eq(Gore.level(), Gore.Amount.BRUTAL)
	for level: int in Gore.Amount.values():
		assert_eq(Gore.choose(level as Gore.Amount), OK)
		assert_false(Gore.is_unasked(), "answered")
		Gore.reset()
		assert_true(Gore.load_saved(_path), "read back")
		assert_eq(Gore.level(), level, "%s survives the app being closed"
			% Gore.word(level as Gore.Amount))
		assert_false(Gore.is_unasked(), "and is not asked again")


func test_an_unreadable_answer_is_asked_again() -> void:
	for bad: Variant in ["LOTS", 1, true, ""]:
		var file := ConfigFile.new()
		file.set_value(Gore.SECTION, "level", bad)
		file.save(_path)
		assert_false(Gore.load_saved(_path), "%s is no answer" % str(bad))
		assert_true(Gore.is_unasked(), "so it is asked")
		assert_eq(Gore.level(), Gore.Amount.BRUTAL)


## --- what is drawn -----------------------------------------------------------

func test_the_duel_spills_what_was_asked_for() -> void:
	var spilled := {}
	for level: int in Gore.Amount.values():
		Gore.use(level as Gore.Amount)
		var field := _field()
		field.spill(_floor_spot(field), 0, 300, 1)
		spilled[level] = field.total()
		field.tick(304)
		assert_eq(field.flying().size() > 0, level != Gore.Amount.OFF,
			"%s: in the air" % Gore.word(level as Gore.Amount))
	assert_eq(spilled[Gore.Amount.OFF], 0, "OFF: not a drop, not a pool")
	assert_eq(spilled[Gore.Amount.STANDARD], GoreField.DROPS_PER_KILL + 2)
	assert_eq(spilled[Gore.Amount.BRUTAL], GoreField.BRUTAL_DROPS_PER_KILL + 2)
	var pulses := 0
	for n: int in GoreField.BRUTAL_PULSES:
		pulses += n
	assert_eq(pulses, GoreField.BRUTAL_DROPS_PER_KILL, "the pulses add up to the count")


## Twice the drops did not show on a phone while each was still one pixel.
func test_a_brutal_drop_leaves_a_thicker_mark() -> void:
	var area := {}
	for level: Gore.Amount in [Gore.Amount.STANDARD, Gore.Amount.BRUTAL]:
		Gore.use(level)
		var field := _field()
		field.spill(_floor_spot(field), 0, 300, 1)
		var marks := 0
		area[level] = 0.0
		for list: Array in field._drops:
			for drop: Dictionary in list:
				for rect: Rect2 in drop["rects"]:
					area[level] += rect.get_area()
					marks += 1
		assert_gt(marks, 0, "%s left marks" % Gore.word(level))
	assert_gt(area[Gore.Amount.BRUTAL], area[Gore.Amount.STANDARD] * 3.0,
		"well over the doubling that the count alone would give")


func test_brutal_keeps_the_zones_bound_and_can_be_taken_back() -> void:
	var field := _field()
	var at := _floor_spot(field)
	for i: int in 30:
		field.spill(at, i % 2, 1000 + i * 150, 1)
	assert_lte(field.count_in(2), GoreField.MAX_PER_ZONE)
	field.clear()
	field.spill(at, 0, 300, 1)
	field.wipe(0, 300)
	assert_eq(field.total(), 0, "a kill the host never had leaves nothing")


func test_the_adventure_bleeds_what_was_asked_for() -> void:
	var game := await _game()
	var blood := game.blood
	var burst := {}
	for level: int in Gore.Amount.values():
		Gore.use(level as Gore.Amount)
		blood.clear()
		var foe := _foe(game)
		blood.bleed_for(foe)
		assert_eq(blood.kills, 1, "%s: the kill counts" % Gore.word(level as Gore.Amount))
		blood.spatter()
		burst[level] = blood.drops_in_flight()
		assert_eq(blood.pool_count(), 0 if level == Gore.Amount.OFF else 1)
		blood.prince_down()
		assert_eq(blood.pool_count(), 0 if level == Gore.Amount.OFF else 2)
	assert_eq(burst[Gore.Amount.OFF], 0, "OFF: nothing thrown by a kill or a wound")
	assert_eq(burst[Gore.Amount.STANDARD], Bloodshed.KILL_DROPS + Bloodshed.HURT_DROPS)
	assert_eq(burst[Gore.Amount.BRUTAL],
		Bloodshed.BRUTAL_KILL_DROPS + Bloodshed.BRUTAL_HURT_DROPS)
	Gore.use(Gore.Amount.OFF)
	blood.clear()
	blood.bleed_for(_foe(game))
	blood.prince_down()
	await wait_physics_frames(30)
	assert_eq(blood.stain_count(), 0, "OFF: and nothing lands later")


## --- the settings page ---------------------------------------------------------

func test_the_settings_page_turns_and_sets_it() -> void:
	Gore.load_saved(_path)
	var panel := SettingsPanel.new()
	add_child_autofree(panel)
	await wait_process_frames(3)
	assert_eq(_row(panel, "gore"), -1, "SOUND is sound")
	var tabs := panel.row_rect(0)
	assert_true(tabs.has_area(), "the pages' names were drawn")
	assert_true(panel.tap(tabs.position + tabs.size * Vector2(0.75, 0.5)))
	assert_eq(panel.page(), SettingsPanel.GAME, "one tap on GAME opens it")
	assert_eq(_row(panel, "music"), -1)
	await wait_process_frames(3)
	assert_true(panel.tap(tabs.position + tabs.size * Vector2(0.25, 0.5)))
	assert_eq(panel.page(), SettingsPanel.SOUND, "and one on SOUND goes back")
	panel.adjust(1)
	assert_eq(panel.page(), SettingsPanel.GAME, "as right does, on the names")
	assert_eq(panel.jump_word(), "TURN")

	var at := _row(panel, "gore")
	assert_gt(at, 0, "GAME has the row")
	panel.move(at - panel.index())
	panel.adjust(-1)
	assert_eq(Gore.level(), Gore.Amount.STANDARD, "left is less")
	panel.adjust(-1)
	assert_eq(Gore.level(), Gore.Amount.OFF)
	panel.confirm()
	assert_eq(Gore.level(), Gore.Amount.STANDARD, "JUMP steps on")
	Gore.reset()
	Gore.load_saved(_path)
	assert_eq(Gore.level(), Gore.Amount.STANDARD, "and each step was saved")


func test_every_setting_is_on_one_page_and_both_have_a_way_back() -> void:
	var panel := SettingsPanel.new()
	add_child_autofree(panel)
	var seen: Array[String] = []
	for page: int in SettingsPanel.PAGE_NAMES.size():
		panel.turn_to(page)
		var ids: Array[String] = []
		for row: Dictionary in panel.rows():
			ids.append(String(row["id"]))
		assert_eq(ids.front(), "page")
		assert_eq(ids.back(), "back")
		seen.append_array(ids.slice(1, -1))
	for id: String in ["master", "music", "sfx", "mute", "gore", "haptics", "warnings", "theme"]:
		assert_eq(seen.count(id), 1, "%s is somewhere, once" % id)


## --- the first start -------------------------------------------------------------

## The boot scene, short of leaving for the title: what it loads, it loads in
## _ready.
class StayingBoot extends "res://scripts/core/boot.gd":
	func _go() -> void:
		pass


func test_the_boot_is_what_looks_for_an_answer() -> void:
	var saved := UserData.at("user://gore.cfg")
	assert_false(FileAccess.file_exists(saved), "a first start")
	add_child_autofree(StayingBoot.new())
	assert_true(Gore.is_unasked(), "booted with no answer: the title will ask")
	Gore.choose(Gore.Amount.OFF)
	Gore.reset()
	add_child_autofree(StayingBoot.new())
	assert_eq(Gore.level(), Gore.Amount.OFF, "booted again: the answer is in use")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(saved))
	PlayerAge.reset()
	GameTheme.reset()
	Assist.reset()


func test_the_first_start_asks_once_and_covers_the_title() -> void:
	Gore.load_saved(_path)
	var menu := await _menu()
	var note := menu.get_node(^"GoreNote") as GoreNote
	assert_true(note.visible, "nothing saved: the question is up")
	assert_eq(note.pointed_at(), Gore.Amount.BRUTAL, "on the default")
	assert_false(menu.tap(Vector2(160.0, 90.0)), "the title under it takes no tap")
	var before := menu.index()
	Input.action_press("move_down")
	await wait_process_frames(2)
	Input.action_release("move_down")
	assert_eq(note.pointed_at(), Gore.Amount.STANDARD, "down is the next answer")
	assert_eq(menu.index(), before, "and the list behind it stays where it was")
	await wait_process_frames(2)
	Input.action_press("jump")
	await wait_process_frames(3)
	Input.action_release("jump")
	assert_false(note.visible, "answered, and gone")
	assert_eq(Gore.level(), Gore.Amount.STANDARD)
	assert_true(FileAccess.file_exists(_path), "saved")
	assert_true(menu.is_inside_tree(), "the press opened nothing behind it")
	menu.free()

	Gore.reset()
	Gore.load_saved(_path)
	var again := await _menu()
	assert_false((again.get_node(^"GoreNote") as GoreNote).visible, "the second start does not ask")


func test_the_note_is_answered_by_tap_and_back_closes_the_app() -> void:
	Gore.load_saved(_path)
	var quits := [0]
	var menu := await _menu(func() -> void: quits[0] += 1)
	var note := menu.get_node(^"GoreNote") as GoreNote
	menu.notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	assert_eq(quits[0], 1, "Back is out, as on the title")
	assert_true(Gore.is_unasked(), "and answers nothing")
	var off := GoreNote.ORDER.find(Gore.Amount.OFF)
	assert_true(note.tap(note.row_rect(off).get_center()))
	assert_true(note.visible, "the first tap selects")
	assert_true(note.tap(note.row_rect(off).get_center()))
	assert_eq(Gore.level(), Gore.Amount.OFF, "the second chooses")
	assert_false(note.visible)


## --- helpers ----------------------------------------------------------------------

func _menu(quit_app: Callable = func() -> void: pass) -> MenuScene:
	var menu := MENU.instantiate() as MenuScene
	menu.quit_app = quit_app
	add_child_autofree(menu)
	await wait_process_frames(3)
	return menu


func _field() -> GoreField:
	var field := GoreField.new()
	add_child_autofree(field)
	field.setup(ZoneStrip.from_manifest(STRIP))
	return field


func _floor_spot(field: GoreField) -> Vector2:
	var strip := field.strip
	var x := strip.zone_left(2) + strip.zone_width() * 0.5
	return Vector2(x, strip.ground_row(floori(x / ZoneStrip.TILE)) * ZoneStrip.TILE)


func _game() -> Game:
	var data := AsciiLevel.new()
	data.parse("; gore\n%s####################\n####################\n"
		% "....................\n".repeat(8))
	data.spawn_point = Vector2i(3, 7)
	data.entities.append({"kind": "patrol", "cell": Vector2i(12, 7)})
	var game := GAME.instantiate() as Game
	game.level_source = data
	add_child_autofree(game)
	await wait_physics_frames(3)
	game.player.set_physics_process(false)
	return game


func _foe(game: Game) -> Foe:
	for node: Node in game.entities().get_children():
		if node is Foe:
			return node as Foe
	fail_test("no foe was placed")
	return null


func _row(panel: SettingsPanel, id: String) -> int:
	for row: int in panel.rows().size():
		if String(panel.rows()[row]["id"]) == id:
			return row
	return -1
