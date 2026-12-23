extends "res://scripts/duel/match_scene.gd"
## The tug of war between two devices: lobby, connection, then the same match
## as the local mode with a NetSession stepping it.
##
## On a desktop two players share one keyboard (the local Duel). Two players do
## not fit on one phone, so on a phone each plays on their own and the phones
## are paired here: one hosts and shows a one-number code, the other types it
## (scripts/net/lan_code.gd), or both use a relay room.
##
## Everything the match looks like -- zones, fighters, gore, the dusk over the
## last rooms, the camera -- is the parent scene's. This file only adds the
## lobby, the transport and the session, in the shape the retired round duel's
## online scene first used.
##
## WHO STEPS THE MATCH
##   in the lobby   nobody: the fighters stand on their marks
##   online         NetSession.poll(), from _physics_process. It may step the
##                  match twice in a frame to catch up, or not at all to let the
##                  host come to it, and it rewinds and replays whenever the host
##                  corrects it -- which is why DuelMatch.step() takes its inputs
##                  as arguments. tests/match_net_test.gd plays exactly this.
##   local          the parent, from two keyboard seats, if the lobby's local
##                  option is chosen or a connection fails
##   meanwhile      the parent, from this player and a DuelCpu, while the relay
##                  looks for a duel. Somebody comes, and it is over at once
##
## A DUEL WITH A STRANGER
## FIND A DUEL waits on the relay. Until the two are seated either may leave, and the one
## who is left has done nothing but wait, and goes on waiting; after that a duel found is
## as any other. Going back is always one step: the computer's duel to the page that
## waits, that page to the list.

@onready var lobby: DuelLobby = $LobbyLayer/Lobby

## How long after a duel is found SWORD does not leave it: the player may be in the
## middle of a fight with the computer, and swinging.
const SWORD_GRACE := 1.0

var transport: WsTransport
var session: NetSession

var _online := false
var _local := false
## The seat this phone was given, once seated; -1 before and after.
var _my_slot := -1
## The other player's look as received in the handshake and checked against
## this build's options; null before seating, after leaving, and in the lobby.
var _their_look: CharacterLook = null
## The relay a duel is being looked for on, or was found on; "" for every other way in.
var _finding := ""
## The computer to fight meanwhile; null when nobody does.
var _cpu: DuelCpu = null
## The other player went, as opposed to the line failing or the two not suiting.
var _other_left := false
## Seconds since a duel was found.
var _found_for := 0.0


func _ready() -> void:
	super._ready()
	hud.footer = "WAITING FOR A SECOND PLAYER"
	# Round one is announced when there is a second player to fight it.
	hud.announce_round(0)
	lobby.host_room_requested.connect(_host_room)
	lobby.join_room_requested.connect(_join_room)
	lobby.find_requested.connect(_find_duel)
	lobby.meanwhile_requested.connect(_fight_meanwhile)
	lobby.host_direct_requested.connect(_host_direct)
	lobby.join_direct_requested.connect(_join_direct)
	lobby.local_requested.connect(_play_locally)
	lobby.back_requested.connect(_to_menu)
	# The rope and its captions belong to a duel, and there is none behind the
	# lobby: they showed through its title.
	hud.visible = not lobby.visible
	lobby.visibility_changed.connect(func() -> void: hud.visible = not lobby.visible)
	_pair_from_arguments()


## `--host`, `--join=CODE` or `--find=RELAY` in the user arguments skip the lobby's
## taps: for two desktop windows, and for checking the whole path -- lobby, code,
## connection, seating -- between two processes without touching a screen.
func _pair_from_arguments() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg == "--host":
			lobby._on_host_direct()
		elif arg.begins_with("--find="):
			lobby.relay_url = arg.trim_prefix("--find=")
			lobby._on_find()
		elif arg.begins_with("--join="):
			var target := LanCode.resolve(arg.trim_prefix("--join="), LanCode.my_address())
			lobby.show_busy("CONNECTING TO %s..." % target)
			_join_direct(target)


