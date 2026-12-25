class_name CampaignProgress
extends RefCounted
## What the player has done in the Adventure, persisted: The Last Light to
## user://progress.cfg, the other worlds to user://long_way_home.cfg (Campaign.path_of()).
##
## How many entries are open, and for each one played: cleared or not, the
## best time, and the most relics and secrets found in one run, with the
## totals they were out of. The Last Light's entries unlock in Campaign's order, one clear
## at a time; a restart or a death changes none of that, only a clear does.
##
## And the run in progress: the last torch reached in an entry not yet left
## by its door, so that CONTINUE picks a chapter up where the player was
## rather than at its start -- on a phone a session ends when a call comes
## in, not when a chapter does. Its cell, the wires latched when it was taken
## and the clock then; Game.resume_at() refuses one the level no longer
## proves. A clear forgets it, and so does starting the entry from its own
## row or from RESTART CHAPTER: those are new runs (CampaignGame).
##
## ## Two files, one journey
##
## The Last Light had a title-screen row and a file of its own before it became the first
## world of the journey, and it keeps the file. So the page of worlds reads two: the
## progress of either file asks the other for what stands there (_keeping()). A progress
## at any other path, a test's, holds everything itself.
##
## Which entry was played last is in the journey's file, whichever world it was in, so that
## CONTINUE finds the world as well as the chapter. A save from before that was kept is
## read for what it shows: a run left at a torch, then a world somebody has begun.
##
## ## The file
##
##     [campaign]
##     unlocked=2
##     last="aqueduct"
##
##     [sun_terrace]
##     cleared=true
##     best_time=62.4
##     relics=4
##     relics_total=6
##     secrets=1
##     secrets_total=3
##     edition=1
##
##     [aqueduct]
##     torch=Vector2i(41, 9)
##     torch_latched=PackedStringArray("1")
##     torch_time=95.2
##
## Sections are entry ids, not positions, so a chapter added or moved in the
## catalogue moves nobody's record. Reading is forgiving to the field, as the
## wardrobe's is: a missing or broken file, a missing section, or a value of
## the wrong type is the default for exactly that field and nothing else -- a
## best time that does not parse loses the best time, not the relics found
## beside it. So does one from an earlier edition of its level (Campaign.EDITIONS).
## What cannot be true is mended rather than believed: an entry
## after a cleared one is open, whatever `unlocked` says, and a count is never
## below zero or above its total.

const PATH := "user://progress.cfg"
const META := "campaign"
## A best time no run has set.
const NO_TIME := -1.0

var path := UserData.at(PATH)
var _unlocked := 1
## id -> {cleared, best_time, relics, relics_total, secrets, secrets_total}
var _records: Dictionary = {}
## id -> {cell: Vector2i, latched: PackedStringArray, time: float}: the last
## torch reached in a run not yet finished.
var _torches: Dictionary = {}
## The id of the entry played last; only the journey's file has one.
var _last := ""
## Whether there is a file here that could not be read.
var _unreadable := false
## The progress in the other of the two files, once it has been asked for.
var _other: CampaignProgress


## The saved progress at `at`, or a fresh campaign if nothing there is usable.
static func open(at: String = "") -> CampaignProgress:
	var progress := CampaignProgress.new()
	progress.path = at if at != "" else UserData.at(PATH)
	progress.load_from_disk()
	return progress


## False when there was no usable file; every field is its default then.
func load_from_disk() -> bool:
	_unlocked = 1
	_records.clear()
	_torches.clear()
	_last = ""
	_other = null
	var file := ConfigFile.new()
	_unreadable = file.load(path) != OK
	if _unreadable:
		_unreadable = FileAccess.file_exists(path)
		return false
	var last: Variant = file.get_value(META, "last", "")
	_last = last if typeof(last) == TYPE_STRING else ""
	_unlocked = maxi(1, _int(file.get_value(META, "unlocked", 1), 1))
	# Every section and not only the entries of the journey chosen now: a world's parts
	# stand in one file with the worlds, and what is not read here is lost at save().
	for id: String in file.get_sections():
		if id == META:
			continue
		var record := _blank()
		record["cleared"] = _bool(file.get_value(id, "cleared", false))
		# A time run in levels that have been built anew since cannot be beaten, or by nobody
		# missed. The clear and the finds were earned and stay.
		if _int(file.get_value(id, "edition", 1), 1) == Campaign.edition_of(id):
			record["best_time"] = _time(file.get_value(id, "best_time", NO_TIME))
		record["relics_total"] = maxi(0, _int(file.get_value(id, "relics_total", 0), 0))
		record["relics"] = clampi(_int(file.get_value(id, "relics", 0), 0), 0,
			int(record["relics_total"]))
		record["secrets_total"] = maxi(0, _int(file.get_value(id, "secrets_total", 0), 0))
		record["secrets"] = clampi(_int(file.get_value(id, "secrets", 0), 0), 0,
			int(record["secrets_total"]))
		_records[id] = record
		var cell: Variant = file.get_value(id, "torch", Vector2.ZERO)
		if typeof(cell) == TYPE_VECTOR2I:
			var latched: Variant = file.get_value(id, "torch_latched", PackedStringArray())
			_torches[id] = {
				"cell": cell,
				"latched": latched if typeof(latched) == TYPE_PACKED_STRING_ARRAY
					else PackedStringArray(),
				"time": maxf(0.0, _time(file.get_value(id, "torch_time", 0.0))),
			}
	if Campaign.is_last_light():
		for index: int in Campaign.count():
			if is_cleared(String(Campaign.entry(index)["id"])):
				_unlocked = maxi(_unlocked, index + 2)
	return true


