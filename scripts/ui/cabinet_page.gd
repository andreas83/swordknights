class_name CabinetPage
extends Control
## The cabinet behind the title: a shelf with one object for every secret
## (CabinetShelf), and on its back OBITUARIES, every way the player has died
## (Obituaries).
##
## No row of the title screen leads here, and nothing says so. The word
## SWORDKNIGHTS is a door, and holding LEFT pushes it (MenuScene); once
## anything has been found it stands a finger open.
##
## A page like the credits: JUMP turns it over, SWORD goes back, the stick
## walks along the shelf or down the list.

signal closed()

const COLUMNS := 6
const COLUMN_WIDTH := 230.0
const SHELF_TOP := 60.0
const SHELF_PITCH := 34.0
const LIST_TOP := 34.0
const LIST_PITCH := 9.0
const LIST_ROWS := 8
const REPEAT_DELAY := 0.24

var showing_obituaries := false

var _index := 0
var _row := 0
var _found: Dictionary = {}
var _deaths: Array[String] = []
var _repeat := 0.0
## The press that opened the page is still down (CreditsPage has the reason).
var _opening := false
var _rects: Array[Rect2] = []


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	get_viewport().size_changed.connect(queue_redraw)
	resized.connect(queue_redraw)


func open() -> void:
	Deeds.record(Deeds.CABINET)
	_found.clear()
	for deed: String in Deeds.ALL:
		_found[deed] = Deeds.has(deed)
	_deaths = Obituaries.known()
	showing_obituaries = false
	_index = 0
	_row = 0
	_repeat = REPEAT_DELAY * 2.0
	_opening = true
	visible = true
	queue_redraw()


func back() -> void:
	GameAudio.cue("ui_back")
	visible = false
	closed.emit()


func turn() -> void:
	GameAudio.cue("ui_confirm")
	showing_obituaries = not showing_obituaries
	queue_redraw()


## The deed whose object is chosen.
func chosen() -> String:
	return Deeds.ALL[_index]


## What is on the card under the shelf: what it is, and what is said of it.
func card() -> PackedStringArray:
	var about: Dictionary = CabinetShelf.CARDS[chosen()]
	if _found.get(chosen(), false):
		return PackedStringArray([about["name"], about["says"]])
	return PackedStringArray(["NOT YET", about["hint"]])


func move(by: Vector2i) -> void:
	if showing_obituaries:
		if not _deaths.is_empty():
			_row = wrapi(_row + by.y + by.x, 0, _deaths.size())
	else:
		_index = wrapi(_index + by.x + by.y * COLUMNS, 0, Deeds.ALL.size())
	GameAudio.cue("ui_move")
	queue_redraw()


## A tap on an object chooses it.
func tap(at: Vector2) -> bool:
	if not visible or showing_obituaries or TouchControls.claims(get_parent(), at):
		return false
	for i: int in _rects.size():
		if _rects[i].has_point(at):
			_index = i
			GameAudio.cue("ui_move")
			queue_redraw()
			return true
	return false


func _input(event: InputEvent) -> void:
	if visible:
		TouchControls.tapped(self, event, tap)


func _process(delta: float) -> void:
	if not visible:
		return
	TouchControls.label(get_parent(), "TURN|ROUND", "BACK")
	if _opening:
		_opening = false
		return
	_repeat = maxf(0.0, _repeat - delta)
	var way := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var step := Vector2i.ZERO
	if way.length() > 0.5:
		step = Vector2i(signi(int(signf(way.x))), 0) if absf(way.x) > absf(way.y) \
			else Vector2i(0, signi(int(signf(way.y))))
	if step == Vector2i.ZERO:
		_repeat = 0.0
	elif is_zero_approx(_repeat):
		move(step)
		_repeat = REPEAT_DELAY
	if Input.is_action_just_pressed("jump"):
		turn()
	elif Input.is_action_just_pressed("attack") or Input.is_action_just_pressed("pause"):
		back()


