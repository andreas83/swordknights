class_name DuelLobby
extends Control
## Getting two people into the same duel.
##
## Six ways in, because no single one of them works everywhere:
##
##   HOST A ROOM      opens a room on a relay and shows a four-letter code.
##                    The only option that works from a web build, which cannot
##                    listen for a connection, and the only one that works from
##                    behind a router without forwarding a port.
##   JOIN A ROOM      the other half of that.
##   FIND A DUEL      waits on the same relay for anybody else who is waiting,
##                    with the computer to fight until then.
##   HOST ON THIS WI-FI   listens on a port and shows a one-number code
##                    (scripts/net/lan_code.gd). No relay, lowest latency; needs
##                    a shared network or a forwarded port. Not on the web.
##   JOIN ON THIS WI-FI   dials that code, or any address.
##   LOCAL TWO-PLAYER no network at all. Also where you end up when a
##                    connection fails, which is why it is on this screen.
##                    Not on a phone (UiLayout.handheld()): it is the two
##                    keyboard seats, and a phone has no keyboard to share.
##
## A NOTE ON THE WIDGETS
## The rows and the text field are real Control nodes. A lobby is a form: it
## needs focus, it needs a tap target on a phone, and it needs a keyboard —
## including the on-screen one a LineEdit asks for on mobile. Re-implementing
## that by hand would be worse, not more consistent.
##
## What they look like is another matter, and is the duel page's, since this is
## the step after it (scripts/ui/duel_select.gd): the same frame (UiPage), the same
## marked row, a caption under the list, the strip on the wall beside it, all of it in
## UiType's cuts. A Row is a Button for everything but its drawing. The lobby
## was once the one screen set in the engine's fallback font, over a match HUD
## that showed through its title; the scene hides the HUD while this is up.

signal host_room_requested(relay_url: String)
signal join_room_requested(relay_url: String, code: String)
signal find_requested(relay_url: String)
## FIGHT THE COMPUTER, on the page that waits for a duel.
signal meanwhile_requested()
signal host_direct_requested(port: int)
signal join_direct_requested(url: String)
signal local_requested()
signal back_requested()

enum Page { MENU, ENTER_CODE, ENTER_ADDRESS, ENTER_RELAY, BUSY, FINDING }

## The relay that is run for this game (docs/server.md). For one of your own, start
##   godot --headless --path . res://scenes/rendezvous.tscn
## and type its address in the lobby. See docs/netplay.md.
const DEFAULT_RELAY := "wss://swordknight.moving-bytes.at/duel"

const TITLE := "ONLINE"
## From the top of the safe area: the list, the text field.
const LIST_DROP := 32.0
const FIELD_DROP := 58.0
## The one row of the page that waits for a duel, under its lozenges.
const FINDING_DROP := 108.0
const FIELD_HEIGHT := 16.0
const FIELD_WIDTH := 168.0

var relay_url := DEFAULT_RELAY
var page: Page = Page.MENU
## Seam, set before _ready: whether this is a phone, where LOCAL TWO-PLAYER
## is not offered.
var handheld := UiLayout.handheld()
## Seams, set before a page opens: where this device's LAN address comes from,
## and the port HOST ON THIS WI-FI listens on.
var my_address: Callable = LanCode.my_address
var direct_port := WsTransport.DEFAULT_PORT

var _time := 0.0
var _status := ""
## What a waiting page is for -- the code the other player types -- kept apart
## from _status, which the transport rewrites with every change of link. Both
## once shared one line, and the transport's "listening on port 45678",
## arriving in the same call that opened the port, wrote over the host's code
## before a single frame showed it: two phones, and nothing to type.
var _headline := ""
var _subline := ""
var _hint := ""
## The hint for a rail with the thumb buttons over its right end.
var _hint_short := ""
var _rows: VBoxContainer
var _field: LineEdit
var _field_row: HBoxContainer
var _buttons: Array[Row] = []
var _wall: MenuWall


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build()
	show_menu()


func _process(delta: float) -> void:
	_time += delta
	_lay_out()
	queue_redraw()


## --- pages ------------------------------------------------------------------

