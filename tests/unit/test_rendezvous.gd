extends GutTest
## The relay itself, over real sockets on this computer: who is cut off, and that the
## people beside them notice nothing.

const PATIENCE := 6000 ## milliseconds to wait for anything

var relay: ClockedRelay
var url := ""


## The relay with a clock that can be put forward.
class ClockedRelay:
	extends Rendezvous
	var ahead := 0.0

	func now() -> float:
		return super() + ahead


## A caller who says exactly what he is told to, good or bad.
class Caller:
	extends RefCounted
	var socket := WebSocketPeer.new()
	var heard: Array[PackedByteArray] = []
	var reads := true
	var greeted := false

	func poll() -> void:
		if not reads:
			return
		socket.poll()
		while socket.get_available_packet_count() > 0:
			var bytes := socket.get_packet()
			if greeted:
				heard.append(bytes)
			greeted = true # the engine's own first word: which number this caller has

	func open() -> bool:
		return socket.get_ready_state() == WebSocketPeer.STATE_OPEN

	func gone() -> bool:
		return socket.get_ready_state() == WebSocketPeer.STATE_CLOSED

	func last(type: NetProtocol.Type) -> Dictionary:
		for i: int in range(heard.size() - 1, -1, -1):
			var bytes := heard[i].duplicate()
			bytes[0] = NetProtocol.VERSION
			var message := NetProtocol.decode(bytes)
			if int(message.get("type", 0)) == type:
				return message
		return {}


var callers: Array[Caller] = []


func before_each() -> void:
	callers = []
	relay = ClockedRelay.new()
	relay.port = _free_port()
	url = "ws://127.0.0.1:%d" % relay.port
	add_child_autofree(relay)


## Asked for first: another relay, or another run of this, may be on this computer.
func _free_port() -> int:
	for port: int in range(46810, 46860):
		var probe := TCPServer.new()
		if probe.listen(port, "127.0.0.1") == OK:
			probe.stop()
			return port
	return Rendezvous.DEFAULT_PORT


func after_each() -> void:
	for caller: Caller in callers:
		caller.socket.close(-1)


func _call_in() -> Caller:
	var caller := Caller.new()
	caller.socket.connect_to_url(url)
	callers.append(caller)
	await _until(func() -> bool: return caller.greeted)
	assert_true(caller.open(), "the relay answers")
	return caller


func _until(true_at_last: Callable) -> bool:
	var end := Time.get_ticks_msec() + PATIENCE
	while Time.get_ticks_msec() < end:
		if true_at_last.call():
			return true
		await _frames(1)
	return false


func _frames(count: int) -> void:
	for i: int in count:
		for caller: Caller in callers:
			caller.poll()
		await get_tree().process_frame


## Two callers in one room, host first.
func _pair() -> Array[Caller]:
	var host := await _call_in()
	host.socket.send(NetProtocol.room_open())
	await _until(func() -> bool: return not host.last(NetProtocol.Type.ROOM_OK).is_empty())
	var code := String(host.last(NetProtocol.Type.ROOM_OK).get("code", ""))
	var guest := await _call_in()
	guest.socket.send(NetProtocol.room_join(code))
	await _until(func() -> bool: return not guest.last(NetProtocol.Type.ROOM_PEER).is_empty())
	assert_true(guest.last(NetProtocol.Type.ROOM_PEER).get("present", false), "paired")
	return [host, guest]


func test_only_this_computer_is_listened_to_unless_told() -> void:
	assert_eq(relay.bind, "127.0.0.1")


func test_what_one_seat_says_the_other_hears_unchanged() -> void:
	var pair := await _pair()
	# Types no version has yet, one of them in the range past the room messages.
	for said: PackedByteArray in [
		PackedByteArray([99, 14, 1, 2, 3]), PackedByteArray([99, 77, 4, 5]),
		NetProtocol.ping(3, 12345),
	]:
		pair[0].socket.send(said)
		assert_true(await _until(func() -> bool: return pair[1].heard.has(said)), str(said))


func test_another_version_gets_its_room_in_its_own_words() -> void:
	var caller := await _call_in()
	var ask := NetProtocol.room_open()
	ask[0] = NetProtocol.VERSION + 1
	caller.socket.send(ask)
	await _until(func() -> bool: return not caller.heard.is_empty())
	assert_eq(caller.last(NetProtocol.Type.ROOM_OK).get("as_host"), true)
	assert_eq(int(caller.heard[0][0]), NetProtocol.VERSION + 1)


func test_guessing_at_codes_ends() -> void:
	var caller := await _call_in()
	for i: int in RelayGuard.STRIKES - 1:
		caller.socket.send(NetProtocol.room_join("ZZZ%d" % (i + 2)))
	await _frames(10)
	assert_true(caller.open(), "a few wrong ones are forgiven")
	caller.socket.send(NetProtocol.room_join("nonsense"))
	assert_true(await _until(caller.gone))


func test_rubbish_outside_a_room_ends() -> void:
	var caller := await _call_in()
	for i: int in RelayGuard.STRIKES:
		caller.socket.send(PackedByteArray([i]))
	assert_true(await _until(caller.gone))


func test_a_broken_room_message_counts_as_rubbish() -> void:
	var caller := await _call_in()
	for i: int in RelayGuard.STRIKES:
		caller.socket.send(PackedByteArray([1, NetProtocol.Type.ROOM_JOIN, 60]))
	assert_true(await _until(caller.gone))


