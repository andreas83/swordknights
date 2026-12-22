class_name PlayerAge
extends RefCounted
## The year the player was born, asked once, and what it lets them see.
##
## A question and not a proof: nothing here can check the answer, and a store's
## own age rating is what keeps the game from a child's account. What this does
## is make sure nobody who says they are young is offered BRUTAL, on the first
## start or later under SETTINGS. It caps Gore (Gore.allow()) and nothing else;
## the fights are the same fights.
##
## Only the year is asked, so for part of each year it leaves two ages
## possible. The lower one counts.
##
## user://age.cfg, read at boot like the blood it caps and for the same reason
## (scripts/core/gore.gd). The year is kept rather than the verdict, so that a
## player grows up. It never leaves the device. There is no second try in the
## game -- a gate that asks again until it likes the answer is not one -- so
## the page that asks makes a careless answer hard (scripts/ui/age_note.gd).

const PATH := "user://age.cfg"
const SECTION := "age"
const EARLIEST := 1900
const BRUTAL_FROM := 18
const STANDARD_FROM := 16

## Whether the player has still to be asked. False until a boot finds no
## answer, so a menu built by a test or a tool is the menu, not the question.
static var _unasked := false
static var _path := ""


static func is_unasked() -> bool:
	return _unasked


static func this_year() -> int:
	return int(Time.get_date_dict_from_system()["year"])


## The most blood somebody born in `born` may be shown in `year`.
static func most_gore(born: int, year: int) -> Gore.Amount:
	var surely := year - born - 1
	if surely >= BRUTAL_FROM:
		return Gore.Amount.BRUTAL
	return Gore.Amount.STANDARD if surely >= STANDARD_FROM else Gore.Amount.OFF


## Keeps the answer and caps the blood by it.
static func answer(born: int) -> Error:
	_unasked = false
	Gore.allow(most_gore(born, this_year()))
	var file := ConfigFile.new()
	file.set_value(SECTION, "born", born)
	return file.save(_path if _path != "" else UserData.at(PATH))


## Reads the answer from `at` -- by default PATH, through UserData -- and caps
## the blood by it. Without a usable one the question is open, and until it is
## answered there is no blood at all. False then.
static func load_saved(at: String = "") -> bool:
	_path = at if at != "" else UserData.at(PATH)
	_unasked = true
	Gore.allow(Gore.Amount.OFF)
	var file := ConfigFile.new()
	if file.load(_path) != OK:
		return false
	var born: Variant = file.get_value(SECTION, "born", 0)
	if not born is int or born < EARLIEST or born > this_year():
		return false
	_unasked = false
	Gore.allow(most_gore(born, this_year()))
	return true


## Test seam: nothing to ask, nothing capped.
static func reset() -> void:
	_unasked = false
	_path = ""
	Gore.allow(Gore.Amount.BRUTAL)