func save() -> Error:
	var file := ConfigFile.new()
	file.set_value(META, "unlocked", _unlocked)
	if _last != "":
		file.set_value(META, "last", _last)
	for id: String in _records:
		var record: Dictionary = _records[id]
		for key: String in record:
			file.set_value(id, key, record[key])
		file.set_value(id, "edition", Campaign.edition_of(id))
	for id: String in _torches:
		var torch: Dictionary = _torches[id]
		file.set_value(id, "torch", torch["cell"])
		file.set_value(id, "torch_latched", torch["latched"])
		file.set_value(id, "torch_time", torch["time"])
	return file.save(path)


## The progress that holds the records of `which` list: this one, or the one in the other
## file.
func _keeping(which: StringName) -> CampaignProgress:
	var at := Campaign.path_of(which)
	if path == at or path not in [Campaign.path_of(Campaign.LAST_LIGHT),
			Campaign.path_of(Campaign.LONG_WAY)]:
		return self
	if _other == null:
		_other = CampaignProgress.open(at)
	return _other


## Notes, and saves, that entry `index` is what is being played, for CONTINUE. Nothing is
## written over a journey's file that is there and cannot be read: whoever plays The Last
## Light has no other business in it.
func stand_at(index: int) -> Error:
	var whole := _keeping(Campaign.LONG_WAY)
	var id := String(Campaign.entry(index).get("id", ""))
	if whole._last == id or (whole != self and whole._unreadable):
		return OK
	whole._last = id
	return whole.save()


## How many entries are open, from the first. Only The Last Light opens one by one.
func unlocked() -> int:
	if not Campaign.is_last_light():
		return maxi(1, Campaign.count())
	return clampi(_unlocked, 1, maxi(1, Campaign.count()))


func is_unlocked(index: int) -> bool:
	return index >= 0 and index < unlocked()


## Open and built: what can be played now.
func is_playable(index: int) -> bool:
	return is_unlocked(index) and Campaign.is_built(index)


## Entry `id`'s record, as a copy; the defaults for one never played.
func record_of(id: String) -> Dictionary:
	return (_records.get(id, _blank()) as Dictionary).duplicate()


func is_cleared(id: String) -> bool:
	return bool(record_of(id)["cleared"])


## Entry `index`'s record, or for a world of several parts what they come to: cleared
## when all are, the times and the finds added up.
func standing_of(index: int) -> Dictionary:
	var world := Campaign.opens(index)
	if world == &"":
		return record_of(String(Campaign.entry(index).get("id", "")))
	var whole := _blank()
	whole["cleared"] = true
	whole["best_time"] = 0.0
	var timed := true
	var kept := _keeping(world)
	for part: Dictionary in Campaign.parts_of(world):
		var record := kept.record_of(String(part["id"]))
		whole["cleared"] = bool(whole["cleared"]) and bool(record["cleared"])
		timed = timed and float(record["best_time"]) > 0.0
		whole["best_time"] = float(whole["best_time"]) + maxf(0.0, float(record["best_time"]))
		for key: String in ["relics", "relics_total", "secrets", "secrets_total"]:
			whole[key] = int(whole[key]) + int(record[key])
	if not timed:
		# A sum with a part missing would be a time nobody ran.
		whole["best_time"] = NO_TIME
	return whole


## How many parts of the world at `index` are cleared.
func parts_cleared(index: int) -> int:
	var world := Campaign.opens(index)
	var kept := _keeping(world)
	return Campaign.parts_of(world).filter(func(part: Dictionary) -> bool:
		return kept.is_cleared(String(part["id"]))).size()


