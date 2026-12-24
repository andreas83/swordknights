extends GutTest
## Gerald (scripts/world/gerald.gd): the first guard of the first chapter goes on
## talking, his body goes home without him, and he can be kicked after it. Both
## endings on the real level, everything that is supposed to cost nothing, and
## the numbers of the way held to the level's own marks.

const GAME_SCENE := "res://scenes/game.tscn"
const LEVEL := "res://levels/level_01.txt"
const G := GeraldBody.Doing
## Frames he needs from the terrace to his own floor, and some.
const HOME_BY := 1100


class Still extends PlayerInput:
	var bits := 0

	func poll() -> void:
		apply_bits(bits)


var _game: Game
var _gerald: Gerald
var _input: Still


func before_each() -> void:
	Gore.use(Gore.Amount.BRUTAL)
	_forget()


func after_each() -> void:
	Gore.reset()
	_forget()


func _forget() -> void:
	var path := UserData.at(Deeds.PATH)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)


func _play(path: String = LEVEL) -> void:
	_game = (load(GAME_SCENE) as PackedScene).instantiate() as Game
	_game.level_source = AsciiLevel.from_file(path)
	add_child_autofree(_game)
	_input = Still.new()
	_game.player.input = _input
	_gerald = _game.get("_gerald")
	await _frames(3)


func _frames(count: int) -> void:
	for _i: int in count:
		await get_tree().physics_frame


func _guard() -> Patrol:
	for node: Node in _game.entities().get_children():
		if node is Patrol and (node as Patrol).post == Gerald.POST:
			return node
	return null


## Stands the prince at `x` on the floor at `y`, and nowhere a guard can reach.
func _stand(x: float, y: float) -> void:
	_game.player.respawn(Vector2(x, y))
	_game.player.invulnerable = 999.0


## Kills him from the right, so that the head goes west, and waits it out.
func _behead(blow: Foe.Blow = Foe.Blow.SWORD) -> void:
	var guard := _guard()
	_stand(guard.position.x + 30.0, 192.0)
	guard.health = 1
	guard.strike(blow, guard.position.x + 30.0)
	await _frames(100)


## The head lying at `x` on the floor at `y`, as if it had been kicked there.
func _drop_head(x: float, y: float) -> void:
	_gerald.head.position = Vector2(x, y - Severed.RADIUS[Severed.Part.HEAD])
	_gerald.head.points = PackedVector2Array([Vector2(x, y - 12.0)])
	_boot(Vector2.ZERO)
	await _frames(40)


## The body's way home, without the wait.
func _walk_home() -> void:
	for _i: int in HOME_BY:
		_gerald.body.step(1.0 / 60.0)


func _boot(velocity: Vector2) -> void:
	(_game.get("_heads") as LooseHeads).boot(_gerald.head, velocity)


func _until(done: Callable, frames: int) -> bool:
	for _i: int in frames:
		if done.call():
			return true
		await get_tree().physics_frame
	return bool(done.call())


func test_the_way_is_the_levels_own() -> void:
	await _play()
	assert_eq(_game.level.data.name, Gerald.TITLE)
	assert_not_null(_guard(), "there is a guard on his post")
	for stop: Vector2 in Gerald.WAY:
		assert_true(_game.level.is_solid_at(stop + Vector2(0.0, 1.0)), "floor under %s" % stop)
		assert_false(_game.level.is_solid_at(stop - Vector2(0.0, 1.0)), "and none in it")
	var mouth := Gerald.GROUND_ROW * 16.0 + 1.0
	for column: int in range(Gerald.WELL.x - 1, Gerald.WELL.y + 2):
		assert_eq(_game.level.is_solid_at(Vector2(column * 16.0 + 8.0, mouth)),
			column < Gerald.WELL.x or column > Gerald.WELL.y, "column %d" % column)
	assert_true(_game.level.is_solid_at(Vector2(Gerald.TERRACE_ENDS * 16.0 - 1.0, 193.0)))
	assert_false(_game.level.is_solid_at(Vector2(Gerald.TERRACE_ENDS * 16.0 + 1.0, 193.0)))


func test_whatever_kills_him_takes_his_head_and_he_speaks_when_he_is_kicked() -> void:
	for blow: Foe.Blow in [Foe.Blow.SWORD, Foe.Blow.PLUNGE, Foe.Blow.THROWN]:
		await _play()
		_game.blood.kills = 1 # the second kill of a level takes the upper half
		await _behead(blow)
		assert_not_null(_gerald.head)
		assert_eq(_gerald.head.part, Severed.Part.HEAD)
		assert_false(await _until(func() -> bool: return _gerald.line() != "", 200),
			"no word at a kill, from him either")
		_boot(Vector2.ZERO)
		assert_true(await _until(func() -> bool: return _gerald.line() == Gerald.NAME, 120))
		assert_true(await _until(func() -> bool: return _gerald.line() == Gerald.ASKS, 400))
		_game.free()


func test_he_talks_to_nobody_who_is_not_there() -> void:
	await _play()
	await _behead()
	_stand(60.0, 256.0)
	_boot(Vector2.ZERO)
	assert_false(await _until(func() -> bool: return _gerald.line() != "", 200))