func _draw() -> void:
	var view := size if size.x > 0.0 else get_viewport_rect().size
	if view.x <= 0.0:
		return
	UiPage.ground(self, view)
	var column := UiLayout.column(view, COLUMN_WIDTH)
	var top := UiPage.top(view)
	UiPage.heading(self, view, "OBITUARIES" if showing_obituaries else "THE CABINET")
	if showing_obituaries:
		_draw_obituaries(column, top)
	else:
		_draw_shelf(column, top)
	_draw_hint(view)


func _draw_shelf(column: Rect2, top: float) -> void:
	_rects.clear()
	var pitch := column.size.x / COLUMNS
	for i: int in Deeds.ALL.size():
		var row := i / COLUMNS
		var foot := Vector2(roundf(column.position.x + (i % COLUMNS + 0.5) * pitch),
			top + SHELF_TOP - 10.0 + row * SHELF_PITCH)
		if i % COLUMNS == 0:
			draw_rect(Rect2(column.position.x, foot.y, column.size.x, 1.0),
				UiTone.dim)
			draw_rect(Rect2(column.position.x, foot.y + 1.0, column.size.x, 3.0), UiTone.panel)
		var niche := Rect2(foot.x - 14.0, foot.y - 25.0, 28.0, 25.0)
		_rects.append(niche)
		draw_rect(niche, UiTone.with_alpha(UiTone.dim, 0.7 if i == _index else 0.38))
		CabinetShelf.draw(self, Deeds.ALL[i], foot, _found.get(Deeds.ALL[i], false))
	var says := card()
	var cx := column.position.x + column.size.x * 0.5
	var y := top + SHELF_TOP + SHELF_PITCH + 3.0
	UiType.draw_text(self, says[0], Vector2(cx, y), UiFont.Cut.TEXT, UiTone.text,
		UiFont.Align.CENTER)
	UiType.draw_text(self, says[1], Vector2(cx, y + 12.0), UiFont.Cut.MICRO,
		UiTone.dim, UiFont.Align.CENTER)


## The list, scrolled so that the chosen line is on it, and that line's epitaph.
func _draw_obituaries(column: Rect2, top: float) -> void:
	var cx := column.position.x + column.size.x * 0.5
	if _deaths.is_empty():
		UiType.draw_text(self, "NOBODY YET", Vector2(cx, top + 60.0), UiFont.Cut.TEXT,
			UiTone.text, UiFont.Align.CENTER)
		return
	var first := clampi(_row - LIST_ROWS + 1, 0, maxi(0, _deaths.size() - LIST_ROWS))
	for line: int in mini(LIST_ROWS, _deaths.size()):
		var cause := _deaths[first + line]
		var y := top + LIST_TOP - 8.0 + line * LIST_PITCH
		var picked := first + line == _row
		if picked:
			draw_rect(Rect2(column.position.x, y - 2.0, column.size.x, LIST_PITCH),
				UiTone.panel)
		var ink := UiPage.ink(picked)
		UiType.draw_text(self, String(Obituaries.CAUSES[cause]["name"]),
			Vector2(column.position.x + 8.0, y), UiFont.Cut.MICRO, ink, UiFont.Align.LEFT)
		UiType.draw_text(self, str(Obituaries.count(cause)),
			Vector2(column.end.x - 8.0, y), UiFont.Cut.MICRO, ink, UiFont.Align.RIGHT)
	UiType.draw_text(self, Obituaries.epitaph(_deaths[_row]),
		Vector2(cx, top + SHELF_TOP + SHELF_PITCH + 12.0), UiFont.Cut.MICRO,
		UiTone.dim, UiFont.Align.CENTER)


func _draw_hint(view: Vector2) -> void:
	var other := "THE SHELF" if showing_obituaries else "WHO DIED"
	UiPage.hint(self, view, PackedStringArray([
		"JUMP FOR %s   ·   SWORD TO GO BACK" % other, "JUMP: %s" % other,
	]), UiPage.thumbs_up(get_parent()))
