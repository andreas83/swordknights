class_name WardrobeScreen
extends Control
## The wardrobe: choose what the stick wears -- its body and its head -- for
## each player.
##
## Three rows on the left -- which player, then the body's colour and the
## head's -- and on the right the figure itself, cycling through a few poses, at three
## times its size and again at the size the game draws it. It stands in front of a
## picture of the game (MenuWall), in little light: a look is judged against the
## colours it will be played against, and a figure on a flat swatch tells you nothing
## about that.
##
## ## Driven like every other page
##
## Up/down choose a row, left/right change it, jump steps it forward, sword or
## pause go back -- the same four actions as the title screen and SETTINGS, so a
## keyboard, a gamepad and the on-screen stick all work with no plumbing.
## Rows can also be tapped: the left half of a value steps it back, the right
## half forward. The list is on the left on purpose. The touch buttons own the
## bottom right of every screen (JUMP and SWORD, with their hit padding, reach
## 66 units in from the right edge and 66 up from the bottom), and a tappable
## row under a thumb button is a tap that does two things.
##
## ## What cannot be chosen
##
## A row that would change nothing is shown, dimmed, and skipped: player two's
## body is sea-green, because in a duel the body is always the seat's colour
## (FighterArt.dress). Showing it dimmed rather than hiding it keeps the list
## from reflowing when the player changes, and says *why* the row is not
## there to change.
##
## The head is open for both, because a duel draws it: the skin a player
## chose, on either seat. Its first choice is no skin but the side's own
## colour (CharacterLook.skins), so for player two it reads SEA-GREEN and is
## drawn so, here and in the duel.
##
## Every change is saved at once (Wardrobe.save), so a phone that kills the app
## from the background never loses a choice.

const MENU_SCENE := "res://scenes/menu.tscn"

const ROW_HEIGHT := 24.0
## The ledge the figure stands on, in canvas units from the top: over JUMP's reach.
const SILL_Y := 122.0
## The large preview is drawn at a whole multiple, so its edges stay hard.
const PREVIEW_SCALE := 3.0
## Of the wall's width, where each of the two stands.
const LARGE_AT := 0.42
const SMALL_AT := 0.86
## How much of a row its value has, from the right.
const VALUE_ROOM := 112.0
## How much light the picture behind them is left in, and what it is of.
const BACKDROP_LIGHT := 0.42
const BACKDROP := "sun_terrace"
## A corner of it that has nobody in it: there are two of him here already.
const BACKDROP_ZOOM := 1.7
const BACKDROP_FOCUS := Vector2(0.85, 0.35)
const REPEAT_DELAY := 0.22
const REPEAT_FIRST := 0.42

const ROWS: Array[Dictionary] = [
	{"id": "player", "label": "FOR"},
	{"id": "outfit", "label": "ROBE"},
	{"id": "skin", "label": "SKIN"},
]
## Below them once there is a hat to put on, and not before: a row with one
## choice would ask what the other one is.
const HAT_ROW := {"id": "hat", "label": "HAT"}
const PLAYER_NAMES: Array[String] = ["PLAYER ONE", "PLAYER TWO"]

## Test seams: set before _ready. Where the wardrobe is kept, and what going
## back does -- the title screen, by default.
var store_path := UserData.at(Wardrobe.PATH)
var leave := Callable()

var _wardrobe: Wardrobe
var _rows: Array[Dictionary] = ROWS.duplicate()
var _player := Wardrobe.PLAYER_ONE
var _look := CharacterLook.new()
var _index := 0
var _repeat := 0.0
var _hold := 0.0
var _time := 0.0
var _row_rects: Array[Rect2] = []
var _value_rects: Array[Rect2] = []
var _caption_rect := Rect2()
var _niche_rect := Rect2()
var _wall: MenuWall
var _preview: FigurePreview
var _actual: FigurePreview


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_wardrobe = Wardrobe.open(store_path)
	_look = _wardrobe.look(_player)
	if CharacterLook.HATS.any(func(hat: Dictionary) -> bool:
			return hat.has("deed") and Deeds.has(String(hat["deed"]))):
		_rows.append(HAT_ROW)

	_wall = MenuWall.install(self)

	_preview = FigurePreview.new()
	_preview.name = "Preview"
	_preview.scale = Vector2.ONE * PREVIEW_SCALE
	_preview.facing = -1
	add_child(_preview)
	_actual = FigurePreview.new()
	_actual.name = "AtSize"
	_actual.facing = -1
	add_child(_actual)
	_dress_previews()

	get_viewport().size_changed.connect(queue_redraw)


## --- the model the page shows -------------------------------------------------

func rows() -> Array[Dictionary]:
	return _rows


## Where the caption was last drawn and the wall the figure stands on; both
## empty until the page has been drawn. For the test that keeps one out of
## the other: a line of text running behind a figure is not otherwise a thing a
## test can see.
func caption_rect() -> Rect2:
	return _caption_rect


func niche_rect() -> Rect2:
	return _niche_rect


func index() -> int:
	return _index


func player() -> int:
	return _player


