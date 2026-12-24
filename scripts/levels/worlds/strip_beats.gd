class_name StripBeats
extends WorldGrammar
## The first page of the Comic: panels in a row, and the white between them, which holds
## nobody.
##
## So a level of it is composed panel by panel. What stands in a panel is beats; what is
## between two is a gutter, a beat too: one to jump, or one too wide to jump with a panel
## standing on its edge in front of it that has to be pushed over (TippingPanel). A panel's
## ground is three rows thick, because its caption is set into it (ComicPage).
##
## The other two pages are this with other beats and another way to be laid out.

const ROWS := 26
const GROUND := 14
const HIGHEST := 10
const LOWEST := 17
const THICK := 3
## Fewest columns in a panel.
const NARROW := 15
## One wire each, and a wire doubles what the proof has to walk.
const TIPS := 2
const LOOKS: Array[String] = ["dawn", "noon", "night", "candy", "lime", "alarm"]
const CAPTIONS: Array[String] = ["MEANWHILE", "LATER", "FURTHER ON", "AND THEN", "SOON AFTER",
	"IN THE NEXT PANEL", "THE SAME EVENING", "NOT FAR AWAY", "A MOMENT LATER", "ELSEWHERE",
	"ON THE OTHER SIDE", "WITHOUT A PAUSE"]


func page() -> String:
	return "strip"


func heading(number: int) -> String:
	return ";! page %s no=%d" % [page(), number]


func titles() -> PackedStringArray:
	return PackedStringArray(["The Strip", "Panel by Panel", "The Gutters"])


func about() -> String:
	return "tip"


func beats() -> Array[Dictionary]:
	return [
		{"id": "guards", "from": 0.0, "likes": 2.0, "hard": 1.0},
		{"id": "shelf", "from": 0.0, "likes": 1.5, "most": 3},
		{"id": "nibs", "from": 0.1, "likes": 1.4, "hard": 1.0},
		{"id": "inker", "from": 0.2, "likes": 1.0, "hard": 1.6},
		{"id": "crier", "from": 0.5, "likes": 1.2, "most": 2},
	]


func blank(ground: int = -1) -> LevelScribe:
	var s := LevelScribe.new(ROWS, ground if ground >= 0 else GROUND)
	s.deep = THICK
	return s


func roll(id: String, rng: RandomNumberGenerator, hard: float, ground: int) -> Dictionary:
	match id:
		"guards":
			return {"many": pick(rng, 1, 2, hard), "apart": rng.randi_range(4, 6)}
		"shelf":
			return {"ring": wants_ring(rng, 0.9), "second": rng.randf() < 0.5, "guard": rng.randf() < hard}
		"nibs":
			return {"wide": 3, "twice": rng.randf() < hard - 0.2}
		"inker", "crier":
			return {"wide": rng.randi_range(8, 10)}
		"gutter":
			var wide := 2 + int(rng.randf() < 0.2 + 0.6 * hard)
			return {"gap": wide, "rise": clampi(rng.randi_range(-3, 4 - wide), ground - LOWEST,
				ground - HIGHEST)}
		"tip":
			return {"tall": rng.randi_range(5, 7), "ring": wants_ring(rng, 0.4)}
	return {}


func lay(s: LevelScribe, id: String, with: Dictionary) -> void:
	match id:
		"guards":
			var many := int(with["many"])
			for i: int in many:
				s.put(Vector2i(s.x + 2 + i * int(with["apart"]), s.ground - 1), LevelScribe.GUARD)
			s.floor_on(5 + (many - 1) * int(with["apart"]))
		"shelf":
			_lay_shelf(s, with)
		"nibs":
			for i: int in 1 + int(bool(with["twice"])):
				s.floor_on(3 if i > 0 else 1)
				s.fill(Rect2i(s.x, s.ground, 3, 1), LevelScribe.SPIKES)
				s.fill(Rect2i(s.x, s.ground + 1, 3, THICK - 1), LevelScribe.SOLID)
				s.x += 3
			s.floor_on(1)
		"inker", "crier":
			s.put(Vector2i(s.x + int(with["wide"]) - 3, s.ground - 1), id)
			s.floor_on(int(with["wide"]))
		"gutter":
			s.x += int(with["gap"])
			s.ground -= int(with["rise"])
		"tip":
			var tall := int(with["tall"])
			s.fill(Rect2i(s.x, s.ground - tall, 1, tall), "tipping")
			s.floor_on(1)
			if bool(with["ring"]):
				s.put(Vector2i(s.x + tall / 2, s.ground - 3), LevelScribe.RELIC)
			s.x += tall


