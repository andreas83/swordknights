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
## screen rather than a scene of its own, like the settings, so answering it is
## the menu appearing, not a load. The answer is saved as it is given
## (Gore.choose()); after that the same choice is a row of the settings page, and
## the last line says so.
##
## The cursor starts on BRUTAL: the default is the default. There is no way
## past without choosing, and no wrong button -- JUMP and SWORD both choose, as
## both open a row on the title screen behind it. Android's Back closes the
## app from here, as it does from there (MenuScene._notification()), and the
## question is still open next time.

signal answered()

const REPEAT_DELAY := 0.26
const ROW_HEIGHT := 22.0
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
	UiPage.ground(self, view)
	var left := UiPage.left(view)
	var grown := Gore.most() == Gore.Amount.BRUTAL
	UiPage.heading(self, view, "18+" if grown else "BLOOD")
	var y := UiPage.top(view) + 22.0
	UiType.draw_text(self, "PEOPLE COME APART IN THIS GAME." if grown
		else "THE SWORDS IN THIS GAME ARE SHARP.", Vector2(left, y), UiFont.Cut.TEXT, UiTone.text)

	y += 20.0
	_row_rects.clear()
	var order := offered()
	for i: int in order.size():
		var band := Rect2(0.0, y + i * ROW_HEIGHT, UiPage.column(view).size.x, ROW_HEIGHT)
		_row_rects.append(band)
		if i == _index:
			UiPage.mark(self, band)
		UiType.draw_text(self, Gore.word(order[i]), Vector2(left, band.get_center().y - 3.5),
			UiFont.Cut.TEXT, UiPage.ink(i == _index))

	y += order.size() * ROW_HEIGHT + 8.0
	UiType.draw_text(self, String(CAPTIONS[pointed_at()]), Vector2(left, y), UiFont.Cut.MICRO,
		UiTone.dim)
	UiPage.hint(self, view, PackedStringArray([
		"YOU CAN CHANGE YOUR MIND UNDER SETTINGS.",
		"ALSO UNDER SETTINGS",
	]), UiPage.thumbs_up(get_parent()))
