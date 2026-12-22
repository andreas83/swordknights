extends GutTest
## A death for each thing that causes one (DuelDeath, DuelDeaths), the sword that
## stays in the body (DuelBlade.carry), the sword drawn smoothly in slow motion
## (MatchGlide) and the sound of it (SlowSound).

const FIGHTER: PackedScene = preload("res://scenes/fighter.tscn")
const DUEL := "res://scenes/duel_match.tscn"
const FLOOR_Y := 160.0
const WALL_X := 200.0


## Stone under FLOOR_Y and from WALL_X on, with a pit where one is asked for.
class Room extends DuelWorld:
	var pit := Vector2.ZERO

	func rect_hits_solid(rect: Rect2) -> bool:
		if rect.end.x > WALL_X:
			return true
		var middle := rect.get_center().x
		return rect.end.y > FLOOR_Y and not (middle > pit.x and middle < pit.y)

	func world_size() -> Vector2:
		return Vector2(400.0, 300.0)


var _scene: Node
var _fight: DuelMatch


func before_each() -> void:
	Gore.use(Gore.Amount.BRUTAL)


func after_each() -> void:
	Gore.reset()


func _duel() -> void:
	_scene = (load(DUEL) as PackedScene).instantiate()
	add_child_autofree(_scene)
	_scene.set_physics_process(false)
	_fight = _scene.get("fight")
	while _fight.phase == DuelMatch.Phase.COUNTDOWN:
		_fight.step(0, 0)


func _fighter(slot: int) -> Fighter:
	return _fight.seats[slot].node as Fighter


func _art(slot: int) -> FighterArt:
	return _fighter(slot).get_node(^"FighterArt") as FighterArt


## Seat 1 killed by a sword seat 0 throws at it from in front of it.
func _throw_and_kill() -> void:
	var at := _fighter(1).position
	_fighter(1).respawn_at(at, -1)
	_fighter(0).respawn_at(at - Vector2(60.0, 0.0), 1)
	_fighter(0).blade.launch(at - Vector2(30.0, 11.0), DuelTuning.Stance.MID, 1, 0,
		_fighter(0).tuning, false)
	for i: int in 12:
		_fight.step(0, 0)
		_scene.call("_follow_the_match")
		if not _fighter(1).is_alive():
			return


## --- which death ----------------------------------------------------------------

func test_each_cause_is_its_own_and_none_looks_like_another() -> void:
	var fighter := FIGHTER.instantiate() as Fighter
	add_child_autofree(fighter)
	fighter.setup(1, DuelTuning.new())
	fighter.world = Room.new()
	var made := {}
	for height: int in [DuelTuning.Stance.HIGH, DuelTuning.Stance.MID, DuelTuning.Stance.LOW,
			MatchLedger.THROWN, MatchLedger.POUNDED]:
		var death := DuelDeath.of(fighter, Vector2(100.0, FLOOR_Y), 1, height,
			DuelDeath.Cause.PLAIN)
		made[death.cause] = death
	for hazard: DuelDeath.Cause in [DuelDeath.Cause.SPIKES, DuelDeath.Cause.BLADE,
			DuelDeath.Cause.WATER]:
		made[hazard] = DuelDeath.of(fighter, Vector2(100.0, FLOOR_Y), 0, -1, hazard)
	assert_eq(made.size(), 8, "eight causes, eight deaths")
	var art := PlayerArt.new()
	autofree(art)
	var seen: Array[Dictionary] = []
	for cause: int in made:
		var pose := art._pose((made[cause] as DuelDeath).pose(0.3, Severed.Part.HEAD))
		for other: Dictionary in seen:
			var apart := 0.0
			for key: String in pose:
				if is_finite(float(pose[key])) and is_finite(float(other[key])):
					apart += absf(float(pose[key]) - float(other[key]))
			assert_gt(apart, 2.0, "cause %d is told from the others a third of a second in" % cause)
		seen.append(pose)


func test_a_head_still_on_is_not_walked_away_from() -> void:
	var death := DuelDeath.new()
	death.cause = DuelDeath.Cause.HEAD
	assert_ne(death.pose(0.2, Severed.Part.NONE), death.pose(0.2, Severed.Part.HEAD),
		"with the blood turned down the head stays on, and so do the hands at the throat")


func test_the_headless_walk_stops_at_a_ledge() -> void:
	var fighter := FIGHTER.instantiate() as Fighter
	add_child_autofree(fighter)
	fighter.setup(1, DuelTuning.new())
	fighter.facing = 1
	var room := Room.new()
	fighter.world = room
	var at := Vector2(100.0, FLOOR_Y)
	var far := DuelDeath.of(fighter, at, -1, DuelTuning.Stance.HIGH, DuelDeath.Cause.PLAIN)
	assert_almost_eq(far.place(2.0).x, 100.0 + DuelDeath.WALK_FAR, 0.6, "two steps on")
	room.pit = Vector2(104.0, 140.0)
	var near := DuelDeath.of(fighter, at, -1, DuelTuning.Stance.HIGH, DuelDeath.Cause.PLAIN)
	assert_lt(near.place(2.0).x, 108.0, "and not into the pit")


