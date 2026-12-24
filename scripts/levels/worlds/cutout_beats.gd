class_name CutoutBeats
extends StripBeats
## The second page: one sheet of cheap advertisements in rows that are read to and fro, and
## scissors standing on its dotted lines.
##
## Nothing here is open until it is cut: a coupon that is a wall, a lid that comes down
## over the pins and is a bridge, a heavy offer over somebody's head. At the end of a row a
## piece of the floor is cut out, and that is the way to the next.
##
## Every row is written from left to right and laid into the page, every second one turned
## round, with the ceiling the row above it makes. A cut is a wire, and a wire doubles what
## the proof has to walk, so a row has two at most (WIRES) besides the one at its end.
##
## Pins come through the paper: under a hole of one row their points are in the air of the
## next. From the ground nobody jumps that high, but from two tiles up he does, so nothing
## that can be stood on is put under them (suits()).

## Air over a row, and the paper under it.
const AIR := 5
const FLOOR := 2
const EDGE := 2
const FIRST := 8
const WIRES := 2
## Where a row is cut off to get to the next: scissors, floor, hole.
const HOLE := 4
const LEAVE := 3 + HOLE
const HEADS: Array[String] = ["CUT_HERE", "ONE_COIN", "SPECIAL_OFFER", "ORDER_TODAY", "NEW!",
	"LAST_CHANCE", "HALF_PRICE", "FREE_SAMPLE", "BEST_QUALITY"]
const SMALL: Array[String] = ["CUT ALONG THE LINE.", "ONE FOR EACH READER.",
	"SEND THIS PIECE.", "PLEASE USE SCISSORS.", "PRINTED ON PAPER.", "WHILE STOCKS LAST."]
const ART: Array[String] = ["knights", "monocle", "boots", "moustache", "trophy", "dolls"]
const INKS: Array[String] = ["ad_red", "ad_teal", "ad_plain"]

## What there is to stand on two tiles up, and how far beside it a jump is still at its top.
const RAISED: Array[String] = ["shelf", "offer"]
const BESIDE := 3

var _cuts := 0
## The columns of the row being written that have pins over them.
var _pinned: Dictionary = {}


func page() -> String:
	return "cutout"


func titles() -> PackedStringArray:
	return PackedStringArray(["Cut Here", "Small Ads", "The Scissors"])


func about() -> String:
	return "coupon"


func beats() -> Array[Dictionary]:
	var out: Array[Dictionary] = [
		{"id": "snips", "from": 0.0, "likes": 1.6, "hard": 1.0},
		{"id": "guards", "from": 0.0, "likes": 1.6, "hard": 1.0},
		{"id": "shelf", "from": 0.0, "likes": 1.2, "most": 3},
		{"id": "inker", "from": 0.25, "likes": 0.8, "hard": 1.4},
	]
	if _cuts < WIRES:
		out.append_array([
			{"id": "coupon", "from": 0.0, "likes": 2.0, "most": 2},
			{"id": "lid", "from": 0.0, "likes": 2.0, "most": 2},
			{"id": "offer", "from": 0.3, "likes": 2.2, "most": 2},
		] as Array[Dictionary])
	return out


func blank(ground: int = -1) -> LevelScribe:
	var s := LevelScribe.new(FIRST + FLOOR + EDGE, ground if ground >= 0 else FIRST)
	s.deep = FLOOR
	return s


func roll(id: String, rng: RandomNumberGenerator, hard: float, ground: int) -> Dictionary:
	match id:
		"coupon":
			return {"wide": 2 + int(rng.randf() < 0.4), "cut": true}
		"lid":
			return {"wide": rng.randi_range(5, 6), "cut": true}
		"offer":
			return {"wide": rng.randi_range(4, 6), "many": pick(rng, 1, 2, hard), "cut": true}
		"snips":
			return {"runs": pick(rng, 1, 3, hard), "ring": wants_ring(rng)}
		"shelf":
			return {"ring": wants_ring(rng, 0.9), "second": false,
				"guard": rng.randf() < hard}
	return super(id, rng, hard, ground)


func lay(s: LevelScribe, id: String, with: Dictionary) -> void:
	match id:
		"coupon":
			var wire := _stand_scissors(s, 3)
			s.fill(Rect2i(s.x, s.ground - AIR, int(with["wide"]), AIR),
				"cut_piece channel=%s falls=out says=THIS_COUPON" % wire)
			s.floor_on(int(with["wide"]))
		"lid":
			var wire := _stand_scissors(s, 2)
			var wide := int(with["wide"])
			s.fill(Rect2i(s.x, s.ground - AIR, wide, 1),
				"cut_piece channel=%s falls=%d says=ONE_BRIDGE" % [wire, AIR])
			_pins(s, wide)
			s.floor_on(1)
		"offer":
			var wire := _stand_scissors(s, 3)
			var wide := int(with["wide"])
			s.fill(Rect2i(s.x, s.ground - AIR, wide, 2),
				"cut_piece channel=%s falls=3 says=HEAVY_OFFER" % wire)
			for i: int in int(with["many"]):
				s.put(Vector2i(s.x + 1 + i * 2, s.ground - 1), LevelScribe.GUARD)
			s.floor_on(wide)
		"snips":
			if bool(with["ring"]):
				s.put(Vector2i(s.x + 1, s.ground - 3), LevelScribe.RELIC)
			for i: int in int(with["runs"]):
				if i > 0:
					s.floor_on(2)
				s.fill(Rect2i(s.x, s.ground, 3, 1), "snipped")
				_pins(s, 3)
			s.floor_on(2)
		"leave":
			var wire := _stand_scissors(s, 2)
			s.fill(Rect2i(s.x, s.ground, HOLE, FLOOR),
				"cut_piece channel=%s falls=out says=NEXT_ROW" % wire)
			s.x += HOLE
		_:
			super(s, id, with)


