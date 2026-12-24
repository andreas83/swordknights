extends GutTest
## The Comic's last page (scripts/worlds/comic/pen_hand.gd, last_page.gd): the hand that
## drew the others.
##
## Held here: every danger it has is told, and for how long; it is open only when it sticks,
## and a blow at any other time costs it nothing; each phase takes its number of wounds and
## the next begins; in the second, a man it draws is nobody until he is drawn, and the word
## he leaves is what brings the hand down; won phases outlive a death and not a restart; the
## letters come down on nobody and can be climbed; and the way out is shut until it is over.
## The whole of the fight is played by the machine in test_world_designs.

const DeathWatch := preload("res://tests/death_watch.gd")
const GAME := preload("res://scenes/game.tscn")
const LEVEL := "res://levels/world_comic_6.txt"
const STEP := 1.0 / 60.0


class Hand extends PlayerInput:
	func poll() -> void:
		apply_bits(0)


func after_each() -> void:
	GameTheme.reset()
	Assist.reset()


## A hand over a floor at 0, with the prince standing at `x` and no level at all.
func _alone(x: float = 0.0, phase: int = PenHand.Phase.PEN) -> PenHand:
	var hand := PenHand.new()
	add_child_autofree(hand)
	hand.set_physics_process(false)
	hand.position = Vector2(0.0, -PenHand.HIGH)
	hand.phase = phase as PenHand.Phase
	_stand(hand, x)
	return hand


func _stand(hand: PenHand, x: float, feet: float = 0.0) -> void:
	hand.target_rect = Rect2(x - 4.5, feet - 22.0, 9.0, 22.0)


## Ticks until `state`, and returns the frames it took, or -1.
func _until(hand: PenHand, state: PenHand.State, most: int = 900) -> int:
	for frame: int in most:
		if hand.state == state:
			return frame
		hand.tick(STEP)
	return -1


func _cut(hand: PenHand) -> Foe.Outcome:
	return hand.take_blow(Foe.Blow.SWORD, hand.position.x - 10.0)


func test_a_stab_is_told_and_where() -> void:
	var hand := _alone(40.0)
	assert_gt(_until(hand, PenHand.State.AIM), 60, "a first beat, and a look")
	assert_almost_eq(hand.mark, Vector2(40.0, 0.0), Vector2(11.0, 0.1), "over him")
	_stand(hand, 90.0)
	var told := 0
	while hand.state == PenHand.State.AIM:
		assert_false(hand.is_dangerous())
		hand.tick(STEP)
		told += 1
	assert_between(told, 26, 28, "for as long as everything is told")
	assert_true(hand.is_dangerous())
	_until(hand, PenHand.State.STUCK)
	assert_almost_eq(hand.position.x, 40.0, 11.0, "where it said, and not where he went")
	assert_false(hand.is_dangerous(), "a pen that sticks is no danger")


func test_a_line_is_told_and_goes_past_him() -> void:
	var hand := _alone(0.0)
	assert_gt(_until(hand, PenHand.State.SET, 2000), 0, "after some stabs")
	var told := 0
	var from := hand.mark.x
	assert_gt(absf(from), 80.0, "from some way off")
	while hand.state == PenHand.State.SET:
		assert_false(hand.is_dangerous())
		hand.tick(STEP)
		told += 1
	assert_gt(told, 27, "for longer than a stab")
	assert_eq(hand.dangers().size(), 1)
	assert_lt(hand.dangers()[0].rect.size.y, Tuning.max_jump_rise() - 8.0, "it can be jumped")
	_until(hand, PenHand.State.LIFT)
	assert_lt(hand.position.x * from, 0.0, "out on the other side of him")


func test_it_is_open_when_it_sticks_and_never_else() -> void:
	var hand := _alone(0.0)
	for _frame: int in 1500:
		hand.tick(STEP)
		assert_eq(hand.open, hand.state == PenHand.State.STUCK)
		if not hand.open:
			assert_eq(_cut(hand), Foe.Outcome.BLOCKED)
		if hand.wounds > 0:
			break
	assert_eq(hand.wounds, 0)
	_until(hand, PenHand.State.STUCK)
	assert_eq(hand.take_blow(Foe.Blow.KICK, 0.0), Foe.Outcome.BLOCKED, "feet do nothing to it")
	assert_eq(hand.take_blow(Foe.Blow.STOMP, 0.0), Foe.Outcome.NONE, "and it is no floor")
	assert_eq(_cut(hand), Foe.Outcome.WOUNDED)
	assert_eq(_cut(hand), Foe.Outcome.BLOCKED, "one a time")


