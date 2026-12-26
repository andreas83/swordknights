class_name Campaign
extends RefCounted
## The Adventure as ordered lists of entries: its worlds, and what each world is played in.
##
## Each entry is a level file played in order: a title, the numeral and
## epigraph on its card, the hour it is set at, and where it lives. The list
## is the single place a chapter is added (docs/architecture.md, "Adding a
## chapter"): a level file and one line in `entries()`. Like ModeRegistry it
## stays a plain list, because several people add to it at once.
##
## ## What an entry is
##
## - `id` keys the saved progress (CampaignProgress). It never changes once a
##   build with the entry has shipped, so an entry can be retitled, or moved,
##   without anybody's record moving with it.
## - `file` is empty until the level is built. Such an entry is shown "still
##   being built", never played; the campaign works with only chapter I.
## - `time` is the stop of the time-of-day grade the chapter is set at. The
##   level file says it too, with `;! time`, and the level is what the grade
##   reads; this is what the chapter select shows, and a test holds the two
##   together for every entry that has a file.
## - `finale` marks an entry that is the end of the chapter before it rather
##   than a chapter of its own: no numeral of its own, and the select draws it
##   under its chapter. The Eclipse is one. Its own entry -- not a phase of
##   Chapter V's level -- because its checkpoint has to be inside the arena
##   and the boss's won phases have to outlive a death (docs/campaign.md,
##   "Decided by the owner"); a respawn is per level, and the arena is its
##   own level. Six entries, then, not five with a sub-entry: progress,
##   unlocking and CONTINUE need no second kind of thing.
##
## - `tower` is how far away the Mirror Tower stands in the chapter's sky,
##   from 1 on the far skyline toward 0 (ParallaxSky.tower). One number per
##   entry, kept in TOWER beside the list rather than in each line of it, so
##   the entries stay one line each. It only ever comes nearer: a test holds
##   it to that, chapter by chapter.
##
## After the last entry comes the ending card, ENDING, and then the chapter
## select.
##
## ## One journey of several worlds
##
## THE LONG WAY HOME (docs/journey.md) is the list the title screen opens: a world to an
## entry, The Last Light first, all of them open from the start. An entry of it may have
## two things more: `design`, the world it is drawn as (Worlds), and `year`, which the
## select says where The Last Light, which is the game's own look and no other year's,
## says the hour.
##
## A world may be as long as a journey, and then it is a list of its own: parts_of() is
## what it is played in, `journey` is the world's id while its parts are chosen and
## played, opens() leads in and outer() back out. The first part of the Comic and of China
## has the world's own id, so whoever cleared the world when it was one level has cleared
## the first part of it.
##
## The Last Light is such a world, and the only one whose parts open one after the other
## and which ends in a dawn (is_last_light()). It was a journey beside this one until the
## two became one, so its records stand in a file of their own (path_of()). They stay in
## it: nothing had to be moved, so nothing could be lost on the way.

const LAST_LIGHT := &"last_light"
const LONG_WAY := &"long_way"
const TITLE := "The Long Way Home"
const LONG_WAY_PATH := "user://long_way_home.cfg"
const NUMERALS: Array[String] = ["I", "II", "III", "IV", "V", "VI", "VII", "VIII"]

## The card after the last entry.
const ENDING := {"title": "Dawn", "epigraph": "The sun remembers"}

## How far away the Mirror Tower stands in each entry's sky, by id
## (docs/campaign.md, "Story without words": it "grows nearer each chapter
## until you are on it"): on the far skyline from the Sun Terrace, over the
## plaza's roofs at the end of the Long Arcade, across the ravine the
## Aqueduct crosses toward it -- and then 0, on it. Chapter IV is its west
## face and Chapter V is under its foot, so a tower in their skies would be a
## second one standing behind the first. The steps shrink as it nears, the
## way a landmark you walk toward grows. An id not here has no tower.
const TOWER := {
	"sun_terrace": 1.0,
	"long_arcade": 0.72,
	"aqueduct": 0.46,
	"mirror_tower": 0.0,
	"sun_well": 0.0,
	"eclipse": 0.0,
}

## Which list all of this is about: LONG_WAY for the worlds, or the id of a world of
## its levels. The title screen sets the first; a scene started by itself plays The
## Last Light.
## How often the levels of a world have been built anew, for those that have: a best time
## belongs to the levels it was run in. Raise it when a world's levels grow or shrink enough
## that an old time says nothing of the new way; what was cleared and found stays.
const EDITIONS := {&"comic": 2, &"china": 2, &"moon": 2}

