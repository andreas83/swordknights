class_name EndlessRecord
extends RefCounted
## How deep the player has got in Endless: the most ruins escaped in one
## descent, and the first seed of the descent that did it.
##
## The mode had a curve and nothing to measure a run against: every descent
## ended with the app and left no trace. It is written the moment a door is
## reached, as a chapter's clear is, so quitting from the complete screen keeps
## it. The seed is kept beside the depth because a seed is what Endless is
## reported and replayed by.
##
## Read forgivingly, like every save here: a missing file, one that does not
## parse or a value of the wrong type is no record, never an error.

const PATH := "user://endless.cfg"
const SECTION := "endless"

var path := UserData.at(PATH)
## Ruins escaped in the best descent; 0 for none.
var best := 0
var best_seed := 0


static func open(at: String = "") -> EndlessRecord:
	var record := EndlessRecord.new()
	if at != "":
		record.path = at
	var file := ConfigFile.new()
	if file.load(record.path) != OK:
		return record
	var depth: Variant = file.get_value(SECTION, "best", 0)
	var from: Variant = file.get_value(SECTION, "seed", 0)
	if typeof(depth) == TYPE_INT:
		record.best = maxi(0, int(depth))
	if typeof(from) == TYPE_INT:
		record.best_seed = int(from)
	return record


## `depth` ruins escaped in the descent that began at `first_seed`. Saves it and
## answers true when it is the deepest yet.
func escaped(depth: int, first_seed: int) -> bool:
	if depth <= best:
		return false
	best = depth
	best_seed = first_seed
	var file := ConfigFile.new()
	file.set_value(SECTION, "best", best)
	file.set_value(SECTION, "seed", best_seed)
	var err := file.save(path)
	if err != OK:
		push_warning("endless: could not save %s: %s" % [path, error_string(err)])
	return true
