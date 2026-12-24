class_name WorldGrammar
extends RefCounted
## The beats one page of a world is generated from: the river's, the bamboo's, the strip's.
##
## The ruins' vocabulary (LevelGrammar) is a heightfield with pits in it, and laid under
## another world's ink it was still the ruins. So a world brings its own beats, taken from
## its hand-made levels, and each page of it (`;! sheet`, `;! page`) its own again: what
## makes a level the river's is that there is water in it and a raft.
##
## ## A beat
##
## roll() makes every random choice of a beat and answers with its numbers; lay() writes
## those numbers down and is given no die. So a beat's numbers are its shape, and a shape is
## proved once: alone() is that beat between two pieces of plain ground, and audit() proves
## there that it leads across, that no state anybody can get into in it is a dead end, that
## crumbling floor strands nobody whoever brings it down (CrumbleAudit), and whatever else
## the page has to promise (promises()). A shape that fails is never laid.
##
## Proving them one at a time is enough for the same reason it is for the ruins' decks
## (LevelGenerator._audit_decks()): a beat changes no cell but its own, and between any two
## there is plain ground (rest()). How high that lies is not part of a shape: there is
## nothing over a beat and nothing under it that a jump could tell the difference by. It is
## also why a torch on that ground needs no proof at the door: from there on, whatever wires
## are on, every beat still leads across. So the level says so itself (`;! torches`), which
## on a phone is the longer half of the wait. The whole level is proved once more before it
## is played (WorldGenerator).

## Plain ground at both ends, wide enough for the prince and for the way out.
const HEAD := 7
const TAIL := 8
## Columns between two torches, at least.
const TORCH_EVERY := 30
const RINGS := 3
## Times a beat is rolled again before the next one is asked for.
const ROLLS := 6
## How much more time there has to be between two blows than it takes to cross.
const CALM_TO_SPARE := 1.5

## Shapes proved already: what audit() said.
static var _proved: Dictionary = {}

var rings := 0
## Every beat there is on the page, in order; how often each; and the last few asked for.
var written := PackedStringArray()
var laid: Dictionary = {}
var recent := PackedStringArray()
var _torch_at := 0


## --- for a page to answer ---------------------------------------------------

## The page's name, as its design knows it.
func page() -> String:
	return ""


## The line that names the page to its design. `no` is what tells a generated level from one
## made by hand: its number is printed where a page has one, and nobody waits at its end to
## tell a story (ChinaDesign, ComicDesign).
func heading(_number: int) -> String:
	return ""


## What heading() said, read back from the level: 0 for one made by hand.
static func number_of(level: AsciiLevel) -> int:
	for called: String in ["sheet", "page"]:
		var said := level.directive(called)
		if not said.is_empty():
			return int((said["params"] as Dictionary).get("no", "0"))
	return 0


## What it can be called.
func titles() -> PackedStringArray:
	return PackedStringArray(["Untitled"])


## `{id, from, likes, most, hard}`: the difficulty it comes in at, how often it is chosen,
## at most how many in a level, and how much oftener it is chosen the harder it gets.
func beats() -> Array[Dictionary]:
	return []


## The beat a level of this page is about: there is always one.
func about() -> String:
	return ""


## An empty page with its ground at `ground`, or where it starts when that is not said.
func blank(ground: int = -1) -> LevelScribe:
	return LevelScribe.new(24, ground if ground >= 0 else 14)


## The numbers of a beat, or nothing when it does not fit where the ground is.
func roll(_id: String, _rng: RandomNumberGenerator, _hard: float, _ground: int) -> Dictionary:
	return {}


func lay(_s: LevelScribe, _id: String, _with: Dictionary) -> void:
	pass


## The numbers of every shape of beat `id` that has floor in it that falls. To play every
## order in which it can fall takes seconds on a phone and says the same each time, so it
## is not done there: these are few, and tests/unit/test_world_generator.gd does it for each.
## A beat that has such floor and is not in here is played through where it is rolled.
func falling(_id: String) -> Array[Dictionary]:
	return []


## What is round all of a finished page, for one that has a frame.
func enclose(_s: LevelScribe) -> void:
	pass


## What this page promises besides: the first promise `level` breaks, or "".
func promises(_level: AsciiLevel) -> String:
	return ""