static var journey := LAST_LIGHT
## Which entry CampaignGame plays: set by the chapter select before it
## changes scene, and moved on by CampaignGame as chapters chain.
static var selected := 0
## Whether CampaignGame picks `selected` up at its last torch reached
## (CampaignProgress.torch_of()) rather than starting it: set by the chapter
## select's CONTINUE, and spent by the first chapter it plays.
static var resume := false

static var _for_tests: Array[Dictionary] = []
static var _parts_for_tests: Dictionary = {}


## Every entry, in the order they are played. One line each.
static func entries() -> Array[Dictionary]:
	return entries_of(journey)


## The entries of `which` list, whichever is chosen now.
static func entries_of(which: StringName) -> Array[Dictionary]:
	if not _for_tests.is_empty():
		return _for_tests.duplicate(true)
	if which == LONG_WAY:
		return _worlds()
	var parts := parts_of(which)
	if parts.is_empty():
		# A world of one level is a list of one.
		parts.assign(_worlds().filter(func(world: Dictionary) -> bool:
			return StringName(world["id"]) == which))
	return parts


## The worlds by id, each a list to choose from.
static func worlds() -> Array[StringName]:
	if not _for_tests.is_empty():
		return [journey]
	var out: Array[StringName] = []
	for world: Dictionary in _worlds():
		out.append(StringName(world["id"]))
	return out


static func _chapters() -> Array[Dictionary]:
	return [
		_entry("sun_terrace", "I", "The Sun Terrace", "The last hour of light",
			"afternoon", "res://levels/level_01.txt"),
		_entry("long_arcade", "II", "The Long Arcade", "The gates are falling", "golden",
			"res://levels/chapter_02.txt"),
		_entry("aqueduct", "III", "The Aqueduct", "The old stone is tired", "sunset",
			"res://levels/chapter_03.txt"),
		_entry("mirror_tower", "IV", "The Mirror Tower", "Catch the last light", "dusk",
			"res://levels/chapter_04.txt"),
		_entry("sun_well", "V", "The Sun Well", "What the city kept", "night",
			"res://levels/chapter_05.txt"),
		_entry("eclipse", "", "The Eclipse", "", "night",
			"res://levels/chapter_06_eclipse.txt", true),
	]


## The worlds that can be played, in the order of the story. One still being built is in
## docs/journey.md and not here: a page of places is for going to them. The Last Light is
## introduced by its first chapter's hour and epigraph.
static func _worlds() -> Array[Dictionary]:
	return [
		_entry(String(LAST_LIGHT), "I", "The Last Light", "The last hour of light",
			"afternoon", "res://levels/level_01.txt"),
		_world("comic", "II", "The Comic", "Mind the gutters", "2006",
			"res://levels/world_comic.txt"),
		_world("china", "III", "China", "Wait for the wind", "2014",
			"res://levels/world_china.txt"),
		_world("lake", "IV", "The Lake", "The first ice", "2026",
			"res://levels/world_lake.txt"),
		_world("moon", "V", "The Moon", "The last mirror", "3000",
			"res://levels/world_moon.txt"),
	]


## What world `id` is played in, in order; empty for one that is a single level.
static func parts_of(id: StringName) -> Array[Dictionary]:
	if id == LAST_LIGHT:
		return _chapters()
	var out: Array[Dictionary] = []
	var parts: Array = _parts_for_tests.get(id, _parts().get(id, []))
	if parts.is_empty():
		return out
	var year := ""
	for world: Dictionary in _worlds():
		if StringName(world["id"]) == id:
			year = String(world["year"])
	for part: Array in parts:
		var at := out.size()
		var made := _world(String(id) if at == 0 else "%s_%d" % [id, at + 1],
			NUMERALS[at], part[0], part[1], year, part[2])
		made["design"] = id
		out.append(made)
	return out


## The worlds of more than one level but The Last Light: title, epigraph and level of each
## part.
static func _parts() -> Dictionary:
	return {
		&"comic": [
			["Mind the Gutters", "The white is a long way down", "res://levels/world_comic.txt"],
			["Cut Along the Line", "The white holds. The line does not", "res://levels/world_comic_2.txt"],
			["Keep It Down", "Read it from the street up", "res://levels/world_comic_3.txt"],
			["To Be Inked", "Nobody has finished it", "res://levels/world_comic_4.txt"],
			["Out of Register", "Right to left, on the beat", "res://levels/world_comic_5.txt"],
			["The Last Page", "He drew the way out, too", "res://levels/world_comic_6.txt"],
		],
		&"china": [
			["The Cliffs", "Wait for the wind", "res://levels/world_china.txt"],
			["The River", "It does not wait", "res://levels/world_china_2.txt"],
			["The Bamboo", "What bends will carry you", "res://levels/world_china_3.txt"],
			["The Hanging Scroll", "Follow the brush", "res://levels/world_china_4.txt"],
			["The Rain", "What is dry will hold", "res://levels/world_china_5.txt"],
			["The Snow", "One more lesson", "res://levels/world_china_6.txt"],
		],
		&"moon": [
			["The Plain", "He weighs a third", "res://levels/world_moon.txt"],
			["The Sea", "Do not stand still", "res://levels/world_moon_2.txt"],
			["The Breath", "Wait for it, and go up", "res://levels/world_moon_3.txt"],
			["The Evening", "It goes as fast as you", "res://levels/world_moon_4.txt"],
			["The Far Side", "Nobody has seen this", "res://levels/world_moon_5.txt"],
			["The Last Mirror", "What leaves comes back", "res://levels/world_moon_6.txt"],
		],
	}


