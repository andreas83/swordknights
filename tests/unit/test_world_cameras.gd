extends GutTest
## Each world of the journey is filmed in its own way: the Comic is cut, China is rolled past,
## the Moon stands still. (The Lake's camera: test_lake_look.gd.) What none of them may do for
## it is lose him, or hide what he is about to run into.

const GAME := preload("res://scenes/game.tscn")
const STEP := 1.0 / 60.0
const HALF := 152.0
const LONG := 3000.0


func after_each() -> void:
	GameTheme.reset()


func _enter(world: StringName, level: String) -> Game:
	GameTheme.use(world)
	var game := GAME.instantiate() as Game
	game.level_source = AsciiLevel.from_file(level)
	add_child_autofree(game)
	await wait_physics_frames(3)
	return game


## --- the Comic ----------------------------------------------------------------

func test_the_comic_is_there_or_it_is_not() -> void:
	var look := ComicLook.new()
	var seen := {}
	var cuts := 0
	var foe := 200.0
	for i: int in 600:
		foe = maxf(20.0, 200.0 - i) if i < 400 else INF
		cuts += int(look.step(STEP, foe))
		seen[look.zoom] = true
	assert_eq(cuts, 2, "in for the fight and out after it")
	assert_eq(seen.size(), 2, "and nothing in between")
	assert_eq(look.zoom, ComicLook.PAGE)
	assert_eq(look.aside, 0.0)


func test_a_panel_is_held() -> void:
	var look := ComicLook.new()
	var since := 99.0
	for i: int in 900:
		# Somebody who comes just as the page is whole again.
		if look.step(STEP, 40.0 if i % 47 < 9 else 120.0):
			assert_gte(since, ComicLook.HOLD - STEP)
			since = 0.0
		since += STEP


func test_only_the_last_blow_has_a_panel_of_its_own() -> void:
	var look := ComicLook.new()
	look.step(STEP, 30.0)
	assert_false(look.killed(30.0, -60.0), "there is another")
	assert_true(look.killed(30.0, 300.0), "somebody a page further on does not count")
	assert_eq(look.zoom, ComicLook.BLOW)
	assert_eq(look.aside, 15.0, "both are in it")
	var left := 0.0
	while look.zoom == ComicLook.BLOW and left < 5.0:
		look.step(STEP, INF)
		left += STEP
	assert_almost_eq(left, ComicLook.LAST, 0.05)
	assert_eq(look.zoom, ComicLook.PAGE)


func test_a_cut_is_not_a_glide() -> void:
	var game := await _enter(&"comic", "res://levels/world_comic.txt")
	var comic := game.world as ComicDesign
	comic.look.zoom = ComicLook.PAIR
	comic.look.aside = 40.0
	comic._turn_to_the_panel()
	game.camera.force_update_scroll()
	var at := game.camera.global_position.x
	assert_almost_eq(game.camera.zoom.x, ComicLook.PAIR, 0.001)
	assert_almost_eq(at - game.player.position.x - game.camera._look_ahead_current, 40.0, 0.01)
	var middle := maxf(at, get_viewport().get_visible_rect().size.x * 0.5 / ComicLook.PAIR)
	assert_almost_eq(game.camera.get_screen_center_position().x, middle, 1.0)


## --- China --------------------------------------------------------------------

func test_china_goes_on_by_itself_and_waits_for_him() -> void:
	var look := ChinaLook.new()
	var fastest := 0.0
	var before := 0.0
	for i: int in 900:
		look.step(STEP, false, true, 1)
		fastest = maxf(fastest, absf(look.aside - before) / STEP)
		before = look.aside
	assert_almost_eq(look.aside, ChinaLook.ON, 1.0)
	assert_lt(fastest, 24.0, "slowly: less than two tiles a second")
	for i: int in 300:
		look.step(STEP, false, false, 1)
	assert_lt(look.aside, 2.0)
	for i: int in 300:
		look.step(STEP, false, true, 1)
	look.step(STEP, true, true, 1)
	for i: int in 90:
		look.step(STEP, true, true, 1)
	assert_gt(look.zoom, ChinaLook.FAR + 0.45, "a fight does not wait for the picture")
	assert_lt(look.aside, 6.0)


func test_china_comes_down_to_him() -> void:
	var game := await _enter(&"china", "res://levels/world_china.txt")
	game.world.begin()
	game.camera.force_update_scroll()
	var shown := Rect2(Vector2.ZERO, get_viewport().get_visible_rect().size / ChinaLook.FAR)
	shown.position = game.camera.get_screen_center_position() - shown.size * 0.5
	assert_true(shown.encloses(game.player.body_rect()), "he is in it from the first")
	assert_gt((game.world as ChinaDesign).look.over, 40.0)
	await wait_seconds(5.0)
	assert_lt((game.world as ChinaDesign).look.over, 3.0)


## --- the Moon -----------------------------------------------------------------

func test_the_moon_stands_still_and_shows_him_where_he_goes() -> void:
	var look := MoonLook.new()
	look.setup(200.0, 1, HALF, LONG)
	var x := 200.0
	var still := 0
	var moves := 0
	var least := INF
	var was_still := true
	for i: int in 900:
		x += Tuning.RUN_SPEED * STEP * (1.0 if i % 240 < 120 else 0.0)
		look.step(STEP, x, 1, HALF)
		least = minf(least, look.at + HALF - x)
		still += int(look.is_still())
		moves += int(was_still and not look.is_still())
		was_still = look.is_still()
	assert_gt(still, 200, "it stands, half the time that he does")
	assert_between(moves, 1, 12)
	assert_gt(least, 104.0, "and never with the edge in his face")


func test_a_glance_back_does_not_turn_the_moon_round() -> void:
	var look := MoonLook.new()
	look.setup(1500.0, 1, HALF, LONG)
	for i: int in 20:
		look.step(STEP, 1500.0, -1, HALF)
	assert_true(look.is_still())
	for i: int in 200:
		look.step(STEP, 1500.0, -1, HALF)
	assert_lt(look.at, 1500.0, "but if he means it, it does")


func test_the_moon_keeps_him_and_follows_him_to_a_torch() -> void:
	var look := MoonLook.new()
	look.setup(200.0, 1, HALF, LONG)
	assert_eq(look.at, 200.0 + MoonLook.BEHIND)
	assert_true(look.step(STEP, 1400.0, 1, HALF), "a cut, not a journey")
	assert_eq(look.at, 1400.0 + MoonLook.BEHIND)
	look.setup(20.0, -1, HALF, LONG)
	assert_eq(look.at, HALF, "never past the end of the world")
	var game := await _enter(&"moon", "res://levels/world_moon.txt")
	var moon := game.world as MoonDesign
	assert_almost_eq(game.camera.get_screen_center_position().x, moon.look.at, 1.0)
	game.player.put_at(game.player.position + Vector2(480.0, 0.0))
	await wait_physics_frames(3)
	assert_almost_eq(game.camera.get_screen_center_position().x, moon.look.at, 1.0)
	assert_lt(absf(moon.look.at - game.player.position.x), HALF)
