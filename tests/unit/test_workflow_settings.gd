extends GutTest
## The Android builds write the SDK's place into the editor's settings, a file
## the engine names for its major and minor version. The workflows work that
## name out from GODOT_VERSION, and when the version went from 4.5.1 to 4.8 they
## looked for `editor_settings-4.tres`: no phone build came out, and nothing in
## the suite could say so. So the workflows' own lines are run here, as the
## shell runs them, against the name this engine uses.

const WORKFLOWS: Array[String] = ["android", "release"]


func test_the_settings_file_is_the_one_the_engine_writes() -> void:
	var engine := Engine.get_version_info()
	var expected := "editor_settings-%d.%d.tres" % [engine["major"], engine["minor"]]
	for name: String in WORKFLOWS:
		var lines := _naming_lines(name)
		assert_string_contains(lines, "settings=", "%s.yml names the settings file" % name)
		assert_eq(_named(lines, _version(name)), expected, "%s.yml, its own version" % name)
		assert_eq(_named(lines, "4.5.1"), "editor_settings-4.5.tres",
			"%s.yml, a version with a patch number" % name)


func _text(name: String) -> String:
	return FileAccess.get_file_as_string("res://.github/workflows/%s.yml" % name)


func _version(name: String) -> String:
	for line: String in _text(name).split("\n"):
		if line.strip_edges().begins_with("GODOT_VERSION:"):
			return line.get_slice("'", 1)
	return ""


## The assignments that lead to the file's name, `minor=` and `settings=`.
func _naming_lines(name: String) -> String:
	var kept := PackedStringArray()
	for line: String in _text(name).split("\n"):
		var bare := line.strip_edges()
		if bare.begins_with("minor=") or bare.begins_with("settings="):
			kept.append(bare)
	return "\n".join(kept)


## Handed to bash as a file: OS.execute() passes its arguments through `sh`,
## which would expand the workflow's own `$` before bash ever saw them.
func _named(lines: String, version: String) -> String:
	var script := FileAccess.create_temp(FileAccess.WRITE, "workflow", "sh")
	script.store_string("GODOT_VERSION='%s'\n%s\necho \"${settings##*/}\"\n" % [version, lines])
	script.flush()
	var said: Array = []
	OS.execute("bash", [script.get_path_absolute()], said)
	return String(said[0]).strip_edges() if not said.is_empty() else ""