func test_the_body_walks_home_over_everything() -> void:
	await _play()
	await _behead()
	var low := 0.0
	for _i: int in HOME_BY:
		_gerald.body.step(1.0 / 60.0)
		low = maxf(low, _gerald.body.position.y)
		if absf(_gerald.body.position.x - 240.0) < 6.0:
			assert_lt(_gerald.body.position.y, Gerald.HOME.y - 8.0, "over the cistern in a hop")
	assert_true(_gerald.body.is_waiting(), "he is home")
	assert_eq(_gerald.body.position, Gerald.HOME)
	assert_almost_eq(low, Gerald.HOME.y, 0.5, "and fell into nothing on the way")
	assert_false(_gerald.body.is_in_group(Foe.GROUP), "he is nobody's foe")


func test_kicked_home_he_is_put_on_backwards_and_it_is_kept() -> void:
	await _play()
	await _behead()
	_walk_home()
	_stand(60.0, 256.0)
	await _drop_head(195.0, 256.0)
	assert_true(await _until(func() -> bool: return Deeds.has(Deeds.GERALD_HOME), 500))
	assert_true(_gerald.body.has_head())
	assert_eq(_gerald.body.art().head_way, -1.0)
	assert_eq(_gerald.line(), Gerald.AT_HOME)
	assert_eq(_game.blood.remains().pieces().size(), 0, "there is one of it")
	assert_false(Deeds.has(Deeds.GERALD_WELL))
	await _frames(300)
	assert_eq(_gerald.body.doing, G.STANDING, "and that is that")


func test_down_the_well_he_stays() -> void:
	await _play()
	await _behead()
	await _drop_head(248.0, 256.0)
	assert_true(await _until(func() -> bool: return Deeds.has(Deeds.GERALD_WELL), 200))
	assert_eq(_gerald.line(), Gerald.IN_THE_WELL)
	assert_false(Deeds.has(Deeds.GERALD_HOME))


func test_he_comes_back_from_the_spikes_the_water_and_the_wrong_way() -> void:
	await _play()
	await _behead()
	for case: Array in [[480.0, 256.0, Gerald.WRONG_WAY], [824.0, 230.0, Gerald.WRONG_WAY],
			[760.0, 240.0, Gerald.WRONG_WAY]]:
		await _drop_head(600.0, 192.0)
		_gerald.head.points = PackedVector2Array([Vector2(case[0], float(case[1]) - 12.0)])
		_game.blood.send(_gerald.head, Vector2.ZERO)
		_gerald.set("_settled", false)
		assert_true(await _until(func() -> bool: return _gerald.line() == case[2], 200),
			"%s" % case[2])
		assert_true(await _until(func() -> bool:
			return float(_gerald.get("_sulk")) <= 0.0 and not _gerald.get("_settled"), 300))
		await _until(func() -> bool: return _gerald.head.lies_still(), 400)
		assert_false(_gerald.head.gone)
		assert_eq(_gerald.place_of(_gerald.head), Gerald.Place.FLOOR)
		assert_almost_eq(_gerald.head.position.y, 192.0, 5.0, "on the terrace again")


func test_he_is_put_where_a_foot_fits_behind_him() -> void:
	await _play()
	for at: Vector2 in [Vector2(717.0, 192.0), Vector2(462.0, 256.0), Vector2(600.0, 192.0)]:
		var put: Vector2 = _gerald.call("_with_footroom", at)
		assert_lte(put.x, at.x)
		assert_true(_game.level.is_solid_at(put + Vector2(20.0, 2.0)), "%s" % at)


func test_the_prince_can_kick_him_the_whole_way() -> void:
	await _play()
	await _behead()
	_walk_home()
	# By the feet alone and always from the right of him, as a player would: a
	# run at each place he comes to lie, and a dive kick once the cistern is near.
	var kicks := 0
	while kicks < 20 and not Deeds.has(Deeds.GERALD_HOME) and not _gerald.get("_over"):
		var lies := _gerald.head.position
		if lies.y > 240.0 and lies.x < 345.0 and lies.x > 272.0:
			await _dive_at(lies)
		else:
			_stand(lies.x + 14.0, lies.y + 3.4)
			_input.bits = PlayerInput.BIT_LEFT | (
				PlayerInput.BIT_WALK if lies.y > 240.0 and lies.x < 400.0 else 0)
			await _frames(10)
			_input.bits = 0
		await _until(func() -> bool:
			return _gerald.head == null or _gerald.head.lies_still(), 500)
		await _until(func() -> bool:
			return (_gerald.get("_over") or (_gerald.head != null and _gerald.get("_settled")
				and float(_gerald.get("_sulk")) <= 0.0 and _gerald.head.position.x > 208.0)), 500)
		kicks += 1
	gut.p("%d kicks" % kicks)
	assert_true(Deeds.has(Deeds.GERALD_HOME), "over the spikes, over the cistern, home")


