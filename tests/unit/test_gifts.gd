extends GutTest
## The gifts of an Endless descent (Gifts, GiftRules, GiftPage, docs/loop.md).
##
## Held here: the offer follows from the seed and what is already held, and never has
## anything in it he could not use; the page is moved, tapped, taken from and declined,
## and what is taken is there in the next ruin; and every word fits the narrowest screen
## with the thumb buttons up. What each gift does is test_gift_rules.gd's.

const ENDLESS := "res://scenes/generated_game.tscn"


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
	for first: int in 30:
		var gifts := Gifts.new()
		var depth := 2
		var offered := gifts.offer(first, depth)
		while not offered.is_empty():
			for gift: StringName in offered:
				assert_true(gifts.suits(gift), "%s beside %s" % [gift, gifts.held()])
			gifts.take(offered[0])
			depth += 1
			offered = gifts.offer(first, depth)
		assert_gte(gifts.held().size(), 7, "a deep descent finds most of them")
		for gift: StringName in Gifts.ALL:
			assert_false(gifts.suits(gift), "and nothing he could use was kept back")


func test_no_two_curses_and_nothing_useless() -> void:
	for one: StringName in Gifts.ALL:
		for other: StringName in Gifts.ALL:
			assert_eq(Gifts.quarrels(one, other), Gifts.quarrels(other, one))
	assert_true(Gifts.quarrels(Gifts.CROWN, Gifts.PURSE))
	assert_true(Gifts.quarrels(Gifts.CROWN, Gifts.FEAST), "nothing to heal")
	assert_true(Gifts.quarrels(Gifts.EDGE, Gifts.TEMPER), "nothing to finish")
	assert_false(Gifts.quarrels(Gifts.CROWN, Gifts.TEMPER))
	assert_false(Gifts.quarrels(Gifts.EDGE, Gifts.BITE), "a parry that kills")


func test_with_the_blood_off_they_are_coins() -> void:
	assert_eq(Gifts.words(Gifts.SWEET), "TEETH COME TO YOU")
	Gore.choose(Gore.Amount.OFF)
	assert_eq(Gifts.words(Gifts.SWEET), "COINS COME TO YOU")
	Gore.choose(Gore.DEFAULT)


func test_every_gift_has_a_name_words_and_a_mark() -> void:
	for gift: StringName in Gifts.ALL:
		assert_true(Gifts.NAMES.has(gift) and Gifts.WORDS.has(gift), gift)
		var rows: Array = Gifts.MARKS[gift]
		assert_eq(rows.size(), 9, gift)
		for row: String in rows:
			assert_eq(row.length(), 9, gift)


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
		assert_lt(UiFont.width(Gifts.words(gift), UiFont.Cut.MICRO), wide, gift)
