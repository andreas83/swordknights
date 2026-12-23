extends GutTest
## What no build may carry: the tests, and the pictures and sounds of the
## documentation. Godot exports every resource in the project, and a picture in
## docs/ is one, so it was in the app: more than half of what the app weighed.

const PRESETS := "res://export_presets.cfg"
const LEFT_OUT: Array[String] = ["tests/*", "docs/*", "addons/gut/*"]


func test_every_preset_leaves_them_out() -> void:
	var file := ConfigFile.new()
	assert_eq(file.load(PRESETS), OK)
	var seen := 0
	for section: String in file.get_sections():
		if not file.has_section_key(section, "exclude_filter"):
			continue
		seen += 1
		var filter := String(file.get_value(section, "exclude_filter"))
		var parts := Array(filter.split(",")).map(func(p: String) -> String: return p.strip_edges())
		for pattern: String in LEFT_OUT:
			assert_has(parts, pattern, String(file.get_value(section, "name")))
	assert_eq(seen, 4, "web, two for Android, and iOS")
