extends GutTest
## The armoury's seven swords (scripts/core/swords.gd), what they cost and what they do.
##
## Held here: the plain one is Tuning, number for number, and is what somebody wears who
## never bought anything; each of the others gives something and takes something; coins
## leave the purse once and only for what is got; a purse from before keeps all of it; no
## sword changes a frame of how he moves; each does what its card says in a real game; and
## with every one of them the chapters of the second journey are still finished.

const GAME := preload("res://scenes/game.tscn")
const Runner := preload("res://tests/world_runner.gd")
const DeathWatch := preload("res://tests/death_watch.gd")
const SPARE_DEATHS := 6
const LONGEST := 60 * 200
const ROOM := "; Room\n\n\n\n\n @       %s                D\n%s\n%s\n"


class Hand extends PlayerInput:
	var bits := 0

	func poll() -> void:
		apply_bits(bits)


var _hand: Hand


func before_each() -> void:
	_empty()


func after_each() -> void:
	_empty()
	GameTheme.reset()


func _empty() -> void:
	if FileAccess.file_exists(UserData.at(Purse.PATH)):
		DirAccess.remove_absolute(UserData.at(Purse.PATH))


func _play(sword: StringName, foe: String = " ") -> Game:
	var game := GAME.instantiate() as Game
	game.level_source = AsciiLevel.new()
	game.level_source.parse(ROOM % [foe, "#".repeat(30), "#".repeat(30)])
	add_child_autofree(game)
	_hand = Hand.new()
	game.player.input = _hand
	game.player.wear(Swords.make(sword))
	await wait_physics_frames(20)
	return game


func _foe(game: Game) -> Foe:
	for foe: Foe in Weight.foes(game.entities()):
		return foe
	return null


## --- the table ----------------------------------------------------------------

func test_the_plain_one_is_the_game_as_it_was() -> void:
	assert_eq(Purse.worn(), Swords.PLAIN)
	for sword: Swords in [Swords.new(), Swords.make(Swords.PLAIN), Swords.make(&"spoon")] \
			as Array[Swords]:
		assert_eq(sword.reach, Tuning.ATTACK_REACH)
		assert_eq(sword.recover, 0.0)
		assert_eq(sword.parry, 1.0)
		assert_eq(sword.throw_range, Tuning.THROW_RANGE)
		assert_false(sword.home or sword.breaks)


func test_each_of_the_others_gives_and_takes() -> void:
	for id: StringName in Swords.ALL:
		if id == Swords.PLAIN:
			continue
		var sword := Swords.make(id)
		var gives := sword.reach > Tuning.ATTACK_REACH or sword.breaks or sword.home \
			or sword.parry > 1.0 or sword.recover < 0.0
		var takes := sword.reach < Tuning.ATTACK_REACH or sword.recover > 0.0 \
			or sword.throw_range < Tuning.THROW_RANGE or sword.parry < 1.0
		assert_true(gives and takes, String(id))


func test_his_page_sells_wears_and_fits() -> void:
	var page := ArmouryPage.new()
	add_child_autofree(page)
	page.open()
	assert_eq(page.chosen(), Swords.PLAIN)
	page.move(1)
	assert_false(page.take(), "nothing in the purse")
	assert_string_contains(page.offer(), "SHORT")
	Purse.add(45)
	assert_true(page.take())
	assert_eq(Purse.worn(), Swords.RAPIER)
	assert_eq(Purse.balance(), 5)
	page.move(-1)
	assert_true(page.take(), "the old one is still his")
	assert_eq(Purse.balance(), 5, "and costs nothing")
	for id: StringName in Swords.ALL:
		for line: String in [Swords.ALL[id]["gives"], Swords.ALL[id]["takes"]]:
			assert_lte(UiType.width(line, UiFont.Cut.MICRO),
				ArmouryPage.WORDS_WIDTH - ArmouryPage.LABEL_WIDTH, line)
	assert_lte(ArmouryPage.WORDS_WIDTH, 240.0 - 2.0 * UiLayout.GUTTER, "on the narrowest screen")


