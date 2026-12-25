extends GutTest
## The river's raft (scripts/worlds/china/raft.gd, carrier.gd, docs/journey.md, "What
## China settled").
##
## Held here: it waits for him and goes home without him; whoever stands on it is taken
## along to the unit, and a foe too; it lends him no speed, so a jump off it is as long as
## a jump off a bank; a crouched man goes under a low bridge and a standing one is left in
## front of it; one the current takes needs nobody; and the paper a level names is the
## paper it is painted on.

const GAME := preload("res://scenes/game.tscn")
const DeathWatch := preload("res://tests/death_watch.gd")
const TILE := 16.0
const ROOM := """;! sheet river
;! mark N raft wide=4
; Room




 @
####NNNNNNNNNNNNNNNN#########
####~~~~~~~~~~~~~~~~#########
####~~~~~~~~~~~~~~~~#########
"""


class Hand extends PlayerInput:
	var bits := 0

	func poll() -> void:
		apply_bits(bits)


var _hand: Hand


func after_each() -> void:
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


func _raft(game: Game) -> Raft:
	for node: Node in game.entities().get_children():
		if node is Raft:
			return node as Raft
	return null


func _aboard(game: Game) -> void:
	var over := _raft(game).plank()
	game.player.position = Vector2(over.get_center().x, over.position.y - 1.0)
	game.player.velocity = Vector2.ZERO


func test_it_waits_for_him_and_goes_home_without_him() -> void:
	var game := await _play(ROOM)
	var raft := _raft(game)
	await wait_physics_frames(200)
	assert_eq(raft.top_left.x, 4.0 * TILE, "it lies at its bank")
	_aboard(game)
	await wait_physics_frames(20)
	assert_eq(raft.top_left.x, 4.0 * TILE, "and does not go at once")
	await wait_physics_frames(260)
	assert_eq(raft.top_left.x, 16.0 * TILE, "it goes all the way")
	await wait_physics_frames(200)
	assert_eq(raft.top_left.x, 16.0 * TILE, "and stays while he stands there")
	game.player.position = Vector2(24.0 * TILE, 7.0 * TILE)
	await wait_physics_frames(400)
	assert_eq(raft.top_left.x, 4.0 * TILE, "and comes home for the next one")


func test_whoever_stands_on_it_stays_where_he_stands() -> void:
	var game := await _play(ROOM)
	var raft := _raft(game)
	_aboard(game)
	await wait_physics_frames(5)
	var where := game.player.position.x - raft.top_left.x
	await wait_physics_frames(150)
	assert_gt(raft.top_left.x, 8.0 * TILE, "it is out on the water")
	assert_almost_eq(game.player.position.x - raft.top_left.x, where, 0.5)
	assert_almost_eq(game.player.velocity.x, 0.0, 0.01, "and it lent him no speed")
	assert_true(game.player.is_grounded())
	assert_eq(game.level.kind_at_world(raft.plank().get_center()), Tiles.Kind.PLATFORM,
		"whoever asks what is under a foot is told")
	assert_eq(game.level.kind_at_world(Vector2(4.5 * TILE, 8.5 * TILE)), Tiles.Kind.WATER
		if game.level.data.kind_at(4, 8) == Tiles.Kind.WATER else Tiles.Kind.EMPTY,
		"and that it has gone from where it was")


func test_a_foe_aboard_goes_with_it() -> void:
	var game := await _play(ROOM.replace(" @\n", " @   p\n"))
	var raft := _raft(game)
	var foe := get_tree().get_first_node_in_group(Foe.GROUP) as Foe
	foe.set_physics_process(false)
	var where := foe.position.x - raft.top_left.x
	game.player.position = Vector2(raft.top_left.x + 50.0, raft.top_left.y - 1.0)
	await wait_physics_frames(75)
	assert_gt(raft.top_left.x, 5.5 * TILE, "it is out on the water")
	assert_almost_eq(foe.position.x - raft.top_left.x, where, 1.0, "where it stood")


func test_a_jump_off_it_is_the_jump_it_always_is() -> void:
	var far: Array[float] = []
	for moving: bool in [false, true]:
		var game := await _play(ROOM)
		if moving:
			_aboard(game)
			await wait_physics_frames(80)
			assert_true(_raft(game).moving)
		else:
			game.player.position = Vector2(22.0 * TILE, 7.0 * TILE)
			await wait_physics_frames(5)
		var from := game.player.position.x
		_hand.bits = PlayerInput.BIT_JUMP | PlayerInput.BIT_RIGHT
		await wait_physics_frames(25)
		far.append(game.player.position.x - from)
		_hand.bits = 0
		game.queue_free()
		await wait_physics_frames(2)
	# One frame more or less of standing on it is one frame of its way.
	assert_almost_eq(far[0], far[1], 1.0, "%s" % [far])


