extends GutTest
## The guards' strike (Strike, Picket).
##
## Held here: a chapter finished without a guard dying sits the next one's guards
## down, and one finished with blood does not; a guard killed before a torch is
## still dead when the run is picked up; on strike they are neither stepped nor
## dangerous and can be walked past; they sit down again after a respawn; one
## blow ends it for all of them, for good; the beasts, the Glassbearers and the King
## work on; and every chapter's own recorded clear run still reaches the door.

const DeathWatch := preload("res://tests/death_watch.gd")
const GAME_SCENE := "res://scenes/game.tscn"
const POSTS := """; Posts





  @    t     p         w         D
###################################
"""
const CampaignRun := preload("res://tests/unit/test_campaign_run.gd")
const TORCH := Vector2i(7, 5)
const CHAPTERS: Array[String] = [
	"level_01", "chapter_02", "chapter_03", "chapter_04", "chapter_05",
]


class ScriptedInput extends PlayerInput:
	var bits := 0

	func poll() -> void:
		apply_bits(bits)


var _progress := UserData.at("user://test_strike.cfg")
var _file := UserData.at("user://test_strike.txt")
var _game: Game
var _input: ScriptedInput


func before_each() -> void:
	var file := FileAccess.open(_file, FileAccess.WRITE)
	file.store_string(POSTS)
	file.close()
	var entries: Array[Dictionary] = []
	for id: String in ["one", "two"]:
		entries.append({"id": id, "numeral": "I", "title": id, "epigraph": "",
			"time": "afternoon", "file": _file, "finale": false})
	Campaign.use_for_test(entries)


func after_each() -> void:
	Campaign.reset()
	for path: String in [_progress, _file]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


func _campaign(at: int) -> CampaignGame:
	Campaign.selected = at
	var scene := load("res://scenes/campaign_game.tscn") as PackedScene
	var campaign := scene.instantiate() as CampaignGame
	campaign.progress_path = _progress
	add_child_autofree(campaign)
	_game = campaign.game()
	await wait_physics_frames(2)
	return campaign


func _play(data: AsciiLevel) -> void:
	_game = (load(GAME_SCENE) as PackedScene).instantiate() as Game
	_game.level_source = data
	_game.on_strike = true
	add_child_autofree(_game)
	_input = ScriptedInput.new()
	_game.player.input = _input
	await wait_physics_frames(3)


func _posts() -> void:
	var data := AsciiLevel.new()
	data.parse(POSTS)
	assert_eq(data.problems, PackedStringArray())
	await _play(data)


func _guards() -> Array[Foe]:
	return Weight.foes(_game.entities())


func test_a_clean_chapter_sits_the_next_ones_guards_down() -> void:
	await _campaign(0)
	assert_null(_game.picket, "a palace at work")
	_game.level_completed.emit(10.0, 0, 0)
	assert_true(Strike.is_on("two"))
	_game.get_parent().free()
	await _campaign(1)
	assert_eq(_game.picket.sitting().size(), 2)


func test_one_dead_guard_and_there_is_no_strike() -> void:
	await _campaign(0)
	_guards()[0].defeated.emit()
	_game.level_completed.emit(10.0, 0, 0)
	assert_false(Strike.is_on("two"))


func test_the_dead_of_a_run_are_dead_when_it_is_picked_up() -> void:
	var campaign := await _campaign(0)
	_guards()[0].defeated.emit()
	campaign.progress.set_torch(0, TORCH, PackedStringArray(), 5.0)
	campaign.progress.save()
	campaign.free()
	Campaign.resume = true
	await _campaign(0)
	assert_false(Strike.is_clean("one"), "CONTINUE does not raise him")
	_game.restarted.emit()
	assert_true(Strike.is_clean("one"), "starting over does")


func test_they_let_him_pass() -> void:
	await _posts()
	assert_eq(_game.picket.sitting().size(), 2)
	var stood := _guards().map(func(foe: Foe) -> Vector2: return foe.position)
	_input.bits = PlayerInput.BIT_RIGHT
	for _frame: int in 600:
		await wait_physics_frames(1)
		if _game.phase == Game.Phase.COMPLETE:
			break
	assert_eq(_game.phase, Game.Phase.COMPLETE, "straight through both of them")
	assert_eq(_game.player.health, Tuning.MAX_HEALTH)
	assert_eq(_guards().map(func(foe: Foe) -> Vector2: return foe.position), stood)


