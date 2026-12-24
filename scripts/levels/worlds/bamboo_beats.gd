class_name BambooBeats
extends ChinaBeats
## The bamboo: ravines too wide for any jump, and stems that let him down on the far side.
##
## A stem is climbed by a scaffold and its crown stands at the edge. Where it sets him down
## is one row over the ground there, so its drop is also how much lower or higher the way
## goes on. And somebody may be sitting in the leaves.

const CROWN := 4


func page() -> String:
	return "bamboo"


func titles() -> PackedStringArray:
	return PackedStringArray(["The Bamboo", "The Green Dark", "The Grove", "The Stems"])


func about() -> String:
	return "stem"


func beats() -> Array[Dictionary]:
	return [
		{"id": "stem", "from": 0.0, "likes": 2.4, "hard": 1.0},
		{"id": "ravine", "from": 0.0, "likes": 1.0},
		{"id": "scaffold", "from": 0.0, "likes": 1.6, "most": 3},
		{"id": "guards", "from": 0.0, "likes": 1.4},
		{"id": "leaves", "from": 0.25, "likes": 1.8, "hard": 1.6},
	]


func roll(id: String, rng: RandomNumberGenerator, hard: float, ground: int) -> Dictionary:
	match id:
		"stem":
			var drop := 3 + clampi(rng.randi_range(-1, 3), HIGHEST + 2 - ground, LOWEST - ground)
			return {"drop": drop, "reach": pick(rng, 8, 12, hard), "ring": wants_ring(rng, 0.5)}
		"scaffold":
			return {"ring": wants_ring(rng, 0.9), "guard": rng.randf() < 0.2 + hard,
				"under": rng.randf() < hard}
		"leaves":
			var many := pick(rng, 1, 3, hard)
			return {"many": many, "apart": rng.randi_range(6, 8), "high": rng.randi_range(5, 6),
				"guard": many < 3 and rng.randf() < hard}
	return super(id, rng, hard, ground)


func lay(s: LevelScribe, id: String, with: Dictionary) -> void:
	match id:
		"stem":
			_lay_stem(s, with)
		"scaffold":
			_lay_scaffold(s, with)
		"leaves":
			_lay_leaves(s, with)
		_:
			super(s, id, with)


func promises(level: AsciiLevel) -> String:
	for mark: Dictionary in level.entities:
		if String(mark["kind"]) != "stem":
			continue
		var home := Mechanism.mark_cells(mark)
		var over := mark["params"] as Dictionary
		var end: Array[Vector2i] = []
		for cell: Vector2i in home:
			end.append(cell + Vector2i(int(over["reach"]), int(over["drop"])))
		var why := carries(level, mark, home, end)
		if why != "":
			return why
	return super(level)


func _lay_stem(s: LevelScribe, with: Dictionary) -> void:
	var reach := int(with["reach"])
	var drop := int(with["drop"])
	s.fill(Rect2i(s.x, s.ground - 2, 4, 1), LevelScribe.PLATFORM)
	var crown := s.x + 6
	var top := s.ground - CROWN
	s.fill(Rect2i(crown, top, 2, 1), "stem bend=right reach=%d drop=%d" % [reach, drop])
	if bool(with["ring"]):
		s.put(Vector2i(crown + reach / 2, top - 3), LevelScribe.RELIC)
	s.floor_on(8)
	s.x = crown + reach + 1
	s.ground = top + drop + 1
	s.floor_on(6)


func _lay_scaffold(s: LevelScribe, with: Dictionary) -> void:
	s.fill(Rect2i(s.x + 1, s.ground - 2, 4, 1), LevelScribe.PLATFORM)
	s.fill(Rect2i(s.x + 6, s.ground - 4, 6, 1), LevelScribe.PLATFORM)
	s.fill(Rect2i(s.x + 13, s.ground - 6, 3, 1), LevelScribe.PLATFORM)
	if bool(with["guard"]):
		s.put(Vector2i(s.x + 9, s.ground - 5), LevelScribe.GUARD)
	if bool(with["under"]):
		s.put(Vector2i(s.x + 12, s.ground - 1), LevelScribe.GUARD)
	if bool(with["ring"]):
		s.put(Vector2i(s.x + 14, s.ground - 7), LevelScribe.RELIC)
	s.floor_on(20)


func _lay_leaves(s: LevelScribe, with: Dictionary) -> void:
	var many := int(with["many"])
	var apart := int(with["apart"])
	for i: int in many:
		s.put(Vector2i(s.x + 3 + i * apart, s.ground - int(with["high"])), "lurker")
	var wide := 6 + many * apart - (0 if bool(with["guard"]) else 4)
	if bool(with["guard"]):
		s.put(Vector2i(s.x + wide - 3, s.ground - 1), LevelScribe.GUARD)
	s.floor_on(wide)
