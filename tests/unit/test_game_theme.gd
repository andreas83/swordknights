extends GutTest
## A theme is a ramp, the atlas baked from it and a recipe (scripts/core/
## game_theme.gd), and GameTheme.use() sets all of it or none.
##
## Held here: every theme in the catalogue is whole -- its files are there,
## its ramp is a whole ramp, its recipe names only tones and silhouettes that
## exist, and its atlas is the reference's shape, because the TileSet's
## collision and custom data are laid over the reference's cells and a theme
## repaints the cells without moving them. And that use() changes the ramp,
## the atlas and the skyline together, refuses a theme it does not know with
## nothing changed, and reset() puts the reference back.
##
## The run's hook fails a test that ends themed (tests/death_watch.gd);
## after_each puts the reference back so that none of these does.

## And the player's side of it: the choice is a save that outlives the build
## that wrote it, the THEME row of the settings page chooses without touching
## the standing title, and closing the page is what uses the choice.

const SKYLINES: Array[StringName] = [&"domes", &"towers"]
const MENU := preload("res://scenes/menu.tscn")
const BOOT := preload("res://scripts/core/boot.gd")


func after_each() -> void:
	# A title a test left running answers every input a later test sends
	# (test_boot_scene.gd says what that once did).
	var running := get_tree().current_scene
	if running is MenuScene:
		running.queue_free()
		await wait_process_frames(1)
	GameTheme.reset()
	if FileAccess.file_exists(UserData.at(GameTheme.PATH)):
		DirAccess.remove_absolute(UserData.at(GameTheme.PATH))


func _atlas_in_use() -> Texture2D:
	return (Level.TILE_SET.get_source(0) as TileSetAtlasSource).texture


func test_every_theme_in_the_catalogue_is_whole() -> void:
	assert_has(GameTheme.CATALOGUE, GameTheme.REFERENCE, "the reference is a theme")
	var reference := (load("res://assets/tiles.png") as Texture2D).get_size()
	for id: StringName in GameTheme.ids():
		var entry: Dictionary = GameTheme.CATALOGUE[id]
		var atlas := load(String(entry["atlas"])) as Texture2D
		assert_not_null(atlas, "%s: its atlas loads" % id)
		if atlas != null:
			assert_eq(atlas.get_size(), reference,
				"%s: its atlas has the reference's cells, which the TileSet is laid over" % id)
		assert_has(SKYLINES, entry["skyline"], "%s: a skyline ParallaxSky can build" % id)
		var sky: Array = entry["sky"]
		assert_true(sky.is_empty() or sky.size() == Palette.SKY_OFFSETS.size(),
			"%s: no bands of its own, or all four" % id)
		for band: StringName in sky:
			assert_has(Palette.TONES, band, "%s: a sky band is a tone of the palette" % id)
		assert_true(GameTheme.use(id), "%s: and it can be used" % id)
		assert_eq(GameTheme.current, id)


func test_using_a_theme_sets_its_ramp_its_atlas_and_its_skyline() -> void:
	var reference_atlas := _atlas_in_use()
	var reference_ink := Palette.ink
	assert_true(GameTheme.use(&"city_night"))
	assert_false(GameTheme.is_reference())
	assert_ne(Palette.ink, reference_ink, "the ramp is the city's")
	assert_eq(_atlas_in_use().resource_path, "res://themes/city_night/tiles.png",
		"the one TileSet draws the city's atlas")
	var sky := ParallaxSky.new()
	add_child_autofree(sky)
	var block: Dictionary = sky._layers[0][0]
	assert_true(block.has("lights"), "and the skyline is built of lit towers")
	GameTheme.reset()
	assert_true(GameTheme.is_reference(), "reset is the reference again")
	assert_eq(_atlas_in_use(), reference_atlas, "with its atlas")
	assert_eq(Palette.ink, reference_ink, "and its ramp")


func test_the_reference_skyline_has_no_towers_in_it() -> void:
	var sky := ParallaxSky.new()
	add_child_autofree(sky)
	var house: Dictionary = sky._layers[0][0]
	assert_false(house.has("lights"), "the Alcazar keeps its domes")