func test_a_finger_on_the_rack_chooses_and_then_takes() -> void:
	var page := ArmouryPage.new()
	add_child_autofree(page)
	page.open()
	page.queue_redraw()
	await wait_process_frames(2)
	assert_eq(page._rects.size(), Swords.ALL.size())
	Purse.add(60)
	var falchion := page._rects[2].get_center()
	assert_true(page.tap(falchion))
	assert_eq(page.chosen(), Swords.FALCHION)
	assert_eq(Purse.balance(), 60, "looking costs nothing")
	page.tap(falchion)
	assert_eq(Purse.worn(), Swords.FALCHION)
	assert_eq(Purse.balance(), 0)


## Every outline has to be one the renderer can fill, at the hand's size and large, or the
## blade is an error in the log and a gap in his hand.
func test_every_blade_is_one_whole_shape() -> void:
	var seen := {}
	for id: StringName in Swords.ALL:
		for steps: int in [SwordArt.STEPS, SwordArt.STEPS_LARGE]:
			var points := SwordArt.outline(id, steps)
			assert_false(Geometry2D.triangulate_polygon(Transform2D(0.0, Vector2(11.0, 1.0), 0.0,
				Vector2.ZERO) * points).is_empty(), "%s in %d steps" % [id, steps])
			seen[points] = true
	assert_eq(seen.size(), 2 * Swords.ALL.size(), "and no two are the same")


## --- the purse ------------------------------------------------------------------

func test_coins_are_paid_once_and_only_for_what_is_got() -> void:
	Purse.add(50)
	assert_false(Purse.buy(Swords.CHAIN, 90), "not enough")
	assert_eq(Purse.balance(), 50, "and nothing is taken for nothing")
	assert_true(Purse.buy(Swords.RAPIER, 40))
	assert_eq(Purse.balance(), 10)
	assert_false(Purse.buy(Swords.RAPIER, 5), "it is his already")
	assert_eq(Purse.balance(), 10)
	Purse.wear(Swords.BREAKER)
	assert_eq(Purse.worn(), Swords.PLAIN, "nobody wears what is not his")
	Purse.wear(Swords.RAPIER)
	assert_eq(Purse.worn(), Swords.RAPIER)
	Purse.wear(Swords.BREAKER)
	assert_eq(Purse.worn(), Swords.RAPIER, "nor loses the one he wears by asking")
	Purse.add(5, "chapter", PackedStringArray(["p@1"]))
	assert_eq(Purse.worn(), Swords.RAPIER, "the next torch does not take it off him")


## Written by hand as the game wrote it when the money was teeth: [purse] teeth, and two
## swords that have another name now.
func test_a_purse_from_before_keeps_its_balance_and_its_swords() -> void:
	var file := FileAccess.open(UserData.at(Purse.PATH), FileAccess.WRITE)
	file.store_string("""[purse]

teeth=137
swords=PackedStringArray("cleaver", "umbrella", "chain")
worn="umbrella"

[paid]

sun_terrace=PackedStringArray("patrol@12,5")
""")
	file.close()
	assert_eq(Purse.balance(), 137)
	assert_false(Purse.is_new())
	assert_eq(Purse.worn(), Swords.BREAKER)
	for sword: StringName in [Swords.FALCHION, Swords.BREAKER, Swords.CHAIN] as Array[StringName]:
		assert_true(Purse.owns(sword), String(sword))
	assert_false(Purse.owns(Swords.RAPIER), "nor is he given what he never bought")
	assert_eq(Purse.paid("sun_terrace"), PackedStringArray(["patrol@12,5"]))
	Purse.add(3)
	assert_true(Purse.buy(Swords.RAPIER, 40), "and it can be spent")
	assert_eq(Purse.balance(), 100)
	assert_eq(Purse.worn(), Swords.BREAKER)
	assert_true(Purse.owns(Swords.FALCHION), "once it is written the new way, too")


func test_the_old_swords_do_what_they_did() -> void:
	assert_true(Swords.make(Swords.now_called(&"cleaver")).breaks)
	assert_eq(Swords.make(Swords.now_called(&"cleaver")).reach, 11.0)
	assert_eq(Swords.make(Swords.now_called(&"umbrella")).parry, 1.5)
	assert_eq(Swords.make(Swords.now_called(&"umbrella")).reach, 11.0)


