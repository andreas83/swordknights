extends GutTest
## Protocol 7: letting go of JUMP is a heavier pull and not a cut
## (DuelTuning.jump_release_gravity; docs/duel-combat.md, "The jump"). Not a
## byte moved on the wire, and a held jump flies as it did, but a version-6
## build would step the first tap along another curve: it has to be refused in
## the lobby, not found out by the desync detector (scripts/net/protocol.gd,
## VERSION).


## The curve is pinned beside the version it belongs to: whoever moves the one
## is told here to move the other.
func test_the_release_is_protocol_seven() -> void:
	assert_gte(NetProtocol.VERSION, 7,
		"the release's pull bumped the protocol to 7, or past it")
	var tuning := DuelTuning.new()
	assert_eq(tuning.jump_release_gravity, 2.55,
		"and this is the pull version 7 plays: a change to it is a new version")
	assert_eq(tuning.jump_min_hold, 3, "with its least hold")


func test_a_version_six_message_is_refused() -> void:
	var bytes := NetProtocol.hello(NetProtocol.VERSION, "x")
	assert_false(NetProtocol.decode(bytes).has("error"), "a current HELLO decodes")
	bytes[0] = 6
	var back := NetProtocol.decode(bytes)
	assert_true(back.has("error"), "a protocol-6 HELLO is refused")
	assert_eq(int(back.get("version", -1)), 6, "and reports version 6")
