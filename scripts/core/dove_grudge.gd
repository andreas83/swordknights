class_name DoveGrudge
extends RefCounted
## What the doves hold against the prince, kept in user://doves.cfg.
##
## One number. It goes up when he puts a flock up (once a flock and an attempt:
## being clumsy is not being cruel) and up a good deal more when he kills one,
## and nothing makes it fade. A relic left where they are takes all of it away
## (DoveQuarrel). What they do about it is told by stage(), read when a level
## begins, so nothing turns on him in the middle of one.
##
## Read forgivingly, like every save here: a missing or broken file is no
## grudge.

const PATH := "user://doves.cfg"
const SECTION := "doves"
const STARTLED := 1
const KILLED := 5
## The points at which the stages begin. The Aqueduct has three flocks, so
## somebody who runs everywhere gets the first in his second visit.
const STAGES: Array[int] = [6, 14, 24]
const NOTHING := 0
const DROPPINGS := 1
const THEFT := 2
const FUNERAL := 3
## Enough is enough: what one relic can still make good.
const MOST := 99


static func points() -> int:
	var file := ConfigFile.new()
	if file.load(UserData.at(PATH)) != OK:
		return 0
	var value: Variant = file.get_value(SECTION, "points", 0)
	return clampi(int(value), 0, MOST) if typeof(value) == TYPE_INT else 0


static func stage() -> int:
	var held := points()
	return STAGES.filter(func(from: int) -> bool: return held >= from).size()


static func add(more: int) -> void:
	_save(points() + more)


static func forgive() -> void:
	_save(0)


static func _save(value: int) -> void:
	var file := ConfigFile.new()
	file.set_value(SECTION, "points", clampi(value, 0, MOST))
	var err := file.save(UserData.at(PATH))
	if err != OK:
		push_warning("doves: could not save: %s" % error_string(err))
