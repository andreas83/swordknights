extends GutTest
## The bamboo's stem and who sits in the leaves (scripts/worlds/china/bending_stem.gd,
## lurker.gd, docs/journey.md, "What China settled").
##
## Held here: a stem gives under him and not before, sets him down where the proof says it
## does, waits while he stands there and is up again when he has gone; it lends him no
## speed; the one in the leaves is told by a guard's twenty-seven frames, hits whoever runs
## on and not whoever stops, stands with his blade in the ground after it, and is a guard
## from then on.

const GAME := preload("res://scenes/game.tscn")
const TILE := 16.0
const RAVINE := """;! sheet bamboo
;! mark N stem bend=right reach=9 drop=3
; Ravine




     NN

  ===
 @
#######       #########
#######       #########
"""
const LEAVES := """;! sheet bamboo
;! mark X lurker
; Leaves

             X





 @
################################
"""


class Hand extends PlayerInput:
	var bits := 0

	func poll() -> void:
		apply_bits(bits)


var _hand: Hand


func after_each() -> void:
	Assist.reset()
	GameTheme.reset()


func _play(text: String) -> Game:
	GameTheme.use(&"china")
	var game := GAME.instantiate() as Game
	game.level_source = AsciiLevel.new()
	game.level_source.parse(text)
	add_child_autofree(game)
	_hand = Hand.new()
	game.player.input = _hand
	await wait_physics_frames(10)
	return game


func _stem(game: Game) -> BendingStem:
	for node: Node in game.entities().get_children():
		if node is BendingStem:
			return node as BendingStem
	return null


func _lurker() -> Lurker:
	for node: Node in get_tree().get_nodes_in_group(Foe.GROUP):
		if node is Lurker:
			return node as Lurker
	return null


func _into_the_crown(game: Game) -> void:
	var over := _stem(game).plank()
	game.player.position = Vector2(over.get_center().x, over.position.y - 1.0)
	game.player.velocity = Vector2.ZERO


func test_a_stem_lets_him_down_where_the_proof_says() -> void:
	var game := await _play(RAVINE)
	var stem := _stem(game)
	var home := stem.top_left
	await wait_physics_frames(60)
	assert_eq(stem.top_left, home, "nobody on it, nothing moves")
	_into_the_crown(game)
	await wait_physics_frames(200)
	assert_eq(stem.bent, 1.0)
	assert_almost_eq(stem.top_left, home + Vector2(9.0, 3.0) * TILE, Vector2(0.5, 0.5))
	assert_true(game.player.is_grounded(), "he is still on it")
	assert_almost_eq(game.player.position.x, stem.plank().get_center().x, 1.0)
	assert_almost_eq(game.player.velocity.x, 0.0, 0.01, "and it lent him no speed")
	var post := {}
	for mark: Dictionary in game.level.data.entities:
		if String(mark["kind"]) == "stem":
			post = mark
	assert_has(BendingStem.along(post), Vector2i(roundi(stem.top_left.x / TILE),
		roundi(stem.top_left.y / TILE)), "the proof's stair ends there")
	await wait_physics_frames(200)
	assert_eq(stem.bent, 1.0, "it stays for as long as he does")
	game.player.position = Vector2(20.0 * TILE, 9.0 * TILE)
	await wait_physics_frames(140)
	assert_eq(stem.top_left, home, "and is up again when he has gone")


func test_he_does_not_fall_off_on_the_way() -> void:
	var game := await _play(RAVINE)
	_into_the_crown(game)
	await wait_physics_frames(4)
	var off := 0
	for _i: int in 170:
		await get_tree().physics_frame
		if not game.player.is_grounded():
			off += 1
	assert_eq(off, 0)


## The first frame of each: told, let go of.
func _watch(lurker: Lurker) -> Array[int]:
	var told := -1
	var fell := -1
	for frame: int in 120:
		await get_tree().physics_frame
		if told < 0 and lurker.hang == Lurker.Hang.TELL:
			told = frame
		if fell < 0 and lurker.hang == Lurker.Hang.FALL:
			fell = frame
			break
	return [told, fell]


func test_he_is_told_like_everybody() -> void:
	var game := await _play(LEAVES)
	var lurker := _lurker()
	await wait_physics_frames(60)
	assert_eq(lurker.hang, Lurker.Hang.CLING, "he waits")
	game.player.position.x = 11.0 * TILE
	var at := await _watch(lurker)
	assert_almost_eq(at[1] - at[0], 27, 1, "twenty-seven frames, %s" % [at])
	Assist.load_saved(UserData.at("user://test_china_bamboo_assist.cfg"))
	Assist.set_longer_warnings(true)
	assert_gt(lurker.windup_time(), Patrol.WINDUP_TIME, "and longer for who asks for it")


func test_who_runs_on_is_hit_and_who_stops_is_not() -> void:
	var lost: Array[int] = []
	for stops: bool in [false, true]:
		var game := await _play(LEAVES)
		var lurker := _lurker()
		var whole := game.player.health
		_hand.bits = PlayerInput.BIT_RIGHT
		for _i: int in 200:
			await get_tree().physics_frame
			if lurker.hang == Lurker.Hang.TELL and stops:
				_hand.bits = 0
			if lurker.hang == Lurker.Hang.STUCK:
				break
		assert_eq(lurker.hang, Lurker.Hang.STUCK, "he has come down")
		assert_false(lurker.is_dangerous(), "with his blade in the ground")
		lost.append(whole - game.player.health)
		game.queue_free()
		await wait_physics_frames(2)
	assert_eq(lost, [1, 0] as Array[int])


func test_after_it_he_is_a_guard() -> void:
	var game := await _play(LEAVES)
	var lurker := _lurker()
	game.player.position.x = 10.0 * TILE
	await wait_until(func() -> bool: return lurker.hang == Lurker.Hang.STUCK, 3.0)
	await wait_physics_frames(ceili(Lurker.STUCK_TIME * 60.0) + 4)
	assert_eq(lurker.hang, Lurker.Hang.DOWN)
	assert_eq(lurker.facing, -1, "and has turned to him")
	assert_eq(lurker.take_blow(Foe.Blow.SWORD, game.player.position.x), Foe.Outcome.WOUNDED)


func test_his_fall_can_be_turned_aside_but_not_rolled_under() -> void:
	await _play(LEAVES)
	var lurker := _lurker()
	lurker.hang = Lurker.Hang.FALL
	var danger := lurker.dangers()[0]
	assert_true(lurker.is_dangerous())
	assert_false(danger.rollable)
	assert_true(danger.can_be_parried())
	assert_true(bool(danger.parry.call()))
	assert_eq(lurker.hang, Lurker.Hang.DOWN)
	assert_eq(lurker.state, Patrol.State.STAGGER)


## The wall (levels/world_china_3.txt, beat 8): the way over it goes back first. Without the
## stem that bends away from it, or without the long one that comes over it, nobody gets by.
func test_the_way_over_the_wall_goes_back_first() -> void:
	for gone: Array in [["left", 9, 1], ["right", 17, 1]]:
		var data := AsciiLevel.from_file("res://levels/world_china_3.txt")
		var before := data.entities.size()
		data.entities.assign(data.entities.filter(func(mark: Dictionary) -> bool:
			var given: Dictionary = mark.get("params", {})
			return String(mark["kind"]) != "stem" or String(given["bend"]) != String(gone[0]) \
				or int(given["reach"]) != int(gone[1]) or int(given["drop"]) != int(gone[2])))
		assert_eq(before - data.entities.size(), 1, "one stem: %s" % [gone])
		assert_false(bool(LevelReachability.verify(data)["ok"]), "without %s" % [gone])