func _physics_process(delta: float) -> void:
	if _online:
		# NetSession.poll() pumps the transport, steps, rewinds and replays.
		session.poll()
		if session == null:
			return
		_follow_the_match()
		if session.stage == NetSession.Stage.ENDED:
			_part(session.status_detail)
		elif _finding != "" and _my_slot < 0:
			_wait_to_be_seated(delta)
		else:
			_drive_online_menu(delta)
		return

	if _local:
		super._physics_process(delta)
		return

	# Still in the lobby. A relay room needs its transport pumped before there
	# is any session to do it, or ROOM_OK never arrives.
	if transport != null:
		var net := transport # any news may put it away, and it is still talking
		net.poll()
		if _online:
			return # it just did, and the next frame is the session's
	if _cpu != null:
		super._physics_process(delta)
		return
	var thumbs := lobby.thumb_labels()
	TouchControls.label(self, thumbs[0], thumbs[1])
	# Nothing to stop in the lobby. Back is read even while a field is being
	# typed in -- it is how a phone leaves one -- but PAUSE is not: P is a
	# letter as well as a key that pauses.
	_went_away()
	var back := _back_asked
	_back_asked = false
	if back:
		_lobby_back()
		return
	if lobby.is_typing():
		return
	lobby.drive()
	# Enter is SWORD as well as the GUI's accept: pressed on a row, it is the
	# row's, never also a step back.
	var sword := DuelLobby.pressed_alone(&"attack", &"ui_accept")
	if Input.is_action_just_pressed("pause"):
		_lobby_back()
	elif sword:
		if lobby.page == DuelLobby.Page.BUSY:
			_offer_fallback("gave up waiting")
		else:
			_lobby_back()


## Back one step from the lobby: a text page to its list, the list to the
## duel page.
func _lobby_back() -> void:
	if lobby.page == DuelLobby.Page.MENU:
		_to_menu()
	elif lobby.page == DuelLobby.Page.FINDING:
		_offer_fallback("gave up waiting")
	else:
		lobby.show_menu()


## --- the menu, online ---------------------------------------------------------
##
## The match cannot stop: the other phone is still stepping it, and the frame
## this one is on is the host's. So the menu has no restart -- KEEP FIGHTING,
## LEAVE MATCH, QUIT TO TITLE -- over a lighter scrim, its heading says the
## match goes on, and while it is up this phone sends no input at all
## (_local_bits()): the fighter stands where he was, as he would if the
## player put the phone down. Leaving, by either row, is the session's own
## shutdown, which says BYE, so the other phone hears "the other player left"
## and goes back to its lobby rather than timing out on a silent socket. Once
## the match is over there is no rematch to offer -- both phones would have
## to agree to it -- so SWORD or PAUSE leaves.

func menu_rows() -> Array[Dictionary]:
	if _cpu != null:
		var rows := super()
		rows[2]["title"] = "BACK TO WAITING"
		return rows
	return [
		{"id": &"resume", "title": "KEEP FIGHTING", "enabled": true},
		{"id": &"leave", "title": "LEAVE MATCH", "enabled": true},
		{"id": &"title", "title": "QUIT TO TITLE", "enabled": true},
	]


func over_jump_label() -> String:
	return super() if _cpu != null else ""


func _drive_online_menu(delta: float) -> void:
	_label_thumbs()
	var pause := _pause_pressed()
	# The other phone is still stepping the match, and the host's simulation
	# must never wait on this one: losing the screen opens nothing here. The
	# fighter stands still while the app is away, as if the phone were put
	# down, because nothing is sent from a phone that is not running.
	_went_away()
	var over := fight.phase == DuelMatch.Phase.MATCH_OVER
	if over:
		menu.close()
		hud.footer = "SWORD OR PAUSE TO LEAVE"
		if pause or Input.is_action_just_pressed("attack"):
			_to_menu()
		return
	if pause:
		if menu.is_open():
			menu.close()
		else:
			menu.title = "THE MATCH GOES ON"
			menu.scrim = 0.5
			menu.open(menu_rows())
		_label_thumbs()
		return
	menu.step(delta)


## This phone's byte for the frame: nothing while the menu is up.
func _local_bits() -> int:
	if menu != null and menu.is_open():
		return 0
	# And not the press that chose KEEP FIGHTING, while it is still down.
	if _held_over:
		if _menu_press_held():
			return 0
		_held_over = false
	return PlayerInput.bits_from_actions("")


## --- finding a duel ----------------------------------------------------------

func _find_duel(relay_url: String) -> void:
	_begin(func(net: WsTransport) -> Error: return net.find_duel(relay_url))
	if transport != null:
		_finding = relay_url


