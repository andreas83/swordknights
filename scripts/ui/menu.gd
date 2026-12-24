class_name MenuScene
extends Control
## The title screen: a gallery above a city, and a list of ways into it.
##
## The first ten seconds should establish the place before they establish the
## menu, so the screen is built back to front — the parallax city, a scrim, a
## loggia of horseshoe arches across the top, the floor you are standing on —
## and the list is set on that, not floated over it.
##
## Navigated with up/down and confirmed with jump, so the keyboard, a gamepad
## and the on-screen touch controls all work without any extra plumbing. Sword
## backs out of a sub-screen. Rows can be tapped, as on every page: a tap
## selects, a tap on the selected row opens it. On a phone the first thing
## anyone does with a list is touch it, and this one ignored every touch.
##
## Only the selected mode shows its subtitle. Five modes each with a caption is
## a wall of small type; one caption that moves is a list with a voice. Every
## row does one thing: it opens a page. A mode with choices to make -- the
## Adventure's chapter, the duel's way and level -- makes them on its own
## second page (ChapterSelect, DuelSelect), not on this one.
##
## A development build also asks the dev channel whether it has been
## superseded (UpdateCheck), and if so hangs a plaque from the lintel:
## UPDATE AVAILABLE · BUILD n. Tapping it hands the APK's URL to the browser,
## which downloads it and lets Android install it over this copy. The plaque is
## the one thing on this screen that is only touched, never chosen with the
## stick, because it is not a way into the game and should not sit in the list
## the stick walks. A release build never asks, so never shows it.

const BuildStamp := preload("res://scripts/core/build_stamp.gd")
## Twelve, not thirteen, since WARDROBE made it seven rows: at thirteen the
## caption under the list landed on the rail. The selection band stays 13 tall
## and overlaps its neighbours' gaps, which is invisible with one band drawn.
## It is the most a row gets: with more rows than fit at twelve -- DUEL VS CPU
## once made eight -- the pitch closes up instead (_row_pitch), never below the
## smallest that still clears a TEXT cap.
const ROW_HEIGHT := 12.0
const MIN_ROW_HEIGHT := 10.0
## Between the last row and the rail's face: the caption's gap, its cap, and
## clear stone under it.
const CAPTION_ROOM := 14.0
const COLUMN_WIDTH := 104.0
const REPEAT_DELAY := 0.26
## Depth of the lintel across the top, before its scalloped fringe.
const LINTEL_HEIGHT := 9.0
const SETTINGS_ID := "settings"
const CREDITS_ID := "credits"
const DENTIST_ID := "dentist"
## The figure editor. Like SETTINGS it is not a mode -- nothing is played there --
## so it is a row of this menu rather than an entry in ModeRegistry.
const WARDROBE_SCENE := "res://scenes/wardrobe.tscn"
## Horizontal room for the plaque's text either side of it. The touch pause and
## mute buttons, with their hit padding, take the top-right 52 units; the same
## is kept clear on the left so the plaque stays centred over the title.
const PLAQUE_CLEARANCE := 56.0
const PLAQUE_PAD := 9.0
## How far the plaque hangs below the lintel.
const PLAQUE_DROP := 7.0
## The plaque's touch target reaches this far below the top of the safe area:
## 24 of the 180 units is about 9 mm on a phone held sideways, over the usual
## 7 mm floor for a thumb. It overlaps the top of the title, which is not
## touchable, rather than shrinking.
const PLAQUE_TOUCH := 24.0
## How long the stick is ignored after a tap on a row: the same thumb is now
## on the floating stick, and a wobble in the tap is not a second move.
const TAP_HOLD := 0.42

var _index := 0
var _time := 0.0
var _repeat := 0.0
var _rows: Array[Dictionary] = []
var _settings: SettingsPanel
var _note: GoreNote
var _age: AgeNote
var _credits: CreditsPage
var _cabinet: CabinetPage
var _dentist: DentistPage
var _word: TitleWord
var _update: UpdateCheck
var _offer: Dictionary = {}
var _version_rect := Rect2()
var _offer_rect := Rect2()
var _hold := 0.0
## Where each row can be tapped, as last drawn; empty before the first draw.
var _row_rects: Array[Rect2] = []