func test_one_blow_ends_it_for_all_of_them() -> void:
	Strike.begun("one")
	Strike.finished("one", "two")
	await _posts()
	var guards := _guards()
	guards[0].strike(Foe.Blow.SWEEP, guards[0].position.x - 20.0)
	assert_true(_game.picket.over)
	assert_eq(_game.picket.sitting().size(), 0)
	for foe: Foe in guards:
		assert_true(foe.is_physics_processing(), "back at work")
	assert_false(Strike.is_on("two"), "and nothing of it is left on disk")


func test_a_respawned_guard_sits_down_again() -> void:
	await _posts()
	DeathWatch.expect_deaths(1)
	_game.player.kill()
	for _frame: int in 300:
		await wait_physics_frames(1)
		if _game.player.is_alive() and _game.phase == Game.Phase.PLAYING:
			break
	await wait_physics_frames(5)
	assert_true(_game.player.is_alive())
	assert_eq(_game.picket.sitting().size(), 2)


func test_every_chapter_has_somebody_to_strike_and_the_beasts_work_on() -> void:
	for chapter: String in CHAPTERS:
		await _play(AsciiLevel.from_file("res://levels/%s.txt" % chapter))
		assert_gt(_game.picket.sitting().size(), 0, chapter)
		for foe: Foe in _game.picket.sitting():
			assert_true(foe is Patrol or foe is Bastion, chapter)
		_game.free()
	await _play(AsciiLevel.from_file("res://levels/chapter_06_eclipse.txt"))
	assert_eq(_game.picket.sitting().size(), 0, "nobody told the King")


## The runs were recorded with everybody at work, one of them by way of a
## Glassbearer's bolt. A chapter on strike must have the same way through it.
func test_every_chapter_can_be_finished_while_they_sit() -> void:
	var programs := CampaignRun.new()
	var runs: Array = programs._programs()
	programs.free()
	Engine.max_physics_steps_per_frame = 80
	Engine.physics_ticks_per_second = 600
	Engine.time_scale = 10.0
	for index: int in range(1, CHAPTERS.size()):
		await _play_from_the_first_frame(CHAPTERS[index], runs[index])
		if CHAPTERS[index] == "chapter_04":
			await _finish_the_tower()
		assert_eq(_game.phase, Game.Phase.COMPLETE, "%s: the door" % CHAPTERS[index])
		# Chapter II's run cuts its Bastion down on the way.
		if CHAPTERS[index] != "chapter_02":
			assert_false(_game.picket.over, "%s: and nobody hit" % CHAPTERS[index])
		_game.free()
	Engine.max_physics_steps_per_frame = 8
	Engine.physics_ticks_per_second = 60
	Engine.time_scale = 1.0


## The tower's run ends in a fight with a sentinel who is now sitting down, so it
## drifts there: past the last sealed door, on the roof. From here the great
## mirror is turned and the door walked to.
func _finish_the_tower() -> void:
	assert_lt(_game.player.position.y, 120.0, "up on the summit, through all three seals")
	var great: SunMirror = null
	for node: Node in _game.find_children("*", "", true, false):
		if node is SunMirror and (node as SunMirror).great:
			great = node as SunMirror
	for _cut: int in 4:
		great.strike()
		_game.player.put_at(Vector2(560.0, 112.0))
		for hop: int in 5:
			_input.bits = PlayerInput.BIT_RIGHT | PlayerInput.BIT_JUMP
			await wait_physics_frames(14)
			_input.bits = PlayerInput.BIT_RIGHT
			await wait_physics_frames(40)
		if _game.phase == Game.Phase.COMPLETE:
			return


func _play_from_the_first_frame(chapter: String, run: Array) -> void:
	_game = (load(GAME_SCENE) as PackedScene).instantiate() as Game
	_game.level_source = AsciiLevel.from_file("res://levels/%s.txt" % chapter)
	_game.on_strike = true
	add_child_autofree(_game)
	_input = ScriptedInput.new()
	_game.player.input = _input
	for step: Array in run:
		_input.bits = int(step[1])
		for _frame: int in int(step[0]):
			await get_tree().physics_frame
			if _game.phase == Game.Phase.COMPLETE:
				return
