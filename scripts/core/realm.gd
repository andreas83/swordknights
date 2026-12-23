class_name Realm
extends RefCounted
## What pulls a body down here: everything about a fall that a place may change.
##
## Tuning is the traversal grammar and holds in every world but the two that float
## (docs/journey.md, "Rules for all of it"). Those say so in the level itself, one line,
##
##     ;! realm moon
##
## and this is what it means: another gravity, another jump, another top speed down, and
## whether a long fall kills. Nothing else: how fast he runs, how far a sword reaches and
## how long a warning lasts are the same everywhere, or a player would have to learn his
## own hands again.
##
## **There is still one derivation.** Tuning's functions -- the hop, the grab, the widest
## gap -- read their four numbers from here, so the same arithmetic answers for both places.
## **The proof does not ask what is on:** it takes the realm of the level it was handed
## (LevelReachability.Solver), so a level is proved the same from a menu, a tool or a test.
##
## Game enters the level's realm before anything is built and leaves it when it goes. A
## test that ends in a foreign one fails (tests/death_watch.gd).

const EARTH := &"earth"
const MOON := &"moon"
const ALL := {
	EARTH: {"gravity": Tuning.GRAVITY, "jump": Tuning.JUMP_SPEED,
		"fall": Tuning.MAX_FALL_SPEED, "kills": true},
	# A sixth would be true and unplayable: three seconds in the air for one jump. A third
	# is a hop of three tiles and a jump of eight, and still a decision.
	MOON: {"gravity": 300.0, "jump": 190.0, "fall": 190.0, "kills": false},
}

static var current := EARTH
static var gravity: float = Tuning.GRAVITY
static var jump_speed: float = Tuning.JUMP_SPEED
static var max_fall: float = Tuning.MAX_FALL_SPEED
## Whether a fall from high enough is a death (Tuning.is_fatal_fall()).
static var falls_kill := true


static func enter(id: StringName) -> void:
	if not ALL.has(id):
		push_error("no such realm: %s" % id)
		return
	var row: Dictionary = ALL[id]
	current = id
	gravity = row["gravity"]
	jump_speed = row["jump"]
	max_fall = row["fall"]
	falls_kill = row["kills"]


static func leave() -> void:
	enter(EARTH)


## The realm a level says it is in.
static func of(level: AsciiLevel) -> StringName:
	var args: PackedStringArray = level.directive("realm").get("args", PackedStringArray())
	if args.is_empty():
		return EARTH
	var id := StringName(args[0])
	if not ALL.has(id):
		push_error("%s: no such realm: %s" % [level.name, id])
		return EARTH
	return id


## The pull here against the Earth's, for what is thrown and only drawn.
static func share() -> float:
	return gravity / Tuning.GRAVITY