## Test seam: what a tap on the plaque calls with the APK's URL. The browser,
## by default; Godot cannot install a package without an Android plugin, and
## the browser's download-then-install is the path Android already trusts.
var opener := Callable(OS, "shell_open")
## Test seam, set before _ready: whether the benches -- the feel lab -- are
## listed (ModeRegistry.shows_benches(): never in an exported build).
var benches := ModeRegistry.shows_benches()
## Test seam: what Android's Back does on this screen, which is the root and
## has nothing behind it: the app closes. A test must never quit its runner.
var quit_app := Callable()
## Test seam, set before _ready: the date, for the one day a year or so that has a
## cat in it (TitleWord). Today's, when empty.
var today: Dictionary = {}

@onready var _sky: ParallaxSky = $Sky/ParallaxSky


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_sky.seed_value = 0xa17e5
	_rows = _build_rows()
	_index = _first_enabled()

	_word = TitleWord.new()
	_word.name = "TitleWord"
	_word.today = today
	_word.opened.connect(_open_cabinet)
	add_child(_word)

	_settings = SettingsPanel.new()
	_settings.name = "SettingsPanel"
	_settings.visible = false
	_settings.closed.connect(_close_settings)
	add_child(_settings)

	_credits = CreditsPage.new()
	_credits.name = "CreditsPage"
	_credits.visible = false
	_credits.closed.connect(queue_redraw)
	add_child(_credits)

	_cabinet = CabinetPage.new()
	_cabinet.name = "CabinetPage"
	_cabinet.visible = false
	_cabinet.closed.connect(queue_redraw)
	add_child(_cabinet)

	_dentist = DentistPage.new()
	_dentist.name = "DentistPage"
	_dentist.visible = false
	_dentist.closed.connect(queue_redraw)
	add_child(_dentist)

	# The first start's question, over a title that waits for the answer.
	_note = GoreNote.new()
	_note.name = "GoreNote"
	_note.visible = Gore.is_unasked() and not PlayerAge.is_unasked()
	_note.answered.connect(queue_redraw)
	add_child(_note)

	# And the one before it. After it in the tree, so that the press answering
	# this one is over by the time the next page looks for a press of its own.
	_age = AgeNote.new()
	_age.name = "AgeNote"
	_age.visible = PlayerAge.is_unasked()
	_age.answered.connect(_age_answered)
	add_child(_age)

	_update = UpdateCheck.new()
	_update.name = "UpdateCheck"
	_update.checked.connect(offer_update)
	add_child(_update)
	_update.start()

	get_viewport().size_changed.connect(queue_redraw)


## Shows the update plaque for `offer`, a manifest from DevUpdate.offer(); an
## empty one takes it down. Public so a screenshot can show the plaque without
## a network.
func offer_update(offer: Dictionary) -> void:
	_offer = offer
	if offer.is_empty():
		_offer_rect = Rect2()
	queue_redraw()


func offered() -> Dictionary:
	return _offer


## The rectangle a tap must land in, in this control's coordinates. Empty until
## the plaque has been drawn once.
func offer_rect() -> Rect2:
	return _offer_rect


## The modes, plus the entries that are not modes. Settings and credits are
## sub-screens of this menu, not something ModeRegistry should have to know
## about.
func _build_rows() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for mode: Dictionary in ModeRegistry.modes(benches):
		out.append({
			"id": String(mode["id"]),
			"title": String(mode["title"]).to_upper(),
			"subtitle": String(mode["subtitle"]).to_upper(),
			"scene": String(mode["scene"]),
			"journey": mode.get("journey", Campaign.LAST_LIGHT),
			"enabled": bool(mode.get("available", true)),
		})
	out.append({
		"id": "wardrobe",
		"title": "WARDROBE",
		"subtitle": "EACH PLAYER'S COLOURS",
		"scene": WARDROBE_SCENE,
		"enabled": true,
	})
	out.append({
		"id": DENTIST_ID,
		"title": "THE DENTIST",
		"subtitle": "HE BUYS TEETH AND SELLS SWORDS",
		"scene": "",
		"enabled": true,
	})
	out.append({
		"id": SETTINGS_ID,
		"title": "SETTINGS",
		"subtitle": "SOUND, BLOOD AND ASSISTS",
		"scene": "",
		"enabled": true,
	})
	out.append({
		"id": CREDITS_ID,
		"title": "CREDITS",
		"subtitle": "MOVING-BYTES.AT",
		"scene": "",
		"enabled": true,
	})
	return out


func rows() -> Array[Dictionary]:
	return _rows


