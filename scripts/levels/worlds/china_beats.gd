class_name ChinaBeats
extends WorldGrammar
## What the three sheets of China have in common, and the first of them: the cliffs.
##
## All height and nothing between: ravines, bridges that fall behind whoever runs over
## them, pillars, wind, and a monk who will not strike first. The river (RiverBeats) and
## the bamboo (BambooBeats) are this with other beats.
##
## A bridge is laid in threes, the planks of one falling together, because three is the
## widest gap there is a jump for. And under the whole length of it stand needles of rock,
## two rows down: whoever turns back over a bridge that has fallen is not left on the wrong
## side with nothing to do but jump into the ravine.

const ROWS := 28
const GROUND := 15
## The ground stays between these rows, so that there is sky over it and depth under it.
const HIGHEST := 10
const LOWEST := 18
const STILL := 3.6
## What stands under a bridge of so many planks, column by column.
const NEEDLES := {6: "..##..", 9: "..#####..", 12: "..###..###.."}
const NEEDLE_DOWN := 2


func page() -> String:
	return "cliffs"


func heading(number: int) -> String:
	return ";! sheet %s no=%d" % [page(), number]


func titles() -> PackedStringArray:
	return PackedStringArray(["The Cliffs", "The Ravine", "The High Path", "The Ridge"])


func about() -> String:
	return "bridge"


func beats() -> Array[Dictionary]:
	return [
		{"id": "ravine", "from": 0.0, "likes": 2.0},
		{"id": "bridge", "from": 0.0, "likes": 2.0, "hard": 1.0},
		{"id": "guards", "from": 0.0, "likes": 2.0, "hard": 1.0},
		{"id": "pine", "from": 0.0, "likes": 1.5, "most": 2},
		{"id": "pillars", "from": 0.15, "likes": 1.6, "hard": 1.0},
		{"id": "monk", "from": 0.3, "likes": 1.4, "most": 2},
	]


func blank(ground: int = -1) -> LevelScribe:
	return LevelScribe.new(ROWS, ground if ground >= 0 else GROUND)


func roll(id: String, rng: RandomNumberGenerator, hard: float, ground: int) -> Dictionary:
	match id:
		"ravine":
			var wide := 2 + int(rng.randf() < 0.25 + 0.6 * hard)
			return {"gap": wide, "rise": _rise(rng, ground, 4 if wide == 2 else 2)}
		"bridge":
			var out := {"threes": pick(rng, 2, 4, hard), "ring": wants_ring(rng, 0.5)}
			if hard > 0.25 and rng.randf() < 0.3 + 0.5 * hard:
				out["wind"] = "right" if rng.randf() < 0.3 else "left"
			return out
		"guards":
			return posted(rng, hard)
		"pine":
			return {"ring": wants_ring(rng, 0.9), "guard": rng.randf() < hard, "third": rng.randf() < 0.5}
		"pillars":
			return _pillars(rng, hard, ground)
		"monk":
			return {"wide": rng.randi_range(8, 11)}
	return {}


func falling(id: String) -> Array[Dictionary]:
	if id != "bridge":
		return []
	return [{"threes": 2, "ring": false}, {"threes": 3, "ring": false},
		{"threes": 4, "ring": false}]


## So many of them on so much ground.
func posted(rng: RandomNumberGenerator, hard: float) -> Dictionary:
	var many := pick(rng, 1, 3, hard)
	return {"many": many, "apart": rng.randi_range(4, 6)}


## How much higher the ground goes on, at most `most` up and four down.
static func _rise(rng: RandomNumberGenerator, ground: int, most: int) -> int:
	var rise := rng.randi_range(-4, most)
	return clampi(rise, ground - LOWEST, ground - HIGHEST)


static func _pillars(rng: RandomNumberGenerator, hard: float, ground: int) -> Dictionary:
	# How high each stands over the ground before the first.
	var tops: Array[int] = []
	var gaps: Array[int] = [2]
	var at := ground
	var up := ground > (HIGHEST + LOWEST) / 2
	for i: int in WorldGrammar.pick(rng, 2, 4, hard):
		var step := rng.randi_range(1, 2) if up else -rng.randi_range(1, 3)
		if clampi(at - step, HIGHEST, LOWEST) != at - step:
			step = 0
		at -= step
		tops.append(ground - at)
		gaps.append(2 + int(step <= 0 and rng.randf() < hard))
	return {"tops": tops, "gaps": gaps, "ring": rng.randf() < 0.6,
		"wind": hard > 0.35 and rng.randf() < 0.6}


