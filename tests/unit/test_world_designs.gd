extends GutTest
## Every world with a design of its own (scripts/worlds/, docs/journey.md): what all of
## them owe the game, whatever they look like.
##
## Held here: a world's level loads clean and is proved from the door to the mirror;
## somebody who reads the floor and the guards gets through it, dying on the way no more
## than a careless player may; the city's own drawing is hidden and its tiles still hold;
## a world is not on the player's list of themes; and it comes off again behind the last
## door, so the chapter select is the player's own. A world of several parts owes it for
## every one of them (Campaign.parts_of()). The Last Light is no such world: it is drawn in
## the player's theme, and test_campaign_run.gd plays it.
##
## What a world does that no other does is in a test of its own name.

const DeathWatch := preload("res://tests/death_watch.gd")
const RUNNER := preload("res://tests/world_runner.gd")
const GAME := preload("res://scenes/game.tscn")
const CAMPAIGN := preload("res://scenes/campaign_game.tscn")
## Half a minute a panel is generous: this is a machine that never stops to look.
const LONGEST := 60 * 200
const SPARE_DEATHS := 6

var _progress := UserData.at("user://test_world_designs.cfg")


func before_each() -> void:
	Campaign.journey = Campaign.LONG_WAY


func after_each() -> void:
	Campaign.reset()
	GameTheme.reset()
	Engine.time_scale = 1.0
	if FileAccess.file_exists(_progress):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_progress))


## Whether entry `index` is built, and drawn as a world.
func _is_designed(index: int) -> bool:
	return StringName(Campaign.entry(index).get("design", &"")) != &""


func _built() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for index: int in Campaign.count():
		if _is_designed(index):
			out.append(Campaign.entry(index))
			var opens := Campaign.opens(index)
			if opens != &"":
				# The first is what the world's own entry is.
				out.append_array(Campaign.entries_of(opens).slice(1))
	assert_gt(out.size(), 0, "a world is built")
	return out


func _enter(entry: Dictionary) -> Game:
	assert_true(GameTheme.use(StringName(entry["design"])), "%s goes on" % entry["id"])
	var game := GAME.instantiate() as Game
	game.level_source = AsciiLevel.from_file(String(entry["file"]))
	add_child_autofree(game)
	return game


func test_every_world_loads_clean_and_is_proved() -> void:
	for entry: Dictionary in _built():
		var level := AsciiLevel.from_file(String(entry["file"]))
		assert_eq(Array(level.problems), [], "%s reads" % entry["id"])
		assert_eq(Array(EntityRegistry.problems_in(level)), [], "%s places" % entry["id"])
		var verdict := LevelReachability.verify(level)
		assert_true(bool(verdict["ok"]), "%s: %s" % [entry["id"], verdict["reason"]])


func test_a_world_is_no_theme_of_the_player_s() -> void:
	for id: StringName in Worlds.ids():
		assert_does_not_have(GameTheme.ids(), id)
		assert_ne(String(Worlds.CATALOGUE[id].get("design", "")), "", "%s has a design" % id)
	assert_null(WorldDesign.install(null, null), "and the city has none")


func test_the_city_is_hidden_and_its_floor_still_holds() -> void:
	for entry: Dictionary in _built():
		var game := _enter(entry)
		await wait_physics_frames(30)
		assert_not_null(game.world, "%s is designed" % entry["id"])
		for layer: TileMapLayer in [game.level.tilemap, game.level.decor_map]:
			assert_false(layer.visible, "%s hides the city's tiles" % entry["id"])
		assert_true(game.player.is_grounded(), "and he stands on them")
		assert_not_null(game.world.mirror, "%s ends at a mirror" % entry["id"])
		assert_not_null(game.world.gerald, "and Gerald is there")
		assert_between(game.world.geralds_lines().size(), 1, 4)
		game.queue_free()
		await wait_physics_frames(2)
		GameTheme.reset()


## Played, not proved: the proof knows the floor and nothing of the guards.
func test_somebody_who_can_play_gets_through_every_world() -> void:
	for entry: Dictionary in _built():
		var game := _enter(entry)
		var done := [false]
		game.level_completed.connect(func(_t: float, _r: int, _n: int) -> void: done[0] = true)
		game.player.input = RUNNER.drive(game)
		var before := DeathWatch.deaths_so_far()
		# As many as he may have; what he had is counted below, against the same number.
		DeathWatch.expect_deaths(before + SPARE_DEATHS)
		var farthest := 0.0
		for _frame: int in LONGEST:
			await get_tree().physics_frame
			farthest = maxf(farthest, game.player.position.x)
			if done[0] or DeathWatch.deaths_so_far() - before > SPARE_DEATHS:
				break
		var deaths := DeathWatch.deaths_so_far() - before
		DeathWatch.expect_deaths(DeathWatch.deaths_so_far())
		assert_true(done[0], "%s is finished (as far as column %d, %d deaths)"
			% [entry["id"], int(farthest / 16.0), deaths])
		assert_lte(deaths, SPARE_DEATHS, "%s is fair" % entry["id"])
		gut.p("%s: %.0f s, %d deaths, %d kills" % [entry["id"], game.elapsed, deaths,
			game.blood.kills])
		game.queue_free()
		await wait_physics_frames(2)
		GameTheme.reset()


func test_a_world_comes_off_when_its_chapter_is_left() -> void:
	for at: Array in _places():
		Campaign.journey = at[0]
		var index: int = at[1]
		Campaign.selected = index
		var left := [0]
		var campaign := CAMPAIGN.instantiate() as CampaignGame
		campaign.progress_path = _progress
		campaign.leave = func() -> void: left[0] += 1
		add_child(campaign)
		await wait_physics_frames(2)
		assert_eq(GameTheme.current, StringName(Campaign.entry(index)["design"]))
		campaign.free()
		assert_true(GameTheme.is_reference(), "the player's own theme is back")


## [journey, index] of everything that can be entered.
func _places() -> Array[Array]:
	var out: Array[Array] = []
	for index: int in Campaign.count():
		if not _is_designed(index):
			continue
		var opens := Campaign.opens(index)
		if opens == &"":
			out.append([Campaign.LONG_WAY, index])
			continue
		for part: int in Campaign.entries_of(opens).size():
			out.append([opens, part])
	assert_gt(out.size(), 0, "there is somewhere to go")
	return out
