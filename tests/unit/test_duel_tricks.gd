extends GutTest
## The pommel and the head hop (DuelTricks), on the real fighter: what each does,
## what gets out of it, what it costs, and that a snapshot carries all of it.

const Support := preload("res://tests/fighter_support.gd")
const DuelSupport := preload("res://tests/duel_support.gd")
const CpuSupport := preload("res://tests/cpu_support.gd")

var _stage: Support.Stage


func before_each() -> void:
	await wait_physics_frames(1)
	_stage = Support.build(self)


func after_each() -> void:
	_stage.dispose()


## A throws it at B, `gap` off, who holds `hold` all the while.
func _throw_it(gap: float, hold: int = 0, frames: int = 24) -> void:
	_stage.place(gap)
	_stage.step(Support.DOWN | Support.THROW, hold)
	_stage.run(frames - 1, 0, hold)


## A over B, `off` px from the middle of the head, on the way down.
func _drop_on(off: float, bits_b: int = 0, frames: int = 14) -> void:
	_stage.place(40.0)
	_stage.run(2, 0, bits_b)
	_stage.a.position = _stage.b.position + Vector2(off, -40.0)
	_stage.a.velocity = Vector2.ZERO
	for frame: int in frames:
		_stage.step(0, bits_b)
		if _stage.saw("hop"):
			return


## --- the pommel -----------------------------------------------------------------

func test_it_staggers_and_nothing_worse() -> void:
	_throw_it(50.0)
	assert_true(_stage.saw("bonk"))
	assert_eq(_stage.b.state, Fighter.State.STAGGER)
	assert_true(_stage.b.is_alive() and _stage.b.is_armed(), "no wound, and still a sword")
	assert_true(_stage.a.is_armed(), "the rest of the sword is where it was")
	var stood := _stage.b.state_frame
	while _stage.b.state == Fighter.State.STAGGER and stood < 100:
		stood = _stage.b.state_frame
		_stage.step(0, Support.ATTACK if stood % 2 == 0 else 0)
	assert_eq(stood, 30, "half a second, whatever they press")
	assert_eq(_stage.events.filter(func(e: Dictionary) -> bool: return e["kind"] == "bonk").size(),
		1, "once")


func test_it_goes_five_tiles() -> void:
	_throw_it(_stage.tuning.pommel_range + 4.0)
	assert_true(_stage.saw("bonk"))
	_throw_it(_stage.tuning.pommel_range + 14.0)
	assert_false(_stage.saw("bonk"))
	assert_eq(_stage.tuning.pommel_range, 80.0)


func test_once_a_life_and_then_down_throws_the_sword_again() -> void:
	_throw_it(120.0, 0, 40)
	assert_true(_stage.a.pommel_spent and _stage.a.is_free())
	_stage.step(Support.DOWN | Support.THROW, 0)
	assert_false(_stage.a.is_armed(), "the low throw is still there")
	assert_eq(_stage.a.blade.stance, Support.LOW)
	_stage.a.respawn_at(_stage.a.position, 1)
	assert_false(_stage.a.pommel_spent, "a new life, a new pommel")


func test_a_duck_goes_under_it_and_a_high_blade_turns_it() -> void:
	_throw_it(50.0, Support.DOWN | Support.WALK)
	assert_false(_stage.saw("bonk") or _stage.saw("tink"), "over a duck")
	_throw_it(50.0, Support.UP)
	assert_true(_stage.saw("tink"), "off the blade")
	assert_ne(_stage.b.state, Fighter.State.STAGGER)
	_throw_it(50.0, Support.DOWN)
	assert_true(_stage.saw("bonk"), "a LOW guard is standing up")


func test_a_back_is_hit_with_the_blade_held_high_or_not() -> void:
	for gap: int in range(40, 60):
		_stage.place(gap)
		_stage.b.facing = 1
		_stage.step(Support.DOWN | Support.THROW, Support.UP)
		_stage.run(23, 0, Support.UP)
		assert_true(_stage.saw("bonk"), "from %d px" % gap)


func test_unscrewing_it_in_reach_of_a_sword_is_fatal() -> void:
	_stage.place(22.0)
	_stage.step(Support.DOWN | Support.THROW, 0)
	_stage.step(0, Support.ATTACK)
	_stage.run(4, 0, 0)
	assert_false(_stage.a.is_alive(), "whatever height he held: no blade is up")
	_stage.run(20, 0, 0)
	assert_false(_stage.saw("bonk"), "and it went with him")


## --- the head hop ---------------------------------------------------------------

func test_a_head_is_somewhere_to_jump_from() -> void:
	_drop_on(0.0)
	assert_true(_stage.saw("hop"))
	assert_lt(_stage.a.velocity.y, -300.0, "up again")
	assert_eq(_stage.b.state, Fighter.State.SQUASHED)
	assert_eq(_stage.b.posture(), DuelTuning.DUCKED)
	assert_true(_stage.b.is_alive() and _stage.b.is_armed())
	_stage.run(_stage.tuning.squash_frames + 1, 0, 0)
	assert_true(_stage.b.is_free(), "and up again")


func test_beside_the_head_is_past_it() -> void:
	for off: float in [-9.0, 9.0]:
		_drop_on(off)
		assert_false(_stage.saw("hop"), "%d px off" % int(off))