## An older version, played for an evening in between, counts teeth again beside the coins.
func test_teeth_beside_coins_are_added_once() -> void:
	var file := ConfigFile.new()
	file.set_value("purse", "coins", 50)
	file.set_value("purse", "teeth", 7)
	file.save(UserData.at(Purse.PATH))
	assert_eq(Purse.balance(), 57)
	Purse.add(1)
	assert_eq(Purse.balance(), 58)


func test_a_purse_somebody_wrote_in_is_not_trusted() -> void:
	var file := ConfigFile.new()
	file.set_value("purse", "worn", "falchion")
	file.set_value("purse", "swords", 7)
	file.save(UserData.at(Purse.PATH))
	assert_eq(Purse.worn(), Swords.PLAIN)


func test_a_game_puts_the_worn_one_in_his_hand() -> void:
	Purse.add(500)
	Purse.buy(Swords.CHAIN, 90)
	Purse.wear(Swords.CHAIN)
	var game := GAME.instantiate() as Game
	game.level_source = AsciiLevel.new()
	game.level_source.parse(ROOM % [" ", "#".repeat(30), "#".repeat(30)])
	add_child_autofree(game)
	assert_eq(game.player.sword.id, Swords.CHAIN)
	assert_true(game.player.moves.blade.comes_home)


## --- what they do -----------------------------------------------------------------

func test_no_sword_changes_how_he_runs_and_jumps() -> void:
	var first: PackedVector2Array = []
	for id: StringName in Swords.ALL:
		var game := await _play(id)
		var path := PackedVector2Array()
		for frame: int in 90:
			_hand.bits = PlayerInput.BIT_RIGHT | (PlayerInput.BIT_JUMP if frame > 20 else 0)
			await get_tree().physics_frame
			path.append(game.player.position)
		game.free()
		if id == Swords.PLAIN:
			first = path
		assert_eq(path, first, String(id))


## Frames in which nothing can be done, from the press on, and how far the swing reached.
func _swing(game: Game) -> Vector2:
	var out := Vector2.ZERO
	_hand.bits = PlayerInput.BIT_ATTACK
	for _frame: int in 60:
		await get_tree().physics_frame
		_hand.bits = 0
		if game.player.state == Player.State.ATTACK:
			out.x += 1.0
		out.y = maxf(out.y, game.player.attack_rect().size.x)
	return out


func test_the_rapier_reaches_further_and_comes_back_later() -> void:
	var plain := await _swing(await _play(Swords.PLAIN))
	var rapier := await _swing(await _play(Swords.RAPIER))
	assert_gt(rapier.y, plain.y)
	assert_gt(rapier.x, plain.x + 5.0)


func test_the_katana_is_ready_again_sooner() -> void:
	var plain := await _swing(await _play(Swords.PLAIN))
	var katana := await _swing(await _play(Swords.KATANA))
	assert_eq(katana.y, plain.y)
	assert_lt(katana.x, plain.x - 1.0)
	assert_gt(Tuning.ATTACK_TIME + Swords.make(Swords.KATANA).recover, Tuning.ATTACK_TIME * 0.8,
		"the live part of the swing is whole")


func test_the_flamberge_reaches_furthest_and_parries_least() -> void:
	var rapier := await _swing(await _play(Swords.RAPIER))
	var flamberge := await _swing(await _play(Swords.FLAMBERGE))
	assert_gt(flamberge.y, rapier.y)
	var game := await _play(Swords.FLAMBERGE)
	_hand.bits = PlayerInput.BIT_UP | PlayerInput.BIT_ATTACK
	var up := 0
	for _frame: int in 40:
		await get_tree().physics_frame
		_hand.bits = 0
		up += int(game.player.is_parrying())
	assert_between(up, 5, 9, "twelve frames with any other")


func test_the_falchion_opens_a_shield_and_the_plain_one_does_not() -> void:
	for id: StringName in [Swords.PLAIN, Swords.FALCHION] as Array[StringName]:
		var game := await _play(id, "w")
		var wall := _foe(game) as Bastion
		assert_not_null(wall)
		game.player.position.x = wall.position.x - 20.0
		wall.facing = -1
		await _swing_until_met(game)
		if id == Swords.PLAIN:
			assert_ne(wall.state, Bastion.State.OPENED)
		else:
			assert_eq(wall.state, Bastion.State.OPENED)
		assert_eq(wall.health, Bastion.MAX_HEALTH, "opened is not wounded")
		game.free()


