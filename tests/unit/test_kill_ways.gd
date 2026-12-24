extends GutTest
## Different ways to kill, and FURY (KillWays, docs/loop.md).
##
## Held here: a new way pays more, the same again less, and the word over the body
## says the number that was thrown; three different ones in a row make FURY; the next
## wound finishes whoever it lands on and pays double; a blow that is turned does not
## spend it; the King and the goose are neither finished by it nor part of a row; a
## parry, a kick and a head each make the cut that follows theirs, for a while; and a
## death or a restart empties the row.

const DeathWatch := preload("res://tests/death_watch.gd")
const GAME_SCENE := "res://scenes/game.tscn"
const ROOM := """; Ways





  @    p     p      p      p    D
#################################
"""


class ScriptedInput extends PlayerInput:
	var bits := 0

	func poll() -> void:
		apply_bits(bits)


var _game: Game


func _play() -> void:
	var data := AsciiLevel.new()
	data.parse(ROOM)
	_game = (load(GAME_SCENE) as PackedScene).instantiate() as Game
	_game.level_source = data
	add_child_autofree(_game)
	_game.player.input = ScriptedInput.new()
	await _frames(6)


func _frames(count: int) -> void:
	for _i: int in count:
		await get_tree().physics_frame


func _foe() -> Foe:
	return Weight.foes(_game.entities())[0]


## Kills the next one with `blow`, as the referee lands it. Answers the coins it threw.
func _kill(blow: Foe.Blow, foe: Foe = null) -> int:
	var before := _game.coins.on_the_floor()
	var target := foe if foe != null else _foe()
	for _i: int in 9:
		if target.is_alive():
			_game.ways.land(target, blow, target.global_position.x - 5.0)
	return _game.coins.on_the_floor() - before


func _last() -> Dictionary:
	return _game.ways.words().back()


## A foe of `kind` the game did not place: `post` gives it something to pay with.
func _bring(kind: String, post: String = "") -> Foe:
	var foe := EntityRegistry.make(kind) as Foe
	foe.level = _game.level
	foe.post = post
	foe.position = _game.player.position + Vector2(60.0, 0.0)
	_game._adopt_runtime(foe)
	foe.set_physics_process(false)
	return foe


func _make_fury() -> void:
	_kill(Foe.Blow.SWORD)
	_kill(Foe.Blow.PLUNGE)
	_kill(Foe.Blow.THROWN)


func test_a_new_way_pays_more_and_the_same_again_less() -> void:
	await _play()
	assert_eq(_kill(Foe.Blow.SWORD), 3, "the first is only itself")
	assert_eq(_last()["word"], "CUT")
	assert_eq(_last()["note"], "+3")
	assert_eq(_kill(Foe.Blow.SWORD), 2)
	assert_eq(_last()["note"], "AGAIN  +2")
	assert_eq(_kill(Foe.Blow.PLUNGE), 5)
	assert_eq(_last()["word"], "PLUNGE")
	assert_eq(_last()["note"], "NEW WAY  +5")
	assert_eq(_kill(Foe.Blow.SWORD), 3, "the one before the last is neither")
	assert_eq(_last()["note"], "+3")


func test_a_finished_chapter_says_what_it_throws() -> void:
	await _play()
	_game.coins.open_account("one", 0.5)
	_kill(Foe.Blow.SWORD)
	assert_eq(_kill(Foe.Blow.PLUNGE), 3, "half of five, rounded up")
	assert_eq(_last()["note"], "NEW WAY  +3")


func test_one_that_has_paid_still_counts_and_promises_nothing() -> void:
	await _play()
	_kill(Foe.Blow.SWORD)
	assert_eq(_kill(Foe.Blow.PLUNGE, _bring("patrol")), 0)
	assert_eq(_last()["note"], "NEW WAY")
	assert_eq(_game.ways.row().size(), 2)


func test_three_different_ways_make_fury() -> void:
	await _play()
	_kill(Foe.Blow.SWORD)
	_kill(Foe.Blow.PLUNGE)
	assert_false(_game.ways.is_furious())
	_kill(Foe.Blow.THROWN)
	assert_true(_game.ways.is_furious())
	assert_true((_game.player.get_node(^"PlayerArt") as PlayerArt).furious, "the blade burns")
	await _frames(10)
	assert_false(_game.hud.lesson_showing(), "after the word of the kill, not over it")
	await _frames(80)
	assert_eq(_game.hud.lesson_line(), KillWays.FURY_LINE)
	_kill(Foe.Blow.SWORD)
	assert_eq(_game.hud.lesson_line(), "", "spent, so there is nothing to explain")
	for blow: Foe.Blow in [Foe.Blow.SWORD, Foe.Blow.PLUNGE, Foe.Blow.THROWN]:
		_kill(blow, _bring("patrol"))
	await _frames(80)
	assert_true(_game.ways.is_furious())
	assert_eq(_game.hud.lesson_line(), "", "and it is said once")