func _fight_meanwhile() -> void:
	var level := DuelChoice.open(choice_path).level
	_cpu = DuelCpu.new(1, level, Time.get_ticks_usec())
	_held_over = true
	dress_fighters()
	hud.your_slot = 0
	hud.seat_tags.assign([
		PackedStringArray(["YOU"]), PackedStringArray(["CPU", DuelBrain.level_name(level)]),
	])
	lobby.visible = false
	_rematch()


## Puts the match back on its marks with nobody in it, as the lobby found it.
func _end_meanwhile() -> void:
	if _cpu == null:
		return
	_cpu = null
	menu.close()
	hud.your_slot = -1
	hud.seat_tags.clear()
	super._rematch()
	hud.announce_round(0)
	hud.footer = "WAITING FOR A SECOND PLAYER"
	dress_fighters()
	lobby.visible = true


func _found(as_host: bool) -> void:
	_end_meanwhile()
	# A match fought before this one may have been left where it stood.
	super._rematch()
	hud.announce_round(0)
	lobby.show_busy("A DUEL IS FOUND")
	GameAudio.cue("secret")
	_found_for = 0.0
	_held_over = true
	_start_session(as_host)


## Found and not seated: a moment, or as long as the other side takes to be given up on.
func _wait_to_be_seated(delta: float) -> void:
	_found_for += delta
	_went_away()
	var thumbs := lobby.thumb_labels()
	TouchControls.label(self, thumbs[0], thumbs[1])
	if _pause_pressed() or (
			_found_for > SWORD_GRACE and Input.is_action_just_pressed("attack")):
		_offer_fallback("gave up waiting")


## The session is over. Who never got as far as a duel with a stranger goes on looking for
## one; anybody else is told why, over the list.
func _part(reason: String) -> void:
	if _finding != "" and _my_slot < 0 and _other_left:
		var relay_url := _finding
		lobby.show_finding()
		_find_duel(relay_url)
	else:
		_offer_fallback(reason)


## What a session says of itself, a moment after it said it: by then it may be another's.
func _part_from(reason: String, from: int) -> void:
	if session != null and session.get_instance_id() == from:
		_part(reason)


func seat_name(slot: int) -> String:
	if _cpu != null:
		return "YOU" if slot == 0 else "CPU"
	return super(slot)


## Against the computer, as match_cpu.gd does it; else the two keyboard seats.
func _step() -> void:
	if _cpu == null:
		super()
		return
	var theirs := _cpu.next_bits()
	fight.step(PlayerInput.bits_from_actions(""), theirs)
	_cpu.watch(fight)


func _rematch() -> void:
	super()
	if _cpu != null:
		_cpu.reset(Time.get_ticks_usec())
		_cpu.watch(fight)
		hud.footer = "STILL LOOKING FOR A DUEL  ·  " + PLAY_FOOTER


## --- opening a connection ---------------------------------------------------

func _host_room(relay_url: String) -> void:
	_begin(func(net: WsTransport) -> Error: return net.join_room(relay_url, ""))


func _join_room(relay_url: String, code: String) -> void:
	_begin(func(net: WsTransport) -> Error: return net.join_room(relay_url, code))


func _host_direct(port: int) -> void:
	_begin(func(net: WsTransport) -> Error: return net.host(port), true)


func _join_direct(url: String) -> void:
	_begin(func(net: WsTransport) -> Error: return net.join(url), false)


## `as_host` is known up front for a direct connection; for a relayed one it
## arrives with the room, so the session is not started until then.
func _begin(open: Callable, as_host: Variant = null) -> void:
	_teardown()
	transport = WsTransport.new()
	transport.link_changed.connect(_on_link_changed)
	transport.room_assigned.connect(_on_room_assigned)
	var err: Error = open.call(transport)
	if err != OK:
		_offer_fallback(transport.detail)
		return
	if as_host != null:
		_start_session(bool(as_host))


func _on_room_assigned(code: String, as_host: bool) -> void:
	if _finding != "":
		_found(as_host)
		return
	lobby.show_room(code, as_host)
	if session == null:
		_start_session(as_host)


