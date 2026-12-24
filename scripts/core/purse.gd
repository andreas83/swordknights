class_name Purse
extends RefCounted
## The teeth the player owns, kept in user://purse.cfg (docs/loop.md).
##
## Only what is safe is here: a tooth in the prince's hand is Teeth's until a torch
## or a door, and a death takes it. What was bought is here too, by name, so that teeth
## and what they paid for change in one write; what a sword does is Swords' to know.
##
## ## Paid once
##
## A chapter left at a torch and picked up again has its guards back, and so has one
## started over. So the posts that have paid are kept beside the balance, by chapter,
## and pay nothing until the chapter is finished; then they are forgotten, because a
## finished chapter pays half and may be played as often as anybody likes.
##
## Read forgivingly, like every save: a missing or broken file is an empty purse, and
## what cannot be true -- a debt -- is nothing.

const PATH := "user://purse.cfg"
const SECTION := "purse"
const PAID := "paid"
const OWNED := "swords"
const WORN := "worn"


static func balance() -> int:
	var value: Variant = _open().get_value(SECTION, "teeth", 0)
	return maxi(0, int(value)) if typeof(value) == TYPE_INT else 0


## Whether nothing was ever put in it. An emptied purse is not a new one.
static func is_new() -> bool:
	return not _open().has_section_key(SECTION, "teeth")


## Puts `teeth` away, and with them the posts of `run` that have paid by now ("" for a
## run nobody can pick up again). Both in one write, so neither is kept without the other.
static func add(teeth: int, run: String = "", posts := PackedStringArray()) -> void:
	var file := _open()
	file.set_value(SECTION, "teeth", balance() + maxi(0, teeth))
	if run != "":
		file.set_value(PAID, run, posts)
	_save(file)


## Pays `price` for `sword`. False, and nothing is paid, when there is not enough.
static func buy(sword: StringName, price: int) -> bool:
	if owns(sword) or price < 0 or balance() < price:
		return false
	var file := _open()
	file.set_value(SECTION, "teeth", balance() - price)
	var owned := _owned()
	owned.append(String(sword))
	file.set_value(SECTION, OWNED, owned)
	_save(file)
	return true


## The plain sword is everybody's.
static func owns(sword: StringName) -> bool:
	return sword == Swords.PLAIN or _owned().has(String(sword))


## Only what is owned can be worn.
static func wear(sword: StringName) -> void:
	if not owns(sword):
		return
	var file := _open()
	file.set_value(SECTION, WORN, String(sword))
	_save(file)


static func worn() -> StringName:
	var value: Variant = _open().get_value(SECTION, WORN, "")
	var sword := StringName(value) if typeof(value) == TYPE_STRING else Swords.PLAIN
	return sword if Swords.ALL.has(sword) and owns(sword) else Swords.PLAIN


static func _owned() -> PackedStringArray:
	var value: Variant = _open().get_value(SECTION, OWNED, PackedStringArray())
	return value if typeof(value) == TYPE_PACKED_STRING_ARRAY else PackedStringArray()


static func paid(run: String) -> PackedStringArray:
	var value: Variant = _open().get_value(PAID, run, PackedStringArray()) if run != "" else null
	return value if typeof(value) == TYPE_PACKED_STRING_ARRAY else PackedStringArray()


## `run` was finished: the next one starts with everybody owing.
static func forget(run: String) -> void:
	var file := _open()
	if run == "" or not file.has_section_key(PAID, run):
		return
	file.erase_section_key(PAID, run)
	_save(file)


static func _open() -> ConfigFile:
	var file := ConfigFile.new()
	if file.load(UserData.at(PATH)) != OK:
		return ConfigFile.new()
	return file


static func _save(file: ConfigFile) -> void:
	var err := file.save(UserData.at(PATH))
	if err != OK:
		push_warning("purse: could not save: %s" % error_string(err))