## What lies between two beats.
func between(s: LevelScribe, rng: RandomNumberGenerator, _hard: float) -> void:
	rest(s, rng.randi_range(4, 6))


## A whole page about `length` columns long. `number` is how far down it is.
func compose(rng: RandomNumberGenerator, length: int, hard: float, number: int) -> LevelScribe:
	var s := blank()
	s.said.append(heading(number))
	start(s)
	while s.x + TAIL < length:
		var along := float(s.x) / float(length)
		add_beat(s, rng, hard * (0.55 + 0.45 * along), along > 0.4)
		between(s, rng, hard)
	finish(s)
	enclose(s)
	return s


## --- composing ---------------------------------------------------------------

func start(s: LevelScribe) -> void:
	s.put(Vector2i(s.x + 2, s.ground - 1), LevelScribe.SPAWN)
	s.floor_on(HEAD)


func finish(s: LevelScribe) -> void:
	s.floor_on(TAIL)
	s.put(Vector2i(s.x - 4, s.ground - 1), LevelScribe.EXIT)


## Plain ground, with a torch on it when the last one is far enough behind.
func rest(s: LevelScribe, wide: int) -> void:
	if s.x - _torch_at >= TORCH_EVERY and wide >= 4:
		light(s, s.x + 1)
	s.floor_on(wide)


func light(s: LevelScribe, column: int) -> void:
	var at := Vector2i(column, s.ground - 1)
	s.put(at, LevelScribe.TORCH)
	s.torches.append(at)
	_torch_at = column


## One more beat, proved. `due` when what the page is about has to come soon. Answers with
## its id, or "" when nothing fitted.
func add_beat(s: LevelScribe, rng: RandomNumberGenerator, hard: float, due: bool,
		room: int = 1 << 20) -> String:
	for _try: int in ROLLS:
		var id := about() if due and not laid.has(about()) else choose(rng, hard)
		var with := roll(id, rng, hard, s.ground)
		if with.is_empty() or int(with.get("wide", 0)) > room:
			recent.append(id)
			continue
		if not suits(s, id, with) or not bool(audit(id, with)["ok"]):
			continue
		lay(s, id, with)
		written.append(id)
		laid[id] = int(laid.get(id, 0)) + 1
		if bool(with.get("ring", false)):
			rings += 1
		recent.append(id)
		while recent.size() > 4:
			recent.remove_at(0)
		return id
	return ""


## Whether the beat of these numbers can stand where `s` has got to: what its own proof,
## which has it alone on a page, cannot know.
func suits(_s: LevelScribe, _id: String, _with: Dictionary) -> bool:
	return true


## By weight, among those that have come in by `hard`.
func choose(rng: RandomNumberGenerator, hard: float) -> String:
	var ids := PackedStringArray()
	var weights: Array[float] = []
	var whole := 0.0
	for beat: Dictionary in beats():
		var id := String(beat["id"])
		if float(beat["from"]) > hard + 0.02 or int(laid.get(id, 0)) >= int(beat.get("most", 99)):
			continue
		var weight := float(beat["likes"]) + float(beat.get("hard", 0.0)) * hard
		weight *= pow(0.25, recent.count(id))
		ids.append(id)
		weights.append(weight)
		whole += weight
	var pick := rng.randf() * whole
	for i: int in ids.size():
		pick -= weights[i]
		if pick <= 0.0:
			return ids[i]
	return ids[-1]


## Whether this beat has a ring to go out of one's way for.
func wants_ring(rng: RandomNumberGenerator, chance: float = 0.6) -> bool:
	return rng.randf() < chance and rings < RINGS


## Between `lo` and `hi`, nearer to `hi` the harder it is.
static func pick(rng: RandomNumberGenerator, lo: int, hi: int, hard: float) -> int:
	return LevelGrammar._pick(rng, lo, hi, hard)


## --- the proof of one beat -------------------------------------------------------

## The beat between two pieces of plain ground, the prince at one end and the way out at
## the other.
func alone(id: String, with: Dictionary) -> AsciiLevel:
	var s := blank()
	start(s)
	lay(s, id, with)
	finish(s)
	enclose(s)
	return read(s)


static func read(s: LevelScribe) -> AsciiLevel:
	var level := AsciiLevel.new()
	level.parse(s.text("Alone", PackedStringArray()))
	return level