func index() -> int:
	return _index


func _first_enabled() -> int:
	for i: int in _rows.size():
		if bool(_rows[i]["enabled"]):
			return i
	return 0


func move(by: int) -> void:
	if _rows.is_empty():
		return
	var next := _index
	for _step: int in _rows.size():
		next = wrapi(next + by, 0, _rows.size())
		if bool(_rows[next]["enabled"]):
			break
	_index = next
	GameAudio.cue("ui_move")
	queue_redraw()


func confirm() -> void:
	if _rows.is_empty():
		return
	var row := _rows[_index]
	if not bool(row["enabled"]):
		GameAudio.cue("ui_back")
		return
	if String(row["id"]) == SETTINGS_ID:
		GameAudio.cue("ui_confirm")
		_open_settings()
		return
	if String(row["id"]) == DENTIST_ID:
		GameAudio.cue("ui_confirm")
		_dentist.open()
		queue_redraw()
		return
	if String(row["id"]) == CREDITS_ID:
		GameAudio.cue("ui_confirm")
		_credits.open()
		queue_redraw()
		return

	var scene := String(row["scene"])
	if ResourceLoader.exists(scene):
		GameAudio.cue("ui_confirm")
		Campaign.journey = row.get("journey", Campaign.LAST_LIGHT)
		get_tree().change_scene_to_file(scene)
	else:
		GameAudio.cue("ui_back")
		push_error("mode '%s' points at a missing scene: %s" % [row["id"], scene])


## Hands the APK's URL to the browser. Android then downloads it and offers to
## install it over this copy; that needs "install unknown apps" allowed for the
## browser once, which Android asks for itself the first time.
func take_offer() -> void:
	if _offer.is_empty():
		return
	GameAudio.cue("ui_confirm")
	opener.call(String(_offer["apk_url"]))


## A tap at `at`, in this control's coordinates: selects a row, or opens the
## one already selected, as the chapter select's does. True if it landed on
## a row. A tap that is a thumb button's is the button's alone
## (TouchControls.claims()). Public so a test can tap without a touch.
func tap(at: Vector2) -> bool:
	if _page_is_up():
		return false
	if TouchControls.claims(self, at):
		return false
	for row: int in _row_rects.size():
		if not _row_rects[row].has_point(at):
			continue
		if row == _index:
			confirm()
		elif bool(_rows[row]["enabled"]):
			_index = row
			GameAudio.cue("ui_move")
			queue_redraw()
		_hold = TAP_HOLD
		return true
	return false


## Where row `row` can be tapped; empty until the menu has been drawn once.
func row_rect(row: int) -> Rect2:
	return _row_rects[row] if row < _row_rects.size() else Rect2()


## Touch only: the plaque and the rows. With emulate_touch_from_mouse on, a
## mouse click arrives here as a touch too, and a real touch also produces an
## emulated mouse click -- so listening to the touch alone is what makes one
## tap open the browser, or a row, once.
func _input(event: InputEvent) -> void:
	if not _page_is_up():
		TouchControls.tapped(self, event, _touched)


func _touched(at: Vector2) -> bool:
	if not _offer.is_empty() and _offer_rect.has_point(at):
		take_offer()
		return true
	return tap(at)


## Android's Back: closes the settings or the credits, as SWORD does, or -- on the
## title screen itself, the root -- closes the app. With
## `quit_on_go_back` off (tools/configure_project.gd) this is the only place
## Back quits, rather than every screen.
func _notification(what: int) -> void:
	if what != NOTIFICATION_WM_GO_BACK_REQUEST:
		return
	if _settings != null and _settings.visible:
		_settings.back()
	elif _credits != null and _credits.visible:
		_credits.back()
	elif _cabinet != null and _cabinet.visible:
		_cabinet.back()
	elif _dentist != null and _dentist.visible:
		_dentist.back()
	elif quit_app.is_valid():
		quit_app.call()
	elif is_inside_tree():
		get_tree().quit()


## Whether a page covers the title: the settings, the credits, or one
## of the first start's notes. It has the buttons, the taps and the screen until it is gone.
func _page_is_up() -> bool:
	for page: Control in [_settings, _credits, _cabinet, _dentist, _note, _age]:
		if page != null and page.visible:
			return true
	return false


