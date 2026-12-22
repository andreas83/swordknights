extends GutTest
## The table of poses leaves none out, and pins what it says it pins
## (scripts/ui/pose_catalogue.gd).
##
## The contact sheets are how this art is judged, and a sheet that silently
## left out a pose would answer "does this read?" for the poses it happened to
## list. So the guard is the enums: every Fighter.State, every
## DuelTuning.Stance, every Player.State and every IdleArt.Bit must be in the
## table, and every entry must actually put the body into that pose -- the
## pinning writes private fields by name, and Object.set() drops a value it
## cannot take in silence (CLAUDE.md).

const PLAYER_SCENE := preload("res://scenes/player.tscn")
const FIGHTER_SCENE := preload("res://scenes/fighter.tscn")


## --- nothing is missing ---------------------------------------------------------

func test_every_fighter_state_and_stance_has_a_pose() -> void:
	var states := {}
	var guards := {}
	for entry: Dictionary in PoseCatalogue.fighter():
		states[int(entry["state"])] = true
		if int(entry["state"]) == Fighter.State.IDLE and not entry.has("drop_blade") \
				and not entry.has("thrown"):
			guards[int(entry.get("stance", DuelTuning.Stance.MID))] = true
	for state: int in Fighter.State.values():
		assert_true(states.has(state),
			"Fighter.State.%s has a pose" % Fighter.State.keys()[state])
	for stance: int in DuelTuning.Stance.values():
		assert_true(guards.has(stance),
			"the %s guard has a pose" % DuelTuning.Stance.keys()[stance])
	assert_gt(states.size(), 0, "the catalogue was read")


func test_every_prince_state_and_idle_bit_has_a_pose() -> void:
	var states := {}
	var bits := {}
	for entry: Dictionary in PoseCatalogue.prince():
		states[int(entry["state"])] = true
		if entry.has("bit"):
			bits[int(entry["bit"])] = true
	for state: int in Player.State.values():
		assert_true(states.has(state),
			"Player.State.%s has a pose" % Player.State.keys()[state])
	for bit: int in IdleArt.Bit.values():
		if bit != IdleArt.Bit.NONE:
			assert_true(bits.has(bit), "the %s idle bit has a pose" % IdleArt.Bit.keys()[bit])
	assert_gt(states.size(), 0, "the catalogue was read")


func test_every_row_of_the_contact_sheet_is_in_the_table() -> void:
	var names: Array[String] = []
	for entry: Dictionary in PoseCatalogue.prince():
		names.append(String(entry["name"]))
	for row: Dictionary in PoseCatalogue.prince_table():
		assert_true(names.has(String(row["name"])), "%s is in the table" % row["name"])


## --- every entry is the pose it says ---------------------------------------------

func test_every_fighter_entry_puts_the_fighter_in_it() -> void:
	var fighter := FIGHTER_SCENE.instantiate() as Fighter
	add_child_autofree(fighter)
	fighter.setup(0, null)
	fighter.respawn_at(Vector2(100.0, 100.0), 1)
	var checked := 0
	for entry: Dictionary in PoseCatalogue.fighter():
		var label := String(entry["label"])
		assert_true(PoseCatalogue.pin_fighter(fighter, entry, Vector2(100.0, 100.0), 3),
			"%s took" % label)
		assert_eq(int(fighter.state), int(entry["state"]), "%s: the state" % label)
		assert_eq(fighter.stance, int(entry.get("stance", DuelTuning.Stance.MID)),
			"%s: the stance" % label)
		var ducked := bool(entry.get("ducked", false))
		if ducked:
			assert_eq(fighter.posture(), DuelTuning.DUCKED, "%s: ducked, as the matrix sees" % label)
		var unarmed := entry.has("drop_blade") or entry.has("thrown") or entry.has("incoming")
		assert_eq(fighter.is_armed(), not unarmed, "%s: the sword is where it says" % label)
		checked += 1
	assert_eq(checked, PoseCatalogue.fighter().size())


## A LOW guard and a duck look alike on a phone and are different postures to
## the matrix, so the two entries must not pin the same thing.
func test_the_low_guard_and_the_duck_are_different_postures() -> void:
	var fighter := FIGHTER_SCENE.instantiate() as Fighter
	add_child_autofree(fighter)
	fighter.setup(0, null)
	var low := _entry(PoseCatalogue.fighter(), PoseCatalogue.GUARD_PREFIX + "LOW")
	var duck := _entry(PoseCatalogue.fighter(), "DUCK")
	PoseCatalogue.pin_fighter(fighter, low, Vector2.ZERO, 1)
	assert_eq(fighter.posture(), DuelTuning.Stance.LOW, "the LOW guard is a LOW posture")
	PoseCatalogue.pin_fighter(fighter, duck, Vector2.ZERO, 1)
	assert_eq(fighter.posture(), DuelTuning.DUCKED, "the duck is ducked")


func test_every_prince_entry_puts_the_prince_in_it() -> void:
	var player := PLAYER_SCENE.instantiate() as Player
	add_child_autofree(player)
	player.set_physics_process(false)
	for entry: Dictionary in PoseCatalogue.prince():
		var label := String(entry["label"])
		assert_true(PoseCatalogue.pin_player(player, entry, Vector2(100.0, 100.0),
			float(entry["t"])), "%s took" % label)
		assert_eq(int(player.state), int(entry["state"]), "%s: the state" % label)
		assert_eq(player.moves.armed(), not bool(entry.get("unarmed", false)),
			"%s: the sword is where it says" % label)


func _entry(entries: Array[Dictionary], label: String) -> Dictionary:
	for entry: Dictionary in entries:
		if String(entry["label"]) == label:
			return entry
	fail_test("no pose labelled %s" % label)
	return {}