func test_the_shadow_solve_reads_the_atlas_of_the_theme_in_use() -> void:
	var before := Level.atlas_image()
	GameTheme.use(&"city_night")
	var city := Level.atlas_image()
	assert_ne(city.get_data(), before.get_data(),
		"a rail there is not shaped as a balustrade here, and casts its own shadow")
	GameTheme.reset()
	assert_eq(Level.atlas_image().get_data(), before.get_data(), "and back")


func test_a_theme_there_is_none_of_is_refused_with_nothing_changed() -> void:
	var atlas := _atlas_in_use()
	assert_false(GameTheme.use(&"atlantis"))
	assert_push_error("no theme 'atlantis'")
	assert_true(GameTheme.is_reference())
	assert_eq(_atlas_in_use(), atlas)


## --- the player's choice ---

func test_the_choice_is_kept_and_a_theme_this_build_has_not_is_the_default() -> void:
	assert_eq(GameTheme.saved_choice(), GameTheme.DEFAULT, "nothing saved is the default")
	assert_eq(GameTheme.save_choice(&"alcazar"), OK)
	assert_eq(GameTheme.saved_choice(), &"alcazar", "kept, though it is not the default")
	assert_true(GameTheme.is_reference(), "and keeping a choice is not using it")
	GameTheme.save_choice(&"atlantis")
	assert_eq(GameTheme.saved_choice(), GameTheme.DEFAULT,
		"a save from a build with a theme this one lacks does not strand the player")


func test_the_choice_steps_round_the_catalogue_both_ways() -> void:
	var all := GameTheme.ids()
	assert_gt(all.size(), 1, "there is something to choose between")
	assert_eq(GameTheme.step(all[0], 1), all[1])
	assert_eq(GameTheme.step(all[0], -1), all[-1], "left of the first is the last")
	assert_eq(GameTheme.step(all[-1], 1), all[0], "and right of the last is the first")


func test_boot_uses_the_saved_choice() -> void:
	GameTheme.save_choice(&"city_night")
	var boot: Node = BOOT.new()
	autofree(boot)
	boot.call(&"_use_the_theme_asked_for")
	assert_eq(GameTheme.current, &"city_night", "the game starts in the theme the player chose")


func test_a_first_start_is_in_the_city() -> void:
	var boot: Node = BOOT.new()
	autofree(boot)
	boot.call(&"_use_the_theme_asked_for")
	assert_eq(GameTheme.current, &"city_night", "nothing chosen yet: City Night")


func test_the_alcazar_chosen_is_the_alcazar_kept() -> void:
	GameTheme.save_choice(&"alcazar")
	var boot: Node = BOOT.new()
	autofree(boot)
	boot.call(&"_use_the_theme_asked_for")
	assert_true(GameTheme.is_reference(), "the default does not outrank a choice")


func _row(panel: SettingsPanel, id: String) -> int:
	var rows := panel.rows()
	for index: int in rows.size():
		if String(rows[index]["id"]) == id:
			return index
	return -1


## The title, with nothing behind its QUIT.
func _title() -> MenuScene:
	var menu := MENU.instantiate() as MenuScene
	menu.quit_app = func() -> void: pass
	return menu


func _menu_on_the_theme_row() -> MenuScene:
	var menu := _title()
	add_child_autofree(menu)
	var panel: SettingsPanel = menu._settings
	panel.turn_to(SettingsPanel.GAME)
	panel.move(_row(panel, "theme") - panel.index())
	assert_eq(String(panel.rows()[panel.index()]["id"]), "theme", "the page has a THEME row")
	return menu


## A touch, as the engine hands it to _input, already in canvas units.
func _touch(screen: Control, at: Vector2) -> void:
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	touch.position = at
	screen._input(touch)


func test_the_theme_row_chooses_without_touching_the_standing_title() -> void:
	var menu := _menu_on_the_theme_row()
	var panel: SettingsPanel = menu._settings
	assert_eq(panel.chosen_theme(), GameTheme.REFERENCE, "it starts on the theme in use")
	panel.adjust(1)
	assert_eq(panel.chosen_theme(), &"city_night", "right is the next theme")
	assert_true(GameTheme.is_reference(), "and the title it is drawn over is not re-lit under it")
	panel.confirm()
	assert_eq(panel.chosen_theme(), GameTheme.REFERENCE, "JUMP steps on too, round to the first")


