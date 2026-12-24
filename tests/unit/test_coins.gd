extends GutTest
## Coins: what a kill leaves, and what of it is kept (Coins, Purse, docs/loop.md).
##
## Held here: every registered foe is worth some and pays when it is beaten; they
## land, lie and are picked up by walking over them; a torch makes them safe, one
## already taken too; a death takes what is in the hand and leaves what is on the
## floor; nobody pays twice, not after a restart and not in a chapter picked up again;
## a finished chapter pays half; relics and guards who were let sit pay at the door;
## and the purse survives nonsense in its file.

const DeathWatch := preload("res://tests/death_watch.gd")
const GAME_SCENE := "res://scenes/game.tscn"
const ROOM := """; Coins





  @    t     p      *      t    D
#################################
"""


class ScriptedInput extends PlayerInput:
	var bits := 0

	func poll() -> void:
		apply_bits(bits)


var _game: Game
var _input: ScriptedInput


func after_each() -> void:
	Gore.use(Gore.DEFAULT)
	Campaign.reset()


func _play(text: String = ROOM) -> void:
	var data := AsciiLevel.new()
	data.parse(text)
	assert_eq(data.problems, PackedStringArray())
	_game = (load(GAME_SCENE) as PackedScene).instantiate() as Game
	_game.level_source = data
	add_child_autofree(_game)
	_input = ScriptedInput.new()
	_game.player.input = _input
	await wait_physics_frames(3)


func _guard() -> Foe:
	return Weight.foes(_game.entities())[0]


func _kill(foe: Foe) -> void:
	for _i: int in 9:
		if foe.is_alive():
			foe.strike(Foe.Blow.SWORD, foe.global_position.x - 5.0)


func _frames(count: int) -> void:
	for _i: int in count:
		await get_tree().physics_frame


## Stands him on column `x` of the floor.
func _stand(x: int) -> void:
	_game.player.put_at(_game.level.entity_world_position(Vector2i(x, 5)))
	await _frames(4)


func _collect_guard() -> void:
	_kill(_guard())
	await _frames(90)
	for x: int in range(8, 19):
		await _stand(x)


func test_every_kind_of_foe_is_worth_something() -> void:
	var kinds := 0
	for kind: String in EntityRegistry.kinds():
		var node := EntityRegistry.make(kind)
		if node is Foe:
			kinds += 1
			assert_gt((node as Foe).worth, 0, kind)
		node.free()
	assert_gt(kinds, 5, "the registry has foes in it")


func test_a_kill_leaves_coins_that_land_and_lie() -> void:
	await _play()
	var worth := _guard().worth
	_kill(_guard())
	assert_eq(_game.coins.on_the_floor(), worth, "thrown on the frame he died")
	assert_eq(_game.coins.carried, 0, "and not in the hand yet")
	await _frames(120)
	assert_eq(_game.coins.on_the_floor(), worth, "none fell through the floor")
	for coin: Dictionary in _game.coins._lying:
		assert_true(coin["lies"])
		assert_almost_eq((coin["at"] as Vector2).y, 6.0 * Level.TILE, 0.1)


func test_a_foe_killed_at_an_edge_does_not_throw_them_into_the_pit() -> void:
	for side: int in [-1, 1]:
		await _play(ROOM.replace("#".repeat(33), "#".repeat(12) + "       " + "#".repeat(14)))
		var guard := _guard()
		guard.set_physics_process(false)
		guard.position = _game.level.entity_world_position(Vector2i(11 if side < 0 else 19, 5))
		_game.player.put_at(guard.position + Vector2(20.0 * side, -40.0))
		_game.player.set_physics_process(false)
		_kill(guard)
		assert_eq(_game.coins.on_the_floor(), guard.worth)
		await _frames(200)
		assert_eq(_game.coins.on_the_floor(), guard.worth, "all still up here")


func test_walking_over_them_puts_them_in_the_hand() -> void:
	await _play()
	var worth := _guard().worth
	await _collect_guard()
	assert_eq(_game.coins.carried, worth)
	assert_eq(_game.coins.on_the_floor(), 0)
	assert_eq(Purse.balance(), 0, "carried is not kept")
	assert_eq(_game.hud.coins_text(), str(worth))


