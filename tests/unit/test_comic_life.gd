extends GutTest
## What moves on the Comic's pages and matters to nobody (scripts/worlds/comic/
## page_life.gd).
##
## Held here: every page has some, of its own; it is one drawing and no body, so it costs a
## phone one draw call and a jump nothing; it is printed again twelve times a second and does
## not pile up; it hears of a kill, a landing and something heavy, and forgets them; and it
## stands still while the game does.

const GAME := preload("res://scenes/game.tscn")


class Hand extends PlayerInput:
	func poll() -> void:
		apply_bits(0)


func after_each() -> void:
	GameTheme.reset()


func _open(file: String) -> Game:
	GameTheme.use(&"comic")
	var game := GAME.instantiate() as Game
	game.level_source = AsciiLevel.from_file(file)
	add_child_autofree(game)
	game.player.input = Hand.new()
	await wait_physics_frames(5)
	return game


func _life(game: Game) -> PageLife:
	return (game.world as ComicDesign).page.life


func test_every_page_has_some_of_its_own_and_none_of_it_is_there() -> void:
	var seen := {}
	for entry: Dictionary in Campaign.entries_of(&"comic"):
		var game := await _open(String(entry["file"]))
		var life := _life(game)
		assert_not_null(life, "%s is alive" % entry["id"])
		if life == null:
			continue
		var script := (life.get_script() as Script).resource_path
		assert_false(seen.has(script), "%s: in its own way" % entry["id"])
		seen[script] = true
		assert_eq(life.get_child_count(), 0, "one drawing")
		assert_lt(life.z_index, WorldDesign.TERRAIN_Z, "behind all there is to stand on")
		life.print_again()
		var many := life.shapes()
		assert_gt(many, 0, "%s: something moves where he sets out" % entry["id"])
		for _again: int in 40:
			life.print_again()
		assert_lt(life.shapes(), many * 2 + 60, "wiped before it is printed")
		game.queue_free()
		await wait_physics_frames(2)
		GameTheme.reset()


func test_it_hears_of_things_and_forgets_them() -> void:
	var game := await _open("res://levels/world_comic.txt")
	var life := _life(game)
	var here := game.player.global_position
	assert_eq(life.stir(here), 0.0)
	life.kill(here)
	assert_gt(life.stir(here), 0.9, "a kill")
	assert_eq(life.stir(here + Vector2(900.0, 0.0)), 0.0, "and not at the other end of the page")
	for _step: int in ceili(PageLife.STIR / PageLife.EVERY) + 1:
		life.print_again()
	assert_eq(life.stir(here), 0.0, "for a while")
	life.puffs.clear()
	life.land(here, 60.0)
	assert_eq(life.puffs.size(), 0, "nobody notices a step down")
	life.land(here, 260.0)
	assert_eq(life.puffs.size(), 1)
	for _step: int in ceili(PageLife.PUFF_TIME / PageLife.EVERY) + 1:
		life.print_again()
	assert_eq(life.puffs.size(), 0, "dust settles")


func test_the_design_tells_it() -> void:
	var game := await _open("res://levels/world_comic.txt")
	var life := _life(game)
	game.player.position.y -= 40.0
	await wait_physics_frames(24)
	assert_gt(life.puffs.size(), 0, "he came down")
	var guard: Patrol = null
	for node: Node in game.entities().get_children():
		if node is Patrol and guard == null:
			guard = node as Patrol
	guard.health = 1
	guard.take_blow(Foe.Blow.SWORD, guard.position.x - 10.0)
	await wait_physics_frames(3)
	assert_lt(life.since_kill, 1.0, "somebody died")
	game.world.on_restart()
	assert_gt(life.since_kill, 1.0e6, "and a new run knows nothing of it")


func test_it_stands_still_when_the_game_does() -> void:
	var game := await _open("res://levels/world_comic.txt")
	var life := _life(game)
	game.phase = Game.Phase.PAUSED
	var step := life.step
	life._process(1.0)
	assert_eq(life.step, step)
	game.phase = Game.Phase.PLAYING
	life._process(1.0)
	assert_eq(life.step, step + 1)
