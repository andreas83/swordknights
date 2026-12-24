extends GutTest
## The Comic's fifth page (scripts/worlds/comic/plates_page.gd): the two inks and the guard
## who is printed twice.
##
## Held here: an ink is there for its share of the round and shakes before it goes; the two
## overlap; no run of one ink takes longer to cross than half of what it lasts; it does not
## come back round him, a guard on it goes with it and none walks onto it; and the Double
## cuts twice, with the whole of a warning before each, unless he is parried.

const GAME := preload("res://scenes/game.tscn")
const LEVEL := "res://levels/world_comic_5.txt"
const TILE := 16.0
const STEP := 1.0 / 60.0
const ROOM := """;! page plates
;! mark a plate_ink ink=c
;! mark u plate_ink ink=m
;! panel x=0-29 y=0-9 look=ad_plain
; Room





 @              p         D
##########aaaauuuu############
##########        ############
##########        ############
##############################
"""


class Hand extends PlayerInput:
	func poll() -> void:
		apply_bits(0)


func after_each() -> void:
	GameTheme.reset()


func _play() -> Game:
	GameTheme.use(&"comic")
	var game := GAME.instantiate() as Game
	var level := AsciiLevel.new()
	level.parse(ROOM)
	assert_eq(Array(level.problems), [])
	game.level_source = level
	add_child_autofree(game)
	game.player.input = Hand.new()
	await wait_physics_frames(5)
	return game


func _plates(game: Game) -> Array[InkPlate]:
	var out: Array[InkPlate] = []
	for node: Node in game.entities().get_children():
		if node is InkPlate:
			out.append(node as InkPlate)
	return out


func test_each_ink_has_its_turn_and_they_overlap() -> void:
	var game := await _play()
	var plates := _plates(game)
	assert_eq(plates.size(), 2)
	var cyan := plates[0] if plates[0].is_cyan() else plates[1]
	var magenta := plates[1] if plates[0].is_cyan() else plates[0]
	var nobody := Contact.new()
	var there := {cyan: 0, magenta: 0}
	var both := 0
	var told := 0
	for plate: InkPlate in plates:
		plate.clock = 0
	for _frame: int in InkPlate.PERIOD:
		for plate: InkPlate in plates:
			plate.meet(nobody)
			there[plate] += int(plate.is_there())
			assert_eq(game.level.kind_at_cell(plate.cells[0]) == Tiles.Kind.SOLID, plate.is_there())
		both += int(cyan.is_there() and magenta.is_there())
		told += int(cyan.is_shaking())
	assert_eq(there[cyan], InkPlate.THERE)
	assert_eq(there[magenta], InkPlate.THERE)
	assert_eq(both, InkPlate.overlap() * 2, "from the one to the other, both ways")
	assert_gt(InkPlate.overlap(), 40, "and time for it")
	assert_between(told, 26, 28, "told as everything is told")


func test_no_run_of_one_ink_is_too_long_to_cross() -> void:
	var seconds := InkPlate.LONGEST * TILE / Tuning.RUN_SPEED
	assert_lt(seconds * 60.0, InkPlate.THERE * 0.5)
	var many := 0
	for mark: Dictionary in AsciiLevel.from_file(LEVEL).entities:
		if String(mark["kind"]) != "plate_ink" \
				or String((mark["params"] as Dictionary).get("as", "")) == "wall":
			continue
		many += 1
		assert_lte((mark["cells"] as Array).size(), InkPlate.LONGEST, "at %s" % mark["cell"])
	assert_gt(many, 6)


func test_it_does_not_come_back_round_him() -> void:
	var game := await _play()
	var plate := _plates(game)[0]
	plate.clock = InkPlate.THERE + (0 if plate.is_cyan() else InkPlate.PERIOD / 2)
	plate.meet(Contact.new())
	assert_false(plate.is_there())
	var inside := Contact.new()
	inside.body = Rect2(plate.box().get_center() - Vector2(4.0, 11.0), Vector2(9.0, 22.0))
	for _frame: int in 80:
		plate.meet(inside)
	assert_false(plate.is_there(), "he is in the way")
	plate.meet(Contact.new())
	assert_true(plate.is_there())


func test_a_guard_goes_with_it_and_none_walks_onto_it() -> void:
	var game := await _play()
	var guard: Patrol = null
	for node: Node in game.entities().get_children():
		if node is Patrol:
			guard = node as Patrol
	assert_true(CrumblingStone.gives_way(game.level, Vector2(12.5 * TILE, 6.5 * TILE)))
	assert_false(CrumblingStone.gives_way(game.level, Vector2(5.5 * TILE, 6.5 * TILE)))
	guard.set_physics_process(false)
	guard.position = Vector2(12.0 * TILE, 6.0 * TILE)
	await wait_physics_frames(InkPlate.PERIOD)
	assert_false(is_instance_valid(guard) and guard.is_alive(), "it was not there any more")


## --- the Double ----------------------------------------------------------------

func _double() -> Double:
	var foe := Double.new()
	add_child_autofree(foe)
	foe.set_physics_process(false)
	foe.facing = -1
	foe.target_rect = Rect2(-24.0, -22.0, 9.0, 22.0)
	return foe


func test_he_cuts_twice_and_warns_twice() -> void:
	var foe := _double()
	var raised := 0
	var warnings: Array[int] = []
	var was := foe.state
	for _frame: int in 100:
		foe.tick(STEP, true)
		if foe.state == Patrol.State.WINDUP:
			raised += 1
		elif foe.state == Patrol.State.STRIKE and was == Patrol.State.WINDUP:
			warnings.append(raised)
			raised = 0
		was = foe.state
		if foe.state == Patrol.State.RECOVER:
			break
	assert_eq(warnings.size(), 2, "two cuts")
	for warning: int in warnings:
		assert_between(warning, 26, 28, "each with the whole of its warning")
	assert_eq(foe.state, Patrol.State.RECOVER, "and then he is as open as anybody")
	var cuts := 0
	for _frame: int in 160:
		was = foe.state
		foe.tick(STEP, true)
		cuts += int(foe.state == Patrol.State.STRIKE and was != Patrol.State.STRIKE)
		if foe.state == Patrol.State.RECOVER and was == Patrol.State.STRIKE:
			break
	assert_eq(cuts, 2, "and the next time it is two again")


func test_he_turns_between_the_two() -> void:
	var foe := _double()
	while foe.state != Patrol.State.STRIKE:
		foe.tick(STEP, true)
	foe.target_rect = Rect2(16.0, -22.0, 9.0, 22.0)
	while foe.state == Patrol.State.STRIKE:
		foe.tick(STEP, true)
	assert_eq(foe.facing, 1, "whoever went round him has the other of him in front")


func test_a_parry_puts_off_both() -> void:
	var foe := _double()
	while foe.state != Patrol.State.STRIKE:
		foe.tick(STEP, true)
	assert_true(foe.parried())
	for _frame: int in 40:
		foe.tick(STEP, true)
		assert_eq(foe.state, Patrol.State.STAGGER)
	assert_false(foe.again)