## The blood question next, unless it was answered before there was an age to
## ask, or the age leaves only one answer.
func _age_answered() -> void:
	if Gore.is_unasked() and Gore.most() == Gore.Amount.OFF:
		var err := Gore.choose(Gore.Amount.OFF)
		if err != OK:
			push_warning("gore: could not save the choice: %s" % error_string(err))
	_note.visible = Gore.is_unasked()
	queue_redraw()


## Behind the word. No row leads there.
func _open_cabinet() -> void:
	GameAudio.cue(&"masonry", {"pitch": 1.3, "volume_db": -6.0})
	_cabinet.open()
	queue_redraw()


func _open_settings() -> void:
	_settings.visible = true
	queue_redraw()


## Closing the page is when a theme chosen on it is used. A theme is set
## before a scene is built and never under one (GameTheme.use()), so the title
## does not re-light itself: it is taken down, the theme is set, and it is
## built again -- what the player sees is the title come back in the place
## they chose. At once, from inside the page's own signal: the standing title
## is out of the tree before it can be drawn in a ramp it was not built in,
## and whatever closed the page -- a key, Back, a tap (TouchControls.tapped())
## -- asks nothing more of it afterwards.
func _close_settings() -> void:
	_settings.visible = false
	queue_redraw()
	if _settings.chosen_theme() != GameTheme.current:
		_rebuild_in(_settings.chosen_theme())


## Uses and keeps the theme `id`, and builds the title again in it. Only a
## title that is the running scene can be built again, and a theme is not set
## under one that cannot: a menu something else holds -- a test, a tool --
## stays in the theme it was built in, and nothing is kept.
func _rebuild_in(id: StringName) -> void:
	if not is_inside_tree() or get_tree().current_scene != self:
		return
	if not GameTheme.use(id):
		return
	var err := GameTheme.save_choice(id)
	if err != OK:
		push_warning("theme: could not save the choice: %s" % error_string(err))
	get_tree().reload_current_scene()


func _process(delta: float) -> void:
	_time += delta
	_repeat = maxf(0.0, _repeat - delta)
	_hold = maxf(0.0, _hold - delta)
	queue_redraw()
	_word.visible = not _page_is_up()

	if _page_is_up():
		return
	_word.listen(delta)
	if _page_is_up():
		return
	# Both buttons open the row here, as both always have: the title screen
	# is the root, and there is nothing for a back button to go back to
	# (docs/ui.md, "Ways back").
	TouchControls.label(self, "OPEN", "OPEN")

	var axis := Input.get_axis("move_up", "move_down")
	if _hold > 0.0:
		pass
	elif absf(axis) > 0.5 and is_zero_approx(_repeat):
		move(signi(int(signf(axis))))
		_repeat = REPEAT_DELAY
	elif absf(axis) <= 0.5:
		_repeat = 0.0

	if Input.is_action_just_pressed("jump") or Input.is_action_just_pressed("attack"):
		confirm()


## --- drawing ----------------------------------------------------------------

func _draw() -> void:
	var view := size
	if view.x <= 0.0:
		return
	var safe := UiLayout.safe(view)
	var content := UiLayout.content(view)
	var column := UiLayout.column(view, COLUMN_WIDTH)
	var cx := column.position.x + column.size.x * 0.5

	# The city is already behind us; this only stops it shouting over the type.
	# Heaviest at the top, where the title is, and again at the foot.
	UiMarks.wash(self, Rect2(0.0, 0.0, view.x, view.y * 0.45),
		Palette.with_alpha(Palette.ink, 0.46), Palette.with_alpha(Palette.ink, 0.26))
	UiMarks.wash(self, Rect2(0.0, view.y * 0.45, view.x, view.y * 0.55),
		Palette.with_alpha(Palette.ink, 0.26), Palette.with_alpha(Palette.ink, 0.5))

	var lintel := _lintel(safe)
	var soffit := _draw_soffit(view, lintel)
	var rail := _draw_balustrade(view)

	# The settings page is a page, not a dialogue: it keeps the scenery and
	# replaces everything else, so the two screens read as one place. So is the
	# first start's note.
	if _page_is_up():
		return

	if not _offer.is_empty():
		_draw_plaque(safe, lintel, cx)
	_draw_version(content.position.x, lintel, cx)

	var title_top := soffit + 8.0
	_word.place(Vector2(cx, title_top), rail)
	UiMarks.rule(self, Vector2(cx, title_top + UiFont.cap(UiFont.Cut.DISPLAY) + 7.0),
		minf(view.x * 0.26, 76.0), Palette.with_alpha(Palette.light_soft, 0.8))

	var list_top := title_top + 29.0
	var pitch := _row_pitch(list_top, rail)
	_row_rects.clear()
	for i: int in _rows.size():
		var y := list_top + i * pitch
		# The selection band's top to the next row's: the whole pitch, so
		# there is no gap between rows a tap can fall through.
		_row_rects.append(Rect2(column.position.x, y - 3.0, column.size.x, pitch))
		_draw_row(_rows[i], column, y, i == _index)

	# One caption slot, below the list, so choosing does not reflow anything.
	var caption_y := list_top + _rows.size() * pitch + 5.0
	if not _rows.is_empty():
		var row := _rows[_index]
		var caption := String(row["subtitle"])
		if not bool(row["enabled"]):
			caption = "COMING SOON"
		UiFont.draw_text(self, caption, Vector2(cx, caption_y), UiFont.Cut.MICRO,
			Palette.with_alpha(Palette.light_soft, 0.8), UiFont.Align.CENTER, 0.6)

	_draw_hint(content, cx, rail)