func test_down_is_the_way_under_a_bridge() -> void:
	var low := ROOM.replace("\n\n @\n", "\n            ##\n @\n")
	var ends: Array[float] = []
	for bits: int in [0, PlayerInput.BIT_DOWN]:
		var game := await _play(low)
		_aboard(game)
		_hand.bits = bits
		await wait_physics_frames(150)
		ends.append(game.player.position.x / TILE)
		game.queue_free()
		await wait_physics_frames(2)
	assert_lt(ends[0], 12.0, "whoever stands is held up by it")
	assert_gt(ends[1], 12.0, "whoever crouches goes under it")


## A bridge does not ask who is under it: a guard aboard does not know to keep down, and the
## river has him.
func test_a_bridge_takes_a_guard_off_a_raft() -> void:
	for low: bool in [true, false]:
		var room := ROOM.replace("wide=4", "wide=7").replace(" @\n", " @      p\n")
		if low:
			room = room.replace("\n\n @", "\n               ##\n @")
		var game := await _play(room)
		var raft := _raft(game)
		var guard: WeakRef = weakref(get_tree().get_first_node_in_group(Foe.GROUP))
		game.player.position = Vector2(raft.top_left.x + 8.0, raft.top_left.y - 1.0)
		_hand.bits = PlayerInput.BIT_DOWN
		var fell := false
		for _i: int in 420:
			await get_tree().physics_frame
			# He keeps to his corner, out of the guard's reach.
			if is_instance_valid(guard.get_ref()) and raft.moving:
				(guard.get_ref() as Patrol).position.x = maxf((guard.get_ref() as Patrol).position.x,
					raft.top_left.x + 60.0)
			fell = fell or not is_instance_valid(guard.get_ref()) \
				or (guard.get_ref() as Patrol).position.y > 9.0 * TILE
		assert_eq(fell, low, "with a bridge over the way: %s" % low)
		assert_true(game.player.is_alive())
		game.queue_free()
		await wait_physics_frames(2)


func test_one_the_current_takes_needs_nobody() -> void:
	var game := await _play(ROOM.replace("wide=4", "wide=4 from=right flow=1"))
	var raft := _raft(game)
	assert_eq(raft.top_left.x, 16.0 * TILE, "it lies at the far end")
	var least := 999.0
	var most := 0.0
	for _i: int in 700:
		await get_tree().physics_frame
		least = minf(least, raft.top_left.x)
		most = maxf(most, raft.top_left.x)
	assert_almost_eq(least, 4.0 * TILE, 1.0)
	assert_almost_eq(most, 16.0 * TILE, 1.0)
	while not (raft.top_left.x == 4.0 * TILE and not raft.moving):
		await get_tree().physics_frame
	_aboard(game)
	await wait_physics_frames(200)
	assert_gt(raft.top_left.x, 6.0 * TILE, "nor does it wait for whoever is on it")


func test_a_level_is_painted_on_the_sheet_it_names() -> void:
	var game := await _play(ROOM)
	assert_true((game.world as ChinaDesign).scroll is RiverSheet)
	var plain := await _play(ROOM.replace(";! sheet river\n", ""))
	assert_true((plain.world as ChinaDesign).scroll is ChinaScroll)


## Presentation, and still a promise: what goes through the water's line leaves a ring, and
## what comes down on a bank does not.
func test_the_water_answers_and_the_bank_does_not() -> void:
	DeathWatch.expect_deaths(1)
	var game := await _play(ROOM)
	var afloat := (game.world as ChinaDesign).scroll.get_node(^"Afloat") as RiverLife
	var top := _raft(game).top_left.y
	afloat._next = 99.0
	afloat._rings.clear()
	(game.world as ChinaDesign).scroll.land(Vector2(24.0 * TILE, top), 1.0)
	assert_eq(afloat.count(), 0, "a bank")
	(game.world as ChinaDesign).scroll.land(Vector2(12.0 * TILE, top), 1.0)
	assert_eq(afloat.count(), 1, "a raft")
	game.player.position = Vector2(12.0 * TILE, top + 2.0 * TILE)
	await wait_process_frames(3)
	assert_gt(afloat.count(), 2, "and somebody in it")
