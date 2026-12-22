extends GutTest
## Protocol 10: executions (DuelExecution). THROW beside a fighter who is down
## used to throw the sword, so a version-9 build would part from this one on the
## press: it is refused in the lobby (scripts/net/protocol.gd, VERSION).
## Protocol 11: with an empty hand too, where version 10 snatched at the air.
## Protocol 12: nobody is knocked down again as they get up, and a kick floors a
## fighter without a sword for as long as a sweep does.


## The frames are pinned beside the version they belong to: whoever moves the one
## is told here to move the other.
func test_executions_are_protocol_eleven() -> void:
	assert_gte(NetProtocol.VERSION, 11, "10 for executions, 11 for the empty hand's")
	assert_eq([Fighter.State.RISING, Fighter.State.EXECUTE, Fighter.State.SEIZED,
		Fighter.State.REVERSAL], [14, 15, 16, 17], "appended, so older states keep theirs")
	assert_eq(Fighter.state_bytes(), 100, "in a block of the size it was")
	var tuning := DuelTuning.new()
	assert_eq([tuning.escape_opens(0), tuning.escape_opens(1), tuning.escape_opens(2),
		tuning.escape_window, tuning.execute_frames, tuning.reversal_blow,
		tuning.reversal_frames], [19, 15, 23, 5, 40, 14, 28],
		"and this is what version 11 plays: a change to it is a new version")
	assert_eq([tuning.execute_reach, tuning.execute_stand], [30.0, 16.0])


func test_getting_up_is_protocol_twelve() -> void:
	assert_gte(NetProtocol.VERSION, 12)
	var tuning := DuelTuning.new()
	assert_eq([tuning.steady_frames, tuning.kick_downed_frames, tuning.downed_frames],
		[14, 12, 45], "a change to one of these is a new version")


func test_older_messages_are_refused() -> void:
	var bytes := NetProtocol.hello(NetProtocol.VERSION, "x")
	assert_false(NetProtocol.decode(bytes).has("error"), "a current HELLO decodes")
	for old: int in [9, 10, 11]:
		bytes[0] = old
		var back := NetProtocol.decode(bytes)
		assert_true(back.has("error"), "a protocol-%d HELLO is refused" % old)
		assert_eq(int(back.get("version", -1)), old, "and reports its version")