func _swing_until_met(game: Game) -> void:
	_hand.bits = PlayerInput.BIT_ATTACK
	for _frame: int in 14:
		await get_tree().physics_frame
		game.player.position.x = _foe(game).position.x - 20.0


func test_the_chain_sword_is_back_without_being_fetched() -> void:
	var out := {}
	var far := {}
	for id: StringName in [Swords.PLAIN, Swords.CHAIN] as Array[StringName]:
		var game := await _play(id)
		_hand.bits = PlayerInput.BIT_THROW
		var from := game.player.position.x
		out[id] = 0
		far[id] = 0.0
		for _frame: int in 100:
			await get_tree().physics_frame
			_hand.bits = 0
			var blade := game.player.moves.blade
			out[id] += int(not blade.is_held())
			if blade.is_flying():
				far[id] = maxf(far[id], blade.position.x - from)
		game.free()
	assert_lt(out[Swords.CHAIN], 60)
	assert_gt(out[Swords.PLAIN], 80)
	assert_lt(far[Swords.CHAIN], far[Swords.PLAIN] * 0.7)


func test_the_swordbreaker_parries_longer_and_is_down_longer() -> void:
	var up := {}
	var down := {}
	for id: StringName in [Swords.PLAIN, Swords.BREAKER] as Array[StringName]:
		var game := await _play(id)
		_hand.bits = PlayerInput.BIT_UP | PlayerInput.BIT_ATTACK
		up[id] = 0
		down[id] = 0
		for _frame: int in 60:
			await get_tree().physics_frame
			_hand.bits = 0
			up[id] += int(game.player.is_parrying())
			down[id] += int(game.player.state == Player.State.PARRY)
		game.free()
	assert_gt(up[Swords.BREAKER], int(up[Swords.PLAIN]) + 4)
	assert_gt(down[Swords.BREAKER], int(down[Swords.PLAIN]) + 8)


## --- the whole way -----------------------------------------------------------------

## The machine player, with one chapter for each sword it can buy. The first
## five were played through all three worlds on 2026-12-24 without a death; that takes nine
## minutes, which is too long for every gate. TOUR says which are left.
const TOUR := {
	Swords.RAPIER: &"china", Swords.FALCHION: &"comic", Swords.CHAIN: &"moon",
	Swords.BREAKER: &"china", Swords.KATANA: &"moon", Swords.FLAMBERGE: &"comic",
}


func test_a_chapter_is_finished_with_every_sword() -> void:
	assert_eq(TOUR.size(), Swords.ALL.size() - 1, "every one but the plain")
	for id: StringName in TOUR:
		var world: StringName = TOUR[id]
		GameTheme.use(world)
		var game := GAME.instantiate() as Game
		game.level_source = AsciiLevel.from_file("res://levels/world_%s.txt" % world)
		add_child(game)
		game.player.wear(Swords.make(id))
		game.player.input = Runner.drive(game)
		var done := [false]
		game.level_completed.connect(func(_t: float, _r: int, _n: int) -> void:
			done[0] = true)
		var before := DeathWatch.deaths_so_far()
		DeathWatch.expect_deaths(before + SPARE_DEATHS)
		for _frame: int in LONGEST:
			await get_tree().physics_frame
			if done[0] or DeathWatch.deaths_so_far() - before > SPARE_DEATHS:
				break
		var deaths := DeathWatch.deaths_so_far() - before
		DeathWatch.expect_deaths(DeathWatch.deaths_so_far())
		gut.p("%s with %s: %.0f s, %d deaths" % [world, id, game.elapsed, deaths])
		assert_true(done[0], "%s with %s, as far as column %d" % [world, id,
			int(game.player.position.x / 16.0)])
		assert_lte(deaths, SPARE_DEATHS, "%s with %s is fair" % [world, id])
		game.queue_free()
		await wait_physics_frames(2)
		GameTheme.reset()