## A title that is the tree's running scene, as the boot leaves it, with the
## settings page open and drawn so its rows can be tapped.
func _running_title() -> MenuScene:
	var menu := _title()
	get_tree().root.add_child(menu)
	get_tree().current_scene = menu
	await wait_process_frames(3)
	menu._open_settings()
	menu._settings.turn_to(SettingsPanel.GAME)
	await wait_process_frames(3)
	return menu


## The whole of it as a thumb does it: tap THEME, tap it again for the next
## one, tap BACK twice. The title that stood in the old theme is gone at once
## and another stands in the new one -- and the page, which finishes handling
## the tap after it has left the tree with its title, still had a viewport to
## tell (TouchControls.tapped() asks for it first; an error there is GUT's to
## fail this on).
func test_a_running_title_is_built_again_in_the_theme_tapped() -> void:
	var menu: MenuScene = await _running_title()
	var first := menu.get_instance_id()
	var panel: SettingsPanel = menu._settings
	var theme_row := panel.row_rect(_row(panel, "theme")).get_center()
	var back_row := panel.row_rect(_row(panel, "back")).get_center()
	_touch(panel, theme_row)
	_touch(panel, theme_row)
	assert_eq(panel.chosen_theme(), &"city_night", "the second tap on THEME is the next theme")
	_touch(panel, back_row)
	_touch(panel, back_row)
	assert_false(menu.is_inside_tree(), "the title that stood in the old theme is taken down")
	await wait_process_frames(3)

	var rebuilt := get_tree().current_scene
	assert_true(rebuilt is MenuScene, "a title is running")
	assert_false(is_instance_id_valid(first), "and it is not the one that stood in the old theme")
	assert_eq(GameTheme.current, &"city_night", "it was built in the theme tapped")
	assert_eq(GameTheme.saved_choice(), &"city_night", "which is kept for the next start")
	var wall := (rebuilt as MenuScene)._wall
	await wait_process_frames(1)
	assert_gt(wall.hanging().size(), 0, "the title has its picture")
	for picture: Dictionary in wall.hanging():
		assert_string_contains(String(picture["path"]), "city_night", "and it is the city's")


func test_closing_the_page_on_the_theme_in_use_changes_nothing() -> void:
	var menu: MenuScene = await _running_title()
	var version := Palette.version
	menu._settings.back()
	await wait_process_frames(3)
	assert_eq(get_tree().current_scene, menu, "the same title is still standing")
	assert_eq(Palette.version, version, "no ramp is applied again for nothing")
	assert_false(FileAccess.file_exists(UserData.at(GameTheme.PATH)), "and nothing is saved")


## A menu something else holds cannot be built again, so the theme is not set
## under it: that is the palette's one rule, and it holds here too.
func test_a_title_that_is_not_the_running_scene_keeps_its_theme() -> void:
	var menu := _menu_on_the_theme_row()
	menu._open_settings()
	menu._settings.adjust(1)
	menu._settings.back()
	await wait_process_frames(3)
	assert_true(GameTheme.is_reference(), "no theme is set under a scene left standing")
	assert_false(FileAccess.file_exists(UserData.at(GameTheme.PATH)), "and nothing is saved")


## The rule is "never under a standing scene", and a rule gets broken. A sky
## that was built as one skyline and is asked to draw as the other must draw
## what it built: it once read the theme again on every frame, found none of
## a tower's parts in a house, and failed ninety-six times a frame.
func test_a_sky_left_standing_through_a_theme_change_draws_what_it_built() -> void:
	var sky := ParallaxSky.new()
	add_child_autofree(sky)
	await wait_process_frames(2)
	GameTheme.use(&"city_night")
	await wait_process_frames(3)
	assert_false((sky._layers[0][0] as Dictionary).has("lights"), "still the houses it built")
	# And one sky, not the reference's houses under the city's: its bands are
	# still mixed from the sky's stops, where the city names four tones.
	assert_eq(sky.sky_at(0.0, Vector2(320.0, 180.0)), Palette.sky_stops[1],
		"under the sky it was built with")
	# The verdict is GUT's: a script error in _draw fails the test.
