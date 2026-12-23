extends SceneTree
## Plays many duels at once at a relay, and says how it held up.
##
##     godot --headless --path . res://scenes/rendezvous.tscn -- --port 45900 &
##     godot --headless --path . --script tools/relay_load.gd -- \
##       --url ws://127.0.0.1:45900 --duels 50 --seconds 20 --bad
##
## Nothing is fought: each pair of seats says what two seats say, as often and as long
## (docs/netplay.md), and every message carries when it was sent and which one it was.
## So a message that did not arrive, or arrived out of its turn, is counted, and the way
## through the relay is timed. One process manages about fifty duels before its own frame
## is the slow part; for a hundred start two.
##
## --bad brings, beside them, one after the other and again: a flood, a guesser, a talker
## of rubbish and one who takes no room. The duels must not notice.
##
## Only for a relay of your own. It is a load, and a stranger's server did not ask for it.

const SNAPSHOT_BYTES := 283
const INPUT_BYTES := 24
## The relay's queue at the door is eight long, and who finds it full knocks again a
## second later.
const FRAMES_A_CALL := 4
const DRAIN_FRAMES := 60

var url := "ws://127.0.0.1:45678"
var duels := 50
var seconds := 20
var bad := false

var _seats: Array[Seat] = []
var _bad: Array[Seat] = []
var _bad_gone := 0
var _bad_slowest := 0.0
var _hosts := 0
var _frame := 0
var _fighting := -1
var _late := PackedFloat32Array()


class Seat:
	extends RefCounted
	var socket := WebSocketPeer.new()
	var partner: Seat
	var hosts := false
	var greeted := false
	var ready := false
	var asked := false
	var sent := 0
	var got := 0
	var wrong := 0
	var since := 0
	var kind := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	for i: int in args.size():
		match args[i]:
			"--url":
				url = args[i + 1]
			"--duels":
				duels = int(args[i + 1])
			"--seconds":
				seconds = int(args[i + 1])
			"--bad":
				bad = true
	Engine.max_fps = 60


func _process(_delta: float) -> bool:
	_frame += 1
	if _hosts < duels and _frame % FRAMES_A_CALL == 0:
		_hosts += 1
		_seats.append(_dial(true))
	for seat: Seat in _seats.duplicate():
		_listen(seat)
	if _fighting < 0:
		if _frame % 60 == 0: # silence in a full room is a player who is gone
			for seat: Seat in _seats:
				if seat.ready:
					seat.socket.send(NetProtocol.ping(0, 0))
		var ready := _seats.filter(func(seat: Seat) -> bool: return seat.ready).size()
		if ready == duels * 2:
			_fighting = _frame
			print("%d duels are seated" % duels)
		elif _frame > 60 * 60:
			print("FAIL  only %d of %d seats were filled in a minute" % [ready, duels * 2])
			quit(1)
		return false
	var at := _frame - _fighting
	if at < seconds * 60:
		for seat: Seat in _seats:
			_speak(seat, at)
		if bad:
			_misbehave()
	elif at > seconds * 60 + DRAIN_FRAMES:
		_judge()
	return false


func _dial(hosts: bool) -> Seat:
	var seat := Seat.new()
	seat.hosts = hosts
	seat.since = Time.get_ticks_msec()
	seat.socket.connect_to_url(url)
	return seat


func _listen(seat: Seat) -> void:
	seat.socket.poll()
	if seat.hosts and seat.greeted and not seat.asked:
		seat.asked = true
		seat.socket.send(NetProtocol.room_open())
	while seat.socket.get_available_packet_count() > 0:
		var bytes := seat.socket.get_packet()
		if not seat.greeted:
			seat.greeted = true # the engine's own first word
		elif bytes[1] == NetProtocol.Type.ROOM_OK and seat.hosts:
			seat.partner = _dial(false)
			seat.partner.partner = seat
			seat.partner.set_meta("code", NetProtocol.decode(bytes)["code"])
			_seats.append(seat.partner)
		elif bytes[1] == NetProtocol.Type.ROOM_PEER:
			seat.ready = bytes[2] != 0
		elif bytes[1] == NetProtocol.Type.SNAPSHOT or bytes[1] == NetProtocol.Type.INPUT:
			seat.wrong += int(bytes.decode_u32(2) != seat.got)
			seat.got += 1
			_late.append((Time.get_ticks_usec() - bytes.decode_u64(6)) / 1000.0)
	if not seat.hosts and seat.greeted and not seat.asked:
		seat.asked = true
		seat.socket.send(NetProtocol.room_join(String(seat.get_meta("code"))))


func _speak(seat: Seat, at: int) -> void:
	if seat.hosts and at % 2 != 0:
		return
	if seat.socket.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return
	var bytes := PackedByteArray()
	bytes.resize(SNAPSHOT_BYTES if seat.hosts else INPUT_BYTES)
	bytes[0] = NetProtocol.VERSION
	bytes[1] = NetProtocol.Type.SNAPSHOT if seat.hosts else NetProtocol.Type.INPUT
	bytes.encode_u32(2, seat.sent)
	bytes.encode_u64(6, Time.get_ticks_usec())
	seat.socket.send(bytes)
	seat.sent += 1


func _misbehave() -> void:
	while _bad.size() < 4:
		var seat := _dial(false)
		seat.kind = _bad.size()
		_bad.append(seat)
	for i: int in _bad.size():
		var seat := _bad[i]
		seat.socket.poll()
		match seat.socket.get_ready_state():
			WebSocketPeer.STATE_OPEN:
				match seat.kind:
					0:
						for n: int in 200:
							seat.socket.send(NetProtocol.ping(n, n))
					1:
						seat.socket.send(NetProtocol.room_join("ZZZZ"))
					2:
						seat.socket.send(PackedByteArray([255]))
			WebSocketPeer.STATE_CLOSED:
				_bad_gone += 1
				_bad_slowest = maxf(
					_bad_slowest, (Time.get_ticks_msec() - seat.since) / 1000.0)
				var next := _dial(false)
				next.kind = seat.kind
				_bad[i] = next


func _judge() -> void:
	var sent := 0
	var got := 0
	var wrong := 0
	for seat: Seat in _seats:
		sent += seat.sent
		got += seat.got
		wrong += seat.wrong
	_late.sort()
	print("%d messages sent, %d lost, %d out of turn" % [sent, sent - got, wrong])
	if not _late.is_empty():
		print("through the relay: half within %.1f ms, 99 of 100 within %.1f, worst %.1f" % [
			_late[_late.size() / 2], _late[_late.size() * 99 / 100], _late[-1],
		])
	if bad:
		print("%d misbehaved and were cut off, the slowest after %.1f s"
			% [_bad_gone, _bad_slowest])
	var fine := sent > 0 and sent == got and wrong == 0 and (not bad or _bad_gone > 0)
	print("PASS" if fine else "FAIL")
	quit(0 if fine else 1)
