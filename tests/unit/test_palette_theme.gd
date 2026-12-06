extends GutTest
## The palette is a theme's to set (scripts/core/palette.gd), and this holds
## the three things that makes true.
##
## A RAMP SETS EVERYTHING OR NOTHING. apply() takes every tone or refuses the
## ramp whole; reset() puts the reference back.
##
## NOTHING KEEPS A TONE. The art scripts used to name their colours with
## `const RIM := Palette.SHADOW_WARM`, which froze the tone into the script as
## it compiled. Those are getters now, and a `const` cannot come back: a tone
## is no longer a constant expression, so the compiler refuses it. A
## `static var` with an initialiser can, compiles, lints, and would draw one
## theme in another's colour for the life of the process -- so the source is
## read for exactly that.
##
## THERE IS ONE RAMP. The atlas and the icon are painted in Python from this
## same file (tools/palette_ramp.py), which finds a tone by the shape of its
## declaration. A tone declared in another shape is one Python does not see,
## and a tone missing from Palette.TONES is one apply() never sets; both are
## silent, so both are checked here.
##
## The run's hook (tests/death_watch.gd) fails any test that ends with a
## theme still applied, and puts the reference back. The last test here proves
## that verdict goes red.

const DeathWatch := preload("res://tests/death_watch.gd")
const PALETTE_SOURCE := "res://scripts/core/palette.gd"
const ROOTS: Array[String] = ["res://scripts", "res://tests", "res://tools"]


func after_each() -> void:
	Palette.reset()


## A ramp no other is like: every tone its own colour, none of them the
## reference's, so a tone that was not set and two that were swapped both show.
func _other_ramp() -> Dictionary:
	var ramp := {}
	var index := 0
	for tone: StringName in Palette.TONES:
		index += 1
		ramp[tone] = Color8(index * 9, 255 - index * 7, 40 + index * 3)
	return ramp


func test_a_ramp_sets_every_tone_and_reset_puts_the_reference_back() -> void:
	var reference := Palette.ramp()
	var before := Palette.version
	var other := _other_ramp()
	assert_true(Palette.apply(other), "a whole ramp is taken")
	assert_eq(Palette.ramp(), other, "every tone is the ramp's")
	assert_eq(Palette.ink, other[&"ink"], "read by name as well as through ramp()")
	assert_eq(Palette.blood_wet, other[&"blood_wet"], "down to the last of them")
	assert_false(Palette.is_reference(), "and the palette knows it is themed")
	assert_gt(Palette.version, before, "anything that bakes tones can see the change")
	Palette.reset()
	assert_eq(Palette.ramp(), reference, "reset puts back the ramp the game was drawn in")
	assert_true(Palette.is_reference())


func test_the_roles_are_the_ramps_tones_and_not_copies_of_them() -> void:
	Palette.apply(_other_ramp())
	assert_eq(Palette.surface_lit, Palette.light, "a surface in the sun is LIGHT")
	assert_eq(Palette.surface_edge, Palette.shadow_warm)
	assert_eq(Palette.sky_stops[0], Palette.shadow_deep, "the sky's top band")
	assert_eq(Palette.night_sky_stops[3], Palette.shadow_pit, "the night's horizon")


func test_what_the_art_calls_its_colours_follows_the_ramp() -> void:
	Palette.apply(_other_ramp())
	assert_eq(BastionArt.armour, Palette.shadow_deep, "a plain alias")
	assert_eq(FighterArt.seat_cloth[1], Palette.water_deep, "a table of them")
	assert_eq(CharacterLook.outfits[0]["cloth"], Palette.cloth, "a table of tables")
	assert_eq(FireLight.inner, Color(Palette.light_warm, 0.2), "a tone with an alpha")
	assert_eq(MatchHud.seat_colours[0], Palette.cloth)


func test_half_a_ramp_is_refused_whole() -> void:
	var reference := Palette.ramp()
	var before := Palette.version
	var short := _other_ramp()
	short.erase(&"blood")
	assert_false(Palette.apply(short), "a ramp with a tone missing is not applied")
	assert_push_error("no colour for 'blood'")
	assert_eq(Palette.ramp(), reference, "and not one tone of it was set")
	assert_eq(Palette.version, before, "so nothing is told to bake again")


func test_a_ramp_naming_a_tone_there_is_none_of_is_refused() -> void:
	var extra := _other_ramp()
	extra[&"moonlight"] = Color.WHITE
	assert_false(Palette.apply(extra))
	assert_push_error("'moonlight'")
	assert_true(Palette.is_reference(), "a misspelt tone does not half-apply the rest")


func test_a_ramp_holding_something_that_is_not_a_colour_is_refused() -> void:
	var wrong := _other_ramp()
	wrong[&"steel"] = "8c8fa3"
	assert_false(Palette.apply(wrong), "a string is not a colour until it is parsed")
	assert_push_error("no colour for 'steel'")
	assert_true(Palette.is_reference())


