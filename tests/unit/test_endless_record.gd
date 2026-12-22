extends GutTest
## The deepest descent is kept: written when the door is reached, only when it
## is deeper, and read back whatever the file holds. Seen to fail with the
## level_completed connection taken out of GeneratedGame.

const SCENE := preload("res://scenes/generated_game.tscn")

var _at := ""


func before_each() -> void:
	_at = UserData.at("user://endless-record-test.cfg")
	_forget()


func after_each() -> void:
	_forget()


func _forget() -> void:
	if FileAccess.file_exists(_at):
		DirAccess.remove_absolute(_at)


func test_only_a_deeper_descent_is_kept() -> void:
	var record := EndlessRecord.open(_at)
	assert_eq(record.best, 0, "nothing yet")
	assert_true(record.escaped(2, 77))
	assert_false(record.escaped(2, 88), "as deep is not deeper")
	assert_false(record.escaped(1, 99))
	var again := EndlessRecord.open(_at)
	assert_eq(again.best, 2, "it outlives the run")
	assert_eq(again.best_seed, 77, "with the seed that began it")


func test_a_broken_file_is_no_record() -> void:
	for text: String in ["not a config [", "[endless]\nbest=\"nine\"\nseed=[]\n",
			"[endless]\nbest=-4\n"]:
		var file := FileAccess.open(_at, FileAccess.WRITE)
		file.store_string(text)
		file.close()
		assert_eq(EndlessRecord.open(_at).best, 0, text.c_escape())
	# The first of them is not a config file at all, and the engine says so.
	for error: Object in get_errors():
		error.set(&"handled", true)


func test_reaching_the_door_records_the_depth() -> void:
	var endless := SCENE.instantiate() as GeneratedGame
	endless.seed_override = 2024
	endless.record_path = _at
	add_child_autofree(endless)
	await wait_physics_frames(3)
	assert_eq(endless._readout.headline(), "RUIN 1", "no best to show before the first")
	endless._game._complete()
	assert_eq(EndlessRecord.open(_at).best, 1, "saved at the door, before any press")
	assert_eq(EndlessRecord.open(_at).best_seed, 2024)
	assert_string_contains(endless._readout.headline(), "BEST 1")


func test_a_player_is_not_shown_the_generators_numbers() -> void:
	var readout := GeneratedGame.Readout.new()
	readout.seed_value = 5
	readout.bench = false
	assert_eq(readout.small_print(), "SEED 5", "the seed, and nothing else")
	readout.bench = true
	assert_string_contains(readout.small_print(), "COLS")
	readout.free()