## The instructions, cut into the rail rather than floating above the floor.
##
## The on-screen stick puts a sword button over the right end of that rail, so
## when it is up the hint moves to the left end and says less. The buttons are
## lettered; they are the instruction at that point.
func _draw_hint(content: Rect2, cx: float, rail: float) -> void:
	var surface := get_node_or_null(^"TouchControls/Surface") as Control
	var thumbs := surface != null and surface.visible

	var room := content.size.x if not thumbs else content.size.x * 0.5
	var phrasings := PackedStringArray([
		"UP / DOWN TO CHOOSE   ·   JUMP TO BEGIN",
		"UP / DOWN  ·  JUMP TO BEGIN",
		"JUMP TO BEGIN",
	])
	var hint := UiFont.fit(phrasings, room, UiFont.Cut.MICRO)

	var at := Vector2(cx, rail + 1.0)
	var align := UiFont.Align.CENTER
	if thumbs:
		at.x = content.position.x
		align = UiFont.Align.LEFT
	UiFont.draw_text(self, hint, at, UiFont.Cut.MICRO,
		Palette.with_alpha(Palette.paper, 0.66), align)


## The y the lintel's face ends at, above its fringe. It may run under a notch —
## it is scenery, not chrome — so it only reaches past the safe top by a little.
func _lintel(safe: Rect2) -> float:
	return maxf(LINTEL_HEIGHT, safe.position.y + 4.0)


## The underside of whatever we are standing under: a shallow lintel with a
## fringe of pendant scallops. Returns the y it ends at.
##
## Shallow on purpose. An arcade deep enough to read as architecture costs
## forty of the hundred and eighty units this screen has, and the list needs
## them more. The foreground balustrade does the heavy lifting.
func _draw_soffit(view: Vector2, bottom: float) -> float:
	var ink := Palette.with_alpha(Palette.ink, 0.88)
	draw_rect(Rect2(0.0, 0.0, view.x, bottom), ink)
	draw_rect(Rect2(0.0, bottom - 1.0, view.x, 1.0),
		Palette.with_alpha(Palette.light_warm, 0.45))

	var step := 10.0
	var x := roundf(fposmod(view.x * 0.5, step) - step)
	while x < view.x:
		draw_colored_polygon(PackedVector2Array([
			Vector2(x, bottom), Vector2(x + step * 0.5, bottom),
			Vector2(x + step * 0.25, bottom + 4.0),
		]), ink)
		x += step
	return bottom + 4.0


