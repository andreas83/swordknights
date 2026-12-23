class_name Obituaries
extends RefCounted
## Every way the player has died, counted, kept in user://obituaries.cfg and read
## out on the back of the cabinet (CabinetPage).
##
## A death has one cause: the ground he hit, the kind of tile he stood in, or
## the kind of foe whose blow took the last heart (GameReferee.culprit). A kind
## with no line of its own is OTHER, so that a new foe is counted from its
## first day; tests/unit/test_cabinet.gd then asks for the line.
##
## Duels count when they were against the computer. Against a person the
## score is on the screen, and online a death can still be taken back.

const PATH := "user://obituaries.cfg"
const SECTION := "deaths"
const OTHER := "other"
## The duel's computer.
const CPU := "cpu"

## In the order they are read out. `says` is by how often: once, more than once,
## ten times. Short: each has to fit a 4:3 tablet in the smallest cut.
const CAUSES: Dictionary = {
	"spikes": {"name": "SPIKES", "says": ["SPIKES.", "SPIKES. AGAIN.", "HE KNEW ABOUT THE SPIKES."]},
	"fall": {"name": "THE GROUND", "says": ["IT WAS CLOSER THAN IT LOOKED.",
		"THE GROUND HAS NOT MOVED.", "HE AND THE GROUND ARE CLOSE."]},
	"void": {"name": "THE EDGE", "says": ["LAST SEEN GOING DOWN.", "STILL GOING DOWN.",
		"THERE IS A QUEUE DOWN THERE."]},
	"water": {"name": "WATER", "says": ["COULD NOT SWIM.", "STILL CANNOT SWIM.",
		"HAS NOT ASKED FOR LESSONS."]},
	"patrol": {"name": "SENTINELS", "says": ["THE GUARD WAS DOING HIS JOB.",
		"THE GUARD GOT A RAISE.", "THE GUARD IS NOW A CAPTAIN."]},
	"bastion": {"name": "BASTIONS", "says": ["ARGUED WITH A DOOR.", "THE DOOR WON AGAIN.",
		"GO ROUND IT. ROUND."]},
	"caracal": {"name": "CATS", "says": ["IT ONLY WANTED TO PLAY.", "NOT A HOUSE CAT.",
		"THE CAT HAS A FAVOURITE."]},
	"owl": {"name": "OWLS", "says": ["LOOKED LEFT. LOOKED RIGHT.", "UP. LOOK UP.",
		"HE HAS NEVER ONCE LOOKED UP."]},
	"glassbearer": {"name": "GLASSBEARERS", "says": ["TOO MUCH SUN.", "TOO MUCH SUN, TWICE.",
		"SHOULD WEAR A HAT."]},
	"shot": {"name": "SUNLIGHT", "says": ["DIED OF GOOD WEATHER.", "ANOTHER LOVELY DAY.",
		"BURNS EASILY."]},
	"scythe": {"name": "PENDULUMS", "says": ["IT WAS VERY REGULAR.", "IT CAME BACK. THEY DO.",
		"TICK. TOCK. HIM."]},
	"goose": {"name": "THE GOOSE", "says": ["A GOOSE.", "THE SAME GOOSE.",
		"WE DO NOT TALK ABOUT IT."]},
	"inker": {"name": "THE INKER", "says": ["WAS CROSSED OUT.", "CROSSED OUT AGAIN.",
		"THE PEN IS RUNNING DRY."]},
	"monk": {"name": "MONKS", "says": ["THE MONK DID NOTHING.", "THE MONK DID NOTHING AGAIN.",
		"HE IS ONLY STANDING THERE."]},
	"astronaut": {"name": "ASTRONAUTS", "says": ["SOMEBODY WAS GLAD TO SEE HIM.",
		"VERY GLAD TO SEE HIM.", "HE COULD HAVE WAVED FIRST."]},
	"eclipse": {"name": "THE KING", "says": ["DIED WELL. STILL DIED.", "THE KING WAS POLITE ABOUT IT.",
		"THEY ARE ON FIRST NAMES."]},
	CPU: {"name": "ARITHMETIC", "says": ["LOST TO A SUM.", "THE SUM CHECKS OUT.",
		"IT DOES NOT EVEN ENJOY IT."]},
	OTHER: {"name": "SOMETHING", "says": ["NOBODY SAW IT.", "NOBODY SAW IT EITHER.",
		"WE SHOULD PUT UP A LAMP."]},
}
const OFTEN := 10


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


static func epitaph(cause: String) -> String:
	var times := count(cause)
	var says: Array = CAUSES[cause]["says"]
	if times >= OFTEN:
		return says[2]
	return says[1] if times > 1 else says[0]


static func _read(file: ConfigFile, cause: String) -> int:
	var value: Variant = file.get_value(SECTION, cause, 0)
	return maxi(0, int(value)) if typeof(value) == TYPE_INT else 0