## A jump from the right of `lies`, and down + JUMP over it.
func _dive_at(lies: Vector2) -> void:
	_stand(lies.x + 34.0, 256.0)
	_input.bits = PlayerInput.BIT_LEFT | PlayerInput.BIT_JUMP
	await _until(func() -> bool: return _game.player.position.x < lies.x + 9.0, 60)
	_input.bits = PlayerInput.BIT_DOWN
	await _frames(1)
	_input.bits = PlayerInput.BIT_DOWN | PlayerInput.BIT_JUMP
	await _frames(2)
	assert_eq(_game.player.state, Player.State.DIVE_KICK)
	await _frames(20)
	_input.bits = 0


func test_he_warns_of_the_well() -> void:
	await _play()
	await _behead()
	await _drop_head(330.0, 256.0)
	assert_true(await _until(func() -> bool:
		return _gerald.line() == Gerald.MIND_THE_WELL, 60))


func test_nothing_happens_where_heads_stay_on() -> void:
	for amount: Gore.Amount in [Gore.Amount.OFF, Gore.Amount.STANDARD]:
		Gore.use(amount)
		await _play()
		# Somebody else's, from before the setting was changed.
		_game.blood.lay_head(PatrolArt.new(), Vector2(700.0, 192.0))
		await _behead()
		assert_null(_gerald.body)
		assert_eq(_gerald.line(), "")
		_game.free()


func test_starting_over_puts_him_back() -> void:
	await _play()
	await _behead()
	await _drop_head(248.0, 256.0)
	await _until(func() -> bool: return Deeds.has(Deeds.GERALD_WELL), 200)
	_game.call("_restart")
	await _frames(3)
	assert_not_null(_guard(), "on his beat")
	assert_null(_gerald.body)
	assert_eq(_gerald.line(), "")
	await _behead()
	_boot(Vector2.ZERO)
	assert_true(await _until(func() -> bool: return _gerald.line() == Gerald.NAME, 120))


func test_a_respawn_leaves_him_as_he_is() -> void:
	await _play()
	await _behead()
	var body := _gerald.body
	var head := _gerald.head
	_game.call("_respawn")
	await _frames(3)
	assert_null(_guard(), "a guard cut down stays down")
	assert_eq(_gerald.body, body)
	assert_eq(_gerald.head, head)


func test_afterwards_he_sees_the_prince_off() -> void:
	for path: String in ["res://levels/chapter_02.txt", "res://levels/chapter_03.txt",
			"res://levels/chapter_04.txt", "res://levels/chapter_05.txt"]:
		_forget()
		await _play(path)
		assert_null(_gerald.body, "a stranger has nobody to see him off")
		_game.free()
		Deeds.record(Deeds.GERALD_HOME)
		await _play(path)
		var level := _game.level
		assert_true(Gerald.SEES_OFF.has(level.data.name), path)
		var at := _gerald.body.position
		assert_true(level.is_solid_at(at + Vector2(0.0, 1.0)), "%s: floor" % path)
		assert_false(level.is_solid_at(at - Vector2(0.0, 10.0)), "%s: air" % path)
		assert_true(await _until(func() -> bool:
			return _gerald.body.doing == G.SALUTING, 90), "%s: a salute" % path)
		_game.free()


func test_from_the_one_well_to_the_other() -> void:
	Deeds.record(Deeds.GERALD_WELL)
	await _play("res://levels/chapter_05.txt")
	assert_not_null(_gerald.head)
	assert_eq(_gerald.line(), Gerald.CONNECTED)
	await _frames(60)
	assert_false(_gerald.head.gone)
	assert_true(_gerald.head.lies_still())


func test_seven_lines_and_every_one_fits_the_narrowest_screen() -> void:
	assert_lte(Gerald.LINES.size(), 7)
	for line: String in Gerald.LINES:
		assert_lt(UiFont.width(line, UiFont.Cut.MICRO) + 6.0, 240.0 / GameCamera.ZOOM, line)


func test_a_deed_is_kept_and_nonsense_is_not_one() -> void:
	assert_false(Deeds.has(Deeds.GERALD_HOME))
	assert_true(Deeds.record(Deeds.GERALD_HOME), "news")
	assert_true(Deeds.record(Deeds.GERALD_WELL))
	assert_false(Deeds.record(Deeds.GERALD_HOME), "and not twice")
	assert_true(Deeds.has(Deeds.GERALD_HOME) and Deeds.has(Deeds.GERALD_WELL))
	var file := ConfigFile.new()
	file.set_value(Deeds.SECTION, Deeds.GERALD_HOME, "yes")
	file.save(UserData.at(Deeds.PATH))
	assert_false(Deeds.has(Deeds.GERALD_HOME))


func test_the_game_speaks_after_him_and_not_over_him() -> void:
	await _play()
	await _behead()
	await _drop_head(248.0, 256.0)
	await _until(func() -> bool: return _gerald.line() == Gerald.IN_THE_WELL, 200)
	await _frames(20)
	assert_false(_game.hud.lesson_showing(), "he has not finished")
	assert_true(await _until(func() -> bool: return _game.hud.lesson_showing(), 200))
	assert_eq(_gerald.line(), "")