func show_menu() -> void:
	page = Page.MENU
	_hint = "UP / DOWN TO CHOOSE   ·   JUMP TO SELECT   ·   SWORD TO GO BACK"
	_hint_short = "JUMP TO SELECT"
	# Same Wi-Fi first: two phones in one room is the common case, and it needs
	# nothing running anywhere. A relay room is for players who are apart.
	var rows: Array[Array] = [
		["HOST ON THIS WI-FI", _on_host_direct, "SHOWS A CODE FOR THE OTHER PHONE"],
		["JOIN ON THIS WI-FI", _on_join_direct, "TYPE THE CODE ON THE HOST'S SCREEN"],
		["FIND A DUEL", _on_find, "ANYBODY ELSE WHO IS WAITING ON THE RELAY"],
		["HOST A ROOM", _on_host_room, "FOR PLAYERS APART, THROUGH THE RELAY"],
		["JOIN A ROOM", _on_join_room, "TYPE THE HOST'S FOUR LETTERS"],
		["LOCAL TWO-PLAYER", _on_local, "TWO PLAYERS, ONE KEYBOARD"],
		["RELAY", _on_edit_relay, "THE SERVER A ROOM IS OPENED ON", _shorten(relay_url)],
		["BACK", _on_back, "TO THE DUEL PAGE"],
	]
	if not WsTransport.new().supports_hosting():
		# A web build cannot accept a connection. Saying so beats offering it.
		rows[0] = ["HOST ON THIS WI-FI", Callable(), "", "NOT ON WEB"]
	if handheld:
		rows.assign(rows.filter(func(row: Array) -> bool: return row[1] != _on_local))
	_set_rows(rows)
	_field_row.visible = false


## A text page: one field, confirm and cancel.
func _show_field(
	next: Page, label: String, value: String, placeholder: String,
	limit: int, uppercase: bool, hint: String, hint_short: String
) -> void:
	page = next
	_hint = hint
	_hint_short = hint_short
	_status = ""
	_set_rows([])
	_field_row.visible = true
	_field.max_length = limit
	_field.placeholder_text = placeholder
	_field.text = value
	_field.set_meta("label", label)
	_field.set_meta("uppercase", uppercase)
	_field.grab_focus()
	_field.caret_column = _field.text.length()


## The small line under the page: what the link is doing now. It never
## touches the headline.
func set_status(text: String) -> void:
	_status = text
	queue_redraw()


## Shown while a connection is being made, with nothing to press but escape.
## `headline` is drawn large and stays until the page changes; `subline` sits
## under it. SWORD gives up and puts the list back
## (DuelMatchOnline._offer_fallback()); it once said it played locally, which
## it never did, and on a phone could not have.
func show_busy(headline: String, subline: String = "") -> void:
	page = Page.BUSY
	_headline = headline
	_subline = subline
	_status = ""
	_hint = "SWORD TO GIVE UP WAITING"
	_hint_short = _hint
	_set_rows([])
	_field_row.visible = false


## Waiting for a stranger. A BUSY page with one thing to do on it, and the same way out.
func show_finding() -> void:
	show_busy("LOOKING FOR A DUEL")
	page = Page.FINDING
	_hint = "JUMP TO SELECT   ·   SWORD TO GIVE UP WAITING"
	_set_rows([["FIGHT THE COMPUTER", meanwhile_requested.emit, ""]])


## A relay's room, once it has one: the code is the headline for the host, who
## has to read it out, and for the guest, who typed it.
func show_room(code: String, as_host: bool) -> void:
	show_busy("ROOM %s" % code, "TELL THE OTHER PLAYER" if as_host else "CONNECTED")


## What the waiting page says in large letters, "" off it.
func headline() -> String:
	return _headline if page == Page.BUSY or page == Page.FINDING else ""


func is_typing() -> bool:
	return _field_row.visible and _field.has_focus()


## --- thumbs -----------------------------------------------------------------
##
## The rows are real Buttons, so the keyboard's arrows and Enter and a pad's
## A already move and press them through the GUI's own ui_* actions. The
## touch stick and the JUMP button press the game's actions instead, which
## the GUI never sees -- so on a phone the stick did nothing here and JUMP did
## nothing, and the only way in was to tap a row. drive() reads the game's
## actions and moves the focus and presses the focused row, but only for a
## press the GUI did not also get: Space is both `jump` and `ui_accept`, and
## pressing a row twice would open two connections.