## A clear of entry `index` in `seconds`, with what was found. Keeps the best
## of each -- the shortest time, the most relics, the most secrets -- opens
## the next entry, and answers what this run improved: `{first, time,
## relics, secrets}`. Saving is the caller's, so a test can look first.
func record_clear(index: int, seconds: float, relics: int, relics_total: int,
		secrets: int, secrets_total: int) -> Dictionary:
	var id := String(Campaign.entry(index).get("id", ""))
	var improved := {"first": false, "time": false, "relics": false, "secrets": false}
	if id == "":
		return improved
	var record := record_of(id)
	improved["first"] = not bool(record["cleared"])
	record["cleared"] = true
	var best := float(record["best_time"])
	if best < 0.0 or seconds < best:
		record["best_time"] = seconds
		improved["time"] = true
	record["relics_total"] = relics_total
	if relics > int(record["relics"]):
		improved["relics"] = true
		record["relics"] = relics
	record["secrets_total"] = secrets_total
	if secrets > int(record["secrets"]):
		improved["secrets"] = true
		record["secrets"] = secrets
	_records[id] = record
	if Campaign.is_last_light():
		_unlocked = maxi(_unlocked, index + 2)
	# Out by the door: there is no run left to pick up.
	_torches.erase(id)
	return improved


## The last torch reached in entry `index`'s unfinished run, as
## `{cell, latched, time}`; empty when there is none.
func torch_of(index: int) -> Dictionary:
	if Campaign.opens(index) != &"":
		return {}
	var id := String(Campaign.entry(index).get("id", ""))
	return (_torches.get(id, {}) as Dictionary).duplicate()


## A torch reached at `cell` in entry `index`, with the channels `latched`
## then and the clock at `seconds`. Saving is the caller's.
func set_torch(index: int, cell: Vector2i, latched: PackedStringArray, seconds: float) -> void:
	var id := String(Campaign.entry(index).get("id", ""))
	if id != "":
		_torches[id] = {"cell": cell, "latched": latched, "time": maxf(0.0, seconds)}


## Forgets entry `index`'s torch. True if there was one, so a caller saves
## only when something changed.
func clear_torch(index: int) -> bool:
	return _torches.erase(String(Campaign.entry(index).get("id", "")))


## Where CONTINUE goes: the entry played last, or the world it is in, while there is
## something left to do there. Otherwise the first that can be played and has not been
## cleared, one with a run left at a torch before one that is begun, and that before one
## nobody has been in. Once everything built is cleared, the last one that can be played.
## Never past what is built.
func continue_index() -> int:
	var last := _keeping(Campaign.LONG_WAY)._last
	var found := -1
	var most := -1
	var end := 0
	for index: int in Campaign.count():
		if not is_playable(index):
			continue
		end = index
		var cleared := bool(standing_of(index)["cleared"])
		var torch := _has_torch_in(index)
		if last in _ids_in(index) and (torch or not cleared):
			return index
		if cleared:
			continue
		var begun := 2 if torch else mini(parts_cleared(index), 1)
		if begun > most:
			most = begun
			found = index
	return found if found >= 0 else end


## The ids of what entry `index` is played in: its parts', or its own.
func _ids_in(index: int) -> Array[String]:
	var out: Array[String] = []
	for part: Dictionary in Campaign.parts_of(Campaign.opens(index)):
		out.append(String(part["id"]))
	return out if not out.is_empty() else [String(Campaign.entry(index)["id"])] as Array[String]


## Whether a run was left at a torch in entry `index` or in any part of it.
func _has_torch_in(index: int) -> bool:
	var world := Campaign.opens(index)
	var kept := self if world == &"" else _keeping(world)
	return _ids_in(index).any(func(id: String) -> bool: return kept._torches.has(id))


static func _blank() -> Dictionary:
	return {
		"cleared": false, "best_time": NO_TIME,
		"relics": 0, "relics_total": 0, "secrets": 0, "secrets_total": 0,
	}


static func _int(value: Variant, fallback: int) -> int:
	return int(value) if typeof(value) == TYPE_INT else fallback


static func _bool(value: Variant) -> bool:
	return bool(value) if typeof(value) == TYPE_BOOL else false


## A best time is a positive number of seconds, or none.
static func _time(value: Variant) -> float:
	if typeof(value) != TYPE_FLOAT and typeof(value) != TYPE_INT:
		return NO_TIME
	var seconds := float(value)
	return seconds if seconds > 0.0 else NO_TIME