## The look being edited, as a copy.
func look() -> CharacterLook:
	return _look.duplicate_look()


## Whether a row can be changed for this player. Player two's body is the
## sea-green seat's in a duel, so its outfit row is closed.
func is_open(row: int) -> bool:
	if String(_rows[row]["id"]) == "outfit":
		return _player == Wardrobe.PLAYER_ONE
	return true


## What a row reads, as drawn.
func value_text(row: int) -> String:
	var id := String(_rows[row]["id"])
	if id == "player":
		return PLAYER_NAMES[_player]
	if _is_the_seats(row):
		return "SEA-GREEN"
	return String(_look.option(id)["name"])


## Whether a row's value is player two's seat colour and no colour of the
## look's: the body always, and the head while it is its side's. One answer
## for the word and the swatch, so a row cannot name one colour and show
## another.
func _is_the_seats(row: int) -> bool:
	if _player != Wardrobe.PLAYER_TWO:
		return false
	var id := String(_rows[row]["id"])
	return id == "outfit" or (id == "skin" and _look.has_team_head())


func move(by: int) -> void:
	var next := _index
	for _step: int in _rows.size():
		next = wrapi(next + by, 0, _rows.size())
		if is_open(next):
			break
	_index = next
	GameAudio.cue("ui_move")
	queue_redraw()


## Left (-1) or right (+1) on the selected row.
func adjust(by: int) -> void:
	if not is_open(_index):
		return
	var id := String(_rows[_index]["id"])
	if id == "player":
		_player = wrapi(_player + by, 0, PLAYER_NAMES.size())
		_look = _wardrobe.look(_player)
	else:
		_look.set_index(id, _look.index_of(id) + by)
		while not _is_found(_look.option(id)):
			_look.set_index(id, _look.index_of(id) + by)
		_wardrobe.set_look(_player, _look)
		var err := _wardrobe.save()
		if err != OK:
			push_warning("wardrobe: could not save %s: %s" % [store_path, error_string(err)])
	# A figure or a player change can close the row the cursor would land on
	# next; the cursor itself stays, because only open rows are ever selected.
	_dress_previews()
	GameAudio.cue("ui_move")
	queue_redraw()


## Whether a choice is one this player knows of.
func _is_found(option: Dictionary) -> bool:
	return not option.has("deed") or Deeds.has(String(option["deed"]))


func confirm() -> void:
	adjust(1)


func back() -> void:
	GameAudio.cue("ui_back")
	if leave.is_valid():
		leave.call()
	else:
		get_tree().change_scene_to_file(MENU_SCENE)


## Android's Back is SWORD on a page: one page back (docs/ui.md, "Ways back").
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		back()


## A tap at `at`, in this control's coordinates. Returns true if it landed on
## a row. Public so a test can tap without synthesising a touch.
func tap(at: Vector2) -> bool:
	for row: int in _row_rects.size():
		if not _row_rects[row].has_point(at):
			continue
		if not is_open(row):
			return true
		_index = row
		var value := _value_rects[row]
		if value.has_point(at):
			adjust(-1 if at.x < value.get_center().x else 1)
		else:
			GameAudio.cue("ui_move")
			queue_redraw()
		# The same thumb is now on the floating stick: hold off a few frames so
		# a wobble in the tap is not read as a second change.
		_hold = REPEAT_FIRST
		return true
	return false


## The previews wear what the game will draw: player one the adventure's
## look, player two the look as the sea-green seat wears it -- put on by the
## duel's own rule, so the head here is the head there.
func _dress_previews() -> void:
	for art: FigurePreview in [_preview, _actual]:
		if art == null:
			continue
		_look.dress(art)
		if _player == Wardrobe.PLAYER_TWO:
			FighterArt.wear_seat(art, Wardrobe.PLAYER_TWO)


## --- input ------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	TouchControls.tapped(self, event, tap)


func _process(delta: float) -> void:
	_time += delta
	_repeat = maxf(0.0, _repeat - delta)
	_hold = maxf(0.0, _hold - delta)
	queue_redraw()
	var backdrop := MenuWall.picture(BACKDROP, UiPage.wall(size), BACKDROP_LIGHT)
	backdrop["zoom"] = BACKDROP_ZOOM
	backdrop["focus"] = BACKDROP_FOCUS
	_wall.hang([backdrop] as Array[Dictionary])
	# Jump steps the selected row to its next choice (confirm()).
	TouchControls.label(self, "NEXT", "BACK")

	var vertical := Input.get_axis("move_up", "move_down")
	var horizontal := Input.get_axis("move_left", "move_right")
	if _hold > 0.0:
		pass
	elif absf(vertical) > 0.5:
		if is_zero_approx(_repeat):
			move(signi(int(signf(vertical))))
			_repeat = REPEAT_FIRST
	elif absf(horizontal) > 0.5:
		if is_zero_approx(_repeat):
			adjust(signi(int(signf(horizontal))))
			_repeat = REPEAT_DELAY
	else:
		_repeat = 0.0

	if Input.is_action_just_pressed("jump"):
		confirm()
	elif Input.is_action_just_pressed("attack") or Input.is_action_just_pressed("pause"):
		back()


