extends GutTest
## Protocol 6: a fighter comes back where the screen can show it -- on the open
## ground the window ahead of the leader holds, DuelMatch.RESPAWN_LEAD off,
## instead of the specification's screen and a half (scripts/duel/match.gd,
## MatchPlacement.ahead_of(); docs/duel-match.md, "Where a fighter comes
## back"). Not a byte moved on the wire. A version-5 build would decode every
## message, agree on every frame up to the first respawn and put the fighter
## 487 px somewhere else: it has to be refused in the lobby, not found out by
## the desync detector two seconds after the first kill
## (scripts/net/protocol.gd, VERSION).
##
## Seen to fail with VERSION left at 5: the first test, and every version-5
## message below decoding as if it were current.

const POLLS := 60


## The distance is pinned beside the version it belongs to: whoever moves the
## one is told here to move the other.
func test_the_respawn_in_the_window_is_protocol_six() -> void:
	assert_gte(NetProtocol.VERSION, 6,
		"the respawn in the window bumped the protocol to 6, or past it")
	assert_eq(float(DuelMatch.RESPAWN_LEAD), 233.0,
		"and this is the distance version 6 plays: a change to it is a new version")
	assert_eq(float(DuelMatch.RESPAWN_NEAREST), 96.0, "with its nearest")
	assert_eq(float(DuelMatch.RESPAWN_REACH), 466.0, "and its furthest")


## Every message a version-5 peer sends is refused, and says which version.
func test_every_version_five_message_is_refused() -> void:
	var messages := {
		"HELLO": NetProtocol.hello(NetProtocol.VERSION, "x"),
		"WELCOME": NetProtocol.welcome(1, 5, 7, {}, "tug"),
		"INPUT": NetProtocol.input_window(10, PackedByteArray([1, 2, 3])),
		"SNAPSHOT": NetProtocol.snapshot(10, 99, PackedByteArray([0, 0, 0, 0]),
			[Vector2i(1, 2)] as Array[Vector2i]),
	}
	for name: String in messages:
		var bytes: PackedByteArray = messages[name]
		assert_false(NetProtocol.decode(bytes).has("error"), "a current %s decodes" % name)
		bytes[0] = 5
		var back := NetProtocol.decode(bytes)
		assert_true(back.has("error"), "a protocol-5 %s is refused" % name)
		assert_eq(int(back.get("version", -1)), 5, "and reports version 5")


## A host of this build hearing a version-5 guest stops and says it is a
## different build.
func test_a_version_five_guest_is_told_it_is_a_different_build() -> void:
	var host := DuelMatch.new()
	add_child_autofree(host)
	assert_true(host.build(DuelStrips.open(DuelStrips.TUG)), "the host's match builds")
	var ends := LoopbackTransport.pair(5)
	var session := NetSession.new()
	session.start(ends[0], host, true)
	var hello := NetProtocol.hello(NetProtocol.VERSION, "old")
	hello[0] = 5
	ends[1].send(hello)
	for i: int in POLLS:
		session.poll()
		ends[1].poll()
		if session.stage == NetSession.Stage.ENDED:
			break
	assert_eq(session.stage, NetSession.Stage.ENDED, "the host does not seat it")
	assert_string_contains(session.status_detail,
		"protocol 5, ours %d" % NetProtocol.VERSION, "and says why")
	session.shutdown()
