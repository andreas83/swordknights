extends GutTest
## A duel fighter's running jump turns once over, where a player can see it
## (FighterArt._flip(), DuelTuning.hop_frames()).
##
## The owner missed the adventure's jump flip in the duel. It was drawn, off the
## vertical speed, and a tapped jump -- most jumps on a phone -- is cut on its
## fifth frame: the turn stood at a quarter round and was nearly done one frame
## later. Held here, on a real fighter stepped frame by frame, with the art
## looking at each frame as a display does:
##
## - a tapped running jump and a held one turn once over with no jump in the
##   turn, and are all but upright on their last frame in the air;
## - the turn is settled at the take-off: letting go of the stick does not
##   stop it, a standing jump steered forward does not start one, and running
##   off a ledge is not a jump at all;
## - a rewind into the middle of a jump draws the frame it drew;
## - and the count the turn is timed to is the airtime the fighter flies.
##
## Seen to fail with the turn read off the vertical speed and the run judged
## every frame, as it was: the tap's turn steps 3.7 radians in one frame, the
## released stick and the steered jump and the ledge each go red; the held
## jump, the airtime and the rewind pass, the last because a turn read off the
## speed keeps nothing a rewind could lose.

const FIGHTER_SCENE := "res://scenes/fighter.tscn"
const DT := 1.0 / 60.0
const JUMP := PlayerInput.BIT_JUMP
const RIGHT := PlayerInput.BIT_RIGHT

## A ledge four tiles high with a floor beyond it.
const COURT := """........................................
........................................
........................................
........................................
........................................
........................................
........................................
........................................
#.......................................
#.......................................
###############.........................
###############.........................
###############.........................
########################################"""
const LEDGE := Vector2(48.0, 160.0)
const FLOOR := Vector2(300.0, 208.0)
## The most a turn may move in one frame: an eighth of the way round. The
## smoothest whole turn over a hop's fourteen frames peaks at 0.67 radians.
const STEP := TAU / 8.0

var _level: Level
var _fighter: Fighter
var _art: FighterArt


func before_each() -> void:
	await wait_physics_frames(1)
	_level = Level.new()
	add_child(_level)
	var ascii := AsciiLevel.new()
	ascii.parse(COURT)
	_level.build(ascii)
	_level.tilemap.update_internals()
	_fighter = (load(FIGHTER_SCENE) as PackedScene).instantiate() as Fighter
	_level.add_child(_fighter)
	_fighter.world = LevelWorld.new(_level)
	_fighter.setup(0, DuelTuning.new())
	_art = _fighter.get_node(^"FighterArt") as FighterArt
	await wait_physics_frames(1)


func after_each() -> void:
	if _level != null:
		_level.free()
		_level = null


## One frame of the fighter and one look by its art; the turn that look draws.
func _step(bits: int) -> float:
	_fighter.input.apply_bits(bits)
	_fighter.simulate(DT)
	_art._process(DT)
	return float(_art._posture()["spin"])


func _stand(at: Vector2, run: int = 0) -> void:
	_fighter.respawn_at(at, 1)
	for _frame: int in 10:
		_step(0)
	for _frame: int in run:
		_step(RIGHT)
	assert_true(_fighter.grounded, "on the floor before the jump")


## The turn on every frame in the air of a jump: JUMP down for `hold` frames,
## and `bits(frame)` held beside it, frame 0 the take-off.
func _flight(hold: int, bits: Callable) -> Array[float]:
	var spins: Array[float] = []
	for frame: int in 120:
		var spin := _step((JUMP if frame < hold else 0) | int(bits.call(frame)))
		if frame > 0 and _fighter.grounded:
			break
		spins.append(spin)
	return spins


func _held_right(_frame: int) -> int:
	return RIGHT


## Asserts a whole, smooth turn: never backward, never more than STEP in a
## frame, through the half turn, and all but upright as it lands.
func _assert_turns_once(spins: Array[float], what: String) -> void:
	var widest := 0.0
	var seen := 0
	for i: int in spins.size():
		var before := spins[i - 1] if i > 0 else 0.0
		# Upright at the end reads 0: the pose has no turn left in it.
		var now := spins[i] if spins[i] > 0.0 or i < spins.size() / 2 else TAU
		assert_gte(now, before - 0.001, "%s: frame %d does not turn back" % [what, i])
		widest = maxf(widest, now - before)
		if spins[i] > 0.0:
			seen += 1
		spins[i] = now
	assert_lte(widest, STEP, "%s: no frame turns more than an eighth (%.2f rad)"
		% [what, widest])
	assert_gte(seen, spins.size() - 3, "%s: turning for the whole of the air (%d of %d)"
		% [what, seen, spins.size()])
	assert_gt(spins[spins.size() - 1], TAU * 0.95, "%s: all but upright as it lands" % what)