func test_they_are_seen_to_fly_before_they_can_be_taken() -> void:
	await _play()
	var guard := _guard()
	guard.set_physics_process(false)
	_game.player.put_at(guard.position)
	_kill(guard)
	await _frames(8)
	assert_eq(_game.coins.carried, 0, "he is standing in them")
	assert_eq(_game.coins.on_the_floor(), guard.worth)


func test_any_torch_makes_them_safe_even_one_behind_him() -> void:
	await _play()
	var worth := _guard().worth
	await _stand(7)
	await _stand(27)
	await _collect_guard()
	await _stand(7)
	assert_eq(_game.coins.carried, 0)
	assert_eq(Purse.balance(), worth, "banked at the torch he had long passed")
	assert_eq(_game.hud.coins_text(), "%d SAFE" % worth)
	assert_eq(_game.checkpoint, _game.level.entity_world_position(Vector2i(27, 5)),
		"and the checkpoint did not move back")


func test_a_death_takes_the_hand_and_leaves_the_floor() -> void:
	DeathWatch.expect_deaths(1)
	await _play()
	_kill(_guard())
	await _frames(60)
	_game.coins.carried = 2
	var lying := _game.coins.on_the_floor()
	_game.player.kill()
	assert_eq(_game.coins.carried, 0)
	assert_eq(_game.coins.on_the_floor(), lying)
	assert_eq(Purse.balance(), 0)


func test_a_restart_does_not_make_him_pay_again_for_what_is_safe() -> void:
	await _play()
	var worth := _guard().worth
	await _collect_guard()
	await _stand(7)
	_game._restart()
	await _frames(4)
	_kill(_guard())
	assert_eq(_game.coins.on_the_floor(), 0, "he has paid")
	assert_eq(Purse.balance(), worth)


func test_a_restart_before_a_torch_starts_the_account_over() -> void:
	await _play()
	await _collect_guard()
	_game._restart()
	await _frames(4)
	assert_eq(_game.coins.carried, 0)
	var again := _guard()
	_kill(again)
	assert_eq(_game.coins.on_the_floor(), again.worth, "nobody was paid for him")


func test_a_run_picked_up_again_remembers_who_has_paid() -> void:
	await _play()
	_game.coins.open_account("one", 1.0)
	await _collect_guard()
	await _stand(7)
	await _play()
	_game.coins.open_account("one", 1.0)
	_kill(_guard())
	assert_eq(_game.coins.on_the_floor(), 0)
	_game.coins.leave()
	assert_eq(Purse.paid("one"), PackedStringArray(), "forgotten once it is finished")


func test_a_finished_chapter_pays_half() -> void:
	await _play()
	_game.coins.open_account("one", 0.5)
	_kill(_guard())
	assert_eq(_game.coins.on_the_floor(), 2, "half of three, rounded up")


func test_the_campaign_opens_the_account_at_the_right_rate() -> void:
	var at := UserData.at("user://test_coins.cfg")
	for cleared: bool in [false, true]:
		var progress := CampaignProgress.open(at)
		if cleared:
			progress.record_clear(0, 50.0, 0, 6, 0, 3)
			progress.save()
		Campaign.selected = 0
		var campaign := (load("res://scenes/campaign_game.tscn") as PackedScene).instantiate()
		campaign.set("progress_path", at)
		add_child_autofree(campaign)
		var game: Game = campaign.call("game")
		assert_eq(game.coins.rate, 0.5 if cleared else 1.0)
		assert_eq(game.coins.run, "sun_terrace")
	DirAccess.remove_absolute(at)


func test_the_door_pays_for_relics_once_and_says_so() -> void:
	await _play()
	await _stand(20)
	assert_eq(_game.relics, 1)
	_game.coins.carried = 4
	await _stand(32)
	assert_eq(_game.phase, Game.Phase.COMPLETE)
	assert_eq(Purse.balance(), 4 + Coins.A_RELIC)
	assert_string_contains(_game._overlay_subtitle(), "+7 COINS")
	_game.coins.leave()
	assert_eq(Purse.balance(), 4 + Coins.A_RELIC, "one door, one pay")


