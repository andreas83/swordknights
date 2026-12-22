extends GutTest
## Protocol 10: executions (DuelExecution). THROW beside a fighter who is down
## used to throw the sword, so a version-9 build would part from this one on the
## press: it is refused in the lobby (scripts/net/protocol.gd, VERSION).


## The frames are pinned beside the version they belong to: whoever moves the one
## is told here to move the other.
func test_executions_are_protocol_ten() -> void:
	assert_gte(NetProtocol.VERSION, 10, "executions bumped the protocol to 10")
	assert_eq([Fighter.State.RISING, Fighter.State.EXECUTE, Fighter.State.SEIZED,
		Fighter.State.REVERSAL], [14, 15, 16, 17], "appended, so older states keep theirs")
	assert_eq(Fighter.state_bytes(), 100, "in a block of the size it was")
	var tuning := DuelTuning.new()
	assert_eq([tuning.escape_opens(0), tuning.escape_opens(1), tuning.escape_opens(2),
		tuning.escape_window, tuning.execute_frames, tuning.reversal_blow,
		tuning.reversal_frames], [19, 15, 23, 5, 40, 14, 28],
		"and this is what version 10 plays: a change to it is a new version")
	assert_eq([tuning.execute_reach, tuning.execute_stand], [30.0, 16.0])


func test_a_version_nine_message_is_refused() -> void:
	var bytes := NetProtocol.hello(NetProtocol.VERSION, "x")
	assert_false(NetProtocol.decode(bytes).has("error"), "a current HELLO decodes")
	bytes[0] = 9
	var back := NetProtocol.decode(bytes)
	assert_true(back.has("error"), "a protocol-9 HELLO is refused")
	assert_eq(int(back.get("version", -1)), 9, "and reports version 9")