## --- drawing ----------------------------------------------------------------

func _draw() -> void:
	var view := size
	if view.x <= 0.0:
		return
	UiPage.heading(self, view, "WARDROBE")
	var column := UiPage.column(view)
	var y := UiPage.top(view) + 24.0
	_row_rects.clear()
	_value_rects.clear()
	for row: int in _rows.size():
		_draw_row(row, Rect2(0.0, y, column.size.x, ROW_HEIGHT))
		y += ROW_HEIGHT

	# One caption slot, so choosing does not reflow anything.
	var at := Vector2(UiPage.left(view), y + 7.0)
	var used := UiType.draw_text(self, UiType.fit(_caption(), column.end.x - at.x,
		UiFont.Cut.MICRO), at, UiFont.Cut.MICRO, UiTone.dim)
	_caption_rect = Rect2(at, Vector2(used, UiType.cap(UiFont.Cut.MICRO)))
	_niche_rect = UiPage.wall(view)
	_stand(_niche_rect)
	UiPage.hint(self, view, PackedStringArray([
		"LEFT / RIGHT TO CHANGE   ·   SWORD TO GO BACK", "LEFT / RIGHT TO CHANGE",
	]), UiPage.thumbs_up(self), column.end.x - at.x)


func _draw_row(row: int, rect: Rect2) -> void:
	var open := is_open(row)
	var selected := row == _index
	var y := rect.get_center().y - 3.5
	_row_rects.append(rect)
	var value_box := Rect2(rect.end.x - VALUE_ROOM, rect.position.y, VALUE_ROOM, rect.size.y)
	_value_rects.append(value_box)
	if selected:
		UiPage.mark(self, rect)
	var ink := UiPage.ink(selected, open)
	UiType.draw_text(self, String(_rows[row]["label"]), Vector2(UiPage.left(size), y),
		UiFont.Cut.TEXT, ink)

	# The value between two arrows.
	var right := value_box.end.x - 8.0
	var text := value_text(row)
	UiType.draw_text(self, text, Vector2(right - 7.0, y + 1.0), UiFont.Cut.MICRO,
		ink, UiFont.Align.RIGHT)
	var text_left := right - 7.0 - UiType.width(text, UiFont.Cut.MICRO)
	var swatch: Variant = _swatch(row)
	if swatch != null:
		text_left -= 9.0
		UiMarks.lozenge(self, Vector2(text_left + 3.0, y + 3.5), 3.5,
			swatch as Color if open else UiTone.with_alpha(swatch as Color, 0.45))
	if open:
		var arrow := UiTone.lit if selected else UiTone.dim
		UiMarks.caret(self, Vector2(right, y + 3.5), 2.5, arrow)
		UiMarks.caret(self, Vector2(text_left - 4.0, y + 3.5), -2.5, arrow)


## The colour a row's value names, or null for a row that names no colour.
func _swatch(row: int) -> Variant:
	var id := String(_rows[row]["id"])
	if _is_the_seats(row):
		return FighterArt.seat_cloth[Wardrobe.PLAYER_TWO]
	if id == "outfit":
		return _look.option(id)["cloth"]
	if id == "skin":
		return _look.option(id)["lit"]
	return null


## One line under the list about the selected row: longest phrasing first, and the last
## one short enough for any screen (tests/unit/test_wardrobe_screen.gd).
func _caption() -> PackedStringArray:
	match String(_rows[_index]["id"]):
		"player":
			if _player == Wardrobe.PLAYER_ONE:
				return PackedStringArray(["ADVENTURE AND CRIMSON SEAT", "CRIMSON SEAT"])
			return PackedStringArray(["THE SEA-GREEN SEAT", "SEA-GREEN SEAT"])
		"outfit":
			return PackedStringArray(["CRIMSON IN A DUEL", "THE BODY"])
		"skin":
			# The side's colour is the seat's in a duel; a skin is the player's.
			if _look.has_team_head():
				return PackedStringArray(["THE SEAT'S IN A DUEL", "SEAT COLOUR"])
			return PackedStringArray(["KEPT IN A DUEL"])
		"hat":
			if _look.hat == 0:
				return PackedStringArray(["THERE IS SOMETHING TO WEAR", "OR NOTHING"])
			return PackedStringArray(_look.option("hat")["says"])
	return PackedStringArray()


## The figure on its ledge, large, and beside it at the size that has to read.
func _stand(wall: Rect2) -> void:
	draw_rect(Rect2(wall.position.x, SILL_Y, wall.size.x, 2.0), UiTone.dim)
	draw_rect(Rect2(wall.position.x, SILL_Y + 2.0, wall.size.x, wall.end.y - SILL_Y),
		UiTone.with_alpha(UiTone.ground, 0.8))
	_preview.position = Vector2(roundf(wall.position.x + wall.size.x * LARGE_AT), SILL_Y)
	_actual.position = Vector2(roundf(wall.position.x + wall.size.x * SMALL_AT), SILL_Y)
