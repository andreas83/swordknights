extends GutTest
## The worlds' own music (scripts/audio/world_score.gd) and how the director changes to it.
##
## Nobody building this can hear it, so what is held is what can be measured: every world has
## a score; its stems are one loop long, so they stay locked; nothing is silent, clipped or
## clicks where the loop closes; a sword stands as far above it in a fight as above the
## city's; the Moon is the quietest; and a score lasts as long as the world that asked.

const DIRECTOR := preload("res://scripts/audio/audio_director.gd")
const MIN_MARGIN_DB := 15.0

static var _made: Dictionary = {}


func _stem(id: StringName, which: String) -> PackedFloat32Array:
	var key := "%s/%s" % [id, which]
	if not _made.has(key):
		match which:
			"bed": _made[key] = WorldScore.bed(id)
			"drive": _made[key] = WorldScore.drive(id)
			_: _made[key] = WorldScore.air(id)
	return _made[key]


func after_all() -> void:
	_made.clear()


func test_every_world_has_a_score() -> void:
	for id: StringName in Worlds.ids():
		assert_true(WorldScore.has(id), "%s sounds like the city" % id)


func test_the_stems_are_one_loop_and_neither_silent_nor_clipped() -> void:
	for id: StringName in WorldScore.SCORES:
		assert_eq(_stem(id, "bed").size(), WorldScore.loop_samples(id), "%s bed" % id)
		assert_eq(_stem(id, "drive").size(), WorldScore.loop_samples(id), "%s drive" % id)
		for which: String in ["bed", "drive", "air"]:
			var buf := _stem(id, which)
			assert_gt(Synth.rms(buf), 0.008, "%s %s is there" % [id, which])
			assert_lt(Synth.peak(buf), 0.95, "%s %s is not clipped" % [id, which])


## A stem may start on a note, so its seam is held to the largest step it takes anywhere. An
## air is noise and has no notes: its seam is a step like its others, or it is heard.
func test_no_loop_clicks_where_it_closes() -> void:
	for id: StringName in WorldScore.SCORES:
		for which: String in ["bed", "drive", "air"]:
			var buf := _stem(id, which)
			var largest := 0.0
			var squares := 0.0
			for i: int in range(1, buf.size()):
				var step := absf(buf[i] - buf[i - 1])
				largest = maxf(largest, step)
				squares += step * step
			var usual := sqrt(squares / buf.size())
			var allowed := usual * 3.0 if which == "air" else maxf(0.01, largest * 0.6)
			assert_lte(absf(buf[0] - buf[buf.size() - 1]), allowed, "%s %s" % [id, which])


func _on_a_phone(id: StringName) -> float:
	var buf := _stem(id, "bed").duplicate()
	var intensity := PlayerAudio.combat_intensity(1.0, 1.0)
	Synth.mix_into(buf, _stem(id, "drive"), 0.0, db_to_linear(Mix.drive_db(intensity)),
		WorldScore.RATE)
	var heard := MixRender.phone(buf)
	return MixRender.db(MixRender.loudest(heard)
		* MixRender.music_gain({"mood": Mix.MOOD_ADVENTURE}))


func test_a_sword_stands_above_every_one_of_them() -> void:
	for id: StringName in WorldScore.SCORES:
		var bed := _on_a_phone(id)
		for voice: String in ["sword", "sword_hit", "guard_hit", "clash", "hurt", "kill", "die"]:
			var level := float(MixRender.cue_level(voice, 1.0, 1.0)["db"])
			assert_gt(level - bed, MIN_MARGIN_DB, "%s over %s" % [voice, id])


func test_the_moon_is_the_quietest() -> void:
	var moon := Synth.rms(_stem(&"moon", "bed"))
	for id: StringName in [&"comic", &"china"] as Array[StringName]:
		assert_lt(moon, Synth.rms(_stem(id, "bed")), String(id))


func test_a_score_lasts_as_long_as_the_world_that_asked_for_it() -> void:
	var director := DIRECTOR.new() as Node
	director.bake_on_ready = false
	add_child_autofree(director)
	var short := Synth.to_wav(Synth.buffer(0.5, 8000), 8000, true)
	var three: Array[AudioStreamWAV] = [short, short, short]
	director._scores[&"moon"] = three
	var world := Node.new()
	add_child(world)
	director.set_score(&"moon", world)
	assert_eq(director.score(), &"", "the old one fades first")
	await wait_until(func() -> bool: return director.score() == &"moon", 3.0)
	assert_eq(director.score(), &"moon")
	await wait_process_frames(3)
	assert_eq(director._bed.stream, short)
	assert_eq(director._ambience.stream, short, "the air as well as the tune")
	world.free()
	await wait_until(func() -> bool: return director.score() == &"", 3.0)
	assert_eq(director.score(), &"", "and the city's comes back")


func test_a_world_asks_for_its_own() -> void:
	var director := get_tree().root.get_node_or_null(^"AudioDirector")
	if director == null:
		fail_test("no director in this run, so nothing was measured")
		return
	GameTheme.use(&"china")
	var game := (load("res://scenes/game.tscn") as PackedScene).instantiate() as Game
	game.level_source = AsciiLevel.new()
	game.level_source.parse("; r\n\n\n\n @        D\n###########\n###########\n")
	add_child(game)
	var asked: StringName = director._score
	game.free()
	GameTheme.reset()
	assert_eq(asked, &"china")


## The Lake is heard across water, and nobody takes the water with them.
func test_a_room_is_left_with_its_world() -> void:
	var director := DIRECTOR.new() as Node
	director.bake_on_ready = false
	add_child_autofree(director)
	var sfx := AudioServer.get_bus_index(&"SFX")
	var music := AudioServer.get_bus_index(&"Music")
	director._enter_room(&"lake")
	assert_eq(AudioServer.get_bus_effect_count(sfx), 2, "duller, and coming back")
	assert_eq(AudioServer.get_bus_effect_count(music), 1)
	director._enter_room(&"lake")
	assert_eq(AudioServer.get_bus_effect_count(sfx), 2, "once")
	director._enter_room(&"china")
	assert_eq(AudioServer.get_bus_effect_count(sfx), 0)
	assert_eq(AudioServer.get_bus_effect_count(music), 0)
	assert_gt(AudioServer.get_bus_effect_count(0), 0, "the limiter stays")
