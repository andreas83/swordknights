extends GutTest
## What the game asks of the phone, the Android preset has to declare.
##
## A missing permission is silent: the engine catches the refusal and writes a
## line to the device's log. HAPTICS stood in the settings, on by default, in
## builds that were never allowed to buzz.

const PRESETS := "res://export_presets.cfg"


func test_the_android_app_may_vibrate() -> void:
	var file := ConfigFile.new()
	assert_eq(file.load(PRESETS), OK, "the presets can be read")
	var seen := 0
	for section: String in file.get_sections():
		if file.get_value(section, "platform", "") != "Android":
			continue
		seen += 1
		assert_true(file.get_value(section + ".options", "permissions/vibrate", false),
			"%s lets Flow.haptic() buzz" % file.get_value(section, "name", section))
	assert_gt(seen, 0, "there is an Android preset to look at")
