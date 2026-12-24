extends GutTest
## What comes off, off whom, and where it ends up (scripts/world/severed.gd,
## remains.gd, scripts/duel/duel_remains.gd). At BRUTAL only.

const DUEL := "res://scenes/duel_match.tscn"
const TILE := 16.0
## A floor with its top at y = 160 and a wall whose face is at x = 192.
const FLOOR_Y := 160.0
const WALL_X := 192.0


func before_each() -> void:
	Gore.use(Gore.Amount.BRUTAL)


func after_each() -> void:
	Gore.reset()


static func _room(at: Vector2) -> Tiles.Kind:
	return Tiles.Kind.SOLID if at.y >= FLOOR_Y or at.x >= WALL_X else Tiles.Kind.EMPTY


func _flown(part: Severed.Part, room: Callable, velocity := Vector2(90.0, -180.0)) -> Severed:
	var piece := Severed.new()
	autofree(piece)
	piece.part = part
	piece.fly(room, Vector2(100.0, FLOOR_Y - 18.0), velocity, 9.0)
	return piece


## --- the flight -----------------------------------------------------------------

func test_every_part_comes_to_lie_on_the_floor() -> void:
	for part: Severed.Part in Severed.RADIUS:
		var piece := _flown(part, _room)
		var last := piece.points[piece.points.size() - 1]
		assert_false(piece.gone, "part %d is still in the world" % part)
		assert_lt(piece.points.size(), Severed.FRAMES, "part %d stopped by itself" % part)
		assert_almost_eq(last.y + float(Severed.RADIUS[part]), FLOOR_Y, 0.1,
			"part %d lies on the floor" % part)
		assert_gt(piece.touches.size(), 1, "part %d bounced" % part)
		for at: Vector2 in piece.points:
			assert_true(_room(at) == Tiles.Kind.EMPTY, "part %d never inside the stone" % part)
			if _room(at) != Tiles.Kind.EMPTY:
				return
		if part != Severed.Part.HEAD:
			var turn := piece.turns[piece.turns.size() - 1]
			assert_almost_eq(absf(sin(turn)), 1.0, 0.01, "part %d lies flat" % part)


func test_a_head_comes_back_off_a_wall() -> void:
	var piece := _flown(Severed.Part.HEAD, _room, Vector2(260.0, -120.0))
	var furthest := 0.0
	for at: Vector2 in piece.points:
		furthest = maxf(furthest, at.x)
	assert_gt(furthest, WALL_X - 12.0, "it reached the wall")
	assert_lt(piece.points[piece.points.size() - 1].x, furthest - 4.0, "and came back off it")


func test_a_platform_is_landed_on_from_above_only() -> void:
	var room := func(at: Vector2) -> Tiles.Kind:
		if at.y >= FLOOR_Y:
			return Tiles.Kind.SOLID
		return Tiles.Kind.PLATFORM if floori(at.y / TILE) == 7 else Tiles.Kind.EMPTY
	var piece := _flown(Severed.Part.HEAD, room, Vector2(10.0, -260.0))
	assert_almost_eq(piece.points[piece.points.size() - 1].y + 3.4, 7.0 * TILE, 0.1,
		"up through it, and down onto it")
	# Thrown too weakly to clear it: it turns round inside, and falls back out.
	var weak := _flown(Severed.Part.HEAD, room, Vector2(10.0, -157.0))
	assert_almost_eq(weak.points[weak.points.size() - 1].y + 3.4, FLOOR_Y, 0.1,
		"not lifted onto it from below")


func test_water_takes_it() -> void:
	var pond := func(at: Vector2) -> Tiles.Kind:
		return Tiles.Kind.WATER if at.y >= FLOOR_Y else Tiles.Kind.EMPTY
	assert_true(_flown(Severed.Part.LEG, pond).gone, "nothing is left of it")


## --- the Adventure --------------------------------------------------------------

func _foe(kind: String) -> Foe:
	var made := EntityRegistry.make(kind)
	if made is Foe:
		return made as Foe
	if made != null:
		made.free()
	return null


func _killed(kind: String, blow := Foe.Blow.SWORD) -> Array:
	var foe := _foe(kind)
	if foe == null:
		return []
	add_child_autofree(foe)
	foe.set_physics_process(false)
	var blood := Bloodshed.new()
	add_child_autofree(blood)
	foe.struck_by = blow
	blood.bleed_for(foe)
	return [foe, blood]


func test_every_foe_there_is_loses_something() -> void:
	var foes := 0
	for kind: String in EntityRegistry.kinds().keys():
		var dead := _killed(kind)
		if dead.is_empty():
			continue
		foes += 1
		var art := (dead[0] as Foe).get_node_or_null("Art") as FoeArt
		assert_not_null(art, "%s is drawn by a FoeArt" % kind)
		var pieces := (dead[1] as Bloodshed).remains().pieces()
		if kind in ["goose", "pen_hand"]:
			assert_eq(pieces.size(), 0, "%s keeps all of itself" % kind)
			continue
		assert_eq(pieces.size(), 1, "%s: one piece" % kind)
		if art != null and pieces.size() == 1:
			assert_eq(art.lost, pieces[0].part, "%s: the body is missing what came off" % kind)
			assert_ne(art.lost, Severed.Part.NONE, "%s: something did" % kind)
	assert_gte(foes, 6, "all of the city's foes were asked")


