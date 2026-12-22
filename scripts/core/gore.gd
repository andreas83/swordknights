class_name Gore
extends RefCounted
## How much blood the player asked for: OFF, STANDARD or BRUTAL.
##
## BRUTAL is the default. The game is for adults and its fights are meant to
## look like it, so a new player gets all of it from the first kill -- having
## been told so once, on the first start, by a page that offers the other two
## (scripts/ui/gore_note.gd). STANDARD is a kill's blood as it was before there
## was a choice. OFF draws none: a kill is still heard, and still falls down.
##
## ## Only a picture
##
## Asked by whatever draws a wound (scripts/duel/gore.gd,
## scripts/world/bloodshed.gd) and by nothing that decides one. Two players
## online may have chosen differently and are still in the same fight.
##
## ## The most there may be
##
## A player who is not old enough for a level is not offered it (PlayerAge):
## allow() caps what is in use and what next() steps through, whatever is saved.
##
## ## The file
##
## user://gore.cfg, the level as a word, read at boot like the assists and for
## the same reason (scripts/core/assist.gd): whatever never boots the game has
## the default, whatever a developer last chose in it. A missing or unreadable
## answer means the question has not been answered, so it is asked again:
## better one page too many than somebody shown what they had said no to.

enum Amount { OFF, STANDARD, BRUTAL }

const PATH := "user://gore.cfg"
const SECTION := "gore"
const DEFAULT := Amount.BRUTAL

static var _level := DEFAULT
## The most this player may be shown (allow()).
static var _most := Amount.BRUTAL
## Whether the player has still to be asked. False until a boot finds no
## answer, so a menu built by a test or a tool is the menu, not the question.
static var _unasked := false
static var _path := ""


static func level() -> Amount:
	return mini(_level, _most) as Amount


## Caps the level at `amount`. Not saved: it follows from the player's age, which
## is.
static func allow(amount: Amount) -> void:
	_most = amount


static func most() -> Amount:
	return _most


static func is_off() -> bool:
	return level() == Amount.OFF


static func is_brutal() -> bool:
	return level() == Amount.BRUTAL


static func is_unasked() -> bool:
	return _unasked


## A level as the settings page and the save write it.
static func word(of: Amount) -> String:
	return String(Amount.keys()[of])


## The level `by` steps from the one in use, round the ends of what is allowed.
static func next(by: int) -> Amount:
	return wrapi(level() + by, 0, _most + 1) as Amount


## Uses `chosen` and saves it at once, which also answers the question.
static func choose(chosen: Amount) -> Error:
	chosen = mini(chosen, _most) as Amount
	use(chosen)
	_unasked = false
	var file := ConfigFile.new()
	file.set_value(SECTION, "level", word(chosen))
	return file.save(_path if _path != "" else UserData.at(PATH))


## Uses `chosen` without saving it: for a test, or a tool that draws one level.
static func use(chosen: Amount) -> void:
	_level = chosen


## Reads the saved level from `at` -- by default PATH, through UserData -- and
## saves there from now on. False when there was no answer to read, which
## leaves the default in use and the question open.
static func load_saved(at: String = "") -> bool:
	_path = at if at != "" else UserData.at(PATH)
	_level = DEFAULT
	_unasked = true
	var file := ConfigFile.new()
	if file.load(_path) != OK:
		return false
	var saved := Amount.keys().find(str(file.get_value(SECTION, "level", "")))
	if saved < 0:
		return false
	_level = saved as Amount
	_unasked = false
	return true


## Test seam: the default, nothing to ask, saving to the default path again.
static func reset() -> void:
	_level = DEFAULT
	_most = Amount.BRUTAL
	_unasked = false
	_path = ""
