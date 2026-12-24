extends GutTest
## What each of the twelve gifts does in a fight (GiftRules, docs/loop.md), and that it
## does nothing without being held: nearly every test plays the same moment twice, once
## with empty hands. And what a death takes, curse and all.

const DeathWatch := preload("res://tests/death_watch.gd")
const GAME_SCENE := "res://scenes/game.tscn"
const ROOM := """; Gifts





  @    p     p      p      p    D
#################################
"""


class ScriptedInput extends PlayerInput:
	var bits := 0

	func poll() -> void:
		apply_bits(bits)


var _game: Game


func _play(held: Array = []) -> void:
	if is_instance_valid(_game):
		# A test that plays twice: the first one's guards are in the same tree.
		_game.queue_free()
		await _frames(2)
	var data := AsciiLevel.new()
	data.parse(ROOM)
	_game = (load(GAME_SCENE) as PackedScene).instantiate() as Game
	_game.level_source = data
	for gift: StringName in held:
		_game.gifts.take(gift)
	add_child_autofree(_game)
	_game.player.input = ScriptedInput.new()
	await _frames(6)
	for foe: Foe in _foes():
		foe.set_physics_process(false)
	_game.player.set_physics_process(false)


func _frames(count: int) -> void:
	for _i: int in count:
		await get_tree().physics_frame


func _foes() -> Array[Foe]:
	return Weight.foes(_game.entities())


## The prince at `off` from `foe`, facing right, in `state`, for one refereed frame.
func _meet(foe: Foe, off: Vector2, state: Player.State) -> void:
	_game.player.put_at(foe.position + off)
	_game.player.facing = 1
	_game.player.state = state
	_game.player.state_time = 0.01
	await _frames(2)
	_game.player.state = Player.State.IDLE


## --- what they do -------------------------------------------------------------

func test_a_parry_wounds_only_with_the_gift() -> void:
	for held: bool in [false, true]:
		await _play([Gifts.BITE] if held else [])
		var foe := _foes()[0]
		foe.set("facing", -1)
		foe.set("state", Patrol.State.STRIKE)
		await _meet(foe, Vector2(-12.0, 0.0), Player.State.PARRY)
		assert_eq(foe.get("state"), Patrol.State.STAGGER)
		assert_eq(foe.get("health"), Patrol.MAX_HEALTH - (1 if held else 0))


func test_a_shot_sent_back_is_twice_as_hard() -> void:
	for held: bool in [false, true]:
		await _play([Gifts.BITE] if held else [])
		var foe := _foes()[0]
		var shot := FoeProjectile.new()
		shot.level = _game.level
		shot.reflected = true
		shot.position = foe.position - Vector2(0.0, 10.0)
		_game.entities().add_child(shot)
		await _frames(2)
		assert_eq(foe.is_alive(), not held)


func test_a_dive_kick_wounds_only_with_the_gift() -> void:
	for held: bool in [false, true]:
		await _play([Gifts.HEEL] if held else [])
		var foe := _foes()[0]
		await _meet(foe, Vector2(-6.0, -8.0), Player.State.DIVE_KICK)
		assert_eq(foe.get("health"), Patrol.MAX_HEALTH - (1 if held else 0))
	_foes()[0].set("health", 1)
	var told: Array[KillWays.Way] = []
	_game.ways.told.connect(func(_foe: Foe, way: KillWays.Way, _teeth: int) -> void:
		told.append(way))
	_game.player.state = Player.State.DIVE_KICK
	_game.rules.kicked(_foes()[0])
	assert_eq(told.back(), KillWays.Way.HEEL)
	_foes()[0].finish(0.0)
	assert_eq(told.back(), KillWays.Way.CUT, "and the next is a cut again")


func test_two_ways_are_fury_only_with_the_gift() -> void:
	for held: bool in [false, true]:
		await _play([Gifts.TEMPER] if held else [])
		var foes := _foes()
		for i: int in 2:
			foes[i].struck_by = Foe.Blow.PLUNGE if i == 1 else Foe.Blow.SWORD
			foes[i].finish(foes[i].position.x - 5.0)
		assert_eq(_game.ways.is_furious(), held)


func test_an_execution_heals_only_with_the_gift() -> void:
	for held: bool in [false, true]:
		await _play([Gifts.FEAST] if held else [])
		_game.player.health = 1
		_game.ways.set("_furious", true)
		var foe := _foes()[0]
		_game.ways.land(foe, Foe.Blow.SWORD, foe.position.x - 5.0)
		assert_eq(_game.player.health, 2 if held else 1)