func test_a_ramp_file_reads_as_the_ramp_it_holds() -> void:
	var other := _other_ramp()
	var written := {}
	for tone: StringName in other:
		written[String(tone)] = (other[tone] as Color).to_html(false)
	var read := Palette.ramp_from_json(JSON.stringify(written))
	assert_eq(read, other, "tone for tone")
	assert_true(Palette.apply(read), "and what was read is a whole ramp")
	assert_eq(Palette.cloth, other[&"cloth"])


func test_a_ramp_file_that_is_not_one_reads_as_nothing() -> void:
	assert_eq(Palette.ramp_from_json("[1, 2, 3]"), {}, "a list is not a ramp")
	assert_push_error("one JSON object")
	assert_eq(Palette.ramp_from_json('{"ink": "not a colour"}'), {})
	assert_push_error("'ink' is not a colour")


## The tones as the source declares them: the one shape tools/palette_ramp.py
## looks for. Its pattern is this one; they change together.
func _declared_tones() -> Array[StringName]:
	var pattern := RegEx.create_from_string(
		"(?m)^static var ([a-z][a-z0-9_]*) := Color\\(\"[0-9a-fA-F]{6}\"\\)")
	var found: Array[StringName] = []
	for hit: RegExMatch in pattern.search_all(FileAccess.get_file_as_string(PALETTE_SOURCE)):
		found.append(StringName(hit.get_string(1)))
	return found


func test_every_tone_is_one_the_ramp_sets_and_one_python_can_read() -> void:
	var declared := _declared_tones()
	assert_gt(declared.size(), 20, "the palette's tones were found at all")
	for tone: StringName in declared:
		assert_has(Palette.TONES, tone,
			"'%s' is declared, so apply() must set it: add it to Palette.TONES" % tone)
	for tone: StringName in Palette.TONES:
		assert_has(declared, tone,
			("'%s' is in Palette.TONES but not declared as `static var %s := Color(\"rrggbb\")`,"
			+ " the only shape tools/palette_ramp.py reads") % [tone, tone])


## `static var <name> ... = <something>`, as against a getter, which has no
## `=` on its first line. Group 1 is everything from the `=` on.
var _stored := RegEx.create_from_string("^static var [A-Za-z_][A-Za-z0-9_]*[^=#]*=(.*)$")


func test_no_script_keeps_a_tone_in_a_static_variable() -> void:
	var files: Array[String] = []
	for root: String in ROOTS:
		_collect(root, files)
	assert_gt(files.size(), 100, "the scripts were found at all")
	var kept: Array[String] = []
	for path: String in files:
		if path == PALETTE_SOURCE:
			continue
		kept.append_array(_tones_kept_in(path))
	assert_eq(kept, [] as Array[String],
		"a static variable set from the palette holds the ramp it was first read in: "
		+ "make it a getter (`static var x: Color:` / `get: return Palette.tone`)")


## Lines of `path` where a static variable is initialised from the palette,
## over as many lines as the initialiser's brackets stay open.
func _tones_kept_in(path: String) -> Array[String]:
	var found: Array[String] = []
	var lines := FileAccess.get_file_as_string(path).split("\n")
	var index := 0
	while index < lines.size():
		var hit := _stored.search(lines[index])
		var start := index
		index += 1
		if hit == null:
			continue
		var text := _code(hit.get_string(1))
		var depth := _depth(text)
		while depth > 0 and index < lines.size():
			var more := _code(lines[index])
			text += more
			depth += _depth(more)
			index += 1
		if text.contains("Palette."):
			found.append("%s:%d" % [path, start + 1])
	return found


func test_the_scan_sees_a_kept_tone_when_there_is_one() -> void:
	var path := UserData.at("user://kept_tone_probe.txt")
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(
		"static var rim: Color:\n\tget:\n\t\treturn Palette.shadow_warm\n"
		+ "static var kept := Palette.ink\n"
		+ "static var table: Array[Color] = [\n\tColor.WHITE,\n\tPalette.mid,\n]\n"
		+ "static var count := 3  # Palette.ink, in a comment, keeps nothing\n")
	file.close()
	assert_eq(_tones_kept_in(path), ["%s:4" % path, "%s:5" % path] as Array[String],
		"the plain one and the one three lines down a table; not the getter, not the comment")


func test_a_test_that_ends_themed_is_failed_and_the_reference_put_back() -> void:
	var heard: Array[String] = []
	var probe := DeathWatch.new()
	probe.attach(get_tree(), func(text: String) -> void: heard.append(text))
	Palette.apply(_other_ramp())
	probe.close_test()
	probe.detach()
	assert_eq(heard.size(), 1, "the watch reports the test")
	if heard.size() == 1:
		assert_string_contains(heard[0], "theme")
	assert_true(Palette.is_reference(), "and the next test starts in the reference ramp")


func _code(line: String) -> String:
	var cut := line.find("#")
	return line if cut < 0 else line.substr(0, cut)


func _depth(text: String) -> int:
	var depth := 0
	for ch: String in text:
		if ch in "([{":
			depth += 1
		elif ch in ")]}":
			depth -= 1
	return depth


func _collect(dir_path: String, into: Array[String]) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	for name: String in dir.get_files():
		if name.get_extension() == "gd":
			into.append(dir_path.path_join(name))
	for sub: String in dir.get_directories():
		_collect(dir_path.path_join(sub), into)
