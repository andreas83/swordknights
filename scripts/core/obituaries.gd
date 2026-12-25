class_name Obituaries
extends RefCounted
## Every way the player has died, counted, kept in user://obituaries.cfg and read
## out on the back of the cabinet (CabinetPage).
##
## A death has one cause: the ground he hit, the kind of tile he stood in, or
## the kind of foe whose blow took the last heart (GameReferee.culprit). A kind
## with no name of its own is OTHER, so that a new foe is counted from its
## first day; tests/unit/test_cabinet.gd then asks for the name.
##
## Duels count when they were against the computer. Against a person the
## score is on the screen, and online a death can still be taken back.

const PATH := "user://obituaries.cfg"
const SECTION := "deaths"
const OTHER := "other"
## The duel's computer.
const CPU := "cpu"

## What each is called on the page, in the order they stand there when their counts are
## equal. A name and a number, and no remark.
const CAUSES: Dictionary = {
	"spikes": "SPIKES",
	"fall": "A FALL",
	"void": "THE DEPTHS",
	"water": "WATER",
	"patrol": "SENTINELS",
	"bastion": "BASTIONS",
	"caracal": "CARACALS",
	"owl": "OWLS",
	"glassbearer": "GLASSBEARERS",
	"shot": "SUNLIGHT",
	"scythe": "PENDULUMS",
	"goose": "THE GOOSE",
	"inker": "THE INKER",
	"crier": "CRIERS",
	"sketch": "SKETCHES",
	"double": "DOUBLES",
	"pen_hand": "THE HAND",
	"monk": "MONKS",
	"lurker": "LURKERS",
	"blot": "BLOTS",
	"master": "THE MASTER",
	"astronaut": "ASTRONAUTS",
	"keeper": "THE KEEPER",
	"eclipse": "THE KING",
	CPU: "THE COMPUTER",
	OTHER: "OTHER CAUSES",
}


static func count(cause: String) -> int:
	var file := ConfigFile.new()
	if file.load(UserData.at(PATH)) != OK:
		return 0
	return _read(file, cause)


static func add(cause: String) -> void:
	var known := cause if CAUSES.has(cause) else OTHER
	var file := ConfigFile.new()
	file.load(UserData.at(PATH)) # nothing there is fine
	file.set_value(SECTION, known, _read(file, known) + 1)
	var err := file.save(UserData.at(PATH))
	if err != OK:
		push_warning("obituaries: could not save: %s" % error_string(err))


## The causes he has died of, the most frequent first.
static func known() -> Array[String]:
	var file := ConfigFile.new()
	var out: Array[String] = []
	if file.load(UserData.at(PATH)) != OK:
		return out
	for cause: String in CAUSES:
		if _read(file, cause) > 0:
			out.append(cause)
	var order := CAUSES.keys()
	out.sort_custom(func(a: String, b: String) -> bool:
		var more := _read(file, a) - _read(file, b)
		return more > 0 if more != 0 else order.find(a) < order.find(b))
	return out


static func _read(file: ConfigFile, cause: String) -> int:
	var value: Variant = file.get_value(SECTION, cause, 0)
	return maxi(0, int(value)) if typeof(value) == TYPE_INT else 0
