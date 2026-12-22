extends GutTest
## Gravity has one source. `get_gravity()` reads a project setting, the level
## grammar reads Tuning, and nothing but these tests would notice the two
## drifting apart: the prince would simply jump another arc than the one every
## level is proved with.

const FIGHTER_SOURCES := "res://scripts/duel"


## Falls the way the prince and the foes do, and writes down what it was told.
class Faller extends CharacterBody2D:
	var raw: Array[float] = []
	var pulls: Array[float] = []

	func _physics_process(_delta: float) -> void:
		raw.append(get_gravity().y)
		pulls.append(BodyGravity.of(self))


func test_the_project_setting_is_the_tuning() -> void:
	var setting: float = ProjectSettings.get_setting("physics/2d/default_gravity")
	assert_eq(setting, Tuning.GRAVITY, "re-run tools/configure_project.gd")


func test_a_body_is_pulled_in_full_from_its_first_tick() -> void:
	var body := Faller.new()
	add_child_autofree(body)
	await wait_physics_frames(5)
	assert_gt(body.pulls.size(), 2, "the body was stepped")
	for pull: float in body.pulls:
		assert_eq(pull, Tuning.GRAVITY)
	assert_eq(body.raw[-1], Tuning.GRAVITY, "the engine itself answers, past the first tick")


## Engine-side state does not survive a snapshot restore, so a duel that asked
## for it would desync (docs/netplay.md).
func test_the_duel_never_asks_the_engine() -> void:
	var read := 0
	for file: String in DirAccess.get_files_at(FIGHTER_SOURCES):
		if not file.ends_with(".gd"):
			continue
		read += 1
		var source := FileAccess.get_file_as_string(FIGHTER_SOURCES.path_join(file))
		for line: String in source.split("\n"):
			var code := line.get_slice("#", 0)
			assert_false(
				code.contains("get_gravity(") or code.contains("BodyGravity"), file + ": " + line)
	assert_gt(read, 5, "the duel's scripts were read")