func test_guards_who_were_let_sit_leave_an_envelope() -> void:
	for broken: bool in [false, true]:
		DirAccess.remove_absolute(UserData.at(Purse.PATH))
		var data := AsciiLevel.new()
		data.parse(ROOM)
		_game = (load(GAME_SCENE) as PackedScene).instantiate() as Game
		_game.level_source = data
		_game.on_strike = true
		add_child_autofree(_game)
		await _frames(4)
		if broken:
			_game.picket.end()
		_game.coins.leave()
		assert_eq(Purse.balance(), 0 if broken else Coins.AN_ENVELOPE)
		assert_eq(_game.coins.had_envelope, not broken)


## The longest it can be, on the narrowest screen the game is laid out for.
func test_the_longest_line_fits_the_narrowest_screen() -> void:
	await _play()
	Purse.add(99999)
	_game.coins.earned = 999
	for envelope: bool in [false, true]:
		_game.coins.had_envelope = envelope
		assert_lt(UiFont.width(_game.coins.tally(), UiFont.Cut.MICRO), 232.0)


func test_a_summoned_foe_pays_nothing() -> void:
	await _play()
	var foe := EntityRegistry.make("patrol") as Foe
	foe.position = _guard().position
	foe.level = _game.level
	_game._adopt_runtime(foe)
	_kill(foe)
	assert_eq(_game.coins.on_the_floor(), 0)


func test_they_are_coins_whatever_he_wants_of_blood() -> void:
	for amount: int in Gore.Amount.values():
		Gore.use(amount as Gore.Amount)
		assert_eq(Coins.noun(1), "COIN")
		assert_eq(Coins.noun(2), "COINS")


## The rim, the face and the hole, looked for where a player sees them, or it is a dot.
## Asked of every ramp there is, since the Moon has two tones for all of them.
func test_a_coin_shows_its_hole_and_its_rim_in_every_ramp() -> void:
	for id: StringName in [&"", &"comic", &"china", &"lake", &"moon",
			&"city_night"] as Array[StringName]:
		GameTheme.reset()
		if id != &"":
			assert_true(GameTheme.use(id), String(id))
		assert_gt(Palette.light.get_luminance() - Palette.ink.get_luminance(), 0.45, String(id))
		var middle := Vector2(0.0, -Coins.RADIUS - Coins.RIM)
		assert_eq(_tone_at(middle + Vector2(0.4, 0.2)), Palette.ink, "%s: a hole" % id)
		assert_eq(_tone_at(middle + Vector2(1.6, 0.0)), Palette.light, "%s: a face" % id)
		assert_eq(_tone_at(middle + Vector2(Coins.RADIUS + 0.4, 0.0)), Palette.ink,
			"%s: a rim" % id)
	assert_ne(Coins._minted(0)["points"], Coins._minted(2)["points"], "and it turns")
	GameTheme.reset()


## What is on top there, on a coin that shows its face.
func _tone_at(at: Vector2) -> Color:
	var coin := Coins._minted(0)
	var points: PackedVector2Array = coin["points"]
	var out := Color.TRANSPARENT
	for i: int in range(0, points.size(), 3):
		if Geometry2D.point_is_inside_triangle(at, points[i], points[i + 1], points[i + 2]):
			out = coin["colours"][i]
	return out


func test_a_broken_purse_is_an_empty_one() -> void:
	assert_true(Purse.is_new())
	var file := FileAccess.open(UserData.at(Purse.PATH), FileAccess.WRITE)
	file.store_string("[purse]\ncoins=-40\n[paid]\none=7\n")
	file.close()
	assert_eq(Purse.balance(), 0)
	assert_eq(Purse.paid("one"), PackedStringArray())
	Purse.add(5)
	assert_eq(Purse.balance(), 5)
	assert_false(Purse.is_new())
