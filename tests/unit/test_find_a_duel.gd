extends GutTest
## FIND A DUEL as a player has it: the real lobby and scene, against the real relay on
## this computer, with a bare transport for the stranger. Whoever leaves, and whenever,
## nobody is left in front of a page that waits for nothing.

const SCENE := "res://scenes/duel_match_online.tscn"
const PATIENCE := 900 ## physics frames to wait for anything

var _store := UserData.at("user://test_find_a_duel.cfg")
var _relay: Rendezvous
var _scene: Node
var _lobby: DuelLobby
var _strangers: Array[WsTransport] = []
var _left := 0


func before_each() -> void:
	_left = 0
	_strangers = []
	_relay = Rendezvous.new()
	for port: int in range(46870, 46920):
		var probe := TCPServer.new()
		if probe.listen(port, "127.0.0.1") == OK:
			probe.stop()
			_relay.port = port
			break
	add_child_autofree(_relay)
	_scene = (load(SCENE) as PackedScene).instantiate()
	_scene.set("wardrobe_path", _store)
	_scene.set("choice_path", _store)
	_scene.set("leave", func() -> void: _left += 1)
	add_child_autofree(_scene)
	await wait_physics_frames(3)
	_lobby = _scene.get_node(^"LobbyLayer/Lobby") as DuelLobby
	_lobby.relay_url = _url()


func after_each() -> void:
	for action: String in ["jump", "attack", "pause", "move_down"]:
		Input.action_release(action)
	for stranger: WsTransport in _strangers:
		stranger.close()
	if FileAccess.file_exists(_store):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_store))


func _url() -> String:
	return "ws://127.0.0.1:%d" % _relay.port


func _stranger() -> WsTransport:
	var stranger := WsTransport.new()
	stranger.find_duel(_url())
	_strangers.append(stranger)
	return stranger


func _until(done: Callable) -> bool:
	for i: int in PATIENCE:
		if done.call():
			return true
		for stranger: WsTransport in _strangers:
			stranger.poll()
		await wait_physics_frames(1)
	return false


func _press(action: String) -> void:
	Input.action_press(action)
	await wait_physics_frames(1)
	Input.action_release(action)
	await wait_physics_frames(1)


func _find() -> void:
	_lobby._on_find()
	assert_true(await _until(func() -> bool: return _relay._line.size() == 1), "in the line")
	assert_eq(_lobby.page, DuelLobby.Page.FINDING)


func _fight() -> DuelMatch:
	return _scene.get("fight") as DuelMatch


func _session() -> NetSession:
	return _scene.get("session") as NetSession


func test_the_page_says_whether_anybody_is_there() -> void:
	await _find()
	assert_true(await _until(func() -> bool: return _lobby._status == "nobody else is here yet"))
	var friend := WsTransport.new()
	friend.join_room(_url(), "")
	_strangers.append(friend)
	assert_true(await _until(func() -> bool: return _lobby._status == "1 other on this relay"))


func test_every_way_back_stops_the_waiting() -> void:
	for action: String in ["attack", "pause"]:
		await _find()
		await _press(action)
		assert_eq(_lobby.page, DuelLobby.Page.MENU, "%s: the list again" % action)
		assert_null(_scene.get("transport"), "%s: and no connection behind it" % action)
		assert_true(await _until(func() -> bool: return _relay._line.size() == 0),
			"%s: nobody can be paired with who has gone" % action)
	await _find()
	_scene.notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await wait_physics_frames(2)
	assert_eq(_lobby.page, DuelLobby.Page.MENU, "Android's Back")
	assert_eq(_left, 0, "one step, not two")


func test_escape_is_one_step_back_and_not_two() -> void:
	await _find()
	for down: bool in [true, false]:
		var key := InputEventKey.new()
		key.keycode = KEY_ESCAPE
		key.physical_keycode = KEY_ESCAPE
		key.pressed = down
		Input.parse_input_event(key)
		await wait_physics_frames(3)
	assert_eq(_lobby.page, DuelLobby.Page.MENU)
	assert_null(_scene.get("transport"))
	assert_eq(_left, 0)


func test_the_computer_fights_until_somebody_comes() -> void:
	await _find()
	await _press("jump")
	assert_false(_lobby.visible, "JUMP starts the fight with the computer")
	assert_eq(_scene.call("seat_name", 1), "CPU")
	assert_true(await _until(func() -> bool: return _fight().frame > 200))
	assert_ne(_fight().fighter_position(1).x, _fight().strip.start_position(1).x,
		"which does something")
	assert_eq(_relay._line.size(), 1, "still in the line")

	var stranger := _stranger()
	assert_true(await _until(func() -> bool: return _session() != null))
	assert_eq(_scene.call("seat_name", 1), DuelRules.slot_label(1), "the computer is gone")
	assert_true(_lobby.visible)
	assert_eq(_lobby.headline(), "A DUEL IS FOUND")
	assert_eq(_fight().frame, 0, "a fresh match, not the computer's")
	assert_true(await _until(stranger.has_peer))
	assert_ne(stranger.is_host_seat, _session().role == NetSession.Role.HOST, "one hosts")


