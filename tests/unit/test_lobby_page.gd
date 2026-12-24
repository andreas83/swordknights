extends GutTest
## The lobby is a page of this game: set in its face, over no match HUD, and
## clear of the thumbs.
##
## It was the one screen drawn in the engine's fallback font, with the duel's
## rope and captions showing through its title. Seen to fail: with the hud line
## taken out of match_online.gd the first test goes red, with an ellipsis put
## back in a string the second does, and with _column() blind to the thumb
## buttons the third does.

const SCENE := preload("res://scenes/duel_match_online.tscn")
## The narrowest and the widest page the game is laid out for, at 180 tall.
const VIEWS: Array[Vector2] = [Vector2(240, 180), Vector2(320, 180), Vector2(400, 180)]

var _scene: Node
var _lobby: DuelLobby


func before_each() -> void:
	_scene = SCENE.instantiate()
	add_child_autofree(_scene)
	await wait_physics_frames(2)
	_lobby = _scene.get_node("LobbyLayer/Lobby") as DuelLobby


func test_the_duels_hud_is_not_behind_the_lobby() -> void:
	var hud := _scene.get(&"hud") as CanvasItem
	assert_not_null(hud, "the match has a HUD")
	assert_true(_lobby.visible, "the lobby is up first")
	assert_false(hud.visible, "and the HUD is not")
	_lobby.hide()
	assert_true(hud.visible, "a seated match shows it")
	_lobby.show()
	assert_false(hud.visible, "and going back to the lobby hides it again")


func test_every_word_on_every_page_is_in_the_games_face() -> void:
	var said := PackedStringArray([DuelLobby.TITLE])
	for row: DuelLobby.Row in _lobby._buttons:
		assert_eq(row.text, "", "the engine draws no second copy of '%s'" % row.title)
		said.append_array([row.title, row.value, row.caption])
	said.append_array([_lobby._hint, _lobby._hint_short])
	_lobby.show_finding()
	said.append_array([_lobby._headline, _lobby._hint, _lobby._buttons[0].title])
	for open: Callable in [_lobby._on_join_direct, _lobby._on_join_room, _lobby._on_edit_relay]:
		open.call()
		said.append_array([_lobby._hint, _lobby._hint_short,
			String(_lobby._field.get_meta("label", "")), _lobby._field.placeholder_text])
	_lobby.show_room("ABCD", true)
	said.append_array([_lobby._headline, _lobby._subline, _lobby._hint])
	said.append(_lobby._shorten("wss://a-relay-with-a-long-name.example.org:45678"))

	var face := UiFont.face(UiFont.Cut.TEXT)
	var checked := 0
	for words: String in said:
		for i: int in words.length():
			assert_true(face.has_char(words.unicode_at(i)),
				"'%s' has a glyph, in '%s'" % [words[i], words])
			checked += 1
	assert_gt(checked, 200, "there were words to check")
	assert_true(_lobby._field.get_theme_font("font") is FontVariation, "the field too")


func test_the_rows_are_clear_of_the_thumbs() -> void:
	var surface := _scene.get_node("TouchControls/Surface") as Control
	surface.visible = true
	for view: Vector2 in VIEWS:
		var column := _lobby._column(view)
		assert_lte(column.end.x, view.x - UiPage.JUMP_CORNER,
			"%s: the list ends short of JUMP" % view)
		var rows := _lobby._buttons.duplicate()
		_lobby.show_finding()
		rows.append_array(_lobby._buttons)
		_lobby.show_menu()
		for row: DuelLobby.Row in rows:
			var wide := UiPage.left(view) + 16.0 + UiType.width(row.title, UiFont.Cut.TEXT) \
				+ UiType.width(row.value, UiFont.Cut.MICRO)
			assert_lte(wide, column.size.x, "%s: '%s' fits its row" % [view, row.title])
	assert_eq(_lobby._buttons.size(), 8, "the longest list there is, a desktop's")
	for open: Callable in [_lobby.show_menu, _lobby.show_finding]:
		open.call()
		await wait_process_frames(2)
		var last := _lobby._buttons[-1]
		assert_lte(last.get_global_rect().end.y, UiLayout.rail(_lobby.size) - 2.0 - 11.0,
			"and '%s' ends above the line that explains it" % last.title)


## What the app dials unless told otherwise: a browser refuses anything unencrypted from a
## secure page, and Android anything in the clear.
func test_the_public_relay_is_the_default_and_encrypted() -> void:
	assert_true(DuelLobby.DEFAULT_RELAY.begins_with("wss://"), "encrypted")
	assert_lte(DuelLobby.DEFAULT_RELAY.length(), 64, "it fits the field it is typed in")
	assert_eq(_lobby.relay_url, DuelLobby.DEFAULT_RELAY)
	var shown := PackedStringArray()
	for row: DuelLobby.Row in _lobby._buttons:
		shown.append(row.value)
	assert_has(shown, "PUBLIC", "said as a word, not as an address cut short")