## Steps the focus with the stick and presses the focused row with JUMP. The
## scene calls it once a frame while the lobby is up and nothing is typed.
func drive() -> void:
	if page != Page.MENU and page != Page.FINDING:
		return
	if pressed_alone(&"move_down", &"ui_down"):
		_step_focus(1)
	elif pressed_alone(&"move_up", &"ui_up"):
		_step_focus(-1)
	if pressed_alone(&"jump", &"ui_accept"):
		var focused := _focused()
		if focused != null and not focused.disabled:
			focused.pressed.emit()


## What the two thumb buttons do on the page now (TouchControls.set_labels()).
func thumb_labels() -> PackedStringArray:
	match page:
		Page.MENU, Page.FINDING:
			return PackedStringArray(["SELECT", "BACK"])
		Page.BUSY:
			# Sword gives up waiting, back to the list.
			return PackedStringArray(["", "BACK"])
		_:
			return PackedStringArray(["", "BACK"])


## Whether `action` was pressed this frame and the GUI's `twin` was not, so a
## key bound to both is left to the GUI.
static func pressed_alone(action: StringName, twin: StringName) -> bool:
	return Input.is_action_just_pressed(action) and not Input.is_action_just_pressed(twin)


func _focused() -> Row:
	for button: Row in _buttons:
		if button.has_focus():
			return button
	return null


func _step_focus(by: int) -> void:
	var open: Array[Row] = []
	for button: Row in _buttons:
		if not button.disabled:
			open.append(button)
	if open.is_empty():
		return
	var at := open.find(_focused())
	open[wrapi(at + by, 0, open.size()) if at >= 0 else 0].grab_focus()


## --- row handlers -----------------------------------------------------------

func _on_host_room() -> void:
	show_busy("OPENING A ROOM...")
	host_room_requested.emit(relay_url)


func _on_find() -> void:
	show_finding()
	find_requested.emit(relay_url)


func _on_join_room() -> void:
	_show_field(
		Page.ENTER_CODE, "ROOM CODE", "", "ABCD", NetProtocol.CODE_LENGTH, true,
		"TYPE THE %d-LETTER CODE   ·   ENTER TO JOIN" % NetProtocol.CODE_LENGTH,
		"ENTER TO JOIN"
	)


func _on_host_direct() -> void:
	# The code is what the other phone types; the full address is for a
	# desktop, or a network where the two do not share the first three numbers.
	var address: String = my_address.call()
	if address == "":
		show_busy("NO WI-FI ADDRESS", "LISTENING ON PORT %d" % direct_port)
	else:
		show_busy(
			"CODE %s" % LanCode.code_for(address),
			"TYPE IT ON THE OTHER PHONE   ·   OR %s" % address
		)
	host_direct_requested.emit(direct_port)


func _on_join_direct() -> void:
	_show_field(
		Page.ENTER_ADDRESS, "HOST CODE", "", "23", 64, false,
		"THE CODE ON THE HOST'S SCREEN, OR ITS ADDRESS   ·   ENTER TO CONNECT",
		"ENTER TO CONNECT"
	)


func _on_edit_relay() -> void:
	_show_field(
		Page.ENTER_RELAY, "RELAY ADDRESS", relay_url, DEFAULT_RELAY, 64, false,
		"THE RENDEZVOUS SERVER   ·   ENTER TO SAVE", "ENTER TO SAVE"
	)


func _on_local() -> void:
	local_requested.emit()


func _on_back() -> void:
	back_requested.emit()