func lay(s: LevelScribe, id: String, with: Dictionary) -> void:
	match id:
		"ravine":
			s.x += int(with["gap"])
			s.ground -= int(with["rise"])
			s.floor_on(2)
		"bridge":
			_lay_bridge(s, with)
		"guards":
			_lay_guards(s, with)
		"pine":
			_lay_pine(s, with)
		"pillars":
			_lay_pillars(s, with)
		"monk":
			s.put(Vector2i(s.x + int(with["wide"]) / 2, s.ground - 1), "monk")
			s.floor_on(int(with["wide"]))


func promises(level: AsciiLevel) -> String:
	return calm_enough(level)


func _lay_bridge(s: LevelScribe, with: Dictionary) -> void:
	var planks := int(with["threes"]) * 3
	for i: int in planks:
		s.put(Vector2i(s.x + i, s.ground), "crumbling /%d" % (i / 3 % 2))
		if String(NEEDLES[planks])[i] == LevelScribe.SOLID:
			s.fill(Rect2i(s.x + i, s.ground + NEEDLE_DOWN, 1, s.rows), LevelScribe.SOLID)
	if bool(with["ring"]):
		s.put(Vector2i(s.x + planks / 2, s.ground - 3), LevelScribe.RELIC)
	if with.has("wind"):
		_blow(s, s.x - 1, planks + 2, String(with["wind"]))
	s.x += planks
	s.floor_on(2)


func _blow(s: LevelScribe, from: int, wide: int, way: String, still: float = STILL) -> void:
	for column: int in wide:
		s.put(Vector2i(from + column, s.ground - 9), "gust way=%s still=%.1f /%d"
			% [way, still, from])


## How long it has to be still for somebody to get over so many columns.
static func calm_for(wide: int) -> float:
	return maxf(3.0, snappedf(wide * LevelScribe.TILE / Tuning.RUN_SPEED * CALM_TO_SPARE
		- Gust.TELL_TIME + 0.1, 0.1))


func _lay_guards(s: LevelScribe, with: Dictionary) -> void:
	var many := int(with["many"])
	var apart := int(with["apart"])
	for i: int in many:
		s.put(Vector2i(s.x + 3 + i * apart, s.ground - 1), LevelScribe.GUARD)
	s.floor_on(6 + (many - 1) * apart)


## A tree over the way, and its branches. The ground is wide enough for one to grow.
func _lay_pine(s: LevelScribe, with: Dictionary) -> void:
	var top := Vector2i(s.x + 8, s.ground - 4)
	s.fill(Rect2i(s.x + 2, s.ground - 2, 4, 1), LevelScribe.PLATFORM)
	s.fill(Rect2i(s.x + 7, top.y, 3, 1), LevelScribe.PLATFORM)
	if bool(with["third"]):
		top = Vector2i(s.x + 4, s.ground - 6)
		s.fill(Rect2i(s.x + 3, top.y, 3, 1), LevelScribe.PLATFORM)
	if bool(with["ring"]):
		s.put(top + Vector2i.UP, LevelScribe.RELIC)
	if bool(with["guard"]):
		s.put(Vector2i(s.x + 9, s.ground - 1), LevelScribe.GUARD)
	s.floor_on(12)


func _lay_pillars(s: LevelScribe, with: Dictionary) -> void:
	var from := s.x
	var level_with := s.ground
	var tops: Array = with["tops"]
	for i: int in tops.size():
		s.x += int(with["gaps"][i])
		s.ground = level_with - int(tops[i])
		if bool(with["ring"]) and i == tops.size() / 2:
			s.put(Vector2i(s.x + 1, s.ground - 3), LevelScribe.RELIC)
		s.floor_on(3)
	s.x += int(with["gaps"][-1])
	if bool(with["wind"]):
		var over := s.ground
		s.ground = mini(level_with, over)
		# From behind: it carries, and whoever does not wait is carried too far.
		_blow(s, from, s.x - from, "right", calm_for(s.x - from))
		s.ground = over
	s.floor_on(2)
