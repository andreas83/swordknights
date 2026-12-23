class_name Deeds
extends RefCounted
## Things found out that no list in the game mentions, persisted to
## user://deeds.cfg: Gerald's two endings, the goose, the doves,
## the strike, and the rest of what stands in the cabinet (CabinetPage).
##
## A deed is a name and done or not. It is kept apart from CampaignProgress
## because it is nobody's progress: no chapter opens for one, no count on any
## screen that is listed goes up, and starting a chapter over does not undo it.
##
## ## The file
##
## One section, one line a deed, read forgivingly like the wardrobe's: a missing
## or broken file, a value of the wrong type or a name this build does not know
## is a deed not done. Read on every question rather than held, because it is
## asked when a scene is built and not while one is played.

const PATH := "user://deeds.cfg"
const SECTION := "deeds"

## Gerald got back to his body, and Gerald went down the well (Gerald).
const GERALD_HOME := "gerald_home"
const GERALD_WELL := "gerald_well"
## On the Moon he was sent home, and on the Moon he was left (MoonGerald).
const GERALD_EARTH := "gerald_earth"
const GERALD_ORBIT := "gerald_orbit"
## The goose was beaten (Goose).
const GOOSE := "goose"
## The doves held a funeral, and the doves were given a relic (DoveQuarrel).
const DOVES_FUNERAL := "doves_funeral"
const DOVES_FORGIVEN := "doves_forgiven"
## The guards sat down (Strike).
const STRIKE := "strike"
## The cabinet was opened; blows honk; the cat had the S (TitleWord).
const CABINET := "cabinet"
const HONK := "honk"
const FRIDAY := "friday"
## Two fighters were brought tea (TeaBreak).
const TEA := "tea"
## All of them, in the order they stand on the cabinet's shelf (CabinetShelf).
const ALL: Array[String] = [
	CABINET, GERALD_HOME, GERALD_WELL, GOOSE, STRIKE,
	DOVES_FUNERAL, DOVES_FORGIVEN, HONK, FRIDAY, TEA, GERALD_EARTH, GERALD_ORBIT,
]


static func has(deed: String) -> bool:
	var file := ConfigFile.new()
	if not ALL.has(deed) or file.load(UserData.at(PATH)) != OK:
		return false
	var value: Variant = file.get_value(SECTION, deed, false)
	return typeof(value) == TYPE_BOOL and bool(value)


## Records `deed` and saves at once. True when it is news.
static func record(deed: String) -> bool:
	if not ALL.has(deed):
		push_error("no such deed: %s" % deed)
		return false
	if has(deed):
		return false
	var file := ConfigFile.new()
	file.load(UserData.at(PATH)) # what is there already stays; nothing there is fine
	file.set_value(SECTION, deed, true)
	var err := file.save(UserData.at(PATH))
	if err != OK:
		push_warning("deeds: could not save: %s" % error_string(err))
	return true