## Which list entry `index` leads into instead of being played: a world of several
## parts. &"" for everything else.
static func opens(index: int) -> StringName:
	if journey != LONG_WAY:
		return &""
	var id := StringName(entry(index).get("id", ""))
	return id if not parts_of(id).is_empty() else &""


## The list the one chosen now is a world of; &"" for the worlds themselves.
static func outer() -> StringName:
	return &"" if journey == LONG_WAY else LONG_WAY


## Which edition of its levels the entry `id` is played in: its world's.
static func edition_of(id: String) -> int:
	for world: StringName in EDITIONS:
		if id == String(world) or id.begins_with("%s_" % world):
			return int(EDITIONS[world])
	return 1


static func _world(id: String, numeral: String, title: String, epigraph: String,
		year: String, file: String = "") -> Dictionary:
	var out := _entry(id, numeral, title, epigraph, "afternoon", file)
	out["year"] = year
	out["design"] = StringName(id) if file != "" else &""
	return out


## Whether it is The Last Light's chapters that are chosen and played: opened one by one,
## with the dawn after the last.
static func is_last_light() -> bool:
	return journey == LAST_LIGHT


## The list's name, which the chapter select letters its picture with.
static func title() -> String:
	return title_of(journey)


static func title_of(list: StringName) -> String:
	for world: Dictionary in _worlds():
		if StringName(world["id"]) == list:
			return String(world["title"])
	return TITLE


## Where the progress of the list chosen now is kept.
static func save_path() -> String:
	return path_of(journey)


## Where the progress of `which` list is kept: The Last Light's in its own file, all the
## others' in the journey's.
static func path_of(which: StringName) -> String:
	if which == LAST_LIGHT:
		return UserData.at(CampaignProgress.PATH)
	return UserData.at(LONG_WAY_PATH)


static func count() -> int:
	return entries().size()


## Entry `index`, or an empty dictionary past either end.
static func entry(index: int) -> Dictionary:
	var all := entries()
	if index < 0 or index >= all.size():
		return {}
	return all[index]


## Whether entry `index` has a level to play (unlocking is the progress's).
static func is_built(index: int) -> bool:
	return String(entry(index).get("file", "")) != ""


## The numeral an entry's card and row carry: its own, or for a finale the
## chapter's it ends.
static func numeral_of(index: int) -> String:
	var all := entries()
	for at: int in range(clampi(index, 0, all.size() - 1), -1, -1):
		if String(all[at]["numeral"]) != "":
			return String(all[at]["numeral"])
	return ""


## What entry `index`'s title card says (Hud.show_card()): its numeral, its
## title and its epigraph -- or, for a finale, its title alone and the mark
## of a finale where the numeral would be (docs/campaign.md, "Story without
## words"). Empty past either end.
static func card(index: int) -> Dictionary:
	var at := entry(index)
	if at.is_empty():
		return {}
	return {
		"numeral": String(at.get("numeral", "")),
		"title": String(at.get("title", "")),
		"epigraph": String(at.get("epigraph", "")),
		"finale": bool(at.get("finale", false)),
	}


## Test seam: plays `list` instead of the real campaign until reset().
static func use_for_test(list: Array[Dictionary]) -> void:
	_for_tests = list.duplicate(true)
	selected = 0
	resume = false


## Test seam: gives worlds parts, `{id: [[title, epigraph, file], ...]}`, until reset().
static func use_parts_for_test(parts: Dictionary) -> void:
	_parts_for_tests = parts


static func reset() -> void:
	_for_tests.clear()
	_parts_for_tests = {}
	journey = LAST_LIGHT
	selected = 0
	resume = false


## An entry, built by name rather than as a literal so every line of
## entries() has every field.
static func _entry(id: String, numeral: String, title: String, epigraph: String,
		time: String, file: String = "", finale: bool = false) -> Dictionary:
	return {
		"id": id, "numeral": numeral, "title": title, "epigraph": epigraph,
		"time": time, "file": file, "finale": finale, "tower": float(TOWER.get(id, 0.0)),
	}
