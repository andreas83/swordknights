class_name MenuScene
extends Control
## The title screen: the game's name, a list of ways into it, and a picture of where
## the chosen one goes.
##
## The list stands on a plain wall (UiTone) in a plain face (UiType), and the picture
## takes the rest of the screen (MenuWall): the strip the next duel is fought on, the
## chapter the Adventure goes on from, the worlds of the second journey side by side.
## It used to stand in a city, and the city was all anybody saw of a game that had
## since gone to other places. A row that is no place leaves the last picture up, in
## less light.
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
## superseded (UpdateCheck), and if so puts a red plate over the picture:
## UPDATE AVAILABLE · BUILD n. Tapping it hands the APK's URL to the browser,
## which downloads it and lets Android install it over this copy. The plate is
## the one thing on this screen that is only touched, never chosen with the
## stick, because it is not a way into the game and should not sit in the list
## the stick walks. A release build never asks, so never shows it.

const BuildStamp := preload("res://scripts/core/build_stamp.gd")
## A row gets as much height as there is, up to this, and never less than the least
## that still clears a TEXT cap. Eight rows on a phone get sixteen units, about six
## millimetres, and the width of the list.
const ROW_HEIGHT := 18.0
const MIN_ROW_HEIGHT := 13.0
## From the name's cap line to the caption, and to the first row.
const CAPTION_DROP := 19.0
const LIST_DROP := 28.0
## Clear wall under the last row, and between the ways to play and the rest.
const FOOT := 5.0
const GROUP_GAP := 5.0
const REPEAT_DELAY := 0.26
## How much light a picture is left in while the cursor is on a row that is no place.
const DIMMED := 0.4
const SETTINGS_ID := "settings"
const CREDITS_ID := "credits"
const ARMOURY_ID := "armoury"
## The figure editor. Like SETTINGS it is not a mode -- nothing is played there --
## so it is a row of this menu rather than an entry in ModeRegistry.
const WARDROBE_SCENE := "res://scenes/wardrobe.tscn"
## The row the ways to play end before.
const WARDROBE_ID := "wardrobe"
## What the touch pause and mute buttons take of the top right, with their hit padding.
const CORNER_BUTTONS := 54.0
## Air either side of the words on a plate over the picture.
const PLATE_PAD := 6.0
const PLATE_HEIGHT := 13.0
## The update plate's touch target reaches this far below the top of the safe area:
## 24 of the 180 units is about 9 mm on a phone held sideways, over the usual
## 7 mm floor for a thumb.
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
var _armoury: ArmouryPage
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