func test_a_ducked_head_is_a_lower_one() -> void:
	_drop_on(0.0, Support.DOWN | Support.WALK)
	assert_true(_stage.saw("hop"))
	assert_almost_eq(_stage.b.position.y - _stage.a.position.y, 13.0, 14.0)


func test_nobody_is_held_down_by_hopping() -> void:
	_drop_on(0.0)
	var free := 0
	var hops := 1
	for frame: int in 240:
		_stage.events.clear()
		_stage.a.position.x = _stage.b.position.x
		_stage.step(0, 0)
		hops += int(_stage.saw("hop"))
		free += int(_stage.b.is_free())
	assert_gt(hops, 6, "they do go on hopping")
	assert_gt(free, 80, "and there is a third of the time and more to do something in")


## --- the snapshot ---------------------------------------------------------------

## Stepped from a snapshot taken on any frame of either trick, two fighters who
## have never seen it end where these do.
func test_a_snapshot_on_any_frame_carries_it() -> void:
	for trick: String in ["bonk", "hop"]:
		if trick == "bonk":
			_throw_it(50.0, 0, 1)
		else:
			_drop_on(0.0, 0, 1)
		for frame: int in 60:
			var kept := _both()
			_stage.run(3, 0, 0)
			var went := _both()
			_stage.a.respawn_at(Vector2(300.0, 60.0), -1)
			_stage.b.respawn_at(Vector2(340.0, 60.0), 1)
			_stage.a.read_state(kept, 0)
			_stage.b.read_state(kept, Fighter.state_bytes())
			assert_eq(_both(), kept, "%s %d is read as it was written" % [trick, frame])
			_stage.run(3, 0, 0)
			if _both() != went:
				fail_test("%s: parted within three frames of frame %d" % [trick, frame])
				return
			_stage.a.read_state(kept, 0)
			_stage.b.read_state(kept, Fighter.state_bytes())
			_stage.step(0, 0)
		assert_true(_stage.saw(trick), "it did happen")


func _both() -> PackedByteArray:
	var bytes := PackedByteArray()
	bytes.resize(Fighter.state_bytes() * 2)
	_stage.a.write_state(bytes, 0)
	_stage.b.write_state(bytes, Fighter.state_bytes())
	return bytes


## --- the computer ---------------------------------------------------------------

func test_the_computer_knows_what_has_been_done_to_somebody() -> void:
	var read := DuelRead.new()
	for pair: Array in [[Fighter.State.STAGGER, _stage.tuning.stagger_frames],
			[Fighter.State.SQUASHED, _stage.tuning.squash_frames],
			[Fighter.State.POMMEL, _stage.tuning.pommel_frames]]:
		var view := DuelView.new()
		view.tuning = _stage.tuning
		_stage.b.state = pair[0]
		_stage.b.state_frame = 5
		view.them = DuelView.Body.of(_stage.b)
		assert_eq(read.helpless(view), int(pair[1]) - 5)


func test_the_version_says_so() -> void:
	assert_gte(NetProtocol.VERSION, 13)
	assert_eq([Fighter.State.POMMEL, Fighter.State.STAGGER, Fighter.State.SQUASHED],
		[18, 19, 20], "appended")
	assert_eq(Fighter.state_bytes(), 100)
	var tuning := DuelTuning.new()
	assert_eq([tuning.pommel_release, tuning.pommel_frames, tuning.stagger_frames,
		tuning.squash_frames], [14, 32, 30, 18], "a change to one of these is a new version")
	assert_eq([tuning.pommel_speed, tuning.pommel_range], [600.0, 80.0])


## Everybody runs alike, so whoever is hopped over stays just out of a thrust's
## reach behind them, and used to run there, sword in hand, as far as the gate.
func test_a_chaser_out_of_reach_throws_it() -> void:
	const RUNS := 8
	var threw := 0
	for run: int in RUNS:
		var fight := DuelSupport.spawn_match(self)
		while fight.phase == DuelMatch.Phase.COUNTDOWN:
			fight.step(0, 0)
		var middle := fight.scroll + fight.strip.zone_width() * 0.5
		var spot: Vector2 = fight.strip.find_open_ground(middle, middle)["position"]
		fight.seats[0].respawn_at(spot, -1)
		fight.seats[1].respawn_at(spot + Vector2(34.0, 0.0), -1)
		fight.initiative = DuelMatch.Initiative.PLAYER_1
		var runner := CpuSupport.closing_bot(0, run)
		var cpu := DuelCpu.new(1, DuelBrain.Difficulty.HARD, run)
		# Both at a run before it looks up, so the distance is the one it is about.
		for frame: int in 12:
			fight.step(PlayerInput.BIT_LEFT, PlayerInput.BIT_LEFT)
			cpu.watch(fight)
		for frame: int in 150:
			fight.step(int(runner.call(fight)), cpu.next_bits())
			cpu.watch(fight)
			if not (fight.seats[1].node as Fighter).is_armed():
				threw += 1
				break
		fight.free()
	assert_gte(threw, RUNS / 2, "%d of %d threw it within two seconds and a half" % [threw, RUNS])