func test_two_ways_in_turn_never_do() -> void:
	await _play()
	for i: int in 6:
		_kill(Foe.Blow.SWORD if i % 2 == 0 else Foe.Blow.PLUNGE, _bring("patrol"))
	assert_false(_game.ways.is_furious())
	assert_eq(_game.ways.row().size(), 2)


func test_the_same_again_starts_the_row_over() -> void:
	await _play()
	for blow: Foe.Blow in [Foe.Blow.SWORD, Foe.Blow.PLUNGE, Foe.Blow.PLUNGE, Foe.Blow.THROWN]:
		_kill(blow)
	assert_false(_game.ways.is_furious())
	assert_eq(_game.ways.row().size(), 2)


func test_the_next_blow_finishes_him_and_pays_double() -> void:
	await _play()
	_make_fury()
	var foe := _foe()
	var before := _game.coins.on_the_floor()
	assert_eq(_game.ways.land(foe, Foe.Blow.SWORD, foe.position.x - 5.0), Foe.Outcome.KILLED)
	assert_false(foe.is_alive(), "two hearts, one blow")
	assert_eq(_game.coins.on_the_floor() - before, 6)
	assert_eq(_last()["word"], "EXECUTED")
	assert_eq(foe.loses, Severed.Part.HEAD)
	assert_false(_game.ways.is_furious(), "spent")
	assert_eq(_game.ways.row().size(), 0, "and it is not the first of the next")


func test_without_it_a_guard_takes_two() -> void:
	await _play()
	var foe := _foe()
	assert_eq(_game.ways.land(foe, Foe.Blow.SWORD, foe.position.x - 5.0), Foe.Outcome.WOUNDED)
	assert_true(foe.is_alive())


func test_a_shield_turns_it_and_it_is_kept() -> void:
	await _play()
	_make_fury()
	var wall := _bring("bastion")
	var front := wall.position.x + 20.0 * float(wall.get("facing"))
	assert_eq(_game.ways.land(wall, Foe.Blow.SWORD, front), Foe.Outcome.BLOCKED)
	assert_true(_game.ways.is_furious())
	assert_eq(wall.loses, Severed.Part.NONE, "nothing was decided about his head")
	assert_eq(_game.ways.land(wall, Foe.Blow.PLUNGE, front), Foe.Outcome.KILLED)


func test_a_kick_rocks_and_does_not_spend_it() -> void:
	await _play()
	_make_fury()
	var foe := _foe()
	assert_eq(_game.ways.land(foe, Foe.Blow.KICK, foe.position.x - 5.0), Foe.Outcome.STAGGERED)
	assert_true(foe.is_alive())
	assert_true(_game.ways.is_furious())


func test_every_foe_that_kneels_can_be_finished_and_two_do_not() -> void:
	await _play()
	var standing: Array[String] = []
	for kind: String in EntityRegistry.kinds():
		var made := EntityRegistry.make(kind)
		var foe := made as Foe
		if foe != null and not foe.kneels:
			standing.append(kind)
		var kneels := foe != null and foe.kneels
		made.free()
		if kneels:
			var there := _bring(kind)
			assert_true(there.finish(there.position.x - 5.0), kind)
	standing.sort()
	assert_eq(standing, ["eclipse", "goose"] as Array[String])


func test_the_goose_is_not_part_of_it() -> void:
	await _play()
	_make_fury()
	var goose := _bring("goose", "goose@1,1")
	goose.set("state", Goose.State.REEL)
	assert_eq(_game.ways.land(goose, Foe.Blow.SWORD, goose.position.x), Foe.Outcome.WOUNDED)
	assert_true(goose.is_alive())
	var said := _game.ways.words().size()
	var before := _game.coins.on_the_floor()
	goose.defeated.emit()
	assert_eq(_game.coins.on_the_floor() - before, goose.worth, "it pays what it is worth")
	assert_eq(_game.ways.words().size(), said)
	assert_true(_game.ways.is_furious())


func test_an_opening_names_the_cut_that_follows_for_a_while() -> void:
	await _play()
	for way: KillWays.Way in [KillWays.Way.RIPOSTE, KillWays.Way.KICK, KillWays.Way.HEAD]:
		var foe := _bring("patrol")
		_game.ways.opened(foe, way)
		_kill(Foe.Blow.SWORD, foe)
		assert_eq(_last()["word"], KillWays.WORDS[way])
	_game.ways.clear_row()
	var late := _foe()
	_game.ways.opened(late, KillWays.Way.KICK)
	await _frames(ceili(KillWays.OPENING * 60.0) + 30)
	_kill(Foe.Blow.SWORD, late)
	assert_eq(_last()["word"], "CUT", "that was a while ago")


