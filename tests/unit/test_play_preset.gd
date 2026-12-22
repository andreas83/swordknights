extends GutTest
## What goes to Google Play is the Android build in another wrapper
## (export_presets.cfg, .github/scripts/build_play.sh).
##
## Two presets for one platform drift: a permission or a filter added to the one
## the phone gets every day, and not to the one nobody runs until a release. So
## the list of what may differ is here, and everything else has to match. The
## app's id is pinned by hand: after the first upload it can never change, and a
## bundle under any other is a different app.

const PRESETS := "res://export_presets.cfg"
const ID := "at.movingbytes.swordknight"
const MAY_DIFFER: Array[String] = ["name", "runnable", "export_path",
	"gradle_build/use_gradle_build", "gradle_build/export_format", "package/unique_name"]


func test_the_store_gets_a_bundle_under_its_own_id() -> void:
	var play := _preset("Google Play")
	assert_eq(play.get("package/unique_name"), ID)
	assert_eq(play.get("gradle_build/use_gradle_build"), true, "only Gradle makes a bundle")
	assert_eq(play.get("gradle_build/export_format"), 1, "1 is AAB, all the store takes")
	assert_eq(play.get("architectures/arm64-v8a"), true, "the store requires 64 bits")


func test_nothing_else_differs_from_the_apk() -> void:
	var play := _preset("Google Play")
	var phone := _preset("Android")
	assert_gt(phone.size(), 20, "the preset was read")
	assert_ne(play.get("package/unique_name"), phone.get("package/unique_name"),
		"two signers, so two names")
	for source: Dictionary in [play, phone]:
		for key: String in source:
			if not MAY_DIFFER.has(key):
				assert_eq(play.get(key), phone.get(key), key)


## Every key of the preset called `name`, its options among them.
func _preset(name: String) -> Dictionary:
	var file := ConfigFile.new()
	assert_eq(file.load(PRESETS), OK)
	var out := {}
	for section: String in file.get_sections():
		if file.get_value(section, "name", "") != name:
			continue
		for part: String in [section, section + ".options"]:
			for key: String in file.get_section_keys(part):
				out[key] = file.get_value(part, key)
	return out
