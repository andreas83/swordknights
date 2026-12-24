extends GutTest
## Endless levels for China and the Comic (scripts/levels/worlds/, docs/level-generation.md,
## "Endless in a world").
##
## Held here: the ruins are, seed for seed, what they were; a level of a world is a function
## of its numbers; every page is finished by the proof and leaves nobody stranded, its rings
## can be had and its torches are good; what a page is about is in it; floor that falls
## strands nobody in any order; the wind leaves time, a raft and a stem are got onto and
## off, an ink is never too long; and the pages come in an order with no page twice in a row.
## tools/prove_worlds.gd does the same with hundreds.

## first seed, depth, sha1 of the level's text.
const RUINS := [
	[2024, 1, "f4bf55109de2e875d7ca183df2635ee38ca79749"],
	[2024, 3, "e6254d85add92ba12e18ed854ff31294ca7e01a4"],
	[2024, 7, "4e4cc17467fdc8a03da9dc3e272458d718772c6d"],
	[26, 1, "5522f8e1356681cb8462aff053461a4d87f457c8"],
	[26, 3, "5f35bb7a832e813c3a630245fcbbe104e9df894f"],
	[7001, 1, "597c408483bbaadea80e34bdcbbbee8697c3d319"],
	[7001, 7, "d735bce448ba01bdc03e1fab3c2920dbd9ac0dad"],
]
const PAGES := ["cliffs", "river", "bamboo", "strip", "cutout", "plates"]
const ABOUT := {"cliffs": "crumbling", "river": "raft", "bamboo": "stem", "strip": "tipping",
	"cutout": "scissors", "plates": "plate_ink"}
const PROVER := preload("res://tools/prove_worlds.gd")

static var _built: Dictionary = {}


## The levels these tests look at: each page easy and hard.
func _levels(page: String) -> Array[AsciiLevel]:
	if not _built.has(page):
		var out: Array[AsciiLevel] = []
		for spec: Array in [[31, 0.2, 1], [32, 0.95, 9]]:
			var made := WorldGenerator.build(page, spec[0], spec[1], spec[2])
			assert_true(bool(made["ok"]), "%s: %s" % [page, made["reason"]])
			if bool(made["ok"]):
				out.append(made["level"])
		_built[page] = out
	return _built[page]


func _kinds(level: AsciiLevel) -> Dictionary:
	var out := {}
	for mark: Dictionary in level.entities:
		out[mark["kind"]] = int(out.get(mark["kind"], 0)) + 1
	return out


func test_the_ruins_are_what_they_were() -> void:
	for pin: Array in RUINS:
		var seed_value := GeneratedGame.next_seed(pin[0], pin[1])
		var made := LevelGenerator.build(seed_value, 170, GeneratedGame.difficulty_at(pin[1], 0.4),
			true)
		assert_eq(String(made["text"]).sha1_text(), String(pin[2]), "ruin %d of %d"
			% [pin[1], pin[0]])


func test_the_same_numbers_are_the_same_level() -> void:
	for page: String in PAGES:
		var once := WorldGenerator.build(page, 77, 0.6, 4)
		# Shapes proved already are remembered: a level may not depend on which.
		WorldGrammar._proved.clear()
		assert_eq(String(WorldGenerator.build(page, 77, 0.6, 4)["text"]), String(once["text"]), page)
		assert_ne(String(WorldGenerator.build(page, 78, 0.6, 4)["text"]), String(once["text"]), page)


func test_every_page_is_proved() -> void:
	for page: String in PAGES:
		for level: AsciiLevel in _levels(page):
			assert_eq(level.problems.size(), 0, page)
			assert_eq(PROVER.fault(level), "", page)


## Easy ones, where little else would bring it.
func test_a_page_always_has_what_it_is_about() -> void:
	for page: String in PAGES:
		for seed_value: int in 8:
			var rng := RandomNumberGenerator.new()
			rng.seed = seed_value
			var written := WorldGenerator.grammar(page).compose(rng, 90, 0.0, 1)
			assert_true(written.cells.values().any(func(words: String) -> bool:
				return words.begins_with(ABOUT[page])), "%s %d has a %s"
				% [page, seed_value, ABOUT[page]])


func test_a_page_keeps_something_for_later() -> void:
	for page: String in PAGES:
		var beats := WorldGenerator.grammar(page)
		var late := beats.beats().filter(func(beat: Dictionary) -> bool:
			return float(beat["from"]) > WorldGenerator.START)
		assert_gt(late.size(), 0, page)
		for i: int in 40:
			var rng := RandomNumberGenerator.new()
			rng.seed = i
			assert_false(late.any(func(beat: Dictionary) -> bool:
				return beat["id"] == beats.choose(rng, 0.1)), "%s: not at the start" % page)


## The proof of a beat has it alone; what the row above does to it is seen here.
func test_no_pins_are_over_what_is_climbed() -> void:
	var climbed := 0
	for seed_value: int in 40:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value
		var level := WorldGrammar.read(WorldGenerator.grammar("cutout").compose(rng, 160, 0.8, 2))
		var tops: Array[Vector2i] = []
		for y: int in level.rows:
			for x: int in level.cols:
				if level.kind_at(x, y) == Tiles.Kind.PLATFORM:
					tops.append(Vector2i(x, y))
		for mark: Dictionary in level.entities:
			if String(mark.get("params", {}).get("falls", "")) == "3":
				for cell: Vector2i in Mechanism.mark_cells(mark):
					tops.append(cell + Vector2i(0, 3))
		climbed += tops.size()
		for top: Vector2i in tops:
			for up: int in range(1, 6):
				assert_ne(level.kind_at(top.x, top.y - up), Tiles.Kind.SPIKES,
					"cutout %d: pins over %s" % [seed_value, top])
	assert_gt(climbed, 100, "and there was something to climb")