func test_a_blow_from_above_takes_the_head() -> void:
	var all: Array[Severed.Part] = [Severed.Part.HEAD, Severed.Part.HALF, Severed.Part.ARM]
	var taken := {}
	for kill: int in range(1, 4):
		taken[Bloodshed.part_for(Foe.Blow.SWORD, all, kill)] = true
		for blow: Foe.Blow in [Foe.Blow.PLUNGE, Foe.Blow.STOMP]:
			assert_eq(Bloodshed.part_for(blow, all, kill), Severed.Part.HEAD)
	assert_eq(taken.size(), 3, "a sword takes a different part each time")


func test_they_keep_their_limbs_below_brutal() -> void:
	for amount: Gore.Amount in [Gore.Amount.OFF, Gore.Amount.STANDARD]:
		Gore.use(amount)
		var dead := _killed("patrol")
		assert_eq(dead.size(), 2, "there is a guard to kill")
		assert_eq((dead[1] as Bloodshed).remains().pieces().size(), 0, Gore.word(amount))


## --- the duel -------------------------------------------------------------------

func test_the_height_of_the_blow_says_what_comes_off() -> void:
	assert_eq(DuelRemains.part_for(DuelTuning.Stance.HIGH, 7), Severed.Part.HEAD)
	assert_eq(DuelRemains.part_for(DuelTuning.Stance.LOW, 7), Severed.Part.LEG)
	assert_eq(DuelRemains.part_for(-1, 7), Severed.Part.NONE, "a hazard kills in one piece")
	var middle := {}
	for frame: int in 40:
		middle[DuelRemains.part_for(DuelTuning.Stance.MID, frame)] = true
	assert_eq(middle.keys().size(), 2, "MID opens the body, or takes an arm")
	assert_true(middle.has(Severed.Part.HALF) and middle.has(Severed.Part.ARM))


## From the referee's own blow to the record of the death.
func test_a_blade_writes_its_height_onto_the_death() -> void:
	for height: DuelTuning.Stance in [DuelTuning.Stance.HIGH, DuelTuning.Stance.LOW]:
		var pair: Array[Fighter] = []
		for id: int in 2:
			var fighter := (load("res://scenes/fighter.tscn") as PackedScene).instantiate() as Fighter
			add_child_autofree(fighter)
			fighter.setup(id, DuelTuning.new())
			fighter.set_physics_process(false)
			pair.append(fighter)
		pair[0].respawn_at(Vector2(100.0, 100.0), 1)
		pair[1].respawn_at(Vector2(114.0, 100.0), 1) # its back to the blade
		pair[0].stance = height
		pair[0].state = Fighter.State.THRUSTING
		pair[0].state_frame = pair[0].tuning.disarm_window
		while not pair[0].is_attacking() and pair[0].state_frame > 0:
			pair[0].state_frame -= 1
		var fought := DuelCombat.resolve(pair[0], pair[1])
		var deaths: Array[Dictionary] = [{"kind": "died", "victim": 1}]
		MatchLedger.mark_heights(deaths, fought)
		assert_false(pair[1].is_alive(), "the thrust killed")
		assert_eq(int(deaths[0].get("height", -1)), int(height), "at the height it was made")


func test_a_death_taken_back_gives_the_leg_back() -> void:
	var scene := (load(DUEL) as PackedScene).instantiate()
	add_child_autofree(scene)
	var fight: DuelMatch = scene.get("fight")
	var remains: DuelRemains = scene.get("remains")
	var fighter := fight.seats[1].node as Fighter
	var art := fighter.get_node("FighterArt") as FighterArt
	fighter.kill(0)
	fight.death_recorded.emit(1, fighter.position, 50, 1, DuelTuning.Stance.LOW)
	assert_eq(remains.pieces().size(), 1, "a leg came off")
	assert_eq(art.lost, Severed.Part.LEG, "and is missing")
	fight.death_retracted.emit(1, 50)
	assert_eq(remains.pieces().size(), 0, "the leg is gone from the floor")
	assert_eq(art.lost, Severed.Part.NONE, "and back on the body")


func test_both_screens_see_the_same_throw_at_the_same_age() -> void:
	var paths: Array[PackedVector2Array] = []
	for peer: int in 2:
		var remains := Remains.new()
		remains.kind_at = _room
		add_child_autofree(remains)
		var piece := remains.throw(Node2D.new(), Severed.Part.HEAD, Vector2(100.0, FLOOR_Y),
			1.0, 900, Vector2i(900, 1), 900)
		paths.append(piece.points)
		# One of them hears of it eleven frames late.
		remains.tick(911 if peer == 1 else 905)
		remains.tick(920)
		assert_eq(piece.position, piece.points[20], "twenty frames after the death")
	assert_eq(paths[0], paths[1])


func test_the_floor_keeps_only_so_many() -> void:
	var remains := Remains.new()
	remains.kind_at = _room
	add_child_autofree(remains)
	for i: int in Remains.MAX_PIECES + 3:
		remains.throw(Node2D.new(), Severed.Part.ARM, Vector2(100.0, FLOOR_Y), 1.0, i,
			Vector2i(i, 0), i)
	assert_eq(remains.pieces().size(), Remains.MAX_PIECES)
	assert_eq(remains.pieces()[0].death.x, 3, "the oldest went")
