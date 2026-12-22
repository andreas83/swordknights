extends GutTest
## Slow motion on a deciding kill (MatchSlow): which kills earn it, and that it
## changes what is seen and nothing that happens.
##
## Seen to fail: with the blades put back on `frame` and with the computer
## deciding on held frames, the first test; with `carried` left out of the
## step, the tap; with `slow_from` left out of read_state(), the snapshot; with
## _evidence() counting frames as if none were held, the blood.
##
## On the real fighter, in a match, inside a physics frame (await one, then run).

const Support := preload("res://tests/duel_support.gd")
const LENGTH := MatchSlow.FULL + MatchSlow.EASE

const L := PlayerInput.BIT_LEFT
const R := PlayerInput.BIT_RIGHT
const U := PlayerInput.BIT_UP
const D := PlayerInput.BIT_DOWN
const J := PlayerInput.BIT_JUMP
const A := PlayerInput.BIT_ATTACK
const T := PlayerInput.BIT_THROW


func _fighting(strip: ZoneStrip = null) -> DuelMatch:
	var fight := Support.spawn_match(self, strip)
	while fight.phase == DuelMatch.Phase.COUNTDOWN:
		fight.step(0, 0)
	return fight


## Both in zone `zone`, `gap` apart and facing, seat 0 on the left.
func _face_off(fight: DuelMatch, zone: int, gap: float) -> void:
	fight.zone_index = zone
	fight.scroll = fight.strip.zone_left(zone)
	var centre := fight.scroll + fight.strip.zone_width() * 0.5
	var spot: Vector2 = fight.strip.find_open_ground(centre, centre)["position"]
	for slot: int in 2:
		var at := spot + Vector2(gap * slot, 0.0)
		fight.seats[slot].respawn_at(at, 1 if slot == 0 else -1)


func _run(fight: DuelMatch, frames: int, a: int = 0, b: int = 0) -> void:
	for i: int in frames:
		fight.step(a, b)


## Seat 0 cuts seat 1 down, HIGH over a LOW guard. True when it did.
func _cut(fight: DuelMatch) -> bool:
	_run(fight, 3, U, D)
	for i: int in 12:
		fight.step(U | A, D)
		if not fight.is_fighter_alive(1):
			return fight.is_fighter_alive(0)
	return false


## Everything after the header's frame counts: timers, the window, both
## fighters, the stones.
func _happenings(fight: DuelMatch) -> PackedByteArray:
	return fight.write_state().slice(DuelMatch.HEADER_BYTES - 32)


## One fight, by two computers from fixed seeds, as `clock -> state`. With
## `forced`, a slow is started every three hundred frames whatever happens.
func _bout(strip: ZoneStrip, forced: bool) -> Dictionary:
	var fight := Support.spawn_match(self, strip)
	var cpus: Array[DuelCpu] = [
		DuelCpu.new(0, DuelBrain.Difficulty.HARD, 3), DuelCpu.new(1, DuelBrain.Difficulty.HARD, 4)]
	for cpu: DuelCpu in cpus:
		cpu.watch(fight)
	var states := {}
	while fight.clock < 1500:
		fight.step(cpus[0].next_bits(), cpus[1].next_bits())
		if forced and fight.frame % 300 == 0:
			fight.slow_from = fight.frame
		for cpu: DuelCpu in cpus:
			cpu.watch(fight)
		states[fight.clock] = _happenings(fight)
	states["stopped"] = fight.stopped
	fight.free()
	return states


func test_a_fight_slowed_is_the_fight_it_would_have_been() -> void:
	await wait_physics_frames(1)
	var timed := 0
	for id: String in DuelStrips.IDS:
		var strip := DuelStrips.open(id)
		if strip.hazards.blades.is_empty() and strip.hazards.floods.is_empty():
			continue
		timed += 1
		var plain := _bout(strip, false)
		var slowed := _bout(strip, true)
		assert_gt(int(slowed["stopped"]), int(plain["stopped"]) + 60, "%s: held far more" % id)
		var apart := -1
		for clock: int in range(1, 1500):
			if plain[clock] != slowed[clock]:
				apart = clock
				break
		assert_eq(apart, -1, "%s: every frame played is the same, to the byte" % id)
	assert_gt(timed, 1, "strips with blades and floods to keep time with")