func test_three_wounds_turn_the_page() -> void:
	var hand := _alone(0.0)
	var began: Array[int] = []
	hand.phase_begun.connect(func(which: int) -> void: began.append(which))
	for _wound: int in PenHand.WOUNDS[PenHand.Phase.PEN]:
		assert_gt(_until(hand, PenHand.State.STUCK, 1500), 0)
		_cut(hand)
	assert_eq(hand.state, PenHand.State.WON)
	_until(hand, PenHand.State.BEGIN)
	assert_eq(hand.phase, PenHand.Phase.PENCIL)
	assert_eq(began, [0, 1] as Array[int])


func test_spilled_ink_swells_before_it_runs_and_can_be_jumped() -> void:
	var hand := _alone(0.0, PenHand.Phase.INK)
	assert_gt(_until(hand, PenHand.State.STUCK), 0)
	assert_eq(hand.runs.size(), 2, "both ways")
	assert_false(hand.open, "the first time it does not stick")
	var still := 0
	while hand.dangers().is_empty():
		hand.tick(STEP)
		still += 1
	assert_between(still, 17, 19, "it swells first")
	assert_lt(hand.dangers()[0].rect.size.y, Tuning.max_jump_rise() - 8.0)
	assert_gt(_until(hand, PenHand.State.AIM), 0)
	assert_gt(_until(hand, PenHand.State.STUCK), 0)
	assert_true(hand.open, "the second time it does")


func test_every_tell_is_longer_with_the_assist() -> void:
	Assist.load_saved(UserData.at("user://test_comic_hand.cfg"))
	Assist.set_longer_warnings(true)
	var hand := _alone(0.0)
	_until(hand, PenHand.State.AIM)
	var told := _until(hand, PenHand.State.STAB)
	assert_almost_eq(float(told), 27.0 * Assist.LONGER, 1.5)


## --- on the page ----------------------------------------------------------------

func _play(phase: int) -> Game:
	GameTheme.use(&"comic")
	var game := GAME.instantiate() as Game
	game.level_source = AsciiLevel.from_file(LEVEL)
	add_child_autofree(game)
	game.player.input = Hand.new()
	await wait_physics_frames(3)
	var hand := _hand_of(game)
	hand.phase = phase as PenHand.Phase
	game.player.put_at(Vector2(hand.west + 40.0, hand.floor_y))
	return game


func _hand_of(game: Game) -> PenHand:
	for node: Node in game.entities().get_children():
		if node is PenHand and not node.is_queued_for_deletion():
			return node as PenHand
	return null


func _man_of(game: Game) -> Sketch:
	for node: Node in game.entities().get_children():
		var man := node as Sketch
		if man != null and man.post == "" and man.is_alive():
			return man
	return null


func test_the_word_somebody_leaves_is_what_brings_it_down() -> void:
	var game := await _play(PenHand.Phase.PENCIL)
	var hand := _hand_of(game)
	await wait_until(func() -> bool: return hand.state == PenHand.State.SKETCH, 5.0)
	var man := _man_of(game)
	assert_not_null(man, "he draws one")
	assert_gt(absf(man.position.x - game.player.position.x), 60.0, "not on top of him")
	await wait_physics_frames(roundi(PenHand.SKETCH_TIME * 60.0) - 12)
	assert_eq(hand.state, PenHand.State.SKETCH)
	assert_eq(man.bounds(), Rect2(), "who is nobody while he is drawn")
	await wait_until(func() -> bool: return man.inked, 5.0)
	assert_true(man.inked, "and then somebody")
	assert_false(hand.open)
	man.finish(man.position.x - 5.0)
	await wait_until(func() -> bool: return hand.state == PenHand.State.RUB, 4.0)
	assert_true(hand.open, "it is at the word, and it can be cut")
	var words := get_tree().get_nodes_in_group(ComicWord.WORDS)
	assert_eq(words.size(), 1)
	assert_eq(hand.position.y, (words[0] as ComicWord).middle().y)
	assert_eq(_cut(hand), Foe.Outcome.WOUNDED)
	assert_eq(get_tree().get_nodes_in_group(ComicWord.WORDS).size(), 0, "the word goes with it")


