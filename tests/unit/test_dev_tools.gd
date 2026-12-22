extends GutTest
## The dev tools -- the generator's numbers in Endless -- are on the owner's phone and in the
## editor, and in no build a store could carry (ModeRegistry.dev_tools_for()).


func test_dev_tools_are_for_dev_builds_and_the_editor_only() -> void:
	assert_true(ModeRegistry.dev_tools_for(false, true, DevUpdate.CHANNEL_DEV),
		"the phone's dev APK shows them")
	assert_true(ModeRegistry.dev_tools_for(true, false, ""), "the editor shows them")
	assert_false(ModeRegistry.dev_tools_for(false, false, ""), "a release does not")
	assert_false(ModeRegistry.dev_tools_for(false, true, ""),
		"nor a debug export nobody stamped for the dev channel")
	assert_false(ModeRegistry.dev_tools_for(false, false, DevUpdate.CHANNEL_DEV),
		"nor a release build that a mistake stamped dev")
	assert_eq(ModeRegistry.dev_tools_for(false, true, DevUpdate.CHANNEL_DEV),
		DevUpdate.should_check(true, DevUpdate.CHANNEL_DEV, "https://example.org/v.json"),
		"the same signal that turns the update check on")
