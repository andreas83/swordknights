extends GutTest
## Each world of the journey is filmed in its own way: the Comic keeps its distance, China is
## rolled past, the Moon stands still. (The Lake's camera: test_lake_look.gd.) What none of
## them may do for it is lose him, or hide what he is about to run into.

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

## It was cut nearer for a fight, and the owner took that out: the page stays as it is.
func test_the_comic_does_not_come_nearer_for_a_fight() -> void:
	var game := await _enter(&"comic", "res://levels/world_comic.txt")
	var foe: Foe = null
	for node: Node in get_tree().get_nodes_in_group(Foe.GROUP):
		if node is Foe and not node is PenHand and (node as Foe).is_alive():
			foe = node as Foe
			break
	assert_not_null(foe, "there is somebody to fight")
	foe.global_position = game.player.global_position + Vector2(30.0, 0.0)
	var seen := {}
	for i: int in 40:
		await wait_physics_frames(1)
		seen[game.camera.zoom] = true
	assert_lt(absf(foe.global_position.x - game.player.position.x), 92.0, "and he is near")
	game.world.on_kill(foe, KillWays.Way.CUT, 0)
	for i: int in 40:
		await wait_physics_frames(1)
		seen[game.camera.zoom] = true
	assert_eq(seen.keys(), [Vector2.ONE * ComicDesign.ZOOM])
	assert_eq(game.camera.aside, 0.0)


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
