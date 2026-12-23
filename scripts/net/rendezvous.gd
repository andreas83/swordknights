class_name Rendezvous
extends Node
## A tiny WebSocket relay: pairs two players, by a four-character room code or because
## both are looking for a duel, and forwards bytes between them.
##
##     godot --headless --path . res://scenes/rendezvous.tscn -- --port 45678 --bind '*'
##
## Without --bind only this computer can reach it, which is how it stands behind a web
## server that holds the certificate (docs/server.md). '*' is every network it is on.
##
## WHY THIS EXISTS
## A browser cannot open a listening socket, so a web player can never be the
## host of a direct connection, and two web players could never meet at all.
## A relay solves that, and incidentally removes port forwarding and NAT from
## the picture for native players too: both sides dial *out* to the relay.
##
## WHAT IT IS NOT
## It is not a game server and it knows nothing about duelling. It reads only
## the ROOM_* messages, WAIT and PAIRED in NetProtocol and forwards everything else
## untouched, so the host-authoritative simulation still runs on one of the two players'
## machines. The cost is a second hop: round trip becomes player -> relay ->
## player, so put the relay somewhere between the two of you.
##
## IT ASSUMES NOTHING ABOUT WHO CALLS
## What a connection may do is RelayGuard's to say. Whoever goes over it -- floods,
## guesses at codes, talks rubbish, never takes a room, falls silent in a duel or
## stops reading -- is cut off and told nothing, and the other seat hears that the
## player left. The log is one line of counts a minute and only when something
## happened: no codes, no addresses, and nothing an attacker could make long.
##
## TWO WHO DO NOT KNOW EACH OTHER
## Who says WAIT stands in the WaitingLine, which decides who is paired and who hosts.
## A duel found there is a room like any other but for its end: nobody can come back to
## it by its code, which nobody was told, so when one seat leaves the room is closed and
## the other is told, whichever of them hosted.
##
## IT OUTLIVES THE GAME'S VERSIONS
## Room messages are read whatever version they carry and answered in the same one,
## so a new protocol version does not need a new relay. Two versions in one room is
## for the two games to notice, and they do, in their own handshake.

const DEFAULT_PORT := 45678
const LOCAL_ONLY := "127.0.0.1"
## A room with nobody in it, or one nobody ever joined, is collected.
const ROOM_IDLE_SECONDS := 600.0
const MAX_ROOMS := RelayGuard.MAX_CONNECTIONS
## What may wait to be read by one player: over three seconds of a duel. Beyond it the
## connection is not slow, it is stuck.
const MAX_UNREAD_BYTES := 32 * 1024
const BUFFER_BYTES := 64 * 1024
## Codes are four characters from a 29-letter alphabet; give up well before
## exhausting the space rather than spinning.
const CODE_ATTEMPTS := 32
const SWEEP_SECONDS := 1.0
const REPORT_SECONDS := 60.0
## Passes a second when it runs as a program of its own. A message waits for the next
## pass, so this is up to four milliseconds of delay against a processor left alone.
const PASSES_A_SECOND := 250

var port := DEFAULT_PORT
var bind := LOCAL_ONLY

var _peer: WebSocketMultiplayerPeer
var _rooms := {} # code -> {host: int, guest: int, opened: float, found: bool}
var _room_of := {} # peer id -> code
var _version_of := {} # peer id -> the protocol version it speaks
var _guard := RelayGuard.new()
var _line := WaitingLine.new()
var _rng := RandomNumberGenerator.new()
var _sweep := 0.0
var _report := 0.0
var _passed_on := 0
var _cut_off := 0


func _ready() -> void:
	_parse_args()
	if get_tree().current_scene == self:
		Engine.max_fps = PASSES_A_SECOND
	if listen() != OK:
		get_tree().quit(1)


