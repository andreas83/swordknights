class_name WorldGenerator
extends RefCounted
## Endless levels for a world of the campaign, each proved before anybody plays it.
##
## What LevelGenerator is to the ruins. It shares the ruins' streams (sub_seed()), their
## rule that a level is a function of its numbers and nothing else, and their proof
## (LevelReachability); it shares none of their beats. A world is played page by page, one
## to a level: PLACES says which there are, page_for() which comes when, and a WorldGrammar
## writes it.
##
## The beats have been proved one at a time by the time a level is written (WorldGrammar);
## here the whole of it is parsed as the game will and walked from the spawn to the way
## out, once more, and a level that fails is thrown away.

const PLACES := {
	&"china": ["cliffs", "river", "bamboo"],
	&"comic": ["strip", "cutout", "plates"],
}
const MAX_ATTEMPTS := 12
## Columns of the first level, and how many more there are of the hardest.
const LENGTH := 128
const LONGER := 40
## Where the difficulty starts. Less than the ruins': the first level teaches its page.
const START := 0.2


static func has(place: StringName) -> bool:
	return PLACES.has(place)


static func grammar(page: String) -> WorldGrammar:
	match page:
		"cliffs":
			return ChinaBeats.new()
		"river":
			return RiverBeats.new()
		"bamboo":
			return BambooBeats.new()
		"strip":
			return StripBeats.new()
		"cutout":
			return CutoutBeats.new()
		"plates":
			return PlatesBeats.new()
	return null


## The page of level `depth` in a run that began with `first`. The first three come in the
## world's own order; after that every three levels have each page once, shuffled by the
## run's seed, and never the same one twice in a row.
static func page_for(place: StringName, first: int, depth: int) -> String:
	var pages: Array = PLACES[place]
	var order := pages.duplicate()
	for bag: int in range(1, (depth - 1) / pages.size() + 1):
		var before: String = order[-1]
		var rng := RandomNumberGenerator.new()
		rng.seed = LevelGenerator.sub_seed(first, 7000 + bag)
		order = pages.duplicate()
		for i: int in range(order.size() - 1, 0, -1):
			var other := rng.randi_range(0, i)
			var kept: String = order[i]
			order[i] = order[other]
			order[other] = kept
		if order[0] == before:
			order.append(order.pop_front())
	return order[(depth - 1) % pages.size()]


## `{ok, text, level, attempts, report, page, beats, reason}`: a proved level of `page`, number
## `depth` in its run. `ok` is false only when nothing could be proved in MAX_ATTEMPTS.
static func build(page: String, seed_value: int, difficulty: float, depth: int = 1) -> Dictionary:
	var hard := clampf(difficulty, 0.0, 1.0)
	var reason := "no such page: %s" % page
	for attempt: int in MAX_ATTEMPTS:
		var beats := grammar(page)
		if beats == null:
			break
		var rng := RandomNumberGenerator.new()
		rng.seed = LevelGenerator.sub_seed(seed_value, attempt)
		var titles := beats.titles()
		var title := titles[rng.randi_range(0, titles.size() - 1)]
		var text := beats.compose(rng, LENGTH + roundi(LONGER * hard), hard, depth).text(title,
			PackedStringArray(["Generated: %s, seed %d, difficulty %.2f, attempt %d."
				% [page, seed_value, hard, attempt]]))
		var level := AsciiLevel.new()
		level.parse(text)
		var report := LevelReachability.verify(level)
		if level.problems.is_empty() and bool(report["ok"]):
			return {"ok": true, "text": text, "level": level, "attempts": attempt + 1,
				"report": report, "page": page, "beats": Array(beats.written), "reason": ""}
		reason = String(report["reason"]) if level.problems.is_empty() else level.problems[0]
	return {"ok": false, "text": "", "level": null, "attempts": MAX_ATTEMPTS, "report": {},
		"page": page, "reason": reason}
