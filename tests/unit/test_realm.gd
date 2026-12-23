extends GutTest
## A place with another gravity (scripts/core/realm.gd).
##
## Held here: Tuning's own functions answer for whichever realm is on, so there is one
## derivation and not two; what a body does in the air there is what they say; the proof
## takes the realm of the level it is given and not the one that is on; a game puts its
## level's realm on and takes it off with itself; and on Earth nothing at all has changed.

const GAME := preload("res://scenes/game.tscn")
const TILE := 16.0
## Seven tiles of nothing, which is one jump on the Moon and more than two on Earth.
const WIDE := """; Wide



 @                D
######       ########
######       ########
"""
const MOON := ";! realm moon\n"


class Hand extends PlayerInput:
	var bits := 0

	func poll() -> void:
		apply_bits(bits)


var _hand: Hand


func after_each() -> void:
	Realm.leave()


func _read(text: String) -> AsciiLevel:
	var level := AsciiLevel.new()
	level.parse(text)
	return level


func _play(text: String) -> Game:
	var game := GAME.instantiate() as Game
	game.level_source = _read(text)
	add_child_autofree(game)
	_hand = Hand.new()
	game.player.input = _hand
	await wait_physics_frames(20)
	return game


func test_the_same_functions_answer_for_both_places() -> void:
	assert_eq([Tuning.hop_tiles(), Tuning.grab_tiles(), Tuning.gap_tiles()], [2, 4, 3], "Earth")
	assert_true(Tuning.is_fatal_fall(400.0))
	Realm.enter(Realm.MOON)
	assert_eq([Tuning.hop_tiles(), Tuning.grab_tiles(), Tuning.gap_tiles()], [3, 5, 8], "Moon")
	assert_false(Tuning.is_fatal_fall(400.0), "nobody dies of a fall up here")
	Realm.leave()
	assert_eq(Tuning.hop_tiles(), 2, "and back")


func test_earth_is_exactly_the_tuning() -> void:
	assert_eq(Realm.gravity, Tuning.GRAVITY)
	assert_eq(Realm.jump_speed, Tuning.JUMP_SPEED)
	assert_eq(Realm.max_fall, Tuning.MAX_FALL_SPEED)
	assert_true(Realm.falls_kill)
	assert_eq(Realm.share(), 1.0)


## He is measured, not computed.
func test_he_jumps_as_high_as_the_functions_say() -> void:
	var game := await _play(MOON + WIDE)
	var from := game.player.position.y
	var top := from
	_hand.bits = PlayerInput.BIT_JUMP
	for _frame: int in 120:
		await get_tree().physics_frame
		top = minf(top, game.player.position.y)
	assert_almost_eq(from - top, Tuning.max_jump_rise(), 3.0)


func test_the_proof_takes_the_realm_of_the_level() -> void:
	assert_false(bool(LevelReachability.verify(_read(WIDE))["ok"]), "not on Earth")
	assert_true(bool(LevelReachability.verify(_read(MOON + WIDE))["ok"]), "in one jump up there")
	Realm.enter(Realm.MOON)
	assert_false(bool(LevelReachability.verify(_read(WIDE))["ok"]),
		"and not on Earth while the Moon is on")


func test_a_game_brings_its_realm_and_takes_it_away() -> void:
	var game := GAME.instantiate() as Game
	game.level_source = _read(MOON + WIDE)
	add_child(game)
	assert_eq(Realm.current, Realm.MOON)
	game.free()
	assert_eq(Realm.current, Realm.EARTH)


func test_a_realm_nobody_knows_is_the_earth_and_an_error() -> void:
	assert_eq(Realm.of(_read(";! realm mars\n" + WIDE)), Realm.EARTH)
	assert_push_error("no such realm")
