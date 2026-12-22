extends GutTest
## What Endless plays: ruins built with the campaign's beats as well as the
## generator's first nine (LevelGenerator.build(), `full`).
##
## Every one here is proved again by the public verifier, stands its foes on
## ground, wires each gate, and keeps to one family of mechanism. And the two
## shortcuts the generator's proof takes for speed are held to the reason each
## is allowed: a deck is audited alone, and a ruin's secret with its wires at
## rest. Seen to fail: with DECK_PIER at 1 the deck test goes red, with
## gate_wall() two lower the gate test does, and with bastion_post and
## cat_run taken out of LevelGrammar.templates() the depth test does.

const SEEDS := 8
const DEPTHS: Array[int] = [1, 3, 6]
const FOES: PackedStringArray = ["patrol", "bastion", "caracal"]

static var _ruins: Array[Dictionary] = []


## Built once for the file: `{depth, result, level}`.
static func _all() -> Array[Dictionary]:
	if _ruins.is_empty():
		for depth: int in DEPTHS:
			for i: int in SEEDS:
				var result := LevelGenerator.build(9000 + i * 77, 170,
					GeneratedGame.difficulty_at(depth, 0.4), true)
				_ruins.append({"depth": depth, "result": result, "level": result["level"]})
	return _ruins


func after_all() -> void:
	_ruins.clear()


func _count(level: AsciiLevel, kinds: PackedStringArray) -> int:
	return level.entities.filter(func(mark: Dictionary) -> bool:
		return kinds.has(String(mark["kind"]))).size()


func test_every_full_ruin_is_built_first_time_and_proved() -> void:
	var retries := 0
	for ruin: Dictionary in _all():
		var result: Dictionary = ruin["result"]
		assert_true(bool(result["ok"]), String(result["reason"]))
		if not bool(result["ok"]):
			continue
		retries += int(result["attempts"]) - 1
		var level := ruin["level"] as AsciiLevel
		assert_true(bool(LevelReachability.verify(level)["ok"]), "%s verifies" % level.name)
		assert_eq(level.problems.size(), 0, "%s parses clean" % level.name)
		assert_eq(EntityRegistry.problems_in(level).size(), 0, "%s is wired" % level.name)
		assert_eq(level.rows, LevelGrammar.ROWS, "%s keeps its rows" % level.name)
	assert_lte(retries, 2, "the grammar places these beats well, not the retry loop")


func test_the_same_seed_is_the_same_ruin() -> void:
	var again := LevelGenerator.build(9000, 170, GeneratedGame.difficulty_at(1, 0.4), true)
	assert_eq(String(again["text"]), String(_all()[0]["result"]["text"]))


func test_foes_stand_on_ground_with_room_over_them() -> void:
	var seen := {}
	for ruin: Dictionary in _all():
		var level := ruin["level"] as AsciiLevel
		for mark: Dictionary in level.entities:
			var kind := String(mark["kind"])
			if not FOES.has(kind):
				continue
			seen[kind] = true
			var cell: Vector2i = mark["cell"]
			assert_true(level.is_solid(cell.x, cell.y + 1), "%s at %s has ground" % [kind, cell])
			assert_false(level.is_solid(cell.x, cell.y - 1), "%s at %s has room" % [kind, cell])
	assert_eq(seen.size(), FOES.size(), "all three foes were met")


func test_a_ruin_has_one_family_of_mechanism() -> void:
	var stone := 0
	var gated := 0
	for ruin: Dictionary in _all():
		var level := ruin["level"] as AsciiLevel
		var slabs := _count(level, ["crumbling"])
		var gates := _count(level, ["gate"])
		assert_true(slabs == 0 or gates == 0, "%s: stone or gates, never both" % level.name)
		assert_eq(gates, _count(level, ["plate"]), "%s: a plate to a gate" % level.name)
		assert_lte(gates, int(LevelGenerator.FAMILIES["gatehouse"]))
		# The last deck may go one over: it is asked for while any wire is left.
		assert_lte(slabs, int(LevelGenerator.FAMILIES["tired_deck"]) + 1)
		stone += int(slabs > 0)
		gated += int(gates > 0)
	assert_gt(stone, 0, "some ruins crumble")
	assert_gt(gated, 0, "and some are gated")


func test_deeper_ruins_hold_more_foes_and_harder_ones() -> void:
	var foes := {}
	var cats := {}
	for ruin: Dictionary in _all():
		var depth := int(ruin["depth"])
		foes[depth] = int(foes.get(depth, 0)) + _count(ruin["level"], FOES)
		cats[depth] = int(cats.get(depth, 0)) + _count(ruin["level"], ["caracal"])
	assert_gt(int(foes[6]), int(foes[1]) * 3 / 2, "half as many again by the sixth")
	assert_gt(int(foes[3]), int(foes[1]), "and more by the third")
	assert_eq(int(cats[1]), 0, "no Caracal in the first ruin")
	assert_gt(int(cats[6]), 0, "and some in the sixth")


## A gate is a gate only if there is no way round it.
func test_no_gate_can_be_climbed_over() -> void:
	var checked := 0
	for ruin: Dictionary in _all():
		var level := ruin["level"] as AsciiLevel
		if _count(level, ["gate"]) == 0:
			continue
		var shut := level.copy()
		for mark: Dictionary in level.entities:
			if String(mark["kind"]) == "gate":
				for cell: Vector2i in Mechanism.mark_cells(mark):
					shut.set_kind(cell.x, cell.y, Tiles.Kind.SOLID)
		shut.entities = level.entities.filter(func(mark: Dictionary) -> bool:
			return String(mark["kind"]) not in ["gate", "plate"])
		assert_false(bool(LevelReachability.verify(shut)["ok"]),
			"%s: with its gates walled up there is no way through" % level.name)
		checked += 1
	assert_gt(checked, 0, "there were gates to try")


## Every shape of deck the grammar can stamp, whoever brings it down.
func test_no_deck_can_strand_anyone() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var shapes := {}
	for i: int in 60:
		var spec := LevelGrammar.instantiate("tired_deck", 4, float(i % 10) / 10.0, rng)
		var params: Dictionary = spec["params"]
		var shape := [params["left"], params["runs"], params["slabs"], params["right"]]
		if shapes.has(shape):
			continue
		shapes[shape] = true
		var report := CrumbleAudit.audit(LevelGenerator.deck_alone(spec))
		assert_true(bool(report["ok"]), "%s: %s" % [shape, report["reason"]])
		assert_eq(int(report["runs"]), int(params["runs"]), "the audit saw every run")
	assert_gt(shapes.size(), 6, "the grammar's decks vary")


func test_a_ruin_at_rest_is_the_ruin_without_its_wires() -> void:
	for ruin: Dictionary in _all():
		var level := ruin["level"] as AsciiLevel
		var still := LevelGenerator.at_rest(level)
		assert_true(ReachModel.for_level(still).is_empty(), "no wires left")
		assert_true(bool(LevelReachability.audit_secrets(still)["ok"]), "and its secret holds")
