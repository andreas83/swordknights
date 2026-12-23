class_name Strike
extends RefCounted
## Whether the palace guards are working, kept in user://strike.cfg.
##
## Finish a chapter without a guard dying in it and the guards of the next one
## have heard, and sit down (Picket). Hit one of them and they get up again.
## Finish that chapter without a death too and it is the turn of the one after.
##
## Two chapter ids. `clean` is the run being played, for as long as nobody has
## died in it: kept in the file and not in the game, because a chapter can be
## left at a torch and picked up the next day, and a guard killed yesterday is
## still dead. `out` is the chapter whose guards are sitting.
##
## Read forgivingly: a missing or broken file is a palace at work.

const PATH := "user://strike.cfg"
const SECTION := "strike"


## The guards of chapter `id` are on strike.
static func is_on(id: String) -> bool:
	return id != "" and _read("out") == id


static func is_clean(id: String) -> bool:
	return id != "" and _read("clean") == id


## A new run of chapter `id`, from its start.
static func begun(id: String) -> void:
	_write("clean", id)


## A guard died.
static func bloodied() -> void:
	_write("clean", "")


## One of them was hit: they are all back at work.
static func broken() -> void:
	_write("out", "")


## Chapter `id` was finished, and `next` comes after it ("" for nothing).
static func finished(id: String, next: String) -> void:
	if is_clean(id):
		_write("out", next)
	elif is_on(id):
		_write("out", "")


static func _read(key: String) -> String:
	var file := ConfigFile.new()
	if file.load(UserData.at(PATH)) != OK:
		return ""
	var value: Variant = file.get_value(SECTION, key, "")
	return String(value) if typeof(value) == TYPE_STRING else ""


static func _write(key: String, value: String) -> void:
	if _read(key) == value:
		return
	var file := ConfigFile.new()
	file.load(UserData.at(PATH)) # nothing there is fine
	file.set_value(SECTION, key, value)
	var err := file.save(UserData.at(PATH))
	if err != OK:
		push_warning("strike: could not save: %s" % error_string(err))