func test_a_flood_is_cut_off_and_the_other_seat_is_told() -> void:
	var pair := await _pair()
	var beside := await _pair()
	for i: int in int(RelayGuard.MESSAGES_AT_ONCE) + 400:
		if pair[1].open():
			pair[1].socket.send(PackedByteArray([1, 3]))
		if i % 200 == 0:
			beside[0].socket.send(PackedByteArray([1, 4, i / 200]))
			await _frames(1)
	assert_true(await _until(pair[1].gone))
	assert_true(await _until(func() -> bool:
		return pair[0].last(NetProtocol.Type.ROOM_PEER).get("present", true) == false))
	assert_true(pair[0].open(), "who did nothing stays")
	var arrived := beside[1].heard.filter(
		func(bytes: PackedByteArray) -> bool: return bytes[1] == 4)
	assert_eq(arrived.size(), 7, "the duel beside it lost nothing")


func test_who_takes_no_room_is_cut_off_and_who_waits_in_one_is_not() -> void:
	var idle := await _call_in()
	var host := await _call_in()
	host.socket.send(NetProtocol.room_open())
	await _until(func() -> bool: return not host.heard.is_empty())
	relay.ahead += RelayGuard.ROOMLESS_SECONDS + 1.0
	assert_true(await _until(idle.gone))
	assert_true(host.open())


func test_silence_in_a_duel_ends_it_for_the_silent_one() -> void:
	var pair := await _pair()
	relay.ahead += RelayGuard.SILENCE_SECONDS - 1.0
	pair[0].socket.send(PackedByteArray([1, 4]))
	await _frames(10)
	relay.ahead += 2.0
	assert_true(await _until(pair[1].gone))
	assert_true(pair[0].open())


func test_two_who_keep_talking_are_left_alone() -> void:
	var pair := await _pair()
	for i: int in 6:
		relay.ahead += RelayGuard.SILENCE_SECONDS * 0.5
		pair[0].socket.send(PackedByteArray([1, 4]))
		pair[1].socket.send(PackedByteArray([1, 3]))
		await _frames(5)
	var swept := Time.get_ticks_msec() + int(Rendezvous.SWEEP_SECONDS * 1500.0)
	await _until(func() -> bool: return Time.get_ticks_msec() > swept)
	assert_true(pair[0].open() and pair[1].open())


## A caller on a bare socket: he goes on talking and never reads a word, which no
## WebSocket library lets anybody do.
func test_who_stops_reading_is_cut_off_and_not_waited_for() -> void:
	var host := await _call_in()
	host.socket.send(NetProtocol.room_open())
	await _until(func() -> bool: return not host.last(NetProtocol.Type.ROOM_OK).is_empty())
	var deaf := StreamPeerTCP.new()
	deaf.connect_to_host("127.0.0.1", relay.port)
	await _until(func() -> bool:
		deaf.poll()
		return deaf.get_status() == StreamPeerTCP.STATUS_CONNECTED)
	deaf.put_data(("GET / HTTP/1.1\r\nHost: relay\r\nUpgrade: websocket\r\n"
		+ "Connection: Upgrade\r\nSec-WebSocket-Key: dGhlIHNhbXBsZSBub25jZQ==\r\n"
		+ "Sec-WebSocket-Version: 13\r\n\r\n").to_utf8_buffer())
	await _frames(10)
	_shout(deaf, NetProtocol.room_join(String(host.last(NetProtocol.Type.ROOM_OK)["code"])))
	var present := func() -> bool:
		return host.last(NetProtocol.Type.ROOM_PEER).get("present", false)
	assert_true(await _until(present), "he got his seat")

	var packet := PackedByteArray([1, 4])
	packet.resize(RelayGuard.MAX_MESSAGE_BYTES)
	# The system's own buffers swallow a few megabytes before the relay's fill.
	for i: int in 6000:
		host.socket.send(packet)
		relay.ahead += 0.15
		if i % 8 == 0:
			_shout(deaf, PackedByteArray([1, 3]))
			await _frames(1)
			if not present.call():
				break
	assert_false(present.call(), "the seat beside him is told")
	assert_true(host.open())


## One short WebSocket message by hand, under a mask of zeros.
func _shout(to: StreamPeerTCP, message: PackedByteArray) -> void:
	to.poll()
	if to.get_status() == StreamPeerTCP.STATUS_CONNECTED:
		to.put_data(PackedByteArray([0x82, 0x80 | message.size(), 0, 0, 0, 0]) + message)


func test_an_idle_room_expires_and_then_its_host() -> void:
	var host := await _call_in()
	host.socket.send(NetProtocol.room_open())
	await _until(func() -> bool: return not host.heard.is_empty())
	relay.ahead += Rendezvous.ROOM_IDLE_SECONDS + 1.0
	assert_true(await _until(func() -> bool:
		return not host.last(NetProtocol.Type.ROOM_ERROR).is_empty()))
	relay.ahead += RelayGuard.ROOMLESS_SECONDS + 1.0
	assert_true(await _until(host.gone))


func test_the_report_is_counts_and_says_nothing_of_nothing() -> void:
	assert_eq(relay.report(), "")
	var pair := await _pair()
	pair[0].socket.send(PackedByteArray([1, 4]))
	await _until(func() -> bool: return pair[1].heard.has(PackedByteArray([1, 4])))
	assert_eq(relay.report(),
		"rendezvous: 2 connected, 1 rooms, 1 duels, 1 messages, 0 cut off")