func test_the_computers_duel_goes_back_to_waiting_and_that_to_the_list() -> void:
	await _find()
	await _press("jump")
	await _press("pause")
	var menu := _scene.get("menu") as PauseMenu
	assert_true(menu.is_open())
	assert_eq(menu.rows()[2]["title"], "BACK TO WAITING")
	menu.chosen.emit(&"leave")
	await wait_physics_frames(2)
	assert_eq(_left, 0)
	assert_true(_lobby.visible)
	assert_eq(_lobby.page, DuelLobby.Page.FINDING)
	assert_eq(_relay._line.size(), 1, "never out of the line")
	assert_not_null(_lobby._focused(), "and the row can be pressed again")
	await _press("attack")
	assert_eq(_lobby.page, DuelLobby.Page.MENU)


func test_two_who_do_not_know_each_other_are_seated() -> void:
	await _find()
	var stranger := _stranger()
	var far := NetSession.new()
	var duel := FarDuel.new()
	duel.like = _fight()
	autofree(duel)
	stranger.room_assigned.connect(func(_code: String, as_host: bool) -> void:
		far.start(stranger, duel, as_host))
	assert_true(await _until(func() -> bool: return int(_scene.get("_my_slot")) >= 0))
	assert_false(_lobby.visible)
	assert_ne(far.role, _session().role)


func test_a_stranger_who_goes_before_the_duel_is_waited_past() -> void:
	await _find()
	for politely: bool in [true, false]:
		await _goes_before_the_duel(politely)
	_stranger()
	assert_true(await _until(func() -> bool: return _session() != null), "and found again")


## With a goodbye, or as a phone out of battery goes.
func _goes_before_the_duel(politely: bool) -> void:
	var stranger := _stranger()
	assert_true(await _until(func() -> bool: return _session() != null))
	if politely:
		assert_true(await _until(stranger.has_peer))
		stranger.send(NetProtocol.bye(NetProtocol.Bye.QUIT))
		# Closed in the same breath the relay sees them gone before it reads the word.
		await wait_physics_frames(5)
		stranger.close()
	else:
		stranger._peer.get_peer(WsTransport.RELAY_PEER).close(-1)
	_strangers.clear()
	assert_true(await _until(func() -> bool:
		return _session() == null and _relay._line.size() == 1), "back in the line, unasked")
	assert_eq(_lobby.page, DuelLobby.Page.FINDING)


func test_a_duel_just_found_can_be_left() -> void:
	for action: String in ["pause", "attack"]:
		await _find()
		var stranger := _stranger()
		var told := [0]
		stranger.peer_left.connect(func() -> void: told[0] += 1)
		if action == "attack":
			await _press("jump") # the computer's duel
		assert_true(await _until(func() -> bool:
			if action == "attack":
				Input.action_release("attack")
				Input.action_press("attack")
			return _session() != null))
		if action == "attack":
			Input.action_release("attack")
			await _press("attack")
			assert_not_null(_session(), "a swing at the computer does not leave it")
			_scene.set("_found_for", 5.0)
		await _press(action)
		assert_null(_session(), action)
		assert_eq(_lobby.page, DuelLobby.Page.MENU)
		assert_true(await _until(func() -> bool: return told[0] == 1),
			"%s: the stranger is told" % action)
		stranger.close()
		_strangers.clear()
		await _until(func() -> bool: return _relay._guard.connected() == 0)


func test_a_relay_that_is_not_there_or_goes_away_says_so() -> void:
	await _find()
	await _press("jump")
	_relay._cut(_relay._line._waiting.keys()[0])
	assert_true(await _until(func() -> bool: return _scene.get("transport") == null))
	assert_true(_lobby.visible)
	assert_eq(_lobby.page, DuelLobby.Page.MENU)
	assert_eq(_fight().frame, 0, "and the computer's duel is cleared away")
	assert_ne(_lobby._status, "")


## A duel with nothing in it, for the far end of a handshake.
## It answers as the scene's own does, so neither refuses the other.
class FarDuel:
	extends DuelSim
	var like: DuelMatch

	func arena_identity() -> int:
		return like.arena_identity()

	func arena_id() -> String:
		return like.arena_id()

	func set_arena(_id: String) -> bool:
		return true

	func match_length() -> int:
		return like.match_length()

	func set_match_length(_length: int) -> bool:
		return true
