extends GutTest
## Protocol 8: a deciding kill is slowed (MatchSlow), and the match header grew
## by the frame it began on and the frames held. A version-7 build would read
## the wrong bytes and play every frame this one holds, so it is refused in the
## lobby (scripts/net/protocol.gd, VERSION).
##
## Seen to fail with VERSION left at 7.


## The pattern is pinned beside the version it belongs to: whoever moves the one
## is told here to move the other.
func test_slow_motion_is_protocol_eight() -> void:
	assert_gte(NetProtocol.VERSION, 8, "slow motion bumped the protocol to 8")
	assert_eq(DuelMatch.HEADER_BYTES, 60, "with a header of 60 bytes")
	assert_eq([MatchSlow.FULL, MatchSlow.FULL_EVERY, MatchSlow.EASE, MatchSlow.EASE_EVERY,
		MatchSlow.COOLDOWN], [24, 4, 12, 2, 240],
		"and this is the slow version 8 plays: a change to it is a new version")


func test_a_version_seven_message_is_refused() -> void:
	var bytes := NetProtocol.hello(NetProtocol.VERSION, "x")
	assert_false(NetProtocol.decode(bytes).has("error"), "a current HELLO decodes")
	bytes[0] = 7
	var back := NetProtocol.decode(bytes)
	assert_true(back.has("error"), "a protocol-7 HELLO is refused")
	assert_eq(int(back.get("version", -1)), 7, "and reports version 7")
