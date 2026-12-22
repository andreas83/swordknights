extends GutTest
## THROW beside a fighter who is down (DuelExecution): the attack, the way out,
## and the way out tried too soon. On the real fighter, inside a physics frame.
##
## The frames are asked of DuelTuning and pressed one by one, so the window that
## is measured is the window there is.

const Support := preload("res://tests/fighter_support.gd")
const DuelSupport := preload("res://tests/duel_support.gd")

const STANCES: Array[int] = [Support.HIGH, Support.MID, Support.LOW]

var _stage: Support.Stage


func before_each() -> void:
	await wait_physics_frames(1)
	_stage = Support.build(self)


func after_each() -> void:
	_stage.dispose()


## B on the floor `gap` from A, for as long as a sweep keeps anybody there.
func _down(gap: float = 20.0, armed: bool = true) -> void:
	_stage.place(gap)
	if not armed:
		_stage.b.disarm()
	_stage.b.knock_down(_stage.a.position.x)
	_stage.b.velocity = Vector2.ZERO
	_stage.run(4, 0, 0)
	_stage.events.clear()


## The frame A begins on is frame 1. B presses JUMP on each of `presses`.
## Runs until frame `until`.
func _execute(stance: int, presses: Array[int], until: int) -> void:
	var hold := Support.stance_bits(stance)
	_stage.step(hold | Support.THROW, 0)
	for frame: int in range(2, until + 1):
		_stage.step(hold, Support.JUMP if frame in presses else 0)


func _kills() -> Array[Dictionary]:
	return _stage.events.filter(func(event: Dictionary) -> bool: return event["kind"] == "kill")


## --- the attack -----------------------------------------------------------------

func test_each_height_kills_on_its_own_frame() -> void:
	var blows := {}
	for stance: int in STANCES:
		_down()
		var blow := _stage.tuning.execute_blow(stance)
		blows[blow] = true
		_execute(stance, [], blow - 1)
		assert_eq(_stage.a.state, Fighter.State.EXECUTE)
		assert_eq(_stage.b.state, Fighter.State.SEIZED, "held until then")
		_stage.step(0, 0)
		assert_false(_stage.b.is_alive(), "stance %d: dead on frame %d" % [stance, blow])
		assert_eq(_kills().size(), 1)
		assert_true(bool(_kills()[0].get("executed", false)), "and the event says how")
		assert_eq(int(_kills()[0]["stance"]), stance)
		assert_true(_stage.a.is_armed(), "the sword never left the hand")
		_stage.run(_stage.tuning.execute_frames - blow, 0, 0)
		assert_eq(_stage.a.state, Fighter.State.EXECUTE, "forty frames of it")
		_stage.step(0, 0)
		assert_true(_stage.a.is_free(), "and no more")
	assert_eq(blows.size(), 3, "three rhythms, not one to learn")


func test_out_of_reach_a_throw_is_a_throw() -> void:
	for gap: float in [20.0, 60.0]:
		_down(gap)
		_stage.step(Support.THROW, 0)
		var near := gap < _stage.tuning.execute_reach
		assert_eq(_stage.a.state == Fighter.State.EXECUTE, near, "%d px off" % int(gap))
		assert_eq(_stage.a.is_armed(), near)


## The way there in play: an empty hand with the sword at its feet sweeps, takes
## the sword up and presses THROW, all while the other is still down.
func test_a_sweep_leaves_time_to_pick_up_a_sword_and_do_it() -> void:
	_stage.place(20.0)
	_stage.a.disarm()
	_stage.run(30, 0, 0)
	_stage.a.blade.position.x = _stage.a.position.x
	_stage.step(Support.ATTACK, 0)
	var spare := 0
	for i: int in 60:
		if _stage.a.prey:
			spare = _stage.tuning.downed_frames - _stage.b.state_frame
			break
		_stage.step(Support.DOWN if _stage.a.is_free() else 0, 0)
	assert_gt(spare, 18, "a third of a second to think of it")
	_stage.step(Support.THROW, 0)
	assert_eq(_stage.a.state, Fighter.State.EXECUTE)


func test_an_empty_hand_takes_the_victims_sword_for_it() -> void:
	for press: int in [0, _stage.tuning.escape_opens(Support.MID)]:
		_down()
		_stage.a.disarm()
		_stage.run(12, 0, 0)
		var theirs := _stage.b.blade
		assert_true(_stage.a.prey, "offered to an empty hand")
		_execute(Support.MID, [press] as Array[int], 2)
		assert_eq(_stage.a.blade, theirs, "out of their hand and into his")
		assert_true(_stage.a.is_armed() and not _stage.b.is_armed())
		for frame: int in range(3, 40):
			_stage.step(0, Support.JUMP if frame == press else 0)
		assert_eq(_stage.b.is_alive(), press > 0, "their way out is the same")
		assert_eq(_stage.a.is_alive(), press == 0)
		assert_ne(_stage.a.blade, _stage.b.blade, "still two swords")