func _lay_shelf(s: LevelScribe, with: Dictionary) -> void:
	var top := s.ground - 2
	s.fill(Rect2i(s.x + 1, top, 3, 1), LevelScribe.PLATFORM)
	var ring := Vector2i(s.x + 2, top - 1)
	if bool(with["second"]):
		s.fill(Rect2i(s.x + 5, top - 2, 3, 1), LevelScribe.PLATFORM)
		ring = Vector2i(s.x + 6, top - 3)
	if bool(with["ring"]):
		s.put(ring, LevelScribe.RELIC)
	if bool(with["guard"]):
		s.put(Vector2i(s.x + 6, s.ground - 1), LevelScribe.GUARD)
	s.floor_on(9)


func compose(rng: RandomNumberGenerator, length: int, hard: float, number: int) -> LevelScribe:
	var s := blank()
	s.said.append(heading(number))
	var looks := shuffled(LOOKS, rng)
	var words := shuffled(CAPTIONS, rng)
	start(s)
	var from := 0
	while true:
		var along := float(s.x) / float(length)
		var now := hard * (0.6 + 0.4 * along)
		var wide := rng.randi_range(NARROW, NARROW + 6)
		while s.x - from < wide - 4:
			add_beat(s, rng, now, false)
			rest(s, 4)
		if s.x >= length - TAIL:
			break
		var edge := s.x
		if _add_gutter(s, rng, now, along > 0.25 and not laid.has("tip")):
			edge += 1
		_frame(s, Rect2i(from, 0, edge - from, s.ground), looks, words)
		from = s.x
		rest(s, 4)
	finish(s)
	_frame(s, Rect2i(from, 0, s.x - from, s.ground), looks, words)
	return s


## Lays what is between two panels, and says whether it is one that has to be bridged.
func _add_gutter(s: LevelScribe, rng: RandomNumberGenerator, hard: float, due: bool) -> bool:
	var tips := int(laid.get("tip", 0))
	var id := "tip" if due or (tips < TIPS and rng.randf() < 0.15 + 0.2 * hard) else "gutter"
	var ground := s.ground
	var with := {}
	for _try: int in ROLLS:
		with = roll(id, rng, hard, ground)
		if bool(audit(id, with)["ok"]):
			break
		with = {}
	if with.is_empty():
		id = "gutter"
		with = {"gap": 2, "rise": 0}
	_before = ground
	lay(s, id, with)
	written.append(id)
	laid[id] = int(laid.get(id, 0)) + 1
	rings += int(bool(with.get("ring", false)))
	return id == "tip"


var _before := 0


## `cells` has the panel's columns; how high it is, is its own affair.
func _frame(s: LevelScribe, cells: Rect2i, looks: Array[String], words: Array[String]) -> void:
	var i := s.panels.size()
	var ground := _before if cells.end.x < s.x else s.ground
	var high := 9 + (i * 5 + cells.size.x) % 3
	s.panels.append({"cells": Rect2i(cells.position.x, ground - high, cells.size.x, high + THICK),
		"words": "look=%s %s" % [looks[i % looks.size()], words[i % words.size()]]})


static func shuffled(from: Array[String], rng: RandomNumberGenerator) -> Array[String]:
	var out := from.duplicate()
	for i: int in range(out.size() - 1, 0, -1):
		var other := rng.randi_range(0, i)
		var kept: String = out[i]
		out[i] = out[other]
		out[other] = kept
	return out