## `{ok, reason}` for the beat of these numbers. Asked again, it is remembered.
func audit(id: String, with: Dictionary) -> Dictionary:
	var shape := [page(), id, with]
	if not _proved.has(shape):
		var level := alone(id, with)
		var why := _fault(level)
		if why == "" and falling(id).is_empty():
			why = falls_under_him(level)
		_proved[shape] = {"ok": why == "", "reason": "%s %s %s: %s" % [page(), id, with, why]}
	return _proved[shape]


func _fault(level: AsciiLevel) -> String:
	if not level.problems.is_empty():
		return level.problems[0]
	var played := LevelReachability.survey(level)
	if not bool(played["ok"]):
		return String(played["reason"])
	if not (played["stranded"] as Dictionary).is_empty():
		return "a dead end at %s" % (played["stranded"] as Dictionary).keys()[0]
	for mark: Dictionary in level.entities:
		if String(mark["kind"]) == "relic" and not _is_in_reach(played["reached"], mark["cell"]):
			return "nobody gets the ring at %s" % mark["cell"]
	return promises(level)


## What goes wrong when floor falls, in whatever order it does, or "".
static func falls_under_him(level: AsciiLevel) -> String:
	var fallen := CrumbleAudit.audit(_as_stone(level))
	return "" if bool(fallen["ok"]) else String(fallen["reason"])


## Standing in it, under it, or a hop below.
static func _is_in_reach(stood: Dictionary, ring: Vector2i) -> bool:
	for down: int in Tuning.hop_tiles() + 1:
		if stood.has(ring + Vector2i(0, down)):
			return true
	return false


## A floor that falls under another name (SnippedStrip) owes what crumbling stone owes.
static func _as_stone(level: AsciiLevel) -> AsciiLevel:
	var out := level.copy()
	for mark: Dictionary in out.entities:
		if String(mark["kind"]) == "snipped":
			mark["kind"] = CrumbleAudit.KIND
	return out


## --- promises more than one page makes -----------------------------------------------

## The wind may be left out of the proof only if whoever waits crosses in still air. On a
## raft, which is slower than any calm is long, he holds on instead: a crouched man is not
## moved (Gust).
static func calm_enough(level: AsciiLevel) -> String:
	for mark: Dictionary in level.entities:
		if String(mark["kind"]) == "raft":
			return ""
	for mark: Dictionary in level.entities:
		if String(mark["kind"]) != "gust":
			continue
		var cells := Mechanism.mark_cells(mark)
		var still := float((mark["params"] as Dictionary).get("still", Gust.STILL_TIME))
		var needs := cells.size() * LevelScribe.TILE / Tuning.RUN_SPEED * CALM_TO_SPARE
		if needs > still + Gust.TELL_TIME:
			return "%.1f s to cross and %.1f s of still air" % [needs, still + Gust.TELL_TIME]
	return ""


## What takes one along is a floor along the whole of its way to the proof, which is true
## for whoever waits and rides. It has to be got onto where it lies and off where it goes:
## asked here with the thing standing at the one end and then at the other.
static func carries(level: AsciiLevel, mark: Dictionary, home: Array[Vector2i],
		end: Array[Vector2i]) -> String:
	var here := _standing(level, mark, home)
	var on: Array[Vector2i] = []
	for cell: Vector2i in home:
		on.append(cell + Vector2i.UP)
	if not bool(LevelReachability.reaches(here, on)["ok"]):
		return "nobody gets onto the %s at %s" % [mark["kind"], mark["cell"]]
	if bool(LevelReachability.verify(here)["ok"]):
		return "nobody needs the %s at %s" % [mark["kind"], mark["cell"]]
	var there := _standing(level, mark, end)
	for cell: Vector2i in end:
		if bool(LevelReachability.verify_from(there, cell + Vector2i.UP)["ok"]):
			return ""
	return "nobody gets off the %s at %s" % [mark["kind"], end]


static func _standing(level: AsciiLevel, mark: Dictionary, at: Array[Vector2i]) -> AsciiLevel:
	var out := level.copy()
	out.entities = out.entities.filter(func(other: Dictionary) -> bool:
		return other["cell"] != mark["cell"] or other["kind"] != mark["kind"])
	for cell: Vector2i in at:
		out.set_kind(cell.x, cell.y, Tiles.Kind.PLATFORM)
	return out