func test_the_referee_s_throw_and_pound_reach_the_record() -> void:
	var deaths: Array[Dictionary] = [{"kind": "died", "victim": 1}]
	var fought: Array[Dictionary] = [{"kind": "kill", "victim": 1, "thrown": true}]
	MatchLedger.mark_heights(deaths, fought)
	assert_eq(int(deaths[0]["height"]), MatchLedger.THROWN)
	fought = [{"kind": "kill", "victim": 1, "stance": 0, "pounded": true}]
	MatchLedger.mark_heights(deaths, fought)
	assert_eq(int(deaths[0]["height"]), MatchLedger.POUNDED)
	assert_eq(DuelRemains.part_for(MatchLedger.THROWN, 5), Severed.Part.NONE, "in one piece")
	assert_eq(DuelRemains.part_for(MatchLedger.POUNDED, 5), Severed.Part.HEAD, "less one head")


## --- the sword goes with them -----------------------------------------------------

func _carried(from: float, room: Room) -> DuelBlade:
	var blade := DuelBlade.new()
	blade.launch(Vector2(from, FLOOR_Y - 11.0), DuelTuning.Stance.MID, 1, 0, DuelTuning.new(), false)
	blade.carry(1, DuelTuning.new(), room)
	return blade


func test_a_thrown_sword_ends_in_the_wall_or_a_little_way_back() -> void:
	var tuning := DuelTuning.new()
	var room := Room.new()
	var near := _carried(130.0, room)
	assert_true(near.is_against_a_wall(1, tuning, room), "a wall in reach has it")
	assert_almost_eq(near.position.x + tuning.blade_length * 0.5, WALL_X, 1.01, "point first")
	assert_true(near.is_loose(), "and it is there to be picked up")
	var far := _carried(40.0, room)
	assert_almost_eq(far.position.x, 40.0 + DuelBlade.CARRY, 0.01, "no wall: a little way")
	room.pit = Vector2(150.0, 180.0)
	assert_almost_eq(_carried(120.0, room).position.x, 120.0 + DuelBlade.CARRY, 0.01,
		"not over a pit, where nobody could fetch it")
	room.pit = Vector2(125.0, 180.0)
	assert_almost_eq(_carried(120.0, room).position.x, 120.0, 0.01, "nor into one")


func test_the_sword_stays_in_the_body_until_a_hand_has_it() -> void:
	await wait_physics_frames(1)
	_duel()
	var stood := _fighter(1).position.x
	_throw_and_kill()
	var victim := _art(1)
	assert_gt(_fighter(0).blade.position.x, stood, "it went on through where they stood")
	assert_false(_fighter(1).is_alive(), "the throw killed")
	assert_not_null(victim.death, "and the figure knows how")
	if victim.death == null:
		return
	assert_true(victim.death.cause in [DuelDeath.Cause.THROWN, DuelDeath.Cause.PINNED])
	assert_true(victim.death.stuck, "it is in the body")
	assert_false(_art(0).draws_loose, "and not on the floor as well")
	assert_true(_fighter(0).blade.is_loose(), "where the match has a sword to pick up")
	_fighter(0).blade.hold()
	_scene.call("_follow_the_match")
	assert_false(victim.death.stuck, "taken, it is out")
	assert_true(_art(0).draws_loose)
	assert_true(is_finite(victim.death.freed), "and the body is let go of")


func test_a_death_taken_back_is_forgotten() -> void:
	await wait_physics_frames(1)
	_duel()
	_throw_and_kill()
	_fight.death_retracted.emit(1, _fight.frame)
	assert_null(_art(1).death)
	assert_true(_art(0).draws_loose, "the sword is a sword on the floor again")


## --- slow motion --------------------------------------------------------------------

## The picture of a thrown sword moves every frame of a slow, by about as much
## each time, though the match moves it on one frame in four.
func test_a_flying_sword_does_not_step_in_slow_motion() -> void:
	await wait_physics_frames(1)
	_duel()
	var glide := MatchGlide.new()
	var at := _fighter(0).position
	_fighter(1).respawn_at(at + Vector2(0.0, 0.0), 1)
	_fighter(0).blade.launch(at + Vector2(10.0, -40.0), DuelTuning.Stance.HIGH, 1, 0,
		_fighter(0).tuning, false)
	for i: int in 4:
		_fight.step(0, 0)
		glide.follow(_fight)
	_fight.slow_from = _fight.frame
	var seen: Array[float] = []
	for i: int in 16:
		_fight.step(0, 0)
		glide.follow(_fight)
		seen.append(_fighter(0).blade.position.x + _art(0).blade_back.x)
	var stride := _fighter(0).tuning.throw_speed / 60.0 / float(MatchSlow.FULL_EVERY)
	for i: int in range(5, seen.size()):
		assert_almost_eq(seen[i] - seen[i - 1], stride, 0.05, "frame %d of the slow" % i)


func test_slow_motion_is_rung_in_and_out_once() -> void:
	await wait_physics_frames(1)
	_duel()
	var sound := SlowSound.new()
	var states: Array[String] = []
	_fight.slow_from = _fight.frame
	for i: int in MatchSlow.FULL + MatchSlow.EASE + 6:
		var rang := sound.rang_in
		var left := sound.rang_out
		_fight.step(0, 0)
		if i == 10:
			_fight.slow_from += 2 # a correction moves it: the same slow
		sound.listen(_fight)
		if sound.rang_in > rang:
			states.append("in")
		if sound.rang_out > left:
			states.append("out")
	assert_eq(states, ["in", "out"] as Array[String])
	for voice: String in ["slow_in", "slow_out"]:
		assert_ne(Voices.resolve(voice), "", "%s is a voice" % voice)


func test_the_carried_sword_is_protocol_nine() -> void:
	assert_gte(NetProtocol.VERSION, 9, "where a killing throw ends is a rule of the duel")
	assert_eq([DuelBlade.PIN_REACH, DuelBlade.CARRY], [112, 22],
		"and this is where version 9 ends it: a change to it is a new version")