func test_a_cut_from_the_air_is_its_own_way() -> void:
	await _play()
	_game.player.put_at(_game.player.position - Vector2(0.0, 40.0))
	await _frames(3)
	assert_false(_game.player.is_grounded())
	_kill(Foe.Blow.SWORD)
	assert_eq(_last()["word"], "AIR CUT")


## His own cut, turned by the prince, through the pass that referees both.
func test_a_parry_is_an_opening() -> void:
	await _play()
	var foe := _foe()
	_game.player.set_physics_process(false)
	foe.set_physics_process(false)
	_game.player.put_at(foe.position - Vector2(12.0, 0.0))
	_game.player.facing = 1
	foe.set("facing", -1)
	foe.set("state", Patrol.State.STRIKE)
	_game.player.state = Player.State.PARRY
	_game.player.state_time = 0.01
	await _frames(1)
	assert_eq(foe.get("state"), Patrol.State.STAGGER, "turned aside")
	_game.player.state = Player.State.IDLE
	await _frames(12)
	_kill(Foe.Blow.SWORD, foe)
	assert_eq(_last()["word"], "RIPOSTE")


func test_a_heel_and_a_head_are_openings() -> void:
	await _play()
	var foe := _foe()
	_game.player.set_physics_process(false)
	foe.set_physics_process(false)
	_game.player.put_at(foe.position - Vector2(6.0, 8.0))
	_game.player.facing = 1
	_game.player.state = Player.State.DIVE_KICK
	await _frames(1)
	assert_eq(foe.get("state"), Patrol.State.STAGGER, "rocked")
	_game.player.state = Player.State.IDLE
	_game.player.put_at(foe.position - Vector2(60.0, 0.0))
	await _frames(12)
	_kill(Foe.Blow.SWORD, foe)
	assert_eq(_last()["word"], "KICK AND CUT")

	var next := _foe()
	next.set_physics_process(false)
	var head := _game.blood.remains().throw(Node2D.new(), Severed.Part.HEAD,
		next.position - Vector2(24.0, 0.0), 1.0, 1, Vector2i.ZERO, 0, Vector2.ZERO)
	(_game.get("_heads") as LooseHeads).boot(head, Vector2(220.0, -60.0))
	await _frames(20)
	_kill(Foe.Blow.SWORD, next)
	assert_eq(_last()["word"], "WITH A HEAD")


func test_his_own_sword_spends_it() -> void:
	await _play()
	_make_fury()
	var foe := _foe()
	foe.set_physics_process(false)
	_game.player.set_physics_process(false)
	_game.player.put_at(foe.position - Vector2(14.0, 0.0))
	_game.player.facing = 1
	_game.player.state = Player.State.ATTACK
	for step: int in 20:
		_game.player.state_time = step / 60.0
		await _frames(1)
	assert_false(foe.is_alive(), "one swing, by the referee")
	assert_eq(_last()["word"], "EXECUTED")


func test_a_cat_lured_over_the_edge_is_a_way_too() -> void:
	await _play()
	var cat := _bring("caracal")
	cat.position.y = _game.level.world_size().y + 10.0
	cat.defeated.emit()
	assert_eq(_last()["word"], "GRAVITY")


func test_a_death_and_a_restart_empty_the_row() -> void:
	DeathWatch.expect_deaths(1)
	await _play()
	_make_fury()
	_game.player.kill()
	assert_false(_game.ways.is_furious())
	assert_eq(_game.ways.row().size(), 0)
	assert_false((_game.player.get_node(^"PlayerArt") as PlayerArt).furious)
	_game._respawn()
	_kill(Foe.Blow.SWORD)
	_game._restart()
	assert_eq(_game.ways.row().size(), 0)


func test_the_words_go_away_and_the_longest_fits_the_narrowest_screen() -> void:
	await _play()
	_kill(Foe.Blow.SWORD)
	await _frames(20)
	assert_eq(_game.ways.words().size(), 1)
	await _frames(90)
	assert_eq(_game.ways.words().size(), 0)
	assert_eq(KillWays.WORDS.size(), KillWays.Way.size())
	for way: KillWays.Way in KillWays.WORDS:
		assert_lt(UiFont.width(KillWays.WORDS[way], UiFont.Cut.TEXT), 120.0)