func test_an_empty_hand_has_all_three_of_them() -> void:
	for stance: int in STANCES:
		_down()
		_stage.a.disarm()
		_stage.run(12, 0, 0)
		var blow := _stage.tuning.execute_blow(stance)
		_execute(stance, [], blow - 1)
		assert_true(_stage.b.is_alive())
		_stage.step(0, 0)
		assert_eq(int(_kills()[0]["stance"]) if not _kills().is_empty() else -1, stance)


func test_two_empty_hands_have_nothing_to_do_it_with() -> void:
	_down(20.0, false)
	_stage.a.disarm()
	_stage.run(12, 0, 0)
	assert_false(_stage.a.prey)
	_stage.step(Support.THROW, 0)
	assert_eq(_stage.a.state, Fighter.State.SNATCH, "a snatch, as ever")


func test_a_victims_own_sword_falls_where_they_lie() -> void:
	_down()
	_execute(Support.HIGH, [], _stage.tuning.execute_blow(Support.HIGH))
	assert_true(_stage.b.blade.is_loose())
	assert_gt(_stage.b.blade.position.y, _stage.b.position.y - 9.0, "low")
	assert_gt(_stage.b.blade.position.x, _stage.b.position.x, "and behind them")


func test_one_who_is_standing_is_not_executed() -> void:
	_stage.place(20.0)
	_stage.step(Support.THROW, 0)
	assert_false(_stage.a.is_armed(), "thrown, as ever")


## The offer is a frame old when THROW reads it.
func test_one_who_got_up_on_that_very_frame_is_let_go() -> void:
	_down()
	while _stage.b.state_frame < _stage.tuning.downed_frames:
		_stage.step(0, 0)
	assert_true(_stage.a.prey, "still offered")
	_stage.step(Support.THROW, 0)
	assert_true(_stage.a.is_free() and _stage.b.is_free(), "and there was nobody there")
	assert_true(_stage.a.is_armed())


func test_an_executioner_who_dies_lets_go() -> void:
	_down()
	_execute(Support.LOW, [], 10)
	_stage.a.kill(-1)
	_stage.step(0, 0)
	assert_true(_stage.b.is_free(), "up again")
	_stage.run(40, 0, 0)
	assert_true(_stage.b.is_alive())


## --- the way out ----------------------------------------------------------------

func test_the_way_out_is_five_frames_wide() -> void:
	for stance: int in STANCES:
		var got_out: Array[int] = []
		for press: int in range(2, _stage.tuning.execute_blow(stance) + 3):
			_down()
			_execute(stance, [press] as Array[int], _stage.tuning.execute_blow(stance) + 2)
			if _stage.b.state == Fighter.State.REVERSAL:
				got_out.append(press)
		var opens := _stage.tuning.escape_opens(stance)
		assert_eq(got_out, range(opens, opens + 5) as Array[int], "stance %d" % stance)


func test_turned_round_the_other_one_dies_by_the_same_sword() -> void:
	for armed: bool in [true, false]:
		_down(20.0, armed)
		var opens := _stage.tuning.escape_opens(Support.MID)
		_execute(Support.MID, [opens] as Array[int], opens)
		assert_eq(_stage.b.state, Fighter.State.REVERSAL)
		assert_eq(_stage.a.state, Fighter.State.SEIZED, "the roles are swapped")
		assert_true(_stage.b.is_armed() and not _stage.a.is_armed(), "and so is the sword")
		assert_true(_stage.saw("reversal"))
		assert_true(_stage.a.escape_spent, "and his eyes are shut: he knows how this goes")
		assert_ne(_stage.a.blade, _stage.b.blade, "two swords before and two after")
		# No way out of a way out, however hard it is pressed.
		for frame: int in _stage.tuning.reversal_blow:
			_stage.step(Support.JUMP if frame % 2 == 0 else 0, 0)
		assert_false(_stage.a.is_alive(), "dead of his own idea")
		assert_true(_stage.b.is_alive())
		assert_eq(int(_kills()[0]["killer"]), 1)


func test_pressed_early_it_is_lost() -> void:
	for stance: int in STANCES:
		_down()
		var opens := _stage.tuning.escape_opens(stance)
		_execute(stance, [opens - 1, opens + 1, opens + 3] as Array[int],
			_stage.tuning.execute_blow(stance))
		assert_false(_stage.b.is_alive(), "a frame early, and then in time: too late")