func _start_session(as_host: bool) -> void:
	session = NetSession.new()
	# One player per device: the unsuffixed actions, which the keyboard, a
	# gamepad and the touch controls all drive.
	session.local_input = _local_bits
	# Sent once, in the handshake, so the other phone can draw this player as
	# they chose. Player one's look: a phone is one player.
	session.local_look = _my_look().to_ids()
	session.desync_detected.connect(_on_desync)
	session.handshake_complete.connect(_on_seated)
	# Deferred: these fire from inside session.poll(), and tearing the session
	# and its socket down there left poll() running on a closed transport --
	# a crash every time the other player closed the app.
	var id := session.get_instance_id()
	session.link_failed.connect(_part_from.bind(id), CONNECT_DEFERRED)
	session.peer_departed.connect(func() -> void: _other_left = true)
	session.peer_departed.connect(
		_part_from.bind("the other player left", id), CONNECT_DEFERRED)
	session.start(transport, fight, as_host)
	hud.session = session
	_online = true


func _on_link_changed(link: NetTransport.Link, detail: String) -> void:
	lobby.set_status(detail)
	if link == NetTransport.Link.FAILED and not _online:
		_offer_fallback(detail)


func _on_seated(slot: int) -> void:
	lobby.visible = false
	_my_slot = slot
	# Checked against this build's options by the rule the wardrobe reads its
	# own file by: a field that is missing or names nothing stays the default,
	# alone. An older build sends nothing, and its player is the prince.
	_their_look = CharacterLook.from_ids(session.remote_look if session != null else {})
	if session != null and session.remote_look_error != "":
		push_warning("the other player's look was dropped: %s" % session.remote_look_error)
	dress_fighters()
	hud.your_slot = slot
	hud.footer = "YOU ARE %s  ·  %s" % ["CRIMSON" if slot == 0 else "SEA-GREEN", PLAY_FOOTER]
	hud.announce_round(1)
	camera.setup(fight)


## --- who wears what ---------------------------------------------------------

## Online, each phone shows its own player in the look chosen on it -- player
## one's, since a phone is one player -- and the other player in the look their
## phone sent in the handshake (docs/netplay.md, "The looks"). Whatever either
## look says, dress_fighters() puts it on through FighterArt.dress(), which
## imposes the seat's colour last, so a received look cannot put a player in
## the other team's colour. Until seated, both seats are the defaults; played
## locally from the lobby, it is the one-keyboard duel's two looks.
func look_for(slot: int) -> CharacterLook:
	if _local or _cpu != null:
		return super.look_for(slot)
	if _online and _my_slot >= 0:
		if slot == _my_slot:
			return _my_look()
		if _their_look != null:
			return _their_look.duplicate_look()
	return CharacterLook.new()


func _my_look() -> CharacterLook:
	return Wardrobe.open(wardrobe_path).look(Wardrobe.PLAYER_ONE)



## --- giving up --------------------------------------------------------------

## A refused connection, a relay that is not running, a peer that walked away:
## say what happened and put the lobby back.
func _offer_fallback(reason: String) -> void:
	_teardown()
	_end_meanwhile()
	menu.close()
	lobby.visible = true
	lobby.show_menu()
	lobby.set_status(reason if reason != "" else "could not connect")
	hud.footer = "WAITING FOR A SECOND PLAYER"
	dress_fighters()


func _play_locally() -> void:
	_teardown()
	_local = true
	dress_fighters()
	lobby.visible = false
	hud.footer = "TWO PLAYERS, ONE KEYBOARD  ·  " + PLAY_FOOTER


func _teardown() -> void:
	if session != null:
		session.shutdown()
		session = null
	hud.session = null
	hud.your_slot = -1
	_my_slot = -1
	_their_look = null
	if transport != null:
		transport.close()
		transport = null
	_online = false
	_finding = ""
	_other_left = false


## Leaves cleanly: the session's shutdown says BYE before the socket closes,
## and only then does the scene go.
## From the computer's duel that is the page that waits, not the way out.
func _to_menu() -> void:
	if _cpu != null:
		_end_meanwhile()
		lobby.show_finding()
		lobby.set_status(transport.detail)
		return
	_teardown()
	super._to_menu()


## The title is no different a way out: BYE first.
func _to_title() -> void:
	_teardown()
	super._to_title()


func _exit_tree() -> void:
	_teardown()


func _on_desync(frame: int, mine: int, theirs: int) -> void:
	push_warning("match desync at frame %d: %08x vs %08x" % [frame, mine, theirs])
