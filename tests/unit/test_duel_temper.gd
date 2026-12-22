extends GutTest
## What sort of person the computer is at each level (DuelTemper): who executes,
## who gets out of one and how often, who kicks a fighter without a sword. And the
## two rules that came with it: steady_frames, and the long kick.
##
## On the real fighter, inside a physics frame, and the computer driven through
## DuelCpu as the scene drives it, so the glint it answers is the one its eyes gave.

const Support := preload("res://tests/fighter_support.gd")
const DuelSupport := preload("res://tests/duel_support.gd")

const EASY := DuelBrain.Difficulty.EASY
const MEDIUM := DuelBrain.Difficulty.MEDIUM
const HARD := DuelBrain.Difficulty.HARD
## Executions a level is held down for. The rates are asked to within what this
## many throws of the dice can say.
const TRIES := 180

var _fight: DuelMatch
## The match as it stood when the fighting began: what the last level did to it must
## not be where the next one starts.
var _begun: PackedByteArray


func before_each() -> void:
	await wait_physics_frames(1)
	_fight = DuelSupport.spawn_match(self)
	while _fight.phase == DuelMatch.Phase.COUNTDOWN:
		_fight.step(0, 0)
	_begun = _fight.write_state()


func after_each() -> void:
	_fight.free()


## The two on open ground, `gap` apart, seat one the computer's.
func _stand(gap: float) -> void:
	_fight.read_state(_begun)
	var middle := _fight.scroll + _fight.strip.zone_width() * 0.5
	var spot: Vector2 = _fight.strip.find_open_ground(middle, middle)["position"]
	_fight.seats[0].respawn_at(spot, 1)
	_fight.seats[1].respawn_at(spot + Vector2(gap, 0.0), -1)
	for i: int in 3:
		_fight.step(0, 0)


## A computer for seat one that has been watching for a while: with nothing seen yet
## it would see the first thing at once.
func _awake(level: int, seed_value: int) -> DuelCpu:
	var cpu := DuelCpu.new(1, level as DuelBrain.Difficulty, seed_value)
	for i: int in 21:
		cpu._eyes.record(_fight)
		cpu._eyes._ring[-1].frame -= 21 - i
	return cpu


func _seat(which: int) -> Fighter:
	return _fight.seats[which].node as Fighter


## How often in TRIES executions each level got out of it.
func _escapes(level: int) -> int:
	_stand(18.0)
	var fresh := _fight.write_state()
	var out := 0
	for i: int in TRIES:
		_fight.read_state(fresh)
		var cpu := _awake(level, 7000 + i)
		var hold := Support.stance_bits(i % 3)
		_seat(1).knock_down(_seat(0).position.x)
		for frame: int in 240: # an execution runs in slow motion
			var bits := hold | (Support.THROW if frame == 6 else 0)
			_fight.step(bits, cpu.next_bits())
			cpu.watch(_fight)
			if _seat(1).state == Fighter.State.REVERSAL:
				out += 1
				break
			if not _seat(1).is_alive():
				break
	return out


func test_each_level_gets_out_as_often_as_it_should() -> void:
	var share := PackedFloat32Array()
	for level: int in [EASY, MEDIUM, HARD]:
		share.append(100.0 * float(_escapes(level)) / float(TRIES))
	gut.p("out of an execution: EASY %.0f %%, MEDIUM %.0f %%, HARD %.0f %%"
		% [share[0], share[1], share[2]])
	assert_between(share[0], 1.0, 11.0, "EASY about one in twenty, by luck")
	assert_between(share[1], 12.0, 28.0, "MEDIUM about one in five")
	assert_between(share[2], 35.0, 55.0, "HARD nearly every second one")


