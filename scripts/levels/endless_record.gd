class_name EndlessRecord
extends RefCounted
## How deep the player has got in Endless: the most levels escaped in one
## descent, and the first seed of the descent that did it. One record for each
## place Endless is played in (EndlessPlace).
##
## The mode had a curve and nothing to measure a run against: every descent
## ended with the app and left no trace. It is written the moment a door is
## reached, as a chapter's clear is, so quitting from the complete screen keeps
## it. The seed is kept beside the depth because a seed is what Endless is
## reported and replayed by.
##
## All places share one file, a section each. The ruins' is still called what it
## was when there was nowhere else, so a record from then is read as theirs.
##
## Read forgivingly, like every save here: a missing file, one that does not
## parse or a value of the wrong type is no record, never an error.

const PATH := "user://endless.cfg"
const SECTION := "endless"

var path := UserData.at(PATH)
## Levels escaped in the best descent; 0 for none.
var best := 0
var best_seed := 0

var _section := SECTION


static func open(at: String = "", place: StringName = EndlessPlace.RUINS) -> EndlessRecord:
	var record := EndlessRecord.new()
	if at != "":
		record.path = at
	if place != EndlessPlace.RUINS:
		record._section = "%s_%s" % [SECTION, place]
	var file := ConfigFile.new()
	if file.load(record.path) != OK:
		return record
	var depth: Variant = file.get_value(record._section, "best", 0)
	var from: Variant = file.get_value(record._section, "seed", 0)
	if typeof(depth) == TYPE_INT:
		record.best = maxi(0, int(depth))
	if typeof(from) == TYPE_INT:
		record.best_seed = int(from)
	return record


## `depth` levels escaped in the descent that began at `first_seed`. Saves it and
## answers true when it is the deepest yet.
func escaped(depth: int, first_seed: int) -> bool:
	if depth <= best:
		return false
	best = depth
	best_seed = first_seed
	var file := ConfigFile.new()
	# The other places' records are in there too. One that does not parse has none.
	if file.load(path) != OK:
		file = ConfigFile.new()
	file.set_value(_section, "best", best)
	file.set_value(_section, "seed", best_seed)
	var err := file.save(path)
	if err != OK:
		push_warning("endless: could not save %s: %s" % [path, error_string(err)])
	return true