func _submit_field() -> void:
	var value := _field.text.strip_edges()
	match page:
		Page.ENTER_CODE:
			var code := value.to_upper()
			if not NetProtocol.is_room_code(code):
				set_status("'%s' IS NOT A ROOM CODE" % code)
				return
			show_busy("JOINING ROOM %s..." % code)
			join_room_requested.emit(relay_url, code)
		Page.ENTER_ADDRESS:
			if value == "":
				set_status("ENTER AN ADDRESS")
				return
			var target := LanCode.resolve(value, my_address.call())
			show_busy("CONNECTING TO %s..." % target)
			join_direct_requested.emit(target)
		Page.ENTER_RELAY:
			relay_url = value if value != "" else DEFAULT_RELAY
			set_status("RELAY SET")
			show_menu()
		_:
			pass


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.is_pressed() and not event.is_echo()):
		return
	var key := event as InputEventKey
	# Escape is PAUSE too, and the scene, which has a connection to end, answers that.
	if key.keycode == KEY_ESCAPE and page != Page.MENU and page != Page.FINDING:
		show_menu()
		accept_event()


## --- building ---------------------------------------------------------------

func _build() -> void:
	_wall = MenuWall.install(self)
	_rows = VBoxContainer.new()
	_rows.name = "Rows"
	_rows.add_theme_constant_override("separation", 0)
	add_child(_rows)

	_field_row = HBoxContainer.new()
	_field_row.name = "Field"
	add_child(_field_row)

	_field = LineEdit.new()
	_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_field.custom_minimum_size.y = FIELD_HEIGHT
	_field.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_field.add_theme_font_override("font", UiType.face(UiFont.Cut.TEXT))
	_field.add_theme_font_size_override("font_size", UiType.SIZE[UiFont.Cut.TEXT])
	_field.add_theme_color_override("font_color", UiTone.text)
	_field.add_theme_color_override(
		"font_placeholder_color", UiTone.with_alpha(UiTone.text, 0.3)
	)
	_field.add_theme_color_override("caret_color", UiTone.lit)
	_field.add_theme_stylebox_override("normal", _box(0.45, 0.4))
	_field.add_theme_stylebox_override("focus", _box(0.6, 0.85))
	_field.text_submitted.connect(func(_t: String) -> void: _submit_field())
	_field_row.add_child(_field)


## Each row is `[title, handler, caption]`, with what it is set to after them
## for one that is set to something. No handler is a row that says why not.
func _set_rows(rows: Array[Array]) -> void:
	for child: Node in _rows.get_children():
		child.queue_free()
	_buttons.clear()

	for row: Array in rows:
		var button := Row.new()
		button.title = String(row[0])
		button.accessibility_name = button.title
		button.caption = String(row[2])
		button.value = String(row[3]) if row.size() > 3 else ""
		var handler: Callable = row[1]
		if handler.is_valid():
			button.pressed.connect(handler)
		else:
			button.disabled = true
			button.focus_mode = Control.FOCUS_NONE
		_rows.add_child(button)
		_buttons.append(button)

	_lay_out()
	for button: Row in _buttons:
		if not button.disabled:
			button.grab_focus()
			break


static func _box(ink_alpha: float, edge_alpha: float) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = UiTone.with_alpha(UiTone.ground, ink_alpha)
	box.set_content_margin_all(3.0)
	box.border_width_bottom = 1
	box.border_color = UiTone.with_alpha(UiTone.dim, edge_alpha)
	return box


## The list's column: the page's, which is clear of the thumb buttons.
func _column(view: Vector2) -> Rect2:
	return UiPage.column(view)


func _lay_out() -> void:
	var column := _column(size)
	var drop := FINDING_DROP if page == Page.FINDING else LIST_DROP
	_rows.position = Vector2(0.0, column.position.y + drop)
	_rows.size = Vector2(column.size.x, 0.0)
	var left := UiPage.left(size)
	_field_row.position = Vector2(left, column.position.y + FIELD_DROP)
	_field_row.size = Vector2(minf(FIELD_WIDTH, column.end.x - left), FIELD_HEIGHT)
	# Waiting, the code has the wall to itself.
	var places: Array[String] = []
	if headline() == "":
		places = MenuPictures.strips(DuelChoice.open().strip)
	_wall.hang(MenuWall.slices(places, UiPage.wall(size)))


func _thumbs_up() -> bool:
	# The scene's, not this page's own: the match under the lobby has them too.
	var surface: Control = null
	if owner != null:
		surface = owner.get_node_or_null(^"TouchControls/Surface") as Control
	return surface != null and surface.visible