## The update notice: a plaque hung from the lintel, over the scallops and
## clear of the title.
##
## Hung from the architecture rather than floated as a toast, so it reads as
## part of the place and not as an interruption; in the lintel's own ink, so
## it is quiet, with the one bright line of type on the screen apart from the
## selected row, so it is still found. It sits at the top centre because that
## is the only spot on this screen that is neither the list nor a touch button,
## and the only one wide enough for the whole phrase at 320 units.
func _draw_plaque(safe: Rect2, lintel: float, cx: float) -> void:
	var room := safe.size.x - PLAQUE_CLEARANCE * 2.0 - PLAQUE_PAD * 2.0
	var label := UiFont.fit(DevUpdate.offer_phrasings(int(_offer["code"])), room,
		UiFont.Cut.MICRO)
	var wide := UiFont.width(label, UiFont.Cut.MICRO)
	var plate := Rect2(roundf(cx - wide * 0.5 - PLAQUE_PAD), 0.0,
		roundf(wide + PLAQUE_PAD * 2.0), lintel + PLAQUE_DROP)

	var edge := Palette.with_alpha(Palette.light_warm, 0.55)
	draw_rect(plate, Palette.with_alpha(Palette.ink, 0.94))
	draw_rect(Rect2(plate.position.x, plate.end.y - 1.0, plate.size.x, 1.0), edge)
	draw_rect(Rect2(plate.position.x, lintel - 1.0, 1.0, plate.end.y - lintel), edge)
	draw_rect(Rect2(plate.end.x - 1.0, lintel - 1.0, 1.0, plate.end.y - lintel), edge)

	var text_y := plate.end.y - 3.0 - UiFont.cap(UiFont.Cut.MICRO)
	UiFont.draw_text(self, label, Vector2(cx, text_y), UiFont.Cut.MICRO,
		Palette.light, UiFont.Align.CENTER, 0.6)
	var mark_y := text_y + UiFont.cap(UiFont.Cut.MICRO) * 0.5
	for x: float in [plate.position.x + 4.5, plate.end.x - 4.5]:
		UiMarks.lozenge(self, Vector2(x, mark_y), 2.0,
			Palette.with_alpha(Palette.light, 0.7))

	_offer_rect = Rect2(plate.position.x - 4.0, 0.0, plate.size.x + 8.0,
		maxf(plate.end.y + 8.0, safe.position.y + PLAQUE_TOUCH))


## Which version this is, cut small into the left end of the lintel: the one stretch of
## the screen no button, row or plaque ever covers. The rest of it (build, commit) is on
## the settings page.
func _draw_version(left: float, lintel: float, cx: float) -> void:
	var end := cx if _offer.is_empty() else _offer_rect.position.x
	var label := UiFont.fit(DevUpdate.version_phrasings(BuildStamp.NAME), end - left - 4.0,
		UiFont.Cut.MICRO)
	var cap := UiFont.cap(UiFont.Cut.MICRO)
	var at := Vector2(left, lintel - 2.0 - cap)
	_version_rect = Rect2(at, Vector2(UiFont.width(label, UiFont.Cut.MICRO), cap))
	UiFont.draw_text(self, label, at, UiFont.Cut.MICRO,
		Palette.with_alpha(Palette.paper, 0.66))


## Where the version was last drawn; no area until it has been.
func version_rect() -> Rect2:
	return _version_rect


## The terrace rail you are standing behind (UiMarks.balustrade). The nearest
## plane in the picture and the only piece of foreground occlusion on this
## screen — which, per the art direction, is worth more than any amount of
## ornament. Returns the y of the rail's face, where the hint line is cut.
func _draw_balustrade(view: Vector2) -> float:
	return UiMarks.balustrade(self, view)


func _draw_row(row: Dictionary, column: Rect2, y: float, selected: bool) -> void:
	var enabled := bool(row["enabled"])
	var label := String(row["title"])

	if selected:
		var pulse := 0.17 + sin(_time * 3.4) * 0.05
		draw_rect(Rect2(column.position.x, y - 3.0, column.size.x, 13.0),
			Palette.with_alpha(Palette.light_soft, pulse))
		UiMarks.caret(self, Vector2(column.position.x - 6.0, y + 3.5), 4.0, Palette.light)
		UiMarks.lozenge(self, Vector2(column.end.x - 4.0, y + 3.5), 3.0,
			Palette.with_alpha(Palette.light, 0.8))

	var colour := Palette.with_alpha(Palette.paper, 0.28)
	if enabled:
		colour = Palette.paper if selected else Palette.with_alpha(Palette.paper, 0.74)
	UiFont.draw_text(self, label, Vector2(column.position.x + 12.0, y),
		UiFont.Cut.TEXT, colour, UiFont.Align.LEFT, 0.7 if enabled else 0.3)


## As many rows as fit at ROW_HEIGHT, closing up when there are more: the
## caption under the list has to stay clear of the rail it sits above.
func _row_pitch(list_top: float, rail: float) -> float:
	var room := rail - CAPTION_ROOM - list_top
	var pitch := floorf(room / maxf(1.0, float(_rows.size())))
	return clampf(pitch, MIN_ROW_HEIGHT, ROW_HEIGHT)
