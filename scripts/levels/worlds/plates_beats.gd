class_name PlatesBeats
extends StripBeats
## The page that is read from right to left, in two inks that have slipped: floors and walls
## that are there by turns.
##
## Every floor of one ink is a run no longer than somebody runs in half the time it lasts
## (InkPlate.LONGEST), and two that touch are of different inks, so there is always one of
## them to stand on: promises() asks that of every beat, because the proof reads them as
## stone. A wall of one ink stands under a black lintel, or it would be jumped.
##
## Written from left to right like every page, and turned round when it is done.

const DEEP := 20
const LINE := 14
## Rows of a wall, under its lintel.
const WALL := 5
## How wide a letter of a caption is, at most.
const LETTER := 6.0
const WORDS: Array[String] = ["READ THIS SIDE FIRST.", "TWO COLOURS.", "THE INK HAS SLIPPED.",
	"BOTH AT ONCE.", "WAIT FOR IT.", "ONE PLATE, THEN THE OTHER."]


func page() -> String:
	return "plates"


func titles() -> PackedStringArray:
	return PackedStringArray(["Two Inks", "Slipped Ink", "Right to Left"])


func about() -> String:
	return "inks"


func beats() -> Array[Dictionary]:
	return [
		{"id": "inks", "from": 0.0, "likes": 2.2, "hard": 1.2},
		{"id": "walls", "from": 0.1, "likes": 1.6, "most": 2},
		{"id": "guards", "from": 0.0, "likes": 1.4},
		{"id": "ledge", "from": 0.0, "likes": 1.0},
		{"id": "shelf", "from": 0.0, "likes": 1.2, "most": 3},
		{"id": "double", "from": 0.25, "likes": 1.2, "hard": 1.4},
		{"id": "crier", "from": 0.35, "likes": 1.0, "hard": 0.8, "most": 2},
	]


func blank(ground: int = -1) -> LevelScribe:
	return LevelScribe.new(DEEP, ground if ground >= 0 else LINE)


func roll(id: String, rng: RandomNumberGenerator, hard: float, ground: int) -> Dictionary:
	match id:
		"inks":
			var runs: Array[int] = []
			for _i: int in pick(rng, 1, 3, hard):
				runs.append(rng.randi_range(4, InkPlate.LONGEST - 1))
			return {"runs": runs, "cyan": rng.randf() < 0.5, "ring": wants_ring(rng, 0.4)}
		"walls":
			return {"many": pick(rng, 1, 2, hard), "cyan": rng.randf() < 0.5,
				"guard": rng.randf() < hard}
		"ledge":
			var rise := rng.randi_range(1, 2) * (1 if ground >= LINE else -1)
			return {"rise": rise, "gap": rng.randi_range(0, 2)}
		"double":
			return {"wide": rng.randi_range(8, 10)}
	return super(id, rng, hard, ground)


func lay(s: LevelScribe, id: String, with: Dictionary) -> void:
	match id:
		"inks":
			var from := s.x
			var cyan := bool(with["cyan"])
			for run: int in with["runs"]:
				s.fill(Rect2i(s.x, s.ground, run, 1), "plate_ink ink=%s" % ("c" if cyan else "m"))
				cyan = not cyan
				s.x += run
			if bool(with["ring"]):
				s.put(Vector2i((from + s.x) / 2, s.ground - 3), LevelScribe.RELIC)
			s.floor_on(2)
		"walls":
			_lay_walls(s, with)
		"ledge":
			s.x += int(with["gap"])
			s.ground -= int(with["rise"])
			s.floor_on(3)
		"double":
			s.put(Vector2i(s.x + int(with["wide"]) - 3, s.ground - 1), id)
			s.floor_on(int(with["wide"]))
		_:
			super(s, id, with)


func _lay_walls(s: LevelScribe, with: Dictionary) -> void:
	var cyan := bool(with["cyan"])
	s.floor_on(2)
	for i: int in int(with["many"]):
		if i > 0:
			if bool(with["guard"]):
				s.put(Vector2i(s.x + 2, s.ground - 1), LevelScribe.GUARD)
			s.floor_on(4)
		s.fill(Rect2i(s.x - 1, 0, 3, s.ground - WALL), LevelScribe.SOLID)
		s.fill(Rect2i(s.x, s.ground - WALL, 1, WALL),
			"plate_ink ink=%s as=wall" % ("c" if cyan else "m"))
		cyan = not cyan
		s.floor_on(1)
	s.floor_on(2)


func promises(level: AsciiLevel) -> String:
	for mark: Dictionary in level.entities:
		if String(mark["kind"]) != "plate_ink" or (mark["params"] as Dictionary).has("as"):
			continue
		var cells := Mechanism.mark_cells(mark)
		if cells.size() > InkPlate.LONGEST:
			return "%d of one ink" % cells.size()
	return ""


func compose(rng: RandomNumberGenerator, length: int, hard: float, number: int) -> LevelScribe:
	var s := blank()
	start(s)
	var words := shuffled(WORDS, rng)
	var from := 0
	while s.x + TAIL < length:
		var along := float(s.x) / float(length)
		add_beat(s, rng, hard * (0.6 + 0.4 * along), along > 0.2)
		rest(s, rng.randi_range(4, 5))
		if s.x - from >= NARROW:
			_print(s, from, s.x, words)
			from = s.x
	finish(s)
	_print(s, from, s.x, words)
	var out := blank()
	out.lay_in(s, 0, true)
	out.x = s.x
	out.said.append(heading(number))
	out.arrows.append({"cells": Rect2i(0, 0, s.x, s.rows), "way": "left",
		"at": Vector2i(s.x - 9, LINE - 7)})
	return out


## A caption is printed where its panel is entered, so it is only said where the ground is
## whole for as long as it is.
func _print(s: LevelScribe, from: int, to: int, words: Array[String]) -> void:
	var said := ""
	if not words.is_empty():
		var room := ceili((words[0].length() * LETTER + 40.0) / LevelScribe.TILE)
		var whole := range(from, from + room).all(func(column: int) -> bool:
			return column < to and s.at(Vector2i(column, LINE)) == LevelScribe.SOLID)
		if whole:
			said = words.pop_front()
	s.panels.append({"cells": Rect2i(from, 1, to - from, LINE + 2),
		"words": ("look=ad_plain %s" % said).strip_edges()})