func test_a_tapped_running_jump_turns_once_over() -> void:
	_stand(FLOOR, 30)
	var spins := _flight(1, _held_right)
	assert_lt(spins.size(), _fighter.tuning.jump_frames() - 3, "a tap is the short hop")
	_assert_turns_once(spins, "a tap")


func test_a_held_running_jump_turns_once_over() -> void:
	_stand(FLOOR, 30)
	var spins := _flight(99, _held_right)
	# Round a little past the apex, then down on its feet: the rest is upright.
	var hop := _fighter.tuning.hop_frames()
	_assert_turns_once(spins.slice(0, hop - 1), "a held jump")
	for i: int in range(hop, spins.size()):
		assert_eq(spins[i], 0.0, "a held jump: upright on frame %d, coming down" % i)


func test_letting_go_of_the_stick_does_not_stop_the_turn() -> void:
	_stand(FLOOR, 30)
	var spins := _flight(1, func(frame: int) -> int: return RIGHT if frame < 2 else 0)
	assert_lt(absf(_fighter.velocity.x), _fighter.tuning.run_speed * Acrobatics.FLIP_FROM,
		"the fighter did slow below a run in the air")
	_assert_turns_once(spins, "a jump let go of")


func test_a_standing_jump_stays_upright_however_it_is_steered() -> void:
	_stand(FLOOR)
	var spins := _flight(99, func(frame: int) -> int: return RIGHT if frame > 0 else 0)
	assert_gt(absf(_fighter.velocity.x), _fighter.tuning.run_speed * Acrobatics.FLIP_FROM,
		"the fighter did reach a run in the air")
	assert_eq(spins.max(), 0.0, "a standing jump does not begin a turn in the air")


func test_running_off_a_ledge_is_not_a_jump() -> void:
	_stand(LEDGE)
	var fell := 0
	for _frame: int in 200:
		var spin := _step(RIGHT)
		if _fighter.state != Fighter.State.JUMPING:
			if fell > 0:
				break
			continue
		fell += 1
		assert_eq(spin, 0.0, "falling off the ledge, frame %d: upright" % fell)
	assert_gt(fell, 8, "the fighter did fall four tiles")


## The online client rewinds: a correction puts the fighter back some frames
## and steps forward again. From a frame already falling, back into the rise --
## inside the frames a take-off is read from, and after them.
func test_a_rewind_into_a_jump_draws_the_frame_it_drew() -> void:
	var bytes := PackedByteArray()
	bytes.resize(Fighter.state_bytes())
	for back_to: int in [1, 2, 5, 7]:
		_stand(FLOOR, 30)
		var kept := 0.0
		var later: Array[float] = []
		for frame: int in 12:
			var spin := _step(RIGHT | (JUMP if frame == 0 else 0))
			if frame == back_to:
				_fighter.write_state(bytes, 0)
				kept = spin
			elif frame > back_to:
				later.append(spin)
		assert_gt(_fighter.velocity.y, 0.0, "falling when the correction came")
		assert_gt(kept, 0.0, "frame %d was mid-turn" % back_to)
		_fighter.read_state(bytes, 0)
		_art._process(DT)
		assert_almost_eq(float(_art._posture()["spin"]), kept, 0.0001,
			"rewound to frame %d: the turn it drew" % back_to)
		for i: int in later.size():
			assert_almost_eq(_step(RIGHT), later[i], 0.0001,
				"rewound to frame %d: and frame %d after it" % [back_to, i + 1])


func test_the_turn_is_timed_to_the_hop_the_fighter_flies() -> void:
	var tuning := _fighter.tuning
	_stand(FLOOR, 30)
	var hop := _flight(1, _held_right).size()
	_stand(FLOOR, 30)
	var full := _flight(99, _held_right).size()
	assert_eq(tuning.hop_frames(), hop + 1, "hop_frames() is the step a tap lands on")
	assert_eq(tuning.jump_frames(), full + 1, "as jump_frames() is a held jump's")
	assert_lt(hop, full, "and a tap is shorter than a held jump")
