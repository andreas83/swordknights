class_name RiverBeats
extends ChinaBeats
## The river: no height at all, and water between one bank and the next.
##
## What crosses it is a raft that waits, or one the current takes to and fro, or a boat
## that lies there. What hangs low over the water has to be ducked or climbed over. Water
## is death, so there is water to the bottom everywhere there is no land, and the land is
## all on one line (RiverSheet draws it from that line).

const DEEP := 24
const LINE := 14
## Between a bank and the first thing over the water, and between two of them.
const CLEAR := 5


func page() -> String:
	return "river"


func titles() -> PackedStringArray:
	return PackedStringArray(["The River", "The Ford", "The Crossing", "Low Water"])


func about() -> String:
	return "raft"


func beats() -> Array[Dictionary]:
	return [
		{"id": "raft", "from": 0.0, "likes": 2.2, "hard": 1.0},
		{"id": "boat", "from": 0.0, "likes": 1.8},
		{"id": "guards", "from": 0.0, "likes": 2.0, "hard": 1.0},
		{"id": "current", "from": 0.25, "likes": 1.2, "hard": 1.0, "most": 2},
		{"id": "monk", "from": 0.45, "likes": 0.9, "most": 1},
	]


func blank(ground: int = -1) -> LevelScribe:
	return LevelScribe.new(DEEP, ground if ground >= 0 else LINE)


func roll(id: String, rng: RandomNumberGenerator, hard: float, ground: int) -> Dictionary:
	match id:
		"raft":
			var low := pick(rng, 0, 3, hard)
			var out := {"span": maxi(rng.randi_range(10, 15), 2 * CLEAR + low * 8 - 5),
				"wide": 6 - pick(rng, 0, 2, hard), "low": low, "ring": wants_ring(rng)}
			if hard > 0.45 and rng.randf() < 0.5:
				out["wind"] = "right" if rng.randf() < 0.4 else "left"
			return out
		"boat":
			return {"deck": rng.randi_range(8, 10), "gap": 2, "after": 2 + int(rng.randf() < hard),
				"ring": wants_ring(rng, 0.8), "guard": rng.randf() < hard}
		"current":
			return {"deck": rng.randi_range(6, 7), "gap": 2, "span": rng.randi_range(11, 16)}
	return super(id, rng, hard, ground)


func lay(s: LevelScribe, id: String, with: Dictionary) -> void:
	match id:
		"raft":
			_lay_raft(s, with)
		"boat":
			_lay_boat(s, with)
		"current":
			_water(s, int(with["gap"]) * 2 + int(with["deck"]) + int(with["span"]))
			s.x += int(with["gap"])
			_deck(s, int(with["deck"]))
			s.x += int(with["gap"])
			_way(s, int(with["span"]), "raft wide=5 from=right flow=1")
			s.floor_on(2)
		_:
			super(s, id, with)


func promises(level: AsciiLevel) -> String:
	for mark: Dictionary in level.entities:
		if String(mark["kind"]) != "raft":
			continue
		var way := Mechanism.mark_cells(mark)
		way.sort()
		var wide := int((mark["params"] as Dictionary)["wide"])
		var why := carries(level, mark, way.slice(0, wide), way.slice(way.size() - wide))
		if why != "":
			return why
	return super(level)


## Water from here on, `wide` columns of it.
func _water(s: LevelScribe, wide: int) -> void:
	s.fill(Rect2i(s.x, s.ground + 1, wide, s.rows - s.ground - 1), LevelScribe.WATER)


func _deck(s: LevelScribe, wide: int) -> void:
	s.fill(Rect2i(s.x, s.ground, wide, 1), LevelScribe.PLATFORM)
	s.x += wide


func _way(s: LevelScribe, span: int, words: String) -> void:
	s.fill(Rect2i(s.x, s.ground, span, 1), words)
	s.x += span


func _lay_raft(s: LevelScribe, with: Dictionary) -> void:
	var span := int(with["span"])
	var low := int(with["low"])
	var from := s.x
	_water(s, span)
	for i: int in low:
		var at := from + CLEAR + i * 8 + (span - 2 * CLEAR - (low - 1) * 8 - 3) / 2
		s.fill(Rect2i(at, s.ground - 2, 3, 1), LevelScribe.SOLID)
		if bool(with["ring"]) and i == low / 2:
			s.put(Vector2i(at + 1, s.ground - 4), LevelScribe.RELIC)
	if bool(with["ring"]) and low == 0:
		s.put(Vector2i(from + span / 2, s.ground - 3), LevelScribe.RELIC)
	if with.has("wind"):
		_blow(s, from + 1, span - 2, String(with["wind"]), 2.6)
	_way(s, span, "raft wide=%d" % int(with["wide"]))
	s.floor_on(2)


func _lay_boat(s: LevelScribe, with: Dictionary) -> void:
	var deck := int(with["deck"])
	_water(s, int(with["gap"]) + deck + int(with["after"]))
	s.x += int(with["gap"])
	var from := s.x
	_deck(s, deck)
	# What it has loaded, which is the step up to its roof.
	s.fill(Rect2i(from + 1, s.ground - 1, 2, 1), LevelScribe.PLATFORM)
	s.fill(Rect2i(from + 3, s.ground - 3, deck - 4, 1), LevelScribe.PLATFORM)
	if bool(with["ring"]):
		s.put(Vector2i(from + 5, s.ground - 5), LevelScribe.RELIC)
	if bool(with["guard"]):
		s.put(Vector2i(from + deck - 2, s.ground - 1), LevelScribe.GUARD)
	s.x += int(with["after"])
	s.floor_on(2)