func listen() -> Error:
	_rng.randomize()
	_peer = WebSocketMultiplayerPeer.new()
	_peer.inbound_buffer_size = BUFFER_BYTES
	_peer.outbound_buffer_size = BUFFER_BYTES
	var err := _peer.create_server(port, bind)
	if err != OK:
		push_error("rendezvous: could not listen on %s port %d (%d)" % [bind, port, err])
		_peer = null
		return err
	_peer.peer_connected.connect(_on_peer_connected)
	_peer.peer_disconnected.connect(_on_peer_disconnected)
	print("rendezvous listening on %s port %d — room codes are %d characters"
		% [bind, port, NetProtocol.CODE_LENGTH])
	return OK


func _process(delta: float) -> void:
	if _peer == null:
		return
	_peer.poll()

	while _peer.get_available_packet_count() > 0:
		# get_packet_peer() must be read before get_packet().
		var from := _peer.get_packet_peer()
		var bytes := _peer.get_packet()
		if not _guard.knows(from):
			continue # cut off with messages still in the queue
		if _guard.spend(from, bytes.size(), now()):
			_handle(from, bytes)
		else:
			_cut(from)

	_sweep += delta
	if _sweep >= SWEEP_SECONDS:
		_sweep = 0.0
		for id: int in _guard.overdue(now()):
			_cut(id)
		_collect_idle_rooms()
		_tend_the_line()
	_report += delta
	if _report >= REPORT_SECONDS:
		_report = 0.0
		var line := report()
		if line != "":
			print(line)


## The last minute in counts, or nothing when there was nothing.
func report() -> String:
	if _guard.connected() + _passed_on + _cut_off == 0:
		return ""
	var duels := 0
	for room: Dictionary in _rooms.values():
		duels += int(int(room["guest"]) != 0)
	var line := ("rendezvous: %d connected, %d waiting, %d rooms, %d duels, "
		+ "%d messages, %d cut off") % [
		_guard.connected(), _line.size(), _rooms.size(), duels, _passed_on, _cut_off,
	]
	_passed_on = 0
	_cut_off = 0
	return line


## --- messages ---------------------------------------------------------------

func _handle(from: int, bytes: PackedByteArray) -> void:
	# The second byte is the type in every version. Only the room messages are the
	# relay's to read; the rest is carried unread, from a room to its other seat.
	var type := bytes[1] if bytes.size() > 1 else 0
	if type < NetProtocol.Type.ROOM_OPEN or type > NetProtocol.Type.PAIRED:
		_forward(from, bytes)
		return

	_version_of[from] = bytes[0]
	bytes[0] = NetProtocol.VERSION
	var message := NetProtocol.decode(bytes)
	if message.has("error"):
		_strike(from)
	elif type == NetProtocol.Type.ROOM_OPEN:
		_open_room(from)
	elif type == NetProtocol.Type.ROOM_JOIN:
		_join_room(from, String(message["code"]))
	elif type == NetProtocol.Type.WAIT:
		_hear_wait(from, int(message["mark"]))
	# The other room messages are the relay's to say, and it does not relay them.


func _open_room(from: int) -> void:
	_leave(from)
	if _rooms.size() >= MAX_ROOMS:
		_say(from, NetProtocol.room_error(
			NetProtocol.RoomError.TOO_MANY_ROOMS, "the relay is full, try later"
		))
		return

	var code := _free_code()
	if code == "":
		_say(from, NetProtocol.room_error(
			NetProtocol.RoomError.TOO_MANY_ROOMS, "could not find a free code"
		))
		return

	_rooms[code] = {"host": from, "guest": 0, "opened": now(), "found": false}
	_room_of[from] = code
	_guard.put(from, RelayGuard.Place.WAITING, now())
	_say(from, NetProtocol.room_ok(code, true))


## A code no room has, or "" when none turned up.
func _free_code() -> String:
	for i: int in CODE_ATTEMPTS:
		var candidate := NetProtocol.make_room_code(_rng)
		if not _rooms.has(candidate):
			return candidate
	return ""


