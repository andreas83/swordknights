extends GutTest
## The gifts of an Endless descent (Gifts, GiftRules, GiftPage, docs/loop.md).
##
## Held here: the offer follows from the seed and what is already held; each of the six
## does what its words say and nothing without being held; a death takes them all, and
## one of them forgives one a ruin; the page is moved, tapped, taken from and declined,
## and what is taken is there in the next ruin; and every word fits the narrowest screen
## with the thumb buttons up.

const DeathWatch := preload("res://tests/death_watch.gd")
const GAME_SCENE := "res://scenes/game.tscn"
const ENDLESS := "res://scenes/generated_game.tscn"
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


## --- the offer ----------------------------------------------------------------

func test_the_same_seed_offers_the_same_and_others_differ() -> void:
	var seen := {}
	for first: int in 40:
		var one := Gifts.new().offer(first, 2)
		assert_eq(one, Gifts.new().offer(first, 2))
		assert_eq(one.size(), Gifts.OFFERED)
		seen[str(one)] = true
		for gift: StringName in one:
			assert_eq(one.count(gift), 1)
	assert_gt(seen.size(), 20, "not the same three for everybody")
	assert_ne(str(Gifts.new().offer(7, 2)), str(Gifts.new().offer(7, 3)))


func test_what_he_has_is_not_offered_and_the_end_is_an_empty_hand() -> void:
	var gifts := Gifts.new()
	for depth: int in range(2, 2 + Gifts.ALL.size()):
		var offered := gifts.offer(11, depth)
		assert_eq(offered.size(), mini(Gifts.OFFERED, Gifts.ALL.size() - gifts.held().size()))
		for gift: StringName in offered:
			assert_false(gifts.has(gift))
		gifts.take(offered[0])
	assert_eq(gifts.offer(11, 20).size(), 0)


func test_every_gift_has_a_name_words_and_a_mark() -> void:
	for gift: StringName in Gifts.ALL:
		assert_true(Gifts.NAMES.has(gift) and Gifts.WORDS.has(gift), gift)
		var rows: Array = Gifts.MARKS[gift]
		assert_eq(rows.size(), 9, gift)
		for row: String in rows:
			assert_eq(row.length(), 9, gift)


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
	_game.player.state = Player.State.DIVE_KICK
	_game.rules.kicked(_foes()[0])
	assert_eq(_game.ways.words().back()["word"], "KICKED")
	_foes()[0].finish(0.0)
	assert_eq(_game.ways.words().back()["word"], "CUT", "and the next is a cut again")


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
	assert_true(_game.gifts.has(Gifts.HEEL), "another ruin, another opinion")
	_game._respawn()
	_game.player.kill()
	assert_eq(_game.gifts.held().size(), 0)


## --- between two ruins --------------------------------------------------------

func _endless() -> GeneratedGame:
	var endless := (load(ENDLESS) as PackedScene).instantiate() as GeneratedGame
	endless.seed_override = 2024
	add_child_autofree(endless)
	return endless


func _press(action: StringName) -> void:
	for down: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = down
		Input.parse_input_event(event)
		await wait_physics_frames(2)


func _next_ruin(endless: GeneratedGame) -> Game:
	await wait_until(func() -> bool: return endless.page == null and not Flow.busy(), 4.0)
	return endless.get("_game")


func test_what_is_taken_is_there_in_the_next_ruin() -> void:
	var endless := _endless()
	await wait_until(func() -> bool: return not Flow.busy(), 3.0)
	endless._descend()
	assert_not_null(endless.page)
	assert_null(endless.get("_game"), "no ruin behind the page")
	var offered := Gifts.new().offer(2024, 2)
	for i: int in offered.size():
		assert_eq(StringName(endless.page.rows()[i]["id"]), offered[i])
	await wait_physics_frames(2)
	endless.page.move(1)
	await _press(&"jump")
	var game: Game = await _next_ruin(endless)
	assert_eq(endless.gifts.held(), [offered[1]] as Array[StringName])
	assert_true(game.gifts.has(offered[1]))
	assert_not_null(TouchControls.of(game), "the ruin's own thumb buttons")
	assert_null(TouchControls.of(endless), "and no second set over them")
	assert_eq(endless.depth, 2)


func test_sword_goes_on_without_one() -> void:
	var endless := _endless()
	await wait_until(func() -> bool: return not Flow.busy(), 3.0)
	endless.gifts.set("_forgiven", true)
	endless._descend()
	watch_signals(endless.page)
	var page := endless.page
	await wait_physics_frames(2)
	await _press(&"attack")
	assert_signal_emitted_with_parameters(page, "chosen", [GiftPage.NONE])
	var game: Game = await _next_ruin(endless)
	assert_not_null(game)
	assert_false(endless.gifts.get("_forgiven"), "a new ruin has its own free death")
	assert_eq(endless.gifts.held().size(), 0)


func test_androids_back_does_not_strand_him_on_the_page() -> void:
	var endless := _endless()
	await wait_until(func() -> bool: return not Flow.busy(), 3.0)
	endless._descend()
	await wait_physics_frames(2)
	endless.notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	assert_not_null(await _next_ruin(endless))


func test_with_nothing_left_to_give_there_is_no_page() -> void:
	var endless := _endless()
	await wait_until(func() -> bool: return not Flow.busy(), 3.0)
	for gift: StringName in Gifts.ALL:
		endless.gifts.take(gift)
	endless._descend()
	assert_null(endless.page)
	assert_not_null(endless.get("_game"))


func test_a_tap_selects_and_a_second_takes() -> void:
	var page := GiftPage.make([Gifts.SKIP, Gifts.TEMPER, Gifts.BITE], [], null)
	add_child_autofree(page)
	watch_signals(page)
	await wait_physics_frames(3)
	var middle := page.row_rect(1).get_center()
	assert_true(page.tap(middle))
	assert_eq(page.selected(), Gifts.TEMPER)
	assert_signal_not_emitted(page, "chosen")
	page.tap(middle)
	assert_signal_emitted_with_parameters(page, "chosen", [Gifts.TEMPER])


## 240 units of screen less JUMP's corner, and a safe area's margin on the left.
func test_the_words_fit_beside_the_thumb_on_the_narrowest_phone() -> void:
	var room := UiLayout.content(Vector2(240.0, 180.0))
	var wide := 240.0 - PauseMenu.JUMP_CORNER - room.position.x - 24.0
	for gift: StringName in Gifts.ALL:
		assert_lt(UiFont.width(Gifts.NAMES[gift], UiFont.Cut.TEXT), wide, gift)
		assert_lt(UiFont.width(Gifts.WORDS[gift], UiFont.Cut.MICRO), wide, gift)
