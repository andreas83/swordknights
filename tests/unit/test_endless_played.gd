extends GutTest
## A machine that reads the floor plays Endless levels of China and the Comic from the
## first column to the way out (tests/world_runner.gd): the proof says there is a way, and
## this that somebody with two thumbs has it, guards and all.
##
## It takes as long as playing does, so here it is the one page of each world with the most to
## work in it; `ENDLESS_LEVELS=5` in the environment plays five levels of every page.

const DeathWatch := preload("res://tests/death_watch.gd")
const RUNNER := preload("res://tests/world_runner.gd")
const GAME := preload("res://scenes/game.tscn")
const LONGEST := 60 * 200
const SPARE_DEATHS := 6


func after_each() -> void:
	GameTheme.reset()


func _finishes(place: StringName, page: String, seed_value: int, depth: int) -> void:
	var made := WorldGenerator.build(page, seed_value,
		GeneratedGame.difficulty_at(depth, WorldGenerator.START), depth)
	assert_true(bool(made["ok"]), String(made["reason"]))
	assert_true(GameTheme.use(place))
	var game := GAME.instantiate() as Game
	game.level_source = made["level"]
	add_child(game)
	var done := [false]
	game.level_completed.connect(func(_t: float, _r: int, _n: int) -> void: done[0] = true)
	game.player.input = RUNNER.drive(game)
	var before := DeathWatch.deaths_so_far()
	DeathWatch.expect_deaths(before + SPARE_DEATHS)
	for _frame: int in LONGEST:
		await get_tree().physics_frame
		if done[0] or DeathWatch.deaths_so_far() - before > SPARE_DEATHS:
			break
	var deaths := DeathWatch.deaths_so_far() - before
	DeathWatch.expect_deaths(DeathWatch.deaths_so_far())
	var called := "%s, seed %d, depth %d" % [page, seed_value, depth]
	assert_true(done[0], "%s is finished (he is at %s, %d deaths)" % [called,
		game.level.cell_of(game.player.position), deaths])
	gut.p("%s: %s %.0f s, %d deaths, %d kills" % [called, "done" if done[0] else "NOT DONE",
		game.elapsed, deaths, game.blood.kills])
	game.queue_free()
	await wait_physics_frames(2)
	GameTheme.reset()


func _play(place: StringName, page: int) -> void:
	var levels := OS.get_environment("ENDLESS_LEVELS").to_int()
	if levels <= 0:
		await _finishes(place, WorldGenerator.PLACES[place][page], 400, 1 + page)
	for i: int in levels:
		for at: int in 3:
			await _finishes(place, WorldGenerator.PLACES[place][at], 400 + i, 1 + at + i * 3)


func test_china_is_finished() -> void:
	await _play(&"china", 2)


func test_the_comic_is_finished() -> void:
	await _play(&"comic", 1)
