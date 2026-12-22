class_name GoreNote
extends Control
## The first start's question after the player's age (AgeNote): this game is for
## adults, and how much of that would you like.
##
## Somebody not old enough for BRUTAL is asked about the rest, in other words
## (Gore.most()); somebody old enough for none of it is not asked at all
## (MenuScene._age_answered()).
##
## Asked once, before the title screen, because BRUTAL is the default and
## nobody should learn that from the first kill. It is a page of the title
## screen rather than a scene of its own, like the settings, so the city is
## already behind it and answering it is the menu appearing, not a load. The
## answer is saved as it is given (Gore.choose()); after that the same choice
## is a row of the settings page, and the last line says so.
##
## The cursor starts on BRUTAL: the default is the default. There is no way
## past without choosing, and no wrong button -- JUMP and SWORD both choose, as
## both open a row on the title screen behind it. Android's Back closes the
## app from here, as it does from there (MenuScene._notification()), and the
## question is still open next time.

signal answered()

const REPEAT_DELAY := 0.26
## Twice the settings page's air: three rows, and the page is about them.
const ROW_HEIGHT := 16.0
const COLUMN_WIDTH := 120.0
const TAP_HOLD := 0.42
const ORDER: Array[Gore.Amount] = [Gore.Amount.BRUTAL, Gore.Amount.STANDARD, Gore.Amount.OFF]
const CAPTIONS := {
	Gore.Amount.BRUTAL: "NOBODY LEAVES IN ONE PIECE",
	Gore.Amount.STANDARD: "THEY BLEED, BUT THEY KEEP THEIR LIMBS",
	Gore.Amount.OFF: "THEY LIE DOWN AND STAY THERE",
}

var _index := 0
var _repeat := 0.0
var _hold := 0.0
## Where each row can be tapped, as last drawn.
var _row_rects: Array[Rect2] = []


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	get_viewport().size_changed.connect(queue_redraw)
	# As the settings page: shown before it is laid out, drawn again once it is.
	resized.connect(queue_redraw)
	visibility_changed.connect(queue_redraw)


## The level under the cursor.
func pointed_at() -> Gore.Amount:
	return offered()[_index]


## The levels this player may choose from, most first.
func offered() -> Array[Gore.Amount]:
	return ORDER.filter(func(of: Gore.Amount) -> bool: return of <= Gore.most())


func move(by: int) -> void:
	_index = wrapi(_index + by, 0, offered().size())
	GameAudio.cue("ui_move")
	queue_redraw()


func confirm() -> void:
	var err := Gore.choose(pointed_at())
	if err != OK:
		push_warning("gore: could not save the choice: %s" % error_string(err))
	GameAudio.cue("ui_confirm")
	visible = false
	answered.emit()


## A tap selects, and a tap on the selected row chooses it, as on every page.
func tap(at: Vector2) -> bool:
	if not visible or TouchControls.claims(get_parent(), at):
		return false
	for row: int in _row_rects.size():
		if not _row_rects[row].has_point(at):
			continue
		_hold = TAP_HOLD
		if row == _index:
			confirm()
		else:
			move(row - _index)
		return true
	return false


func row_rect(row: int) -> Rect2:
	return _row_rects[row] if row < _row_rects.size() else Rect2()


func _input(event: InputEvent) -> void:
	if visible:
		TouchControls.tapped(self, event, tap)


func _process(delta: float) -> void:
	if not visible:
		return
	_repeat = maxf(0.0, _repeat - delta)
	_hold = maxf(0.0, _hold - delta)
	TouchControls.label(get_parent(), "CHOOSE|PICK", "CHOOSE|PICK")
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


func _draw() -> void:
	var view := size if size.x > 0.0 else get_viewport_rect().size
	if view.x <= 0.0:
		return
	draw_rect(Rect2(Vector2.ZERO, view), Palette.with_alpha(Palette.ink, 0.42))
	var column := UiLayout.column(view, COLUMN_WIDTH)
	var cx := column.position.x + column.size.x * 0.5
	var top := UiLayout.content(view).position.y + 14.0

	var grown := Gore.most() == Gore.Amount.BRUTAL
	UiFont.draw_text(self, "18+" if grown else "BLOOD", Vector2(cx, top), UiFont.Cut.DISPLAY,
		Palette.paper, UiFont.Align.CENTER, 0.85)
	var y := top + UiFont.cap(UiFont.Cut.DISPLAY) + 7.0
	UiMarks.rule(self, Vector2(cx, y), 54.0, Palette.with_alpha(Palette.light_soft, 0.8))
	y += 10.0
	var warning := "PEOPLE COME APART IN THIS GAME." if grown \
		else "THE SWORDS IN THIS GAME ARE SHARP."
	UiFont.draw_text(self, warning, Vector2(cx, y), UiFont.Cut.TEXT, Palette.paper,
		UiFont.Align.CENTER, 0.7)

	y += 23.0
	_row_rects.clear()
	var order := offered()
	for i: int in order.size():
		var row_y := y + i * ROW_HEIGHT
		var band := Rect2(column.position.x, row_y - 4.0, column.size.x, ROW_HEIGHT)
		_row_rects.append(band)
		var chosen := i == _index
		if chosen:
			draw_rect(band, Palette.with_alpha(Palette.light_soft, 0.16))
			UiMarks.caret(self, Vector2(band.position.x - 6.0, row_y + 3.5), 4.0, Palette.light)
		UiFont.draw_text(self, Gore.word(order[i]), Vector2(cx, row_y), UiFont.Cut.TEXT,
			Palette.paper if chosen else Palette.with_alpha(Palette.paper, 0.7),
			UiFont.Align.CENTER, 0.5)

	y += order.size() * ROW_HEIGHT + 5.0
	UiFont.draw_text(self, String(CAPTIONS[pointed_at()]), Vector2(cx, y), UiFont.Cut.MICRO,
		Palette.with_alpha(Palette.light_soft, 0.85), UiFont.Align.CENTER, 0.6)
	_draw_hint(UiLayout.content(view), cx, UiLayout.rail(view))


## Cut into the rail as every page's hint is, and like theirs moved to its left
## end and shortened when the thumb buttons stand on the right one.
func _draw_hint(content: Rect2, cx: float, rail: float) -> void:
	var surface := get_parent().get_node_or_null(^"TouchControls/Surface") as Control
	var thumbs := surface != null and surface.visible
	var hint := UiFont.fit(PackedStringArray([
		"YOU CAN CHANGE YOUR MIND UNDER SETTINGS.",
		"ALSO UNDER SETTINGS",
	]), content.size.x * (0.5 if thumbs else 1.0), UiFont.Cut.MICRO)
	UiFont.draw_text(self, hint, Vector2(content.position.x if thumbs else cx, rail + 1.0),
		UiFont.Cut.MICRO, Palette.with_alpha(Palette.paper, 0.66),
		UiFont.Align.LEFT if thumbs else UiFont.Align.CENTER)