func test_nobody_stands_in_a_wall_and_nothing_hangs_in_the_air() -> void:
	for page: String in PAGES:
		for level: AsciiLevel in _levels(page):
			for mark: Dictionary in level.entities:
				if not String(mark["kind"]) in ["patrol", "monk", "inker", "crier", "double",
						"torch", "exit"]:
					continue
				var at: Vector2i = mark["cell"]
				assert_eq(level.kind_at(at.x, at.y), Tiles.Kind.EMPTY, "%s %s" % [page, mark])
				assert_true(level.kind_at(at.x, at.y + 1) in [Tiles.Kind.SOLID,
					Tiles.Kind.PLATFORM], "%s %s" % [page, mark])


func test_floor_that_falls_strands_nobody() -> void:
	var many := 0
	for page: String in PAGES:
		var beats := WorldGenerator.grammar(page)
		for beat: Dictionary in beats.beats():
			for with: Dictionary in beats.falling(beat["id"]):
				many += 1
				assert_eq(WorldGrammar.falls_under_him(beats.alone(beat["id"], with)), "",
					"%s %s %s" % [page, beat["id"], with])
	assert_eq(many, 6)


## A beat that says its falling floor is proved above may only be rolled as one of those.
func test_no_floor_falls_that_is_not_among_the_proved() -> void:
	for page: String in ["cliffs", "cutout"]:
		var beats := WorldGenerator.grammar(page)
		var id := "bridge" if page == "cliffs" else "snips"
		var number := "threes" if page == "cliffs" else "runs"
		var known := beats.falling(id).map(func(with: Dictionary) -> int: return with[number])
		for i: int in 60:
			var rng := RandomNumberGenerator.new()
			rng.seed = i
			assert_has(known, int(beats.roll(id, rng, i / 60.0, beats.blank().ground)[number]))


## Without its needles a bridge that has fallen behind him is a dead end.
func test_a_bridge_with_nothing_under_it_would() -> void:
	var beats := ChinaBeats.new()
	var level := beats.alone("bridge", {"threes": 2, "ring": false})
	for y: int in range(ChinaBeats.GROUND + 1, level.rows):
		for x: int in range(WorldGrammar.HEAD, WorldGrammar.HEAD + 6):
			level.set_kind(x, y, Tiles.Kind.EMPTY)
	assert_ne(WorldGrammar.falls_under_him(level), "")


func test_the_wind_has_to_leave_time() -> void:
	var beats := ChinaBeats.new()
	var bridge := beats.alone("bridge", {"threes": 4, "ring": false, "wind": "left"})
	assert_eq(WorldGrammar.calm_enough(bridge), "")
	for mark: Dictionary in bridge.entities:
		if String(mark["kind"]) == "gust":
			mark["params"]["still"] = "1.0"
	assert_ne(WorldGrammar.calm_enough(bridge), "")


func test_a_raft_that_cannot_be_got_off_is_not_laid() -> void:
	var beats := RiverBeats.new()
	var with := {"span": 12, "wide": 4, "low": 0, "ring": false}
	var level := beats.alone("raft", with)
	assert_eq(beats.promises(level), "")
	# The far bank, five rows higher than it was.
	for x: int in range(WorldGrammar.HEAD + 12, level.cols):
		for y: int in range(RiverBeats.LINE - 5, RiverBeats.LINE):
			level.set_kind(x, y, Tiles.Kind.SOLID)
	assert_string_contains(beats.promises(level), "off the raft")


func test_a_stem_needs_its_scaffold() -> void:
	var beats := BambooBeats.new()
	var level := beats.alone("stem", {"drop": 3, "reach": 9, "ring": false})
	assert_eq(beats.promises(level), "")
	for x: int in level.cols:
		if level.kind_at(x, ChinaBeats.GROUND - 2) == Tiles.Kind.PLATFORM:
			level.set_kind(x, ChinaBeats.GROUND - 2, Tiles.Kind.EMPTY)
	assert_string_contains(beats.promises(level), "onto the stem")


func test_no_ink_is_too_long_to_run() -> void:
	var beats := PlatesBeats.new()
	assert_eq(beats.promises(beats.alone("inks", {"runs": [5, 5], "cyan": true, "ring": false})), "")
	assert_ne(beats.promises(beats.alone("inks", {"runs": [7], "cyan": true, "ring": false})), "")


func test_the_pages_take_turns() -> void:
	for place: StringName in WorldGenerator.PLACES:
		var orders := {}
		for first: int in range(1, 9):
			var order: Array[String] = []
			for depth: int in range(1, 13):
				order.append(WorldGenerator.page_for(place, first, depth))
			assert_eq(order.slice(0, 3), Array(WorldGenerator.PLACES[place], TYPE_STRING, &"", null),
				"it begins in the world's own order")
			for i: int in range(1, order.size()):
				assert_ne(order[i], order[i - 1], "never the same page twice in a row")
			for bag: int in 4:
				var three := order.slice(bag * 3, bag * 3 + 3)
				three.sort()
				assert_eq(three.size(), 3)
				assert_true(three[0] != three[1] and three[1] != three[2], "each once in three")
			orders[order] = true
		assert_gt(orders.size(), 3, "and another order in another run")


func test_a_page_nobody_knows_is_no_level() -> void:
	assert_false(bool(WorldGenerator.build("moon", 1, 0.5)["ok"]))
	assert_false(WorldGenerator.has(EndlessPlace.RUINS))