func test_won_phases_outlive_a_death_and_not_a_restart() -> void:
	DeathWatch.expect_deaths(1)
	var game := await _play(PenHand.Phase.PEN)
	var hand := _hand_of(game)
	hand.wounds = 2
	hand.state = PenHand.State.STUCK
	hand.open = true
	_cut(hand)
	assert_eq(hand.state, PenHand.State.WON)
	var first := hand.get_instance_id()
	game.player.kill()
	await wait_until(func() -> bool:
		var now := _hand_of(game)
		return now != null and now.get_instance_id() != first and game.phase == Game.Phase.PLAYING, 5.0)
	hand = _hand_of(game)
	assert_eq(hand.phase, PenHand.Phase.PENCIL, "the first stays won")
	assert_eq(hand.state, PenHand.State.AWAIT)
	game.call(&"_restart")
	await wait_physics_frames(3)
	assert_eq(_hand_of(game).phase, PenHand.Phase.PEN, "from the beginning")


func test_the_letters_come_down_on_nobody() -> void:
	var letter := BigLetter.new()
	add_child_autofree(letter)
	letter.cells = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]
	var under := Contact.new()
	under.alive = true
	under.body = Rect2(10.0, 10.0, 9.0, 22.0)
	letter.write()
	for _frame: int in 200:
		letter.meet(under)
	assert_eq(letter.stand, BigLetter.Stand.HANGING, "it waits")
	var away := Contact.new()
	away.alive = true
	away.body = Rect2(90.0, 10.0, 9.0, 22.0)
	for _frame: int in 40:
		letter.meet(away)
	assert_true(letter.is_standing())
	assert_eq(letter.current_kind(), Tiles.Kind.SOLID)


## No letter is needed for the way out, and none may shut anybody in: what they build is
## climbed from either side.
func test_what_he_writes_can_be_climbed_from_both_sides() -> void:
	var data := AsciiLevel.from_file(LEVEL)
	var tops: Dictionary = {}
	var floor_row := 0
	for mark: Dictionary in data.entities:
		if String(mark["kind"]) == "pen_hand":
			floor_row = (mark["cell"] as Vector2i).y + 1
	for mark: Dictionary in data.entities:
		if String(mark["kind"]) == "letter":
			for cell: Vector2i in mark["cells"]:
				tops[cell.x] = mini(int(tops.get(cell.x, 99)), cell.y)
	var columns := tops.keys()
	columns.sort()
	assert_gt(columns.size(), 6)
	for way: int in [1, -1]:
		var before := floor_row
		var order := columns.duplicate()
		if way < 0:
			order.reverse()
		var highest := floor_row
		for x: int in order:
			assert_lte(before - int(tops[x]), 3, "column %d from side %d" % [x, way])
			before = int(tops[x])
			highest = mini(highest, before)
		assert_eq(floor_row - highest, 5)


func test_the_full_stop_is_the_end_and_opens_the_door() -> void:
	var game := await _play(PenHand.Phase.THE_END)
	var hand := _hand_of(game)
	await wait_until(func() -> bool: return hand.state == PenHand.State.HOVER, 12.0)
	var top := Vector2.ZERO
	for node: Node in get_tree().get_nodes_in_group(BigLetter.THE_END):
		assert_true((node as BigLetter).is_standing())
		if (node as BigLetter).turn() == 4:
			top = Vector2((node as BigLetter).box().get_center().x, (node as BigLetter).box().position.y)
	assert_true(get_tree().has_group(ExitDoor.HELD_SHUT), "shut")
	game.player.put_at(top)
	await wait_until(func() -> bool: return hand.state == PenHand.State.AIM, 5.0)
	assert_true(hand.is_the_stop())
	assert_almost_eq(hand.aim_time(), Patrol.WINDUP_TIME * 2.0, 0.001, "told twice as long")
	game.player.put_at(top + Vector2(34.0, 0.0))
	await wait_until(func() -> bool: return hand.state == PenHand.State.STUCK, 3.0)
	assert_almost_eq(hand.position.y, top.y, 0.1, "on top of what he wrote")
	assert_eq(_cut(hand), Foe.Outcome.KILLED)
	assert_false(hand.is_alive())
	await wait_until(func() -> bool: return get_tree().get_first_node_in_group(
		ExitDoor.HELD_SHUT) == null, 5.0)
	assert_null(get_tree().get_first_node_in_group(ExitDoor.HELD_SHUT), "open")