func _join_room(from: int, raw: String) -> void:
	var code := raw.strip_edges().to_upper()
	if not NetProtocol.is_room_code(code):
		_say(from, NetProtocol.room_error(
			NetProtocol.RoomError.BAD_CODE, "'%s' is not a room code" % code
		))
		_strike(from)
		return
	if not _rooms.has(code):
		_say(from, NetProtocol.room_error(
			NetProtocol.RoomError.NO_SUCH_ROOM, "no room %s" % code
		))
		_strike(from)
		return

	var room: Dictionary = _rooms[code]
	if int(room["guest"]) != 0 or int(room["host"]) == from:
		_say(from, NetProtocol.room_error(
			NetProtocol.RoomError.ROOM_FULL, "room %s is full" % code
		))
		_strike(from)
		return

	_leave(from)
	room["guest"] = from
	_room_of[from] = code
	_guard.put(from, RelayGuard.Place.DUEL, now())
	_guard.put(int(room["host"]), RelayGuard.Place.DUEL, now())
	_say(from, NetProtocol.room_ok(code, false))
	# Both sides are told the room is complete, so neither has to poll for it.
	_say(from, NetProtocol.room_peer(true))
	_say(int(room["host"]), NetProtocol.room_peer(true))


## --- the line for a duel ------------------------------------------------------

func _hear_wait(from: int, mark: int) -> void:
	if mark != 0:
		if _line.has(from):
			_hear_answer(from, mark)
		# Else it crossed with the news that somebody was found, and is nothing.
		return
	if not _guard.ask_to_wait(from):
		_cut(from)
		return
	_leave(from)
	_line.join(from, int(_version_of[from]), now())
	_guard.put(from, RelayGuard.Place.LINE, now())
	_ask(from)


func _hear_answer(from: int, mark: int) -> void:
	if not _line.answer(from, mark, now()):
		_strike(from)
		return
	_guard.put(from, RelayGuard.Place.LINE, now())
	if not _line.is_measured(from):
		_ask(from) # at once: a newcomer is known in a few round trips, not seconds
		return
	# Only an answer can make anybody ready, so this is the one place to look.
	var pair := _line.next_pair(now())
	if not pair.is_empty():
		_seat(pair[0], pair[1])


## Sends a waiting player a mark to send back. Nobody can guess it, so a round trip can
## be made to look longer than it is but never shorter.
func _ask(id: int) -> void:
	var mark := _rng.randi_range(1, 0x7fffffff)
	_line.asked(id, mark, now())
	_say(id, NetProtocol.wait(mark, _guard.connected() - 1))


func _tend_the_line() -> void:
	for id: int in _line.outstayed(now()):
		_leave(id)
		_say(id, NetProtocol.room_error(NetProtocol.RoomError.NOBODY_CAME, "nobody came"))
	for id: int in _line.unasked():
		_ask(id)


func _seat(host: int, guest: int) -> void:
	var code := _free_code()
	if code == "":
		return # both go on waiting, and the next answer tries again
	_line.leave(host)
	_line.leave(guest)
	_rooms[code] = {"host": host, "guest": guest, "opened": now(), "found": true}
	for id: int in [host, guest]:
		_room_of[id] = code
		_guard.put(id, RelayGuard.Place.DUEL, now())
		_say(id, NetProtocol.paired(id == host))


func _forward(from: int, bytes: PackedByteArray) -> void:
	var other := _other_in_room(from)
	if other != 0:
		_passed_on += 1
		_send(other, bytes)
	elif not _room_of.has(from):
		_strike(from)


## --- peers ------------------------------------------------------------------

func _on_peer_connected(id: int) -> void:
	if not _guard.arrive(id, now()):
		_cut_off += 1
		_peer.disconnect_peer.call_deferred(id, true)


func _on_peer_disconnected(id: int) -> void:
	_leave(id)
	_forget(id)


func _strike(id: int) -> void:
	if not _guard.strike(id):
		_cut(id)


