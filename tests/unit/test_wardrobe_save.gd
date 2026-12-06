extends GutTest
## The wardrobe survives a restart, and a bad file costs nothing worse than the
## defaults (scripts/player/wardrobe.gd).
##
## Every case runs against its own file under user://, never the real
## user://wardrobe.cfg: a test that rewrote what someone plays as would be a
## test with a side effect nobody asked for.
##
## With the stick the only figure, a look has one field. A save from when the
## prince and the heroine were choices names them; those fall back to the stick
## and nothing else is lost.

var _path := UserData.at("user://test_wardrobe_save.cfg")


func before_each() -> void:
	_remove()


func after_each() -> void:
	_remove()


func _remove() -> void:
	if FileAccess.file_exists(_path):
		DirAccess.remove_absolute(_path)


func _is_default(look: CharacterLook) -> bool:
	return look.equals(CharacterLook.new())


func test_the_default_is_the_stick() -> void:
	var look := CharacterLook.new()
	assert_eq(look.figure, CharacterLook.Figure.STICK)
	var art := PlayerArt.new()
	add_child_autofree(art)
	look.dress(art)
	assert_true(art.costume is StickCostume, "the default look is the stick")


func test_a_look_survives_save_and_load() -> void:
	var wardrobe := Wardrobe.open(_path)
	wardrobe.set_look(Wardrobe.PLAYER_ONE, CharacterLook.new())
	var two := CharacterLook.new()
	wardrobe.set_look(Wardrobe.PLAYER_TWO, two)
	assert_eq(wardrobe.save(), OK)

	var again := Wardrobe.open(_path)
	assert_true(_is_default(again.look(Wardrobe.PLAYER_ONE)), "player one")
	assert_true(again.look(Wardrobe.PLAYER_TWO).equals(two), "player two")


func test_a_look_is_handed_out_as_a_copy() -> void:
	var wardrobe := Wardrobe.open(_path)
	var copy := wardrobe.look(Wardrobe.PLAYER_ONE)
	copy.set_index("figure", 99)
	assert_true(_is_default(wardrobe.look(Wardrobe.PLAYER_ONE)),
		"only set_look() changes what is kept")


func test_a_missing_file_is_the_defaults() -> void:
	var wardrobe := Wardrobe.new()
	wardrobe.path = _path
	assert_false(wardrobe.load_from_disk(), "there was nothing to load")
	assert_true(_is_default(wardrobe.look(Wardrobe.PLAYER_ONE)))
	assert_true(_is_default(wardrobe.look(Wardrobe.PLAYER_TWO)))


func test_a_file_that_does_not_parse_is_the_defaults() -> void:
	var file := FileAccess.open(_path, FileAccess.WRITE)
	file.store_string("[player_one\nfigure = = \"stick\n\u0000ÿ garbage {{{")
	file.close()
	var wardrobe := Wardrobe.new()
	wardrobe.path = _path
	assert_false(wardrobe.load_from_disk(), "a corrupt file is not a loaded one")
	# ConfigFile logs the parse error itself. It is the expected one, and it is
	# the only one: the wardrobe adds no error of its own for a player to see.
	assert_engine_error("ConfigFile parse error", "the engine noticed the corruption")
	assert_eq(get_errors().size(), 1, "and nothing else went wrong")
	assert_true(_is_default(wardrobe.look(Wardrobe.PLAYER_ONE)))
	assert_true(_is_default(wardrobe.look(Wardrobe.PLAYER_TWO)))


func test_a_retired_figure_falls_back_to_the_stick() -> void:
	# A save from when the prince and the heroine were choices.
	var file := ConfigFile.new()
	file.set_value("player_one", "figure", "heroine")
	file.set_value("player_one", "outfit", "tartan")
	file.set_value("somebody_else", "figure", "prince") # an unknown section
	assert_eq(file.save(_path), OK)

	var look := Wardrobe.open(_path).look(Wardrobe.PLAYER_ONE)
	assert_true(_is_default(look), "the heroine is the stick now, and the tartan is no body")
	assert_true(_is_default(Wardrobe.open(_path).look(Wardrobe.PLAYER_TWO)),
		"a missing section is the default")


func test_the_file_names_ids_not_positions() -> void:
	var wardrobe := Wardrobe.open(_path)
	wardrobe.save()
	var file := ConfigFile.new()
	assert_eq(file.load(_path), OK)
	assert_eq(file.get_value("player_one", "figure"), "stick")