var _wall: MenuWall
## The pictures of each row that is a place, by the row's id.
var _places: Dictionary = {}
## The last of them that was up.
var _last_place := ""


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_wall = MenuWall.install(self)
	_rows = _build_rows()
	_places = _find_places()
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

	_armoury = ArmouryPage.new()
	_armoury.name = "ArmouryPage"
	_armoury.visible = false
	_armoury.closed.connect(queue_redraw)
	add_child(_armoury)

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
		"id": WARDROBE_ID,
		"title": "WARDROBE",
		"subtitle": "EACH PLAYER'S COLOURS",
		"scene": WARDROBE_SCENE,
		"enabled": true,
	})
	out.append({
		"id": ARMOURY_ID,
		"title": "THE ARMOURY",
		"subtitle": "SEVEN SWORDS, FOR COINS",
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


## What there is to see behind each way to play: a list of pictures (MenuPictures), one
## for a place and several for a choice of them.
func _find_places() -> Dictionary:
	var worlds: Array[String] = []
	for entry: Dictionary in Campaign.entries_of(Campaign.LONG_WAY):
		if String(entry["file"]) != "":
			worlds.append(String(entry["id"]))
	return {
		"duel": MenuPictures.strips(DuelChoice.open().strip),
		"adventure": [_chapter_reached()] as Array[String],
		"long_way": worlds, "endless": [MenuPictures.ENDLESS, "china", "comic"] as Array[String],
	}


## The chapter of The Last Light that the Adventure goes on from.
static func _chapter_reached() -> String:
	var journey := Campaign.journey
	Campaign.journey = Campaign.LAST_LIGHT
	var at := CampaignProgress.open(Campaign.save_path()).continue_index()
	var id := String(Campaign.entry(at).get("id", ""))
	Campaign.journey = journey
	return id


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
	if String(row["id"]) == ARMOURY_ID:
		GameAudio.cue("ui_confirm")
		_armoury.open()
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
	elif _armoury != null and _armoury.visible:
		_armoury.back()
	elif quit_app.is_valid():
		quit_app.call()
	elif is_inside_tree():
		get_tree().quit()


## Whether a page covers the title: the settings, the credits, or one
## of the first start's notes. It has the buttons, the taps and the screen until it is gone.
func _page_is_up() -> bool:
	for page: Control in [_settings, _credits, _cabinet, _armoury, _note, _age]:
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
	_hang()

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

## What is on the wall now: the chosen row's place, or the last one in less light. The
## settings keep it, in the theme they stand on, because that is what THEME chooses;
## the pages that fill the screen have the wall to themselves.
func _hang() -> void:
	var id := String(_rows[_index]["id"]) if not _rows.is_empty() else ""
	var is_place := _places.has(id)
	if is_place or _last_place == "":
		_last_place = id if is_place else String(_places.keys()[0])
	var theme := GameTheme.current
	var light := 1.0 if is_place else DIMMED
	if _settings.visible:
		theme = _settings.chosen_theme()
		light = 1.0
	elif _page_is_up() and not _credits.visible:
		_wall.hang([])
		return
	_wall.hang(MenuWall.slices(_places[_last_place], UiPage.wall(size), light, theme))


func _draw() -> void:
	var view := size
	if view.x <= 0.0 or _page_is_up():
		return
	var top := UiPage.top(view)
	_word.place(Vector2(UiPage.left(view)
		+ UiFont.width(TitleWord.WORD, UiFont.Cut.DISPLAY) * 0.5, top), view.y - 4.0)

	# One caption slot, above the list, where no thumb button comes.
	var row := _rows[_index]
	UiType.draw_text(self, String(row["subtitle"]) if bool(row["enabled"]) else "COMING SOON",
		Vector2(UiPage.left(view), top + CAPTION_DROP), UiFont.Cut.MICRO, UiTone.dim)

	var column := UiPage.column(view)
	var y := top + LIST_DROP
	var pitch := _row_pitch(y, column.end.y - FOOT)
	_row_rects.clear()
	for i: int in _rows.size():
		if String(_rows[i]["id"]) == WARDROBE_ID:
			y += GROUP_GAP
		# The whole pitch, and the whole width of the list: there is no gap between
		# rows a tap can fall through.
		var rect := Rect2(0.0, y, column.size.x, pitch)
		_row_rects.append(rect)
		_draw_row(_rows[i], rect, UiPage.left(view), i == _index)
		y += pitch

	_draw_plates(view)


func _draw_row(row: Dictionary, rect: Rect2, left: float, chosen: bool) -> void:
	if chosen:
		UiPage.mark(self, rect)
	var ink := UiPage.ink(chosen, bool(row["enabled"]))
	if _places.has(String(row["id"])):
		ink = UiTone.text
	UiType.draw_text(self, String(row["title"]), Vector2(left, rect.get_center().y
		- UiType.cap(UiFont.Cut.TEXT) * 0.5), UiFont.Cut.TEXT, ink)


## What stands over the picture, each on a plate of the wall: the update notice and the
## version at the top, left of the corner buttons, and the hint at the foot. The hint
## is for a keyboard; with the thumbs up the buttons are lettered and stand there.
func _draw_plates(view: Vector2) -> void:
	var wall := UiPage.wall(view)
	var safe := UiLayout.safe(view)
	var at := Vector2(wall.position.x, safe.position.y)
	var room := safe.end.x - CORNER_BUTTONS - at.x - PLATE_PAD * 2.0
	_offer_rect = Rect2()
	if not _offer.is_empty():
		var plate := _draw_plate(at, UiType.fit(DevUpdate.offer_phrasings(int(_offer["code"])),
			room, UiFont.Cut.MICRO), PLAQUE_TOUCH - 4.0, UiTone.mark, UiTone.lit)
		_offer_rect = Rect2(plate.position, Vector2(plate.size.x, PLAQUE_TOUCH))
		at.y = _offer_rect.end.y
	_version_rect = _draw_plate(at, UiType.fit(DevUpdate.version_phrasings(BuildStamp.NAME),
		room, UiFont.Cut.MICRO), PLATE_HEIGHT, UiTone.ground, UiTone.dim)
	if not UiPage.thumbs_up(self):
		var hint := UiType.fit(PackedStringArray(["UP / DOWN TO CHOOSE   ·   JUMP TO BEGIN",
			"UP / DOWN  ·  JUMP TO BEGIN", "JUMP TO BEGIN"]),
			safe.end.x - at.x - PLATE_PAD * 2.0, UiFont.Cut.MICRO)
		_draw_plate(Vector2(at.x, view.y - PLATE_HEIGHT), hint, PLATE_HEIGHT, UiTone.ground,
			UiTone.dim)


func _draw_plate(at: Vector2, words: String, tall: float, ground: Color, ink: Color) -> Rect2:
	var plate := Rect2(at, Vector2(UiType.width(words, UiFont.Cut.MICRO) + PLATE_PAD * 2.0,
		tall))
	draw_rect(plate, ground)
	UiType.draw_text(self, words, plate.position + Vector2(PLATE_PAD,
		(tall - UiType.cap(UiFont.Cut.MICRO)) * 0.5), UiFont.Cut.MICRO, ink)
	return plate


## Where the version was last drawn; no area until it has been.
func version_rect() -> Rect2:
	return _version_rect


## As much height as the rows can have between `from` and `to`.
func _row_pitch(from: float, to: float) -> float:
	var pitch := floorf((to - from - GROUP_GAP) / maxf(1.0, _rows.size()))
	return clampf(pitch, MIN_ROW_HEIGHT, ROW_HEIGHT)