func suits(s: LevelScribe, id: String, with: Dictionary) -> bool:
	if _pinned.is_empty() or id not in RAISED:
		return true
	var tried := blank()
	lay(tried, id, with)
	for column: int in range(s.x - BESIDE, s.x + tried.x + BESIDE):
		if _pinned.has(column):
			return false
	return true


func falling(id: String) -> Array[Dictionary]:
	if id != "snips":
		return []
	return [{"runs": 1, "ring": false}, {"runs": 2, "ring": false}, {"runs": 3, "ring": false}]


## Scissors on a line, `after` columns before what they cut.
func _stand_scissors(s: LevelScribe, after: int) -> String:
	var wire := s.wire()
	s.put(Vector2i(s.x, s.ground - 1), "scissors channel=%s" % wire)
	s.floor_on(after)
	return wire


## A hole in the paper with the points of pins in it, one row down.
func _pins(s: LevelScribe, wide: int) -> void:
	s.fill(Rect2i(s.x, s.ground + 1, wide, 1), LevelScribe.SPIKES)
	s.x += wide


## The paper round one row, where nothing else is.
func enclose(s: LevelScribe) -> void:
	for column: int in s.x:
		for y: int in range(s.ground - AIR - FLOOR, s.ground - AIR):
			if s.at(Vector2i(column, y)) == "":
				s.put(Vector2i(column, y), LevelScribe.SOLID)


func compose(rng: RandomNumberGenerator, length: int, hard: float, number: int) -> LevelScribe:
	var rows := 2 if hard < 0.3 else 3
	var inner := clampi(length / rows, 42, 56)
	var pitch := AIR + FLOOR
	var s := LevelScribe.new(FIRST + (rows - 1) * pitch + FLOOR + 1, FIRST)
	s.said.append(heading(number))
	var heads := shuffled(HEADS, rng)
	var small := shuffled(SMALL, rng)
	var art := shuffled(ART, rng)
	_pinned = {}
	for i: int in rows:
		var row := LevelScribe.new(s.rows, FIRST + i * pitch)
		row.deep = FLOOR
		row.wires = s.wires
		_write_row(row, rng, hard * (0.7 + 0.15 * i), inner, i == 0, i == rows - 1)
		var turned := i % 2 == 1
		_pinned = _pins_under(row)
		_advertise(row, [heads, small, art], i * 3)
		s.lay_in(row, EDGE, turned)
		s.arrows.append({"cells": Rect2i(EDGE, row.ground - AIR, inner, AIR + 1),
			"way": "left" if turned else "right",
			"at": Vector2i(EDGE + (inner - 6 if turned else 5), row.ground - AIR + 1)})
	s.x = inner + 2 * EDGE
	for y: int in range(1, s.rows):
		for column: int in s.x:
			var inside := column >= EDGE and column < s.x - EDGE
			if y < FIRST - AIR or not inside:
				s.put(Vector2i(column, y), LevelScribe.SOLID)
	return s


## Where the pins of `row` are for the row below it, which is read the other way.
static func _pins_under(row: LevelScribe) -> Dictionary:
	var out := {}
	for cell: Vector2i in row.cells:
		if row.at(cell).begins_with(LevelScribe.SPIKES):
			out[row.x - 1 - cell.x] = true
	return out


## One row, read from left to right.
func _write_row(row: LevelScribe, rng: RandomNumberGenerator, hard: float, inner: int,
		first: bool, last: bool) -> void:
	_cuts = 0
	var end := inner - (TAIL if last else LEAVE)
	if first:
		start(row)
	else:
		row.floor_on(HOLE + 2)
		light(row, row.x)
		row.floor_on(2)
	while end - row.x >= 6:
		var due := first and row.x > inner / 3
		if add_beat(row, rng, hard, due, end - row.x - 4) == "":
			break
		if row.x > end - 3:
			break
		row.floor_on(3 if end - row.x < 7 else 4)
	if row.x < end:
		row.floor_on(end - row.x)
	if last:
		finish(row)
	else:
		lay(row, "leave", {})


func add_beat(s: LevelScribe, rng: RandomNumberGenerator, hard: float, due: bool,
		room: int = 1 << 20) -> String:
	var before := s.wires
	var id := super(s, rng, hard, due and _cuts < WIRES, room)
	_cuts += s.wires - before
	return id


## What is advertised over each stretch of a row.
func _advertise(row: LevelScribe, words: Array, from: int) -> void:
	var many := maxi(2, row.x / 16)
	for i: int in many:
		var left := row.x * i / many
		var right := row.x * (i + 1) / many
		var n := from + i
		var picks: Array[String] = []
		for list: Array[String] in words:
			picks.append(list[n % list.size()])
		row.panels.append({"cells": Rect2i(left, row.ground - AIR, right - left, AIR + 1),
			"words": "look=%s head=%s art=%s %s" % [INKS[n % INKS.size()], picks[0], picks[2],
				picks[1]]})