func test_a_slow_plays_a_third_of_its_frames_and_ends() -> void:
	var played := 0
	for at: int in LENGTH:
		played += int(not MatchSlow.holds(100, 100 + at))
	assert_eq(played, 12, "twelve of thirty-six")
	assert_false(MatchSlow.holds(100, 99), "none before")
	assert_false(MatchSlow.holds(100, 100 + LENGTH), "none after")
	assert_false(MatchSlow.holds(-1, 5), "and none when nothing has been slowed")


func test_a_tap_on_a_held_frame_is_not_lost() -> void:
	await wait_physics_frames(1)
	var fight := _fighting()
	var stood := fight.fighter_position(0).y
	fight.slow_from = fight.frame
	assert_true(fight.holding)
	fight.step(J, 0)
	assert_eq(fight.fighter_position(0).y, stood, "the frame was held")
	_run(fight, LENGTH)
	assert_lt(fight.fighter_position(0).y, stood - 4.0, "and the tap jumped all the same")
	fight.free()


func test_a_kill_in_a_last_zone_is_slowed_and_one_midway_is_not() -> void:
	await wait_physics_frames(1)
	for zone: int in [0, 2, 4]:
		var fight := _fighting()
		_face_off(fight, zone, 20.0)
		assert_true(_cut(fight), "zone %d: a kill" % zone)
		assert_eq(fight.slow_from, -1 if zone == 2 else fight.frame, "zone %d" % zone)
		fight.free()


func test_a_thrown_sword_is_slowed_anywhere() -> void:
	await wait_physics_frames(1)
	var fight := _fighting()
	_face_off(fight, 2, 70.0)
	_run(fight, 3)
	var guard := 0
	while fight.is_fighter_alive(1) and guard < 90:
		fight.step(T if guard < 2 else 0, 0)
		guard += 1
	assert_false(fight.is_fighter_alive(1), "the sword landed")
	assert_eq(fight.slow_from, fight.frame, "and time slows")
	fight.free()


func test_what_never_earns_one() -> void:
	await wait_physics_frames(1)
	var fight := _fighting()
	_face_off(fight, 0, 20.0)
	var kill := {"kind": "kill", "victim": 1, "killer": 0}
	var other := {"kind": "kill", "victim": 0, "killer": 1}
	assert_true(MatchSlow.earned(fight, [kill] as Array[Dictionary]), "this one does")
	assert_false(MatchSlow.earned(fight, [kill, other] as Array[Dictionary]), "a double kill")
	assert_false(MatchSlow.earned(fight, [] as Array[Dictionary]), "a hazard's: no kill of anyone's")
	_run(fight, MatchSlow.COOLDOWN)
	fight.slow_from = fight.frame - MatchSlow.COOLDOWN + 1
	assert_false(MatchSlow.earned(fight, [kill] as Array[Dictionary]), "one too soon")
	fight.free()


func test_a_snapshot_in_the_middle_goes_on_the_same() -> void:
	await wait_physics_frames(1)
	var fight := _fighting()
	_face_off(fight, 0, 20.0)
	assert_true(_cut(fight))
	_run(fight, 6, R)
	fight.step(R | J, 0)
	var blob := fight.write_state()
	var sums: Array[int] = []
	for lap: int in 2:
		if lap == 1:
			_run(fight, 9, L)
			# As a peer that never saw the kill: nothing left over to be right by.
			fight.slow_from = -1
			fight.stopped = 0
			assert_true(fight.read_state(blob))
			assert_eq(fight.write_state(), blob, "read back to the byte")
		for i: int in 60:
			fight.step(R, 0)
			sums.append(fight.checksum())
	assert_eq(sums.slice(0, 60), sums.slice(60), "and the same frames are held after it")
	fight.free()


## The ledger holds the blood to the frame the respawn timer names, and the
## timer stands still on held frames.
func test_the_blood_stays_where_it_fell() -> void:
	await wait_physics_frames(1)
	var fight := _fighting()
	var told: Array[int] = []
	var undone: Array[int] = []
	fight.death_recorded.connect(func(_v: int, _at: Vector2, frame: int, _b: int, _h: int) -> void:
		told.append(frame))
	fight.death_retracted.connect(func(_v: int, frame: int) -> void: undone.append(frame))
	_face_off(fight, 0, 20.0)
	assert_true(_cut(fight))
	var fell := fight.frame - 1
	_run(fight, LENGTH + roundi(DuelMatch.RESPAWN_DELAY / DuelMatch.DT) + 5)
	assert_true(fight.is_fighter_alive(1), "back by now")
	assert_eq(told, [fell] as Array[int], "told once, on its frame")
	assert_eq(undone, [] as Array[int], "and never taken back")
	fight.free()