## Ends a connection without waiting for it to agree: one that has stopped reading
## would never answer a polite goodbye. The engine does not report a forced end, so
## what a disconnection does is done here.
func _cut(id: int) -> void:
	if not _guard.knows(id):
		return
	_cut_off += 1
	_leave(id)
	_forget(id)
	_peer.disconnect_peer(id, true)


func _forget(id: int) -> void:
	_guard.forget(id)
	_version_of.erase(id)


## Takes a peer out of its room, or out of the line, and tells whoever is left. A room
## whose host leaves is closed: the authoritative simulation was running there.
func _leave(id: int) -> void:
	if _line.has(id):
		_line.leave(id)
		_guard.put(id, RelayGuard.Place.NOWHERE, now())
	if not _room_of.has(id):
		return
	var code: String = _room_of[id]
	_room_of.erase(id)
	_guard.put(id, RelayGuard.Place.NOWHERE, now())
	if not _rooms.has(code):
		return

	var room: Dictionary = _rooms[code]
	var host := int(room["host"])
	var guest := int(room["guest"])

	if bool(room["found"]):
		var other := guest if id == host else host
		_rooms.erase(code)
		_room_of.erase(other)
		_guard.put(other, RelayGuard.Place.NOWHERE, now())
		_say(other, NetProtocol.room_peer(false))
	elif id == host:
		if guest != 0:
			_say(guest, NetProtocol.room_error(
				NetProtocol.RoomError.NO_SUCH_ROOM, "the host left room %s" % code
			))
			_room_of.erase(guest)
			_guard.put(guest, RelayGuard.Place.NOWHERE, now())
		_rooms.erase(code)
	elif id == guest:
		room["guest"] = 0
		room["opened"] = now()
		_guard.put(host, RelayGuard.Place.WAITING, now())
		_say(host, NetProtocol.room_peer(false))


func _other_in_room(id: int) -> int:
	if not _room_of.has(id):
		return 0
	var code: String = _room_of[id]
	if not _rooms.has(code):
		return 0
	var room: Dictionary = _rooms[code]
	var host := int(room["host"])
	var guest := int(room["guest"])
	if id == host:
		return guest
	return host if id == guest else 0


func _collect_idle_rooms() -> void:
	for code: String in _rooms.keys():
		var room: Dictionary = _rooms[code]
		if int(room["guest"]) != 0:
			continue
		if now() - float(room["opened"]) < ROOM_IDLE_SECONDS:
			continue
		var host := int(room["host"])
		_say(host, NetProtocol.room_error(
			NetProtocol.RoomError.NO_SUCH_ROOM, "room %s expired" % code
		))
		_room_of.erase(host)
		_guard.put(host, RelayGuard.Place.NOWHERE, now())
		_rooms.erase(code)


## Something the relay says itself, in the version the listener speaks.
func _say(to: int, bytes: PackedByteArray) -> void:
	bytes[0] = int(_version_of.get(to, NetProtocol.VERSION))
	_send(to, bytes)


func _send(to: int, bytes: PackedByteArray) -> void:
	if not _guard.knows(to):
		return
	var socket := _peer.get_peer(to)
	if socket == null or socket.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return # on its way out; the engine will say so
	if socket.get_current_outbound_buffered_amount() + bytes.size() > MAX_UNREAD_BYTES:
		_cut.call_deferred(to)
		return
	_peer.set_target_peer(to)
	_peer.put_packet(bytes)


## Seconds, by a clock a test can replace.
func now() -> float:
	return float(Time.get_ticks_msec()) / 1000.0


func _parse_args() -> void:
	var args := OS.get_cmdline_user_args()
	var i := 0
	while i < args.size():
		if args[i] == "--port" and i + 1 < args.size():
			port = int(args[i + 1])
			i += 2
		elif args[i] == "--bind" and i + 1 < args.size():
			bind = args[i + 1]
			i += 2
		else:
			i += 1
	if port <= 0 or port > 65535:
		port = DEFAULT_PORT