## What it does with a fighter who goes down beside it, over a few seeds.
func _with_one_down(level: int) -> Dictionary:
	_stand(18.0)
	var fresh := _fight.write_state()
	var seen := {"did": 0, "backed": 0}
	for i: int in 12:
		_fight.read_state(fresh)
		var cpu := _awake(level, 40 + i)
		_seat(0).knock_down(_seat(1).position.x)
		var furthest := 0.0
		# Hands still until it has seen them fall: before that it is only fencing.
		for i_see: int in cpu.brain.reaction():
			_fight.step(0, 0)
			cpu.watch(_fight)
		for frame: int in 44:
			_fight.step(0, cpu.next_bits())
			cpu.watch(_fight)
			furthest = maxf(furthest, absf(_seat(1).position.x - _seat(0).position.x))
			if _seat(1).state == Fighter.State.EXECUTE:
				seen["did"] += 1
				break
		seen["backed"] += int(furthest > 45.0)
	return seen


func test_the_coward_the_fencer_and_the_show_off() -> void:
	var easy := _with_one_down(EASY)
	var medium := _with_one_down(MEDIUM)
	var hard := _with_one_down(HARD)
	assert_eq(int(easy["did"]), 0, "EASY has not the stomach for it")
	assert_gt(int(easy["backed"]), 6, "and keeps its distance")
	assert_between(int(medium["did"]), 3, 10, "MEDIUM when it feels like it")
	assert_eq(int(hard["did"]), 12, "HARD every time")


func test_the_show_off_kicks_a_swordless_fighter_over_first() -> void:
	var done := {EASY: 0, HARD: 0}
	_stand(46.0)
	_seat(0).disarm()
	_seat(0).blade.position = _seat(0).position - Vector2(140.0, 4.0)
	var fresh := _fight.write_state()
	for level: int in done:
		for i: int in 10:
			_fight.read_state(fresh)
			var cpu := _awake(level, 90 + i)
			for frame: int in 140:
				_fight.step(0, cpu.next_bits())
				cpu.watch(_fight)
				if _seat(1).state == Fighter.State.EXECUTE:
					done[level] += 1
				if _seat(1).state == Fighter.State.EXECUTE or not _seat(0).is_alive():
					break
	assert_eq(int(done[EASY]), 0)
	assert_gte(int(done[HARD]), 6, "down, and then the rest of it")


## --- the two rules -----------------------------------------------------------------

## A sweep timed for any frame of the getting up. Before steady_frames six of these
## put the fighter straight down again, whatever they pressed.
func test_nobody_is_swept_again_as_they_get_up() -> void:
	var stage := Support.build(self)
	var again := 0
	for lead: int in range(-8, 6):
		stage.place(14.0)
		stage.a.disarm()
		stage.run(14, 0, 0)
		stage.b.knock_down(stage.a.position.x)
		var up := stage.tuning.downed_frames
		for frame: int in range(1, up + 12):
			stage.step(Support.ATTACK if frame == up + lead else 0, 0)
			again += int(frame > up + 1 and stage.b.state == Fighter.State.DOWNED)
	assert_eq(again, 0, "not on any of fourteen timings")
	# And it wears off: the same sweep later is a sweep.
	stage.run(stage.tuning.steady_frames + 20, 0, 0)
	stage.step(Support.ATTACK, 0)
	stage.run(8, 0, 0)
	assert_eq(stage.b.state, Fighter.State.DOWNED, "a little later they go down again")
	stage.dispose()


func test_a_kick_floors_the_swordless_for_as_long_as_a_sweep() -> void:
	for armed: bool in [true, false]:
		var stage := Support.build(self)
		stage.place(16.0)
		if not armed:
			stage.b.disarm()
			stage.run(20, 0, 0)
		var events: Array[Dictionary] = []
		DuelCombat._apply_strike(stage.a, stage.b, Fighter.Strike.KICK, events)
		var frames := 0
		while stage.b.state == Fighter.State.DOWNED and frames < 90:
			stage.step(0, 0)
			frames += 1
		var want := stage.tuning.kick_downed_frames if armed else stage.tuning.downed_frames
		assert_almost_eq(frames, want, 1, "armed: %s" % armed)
		stage.dispose()


func test_the_steady_frames_are_in_the_snapshot() -> void:
	_stand(30.0)
	_seat(1).steady = 9
	var blob := _fight.write_state()
	_seat(1).steady = 0
	_fight.read_state(blob)
	assert_eq(_seat(1).steady, 9)
	assert_lte(_seat(1).tuning.steady_frames, Fighter.JUMP_COUNTER_MAX, "and fit in it")