## --- drawing ----------------------------------------------------------------

func _draw() -> void:
	var view := size
	if view.x <= 0.0:
		return
	UiPage.heading(self, view, TITLE)
	if headline() != "":
		_draw_wait(view, roundf(UiLayout.safe(view).get_center().x))
	elif _field_row.visible:
		UiType.draw_text(self, String(_field.get_meta("label", "")),
			Vector2(UiPage.left(view), _field_row.position.y - 11.0), UiFont.Cut.MICRO, UiTone.dim)

	_draw_foot(view)
	UiPage.hint(self, view, PackedStringArray([_hint, _hint_short]), _thumbs_up(),
		INF if headline() != "" else _column(view).end.x - UiPage.left(view))


## The waiting page: the code to read across a table as large as the room lets
## it be, what to do with it, and three lozenges marching, so a slow
## connection does not look like a freeze.
func _draw_wait(view: Vector2, cx: float) -> void:
	var room := UiLayout.content(view).size.x
	var y := roundf(view.y * 0.36)
	var cut := UiFont.Cut.DISPLAY
	if UiType.width(_headline, cut) > room * 0.8:
		cut = UiFont.Cut.TEXT
	UiType.draw_text(self, _headline, Vector2(cx, y), cut, UiTone.text,
		UiFont.Align.CENTER)
	# Too long for a tablet's width, it says its first half: the code is enough
	# there, and the address after the dot is for a desktop.
	var under := UiType.fit(PackedStringArray([_subline, _subline.get_slice("   ·   ", 0)]),
		room, UiFont.Cut.MICRO)
	UiType.draw_text(self, under, Vector2(cx, y + UiType.cap(cut) + 8.0),
		UiFont.Cut.MICRO, UiTone.dim,
		UiFont.Align.CENTER)
	var lit := int(_time * 2.5) % 4
	for i: int in 3:
		UiMarks.lozenge(self, Vector2(cx - 10.0 + i * 10.0, y + 42.0), 3.0,
			UiTone.with_alpha(UiTone.dim, 0.9 if i < lit else 0.25))


## The line above the hint: what the link last said, or, with nothing said,
## what the row under the cursor does.
func _draw_foot(view: Vector2) -> void:
	var words := _status.to_upper().replace("…", "...")
	var ink := UiTone.lit
	if words == "":
		var row := _focused()
		words = row.caption if row != null else ""
		ink = UiTone.dim
	UiType.draw_text(self, words, Vector2(UiPage.left(view), UiLayout.rail(view) - 11.0),
		UiFont.Cut.MICRO, ink)


func _shorten(url: String) -> String:
	if url == DEFAULT_RELAY:
		return "PUBLIC"
	var text := url.trim_prefix("ws://").trim_prefix("wss://").to_upper()
	return text if text.length() <= 22 else text.substr(0, 19) + "..."


## One row of the list: a Button to the GUI, and the duel page's row to the
## eye. Its words are its own rather than Button.text, which the engine would
## draw a second time in a face that is not the game's.
class Row extends Button:
	const HEIGHT := 15.0

	var title := ""
	## What the row is set to, at its right end; "" for one that only acts.
	var value := ""
	## What it does, for the line under the list while it has the focus.
	var caption := ""

	func _init() -> void:
		custom_minimum_size.y = HEIGHT
		focus_mode = Control.FOCUS_ALL
		for state: String in ["normal", "hover", "pressed", "focus", "disabled"]:
			add_theme_stylebox_override(state, StyleBoxEmpty.new())

	func _process(_delta: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var chosen := has_focus()
		if chosen:
			UiPage.mark(self, Rect2(Vector2.ZERO, size))
		UiType.draw_text(self, title, Vector2(UiPage.left(get_viewport_rect().size), 4.0),
			UiFont.Cut.TEXT, UiPage.ink(chosen or is_hovered(), not disabled))
		UiType.draw_text(self, value, Vector2(size.x - 8.0, 5.0), UiFont.Cut.MICRO,
			UiTone.lit if chosen else UiTone.dim, UiFont.Align.RIGHT)