## A JUMP held since before is no press.
func test_a_button_held_down_gets_nobody_out() -> void:
	_down()
	_stage.step(Support.THROW, Support.JUMP)
	for frame: int in _stage.tuning.execute_blow(Support.MID):
		_stage.step(0, Support.JUMP)
	assert_false(_stage.b.is_alive())


## --- what is seen of it -----------------------------------------------------------

func test_the_glint_is_at_the_point_exactly_while_the_way_is_open() -> void:
	var tuning := _stage.tuning
	for stance: int in STANCES:
		var opens := tuning.escape_opens(stance)
		var last := -1.0
		for frame: int in range(1, tuning.execute_frames + 1):
			var at := ExecutionPoses.glint_at(tuning, stance, float(frame))
			assert_eq(at == 1.0, frame >= opens and frame < opens + tuning.escape_window,
				"stance %d, frame %d" % [stance, frame])
			if at >= 0.0:
				assert_gte(at, last, "and it only climbs")
				last = at
		assert_gte(opens - tuning.glint_run, 2, "all of its run is inside the move")


func test_each_height_is_a_death_of_its_own() -> void:
	var parts := {}
	var causes := {}
	for stance: int in STANCES:
		var height := MatchLedger.EXECUTED + stance
		parts[stance] = DuelRemains.part_for(height, 3)
		causes[DuelDeath._cause(height, 1, DuelDeath.Cause.PLAIN)] = true
	assert_eq(causes.size(), 3)
	assert_false(causes.has(DuelDeath.Cause.PLAIN))
	assert_eq(parts, {Support.HIGH: Severed.Part.HEAD, Support.MID: Severed.Part.NONE,
		Support.LOW: Severed.Part.HEAD})
	var deaths: Array[Dictionary] = [{"kind": "died", "victim": 1}]
	MatchLedger.mark_heights(deaths, [{"kind": "kill", "victim": 1, "stance": Support.LOW,
		"executed": true}] as Array[Dictionary])
	assert_eq(int(deaths[0]["height"]), DuelRemains.DRIVE, "and the record carries it")


## --- in a match ---------------------------------------------------------------------

func _match_with_one_down() -> DuelMatch:
	var fight := DuelSupport.spawn_match(self)
	while fight.phase == DuelMatch.Phase.COUNTDOWN:
		fight.step(0, 0)
	var middle := fight.scroll + fight.strip.zone_width() * 0.5
	var spot: Vector2 = fight.strip.find_open_ground(middle, middle)["position"]
	fight.seats[0].respawn_at(spot, 1)
	fight.seats[1].respawn_at(spot + Vector2(18.0, 0.0), -1)
	for i: int in 3:
		fight.step(0, 0)
	(fight.seats[1].node as Fighter).knock_down(spot.x)
	for i: int in 6:
		fight.step(0, 0)
	return fight


func test_an_execution_is_slowed_wherever_it_is_done() -> void:
	var fight := _match_with_one_down()
	assert_eq(fight.zone_index, 2, "midway, where a cut is not")
	fight.step(Support.THROW, 0)
	for i: int in 60:
		if not fight.is_fighter_alive(1):
			break
		fight.step(0, 0)
	assert_false(fight.is_fighter_alive(1))
	assert_eq(fight.slow_from, fight.frame)
	fight.free()


## From every frame of one that is turned round, with a press lost on the way in a
## second run: read back to the byte, and the same frames after it.
func test_a_snapshot_anywhere_in_it_goes_on_the_same() -> void:
	var fight := _match_with_one_down()
	var opens := (fight.seats[0].node as Fighter).tuning.escape_opens(Support.MID)
	var start := fight.write_state()
	for presses: Array in [[opens + 2], [6, opens + 2]]:
		fight.read_state(start)
		var blobs: Array[PackedByteArray] = []
		var sums: Array[int] = []
		var bits := func(i: int) -> Vector2i:
			return Vector2i(Support.THROW if i == 1 else 0, Support.JUMP if i in presses else 0)
		for i: int in range(1, 71):
			blobs.append(fight.write_state())
			var pair: Vector2i = bits.call(i)
			fight.step(pair.x, pair.y)
			sums.append(fight.checksum())
		var turned := presses.size() == 1
		assert_eq(fight.is_fighter_alive(1), turned, "the escape, and the press too soon")
		assert_eq(fight.is_fighter_alive(0), not turned)
		var apart := 0
		for from: int in blobs.size():
			fight.read_state(blobs[from])
			apart += int(fight.write_state() != blobs[from])
			for i: int in range(from + 1, mini(from + 12, 71)):
				var pair: Vector2i = bits.call(i)
				fight.step(pair.x, pair.y)
				apart += int(fight.checksum() != sums[i - 1])
		assert_eq(apart, 0, "every frame of it, from every frame of it")
	fight.free()