func test_a_thrown_sword_comes_back_off_the_first_and_finds_the_second() -> void:
	for held: bool in [false, true]:
		await _play([Gifts.SKIP] if held else [])
		var foes := _foes()
		var middle := foes[1].position
		foes[0].position = middle - Vector2(50.0, 0.0)
		foes[1].position = middle + Vector2(20.0, 0.0)
		_game.player.put_at(middle + Vector2(120.0, 0.0)) # out of its way
		_game.player.set_physics_process(true)
		_game.player.moves.blade.launch(middle - Vector2(0.0, 12.0), 1)
		await _frames(50)
		assert_eq(foes[1].get("health"), Patrol.MAX_HEALTH - 1, "once, though it was inside him")
		assert_eq(foes[0].get("health"), Patrol.MAX_HEALTH - (1 if held else 0))


func test_thrown_from_inside_him_it_still_hits_him_once() -> void:
	await _play([Gifts.SKIP])
	var foe := _foes()[1]
	_game.player.put_at(foe.position)
	_game.player.set_physics_process(true)
	_game.player.moves.blade.launch(foe.position - Vector2(0.0, 12.0), 1)
	await _frames(40)
	assert_eq(foe.get("health"), Patrol.MAX_HEALTH - 1)


func test_he_catches_it_on_its_way_back_where_he_stands() -> void:
	for held: bool in [false, true]:
		await _play([Gifts.SKIP] if held else [])
		var foe := _foes()[1]
		_game.player.put_at(foe.position - Vector2(40.0, 0.0))
		_game.player.facing = 1
		_game.player.set_physics_process(true)
		_game.player.moves.blade.launch(_game.player.moves.hand(), 1)
		await _frames(4)
		assert_false(_game.player.moves.armed(), "not on the way out")
		await _frames(36)
		assert_eq(foe.get("health"), Patrol.MAX_HEALTH - 1)
		assert_eq(_game.player.moves.armed(), held)


func test_it_skips_off_stone_once_and_only_once() -> void:
	var data := AsciiLevel.new()
	data.parse("; Walls\n\n\n#   @  D  #\n###########\n")
	var level := (load("res://scenes/game.tscn") as PackedScene).instantiate() as Game
	level.level_source = data
	add_child_autofree(level)
	await _frames(3)
	var blade := PrinceBlade.new()
	blade.skips = 1
	blade.launch(Vector2(88.0, 40.0), 1)
	var turned := 0
	var way := blade.direction
	for _i: int in 90:
		blade.step(1.0 / 60.0, level.level, Vector2(88.0, 400.0))
		if blade.direction != way:
			way = blade.direction
			turned += 1
	assert_eq(turned, 1)
	assert_true(blade.is_loose(), "and then it falls")


func test_teeth_come_to_him_only_with_the_gift() -> void:
	for held: bool in [false, true]:
		await _play([Gifts.SWEET] if held else [])
		var foe := _foes()[1]
		_game.player.put_at(foe.position - Vector2(60.0, 0.0))
		foe.finish(foe.position.x - 5.0)
		await _frames(100)
		assert_eq(_game.teeth.carried, foe.worth if held else 0)


func test_they_do_not_come_from_the_other_end_of_the_ruin() -> void:
	await _play([Gifts.SWEET])
	var foe := _foes()[3]
	_game.player.put_at(foe.position - Vector2(220.0, 0.0))
	foe.finish(foe.position.x - 5.0)
	await _frames(100)
	assert_eq(_game.teeth.carried, 0)
	assert_eq(_game.teeth.on_the_floor(), foe.worth)


func test_five_teeth_pay_for_a_hit_and_four_do_not() -> void:
	for held: bool in [false, true]:
		await _play([Gifts.HUSH] if held else [])
		_game.teeth.carried = 9
		assert_true(_game.harm(1, 0.0), "it still lands")
		assert_eq(_game.player.health, 3 if held else 2)
		assert_eq(_game.teeth.carried, 4 if held else 9)
		assert_false(_game.harm(1, 0.0), "not twice in the same moment")
		assert_eq(_game.teeth.carried, 4 if held else 9, "and not paid for twice")
		_game.player.invulnerable = 0.0
		_game.harm(1, 0.0)
		assert_eq(_game.player.health, 2 if held else 1)


func test_the_last_heart_is_fury_only_with_the_gift() -> void:
	for held: bool in [false, true]:
		await _play([Gifts.STRAW] if held else [])
		_game.harm(1, 0.0)
		assert_false(_game.ways.is_furious(), "two left")
		_game.player.invulnerable = 0.0
		_game.harm(1, 0.0)
		assert_eq(_game.ways.is_furious(), held)
		if held:
			assert_eq(_game.hud.lesson_line(), "", "shown, not said")
			_game.ways.land(_foes()[0], Foe.Blow.SWORD, 0.0)
			assert_false(_game.ways.is_furious(), "spent")


func test_a_paid_hit_at_one_heart_is_not_another_last_stand() -> void:
	await _play([Gifts.STRAW, Gifts.HUSH])
	_game.player.health = 1
	_game.teeth.carried = 5
	_game.harm(1, 0.0)
	assert_eq(_game.player.health, 1)
	assert_false(_game.ways.is_furious())


## --- the curses ---------------------------------------------------------------

func test_the_crown_pays_double_and_leaves_one_heart() -> void:
	for held: bool in [false, true]:
		await _play([Gifts.CROWN] if held else [])
		assert_eq(_game.player.health, 1 if held else 3)
		assert_eq(_game.hud.max_health, 1 if held else 3)
		assert_eq(_game.player.heal(1), false)
		if not held:
			_game.player.health = 2
			_game.player.heal(5)
			assert_eq(_game.player.health, 3, "and never more than he can have")
		var foe := _foes()[0]
		foe.finish(foe.position.x - 5.0)
		assert_eq(_game.teeth.on_the_floor(), foe.worth * (2 if held else 1))


func test_one_hit_kills_with_the_edge_and_is_still_that_way_to_die() -> void:
	for held: bool in [false, true]:
		await _play([Gifts.EDGE] if held else [])
		var foes := _foes()
		_game.ways.land(foes[0], Foe.Blow.PLUNGE, foes[0].position.x - 5.0)
		assert_eq(foes[0].is_alive(), not held)
		_game.ways.strike_as(KillWays.Way.RIPOSTE, foes[1], foes[1].position.x - 5.0)
		assert_eq(foes[1].is_alive(), not held)
		assert_eq(_game.player.health, 1 if held else 3)
		if held:
			assert_eq(_game.ways.row(), [KillWays.Way.PLUNGE, KillWays.Way.RIPOSTE]
				as Array[KillWays.Way])


func test_the_purse_opens_at_the_door_and_not_at_a_torch() -> void:
	for held: bool in [false, true]:
		await _play([Gifts.PURSE] if held else [])
		var safe := Purse.balance()
		var foe := _foes()[0]
		foe.finish(foe.position.x - 5.0)
		assert_eq(_game.teeth.on_the_floor(), foe.worth * (2 if held else 1))
		_game.teeth.carried = 7
		_game.teeth.bank()
		assert_eq(_game.teeth.carried, 7 if held else 0)
		assert_eq(Purse.balance(), safe + (0 if held else 7))
		_game.teeth.leave()
		assert_eq(Purse.balance(), safe + 7)


func test_a_curse_goes_with_the_rest() -> void:
	DeathWatch.expect_deaths(1)
	await _play([Gifts.CROWN])
	_game.harm(1, 0.0)
	assert_false(_game.player.is_alive())
	_game._respawn()
	assert_eq(_game.player.health, 3)
	assert_eq(_game.hud.max_health, 3)


func test_the_pause_menu_tells_what_he_holds() -> void:
	await _play([Gifts.CROWN, Gifts.HEEL])
	_game.pause.toggle()
	assert_eq(_game.menu.gifts, [Gifts.CROWN, Gifts.HEEL] as Array[StringName])


## --- losing them --------------------------------------------------------------

func test_a_death_takes_them_all() -> void:
	DeathWatch.expect_deaths(1)
	await _play([Gifts.SKIP, Gifts.HEEL])
	assert_eq(_game.player.moves.blade.skips, 1)
	_game.teeth.carried = 4
	_game.player.kill()
	assert_eq(_game.gifts.held().size(), 0)
	assert_eq(_game.teeth.carried, 0)
	assert_eq(_game.player.moves.blade.skips, 0)
	assert_eq(_game.hud.lesson_line(), "YOUR GIFTS ARE GONE")


func test_one_death_a_ruin_is_forgiven() -> void:
	DeathWatch.expect_deaths(3)
	await _play([Gifts.MERCY, Gifts.HEEL])
	_game.teeth.carried = 4
	_game.player.kill()
	assert_true(_game.gifts.has(Gifts.HEEL))
	assert_eq(_game.teeth.carried, 4, "and what he carried with them")
	_game._respawn()
	_game.gifts.enter_ruin()
	_game.player.kill()
	assert_true(_game.gifts.has(Gifts.HEEL), "another ruin, another life")
	_game._respawn()
	_game.player.kill()
	assert_eq(_game.gifts.held().size(), 0)
