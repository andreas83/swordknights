class_name AgeNote
extends Control
## The very first page of the first start: what year were you born?
##
## It comes before GoreNote, because what that page may offer depends on the
## answer (PlayerAge). It asks for a year rather than "are you 18", and does not
## say what hangs on it, so that it does not tell anybody which answer to give.
##
## It opens on this year, which is nobody's answer, and JUMP does nothing until
## the year has been moved: the question is asked once, and a thumb already
## tapping to get past the start must not have answered it. Up and down go by
## ten years, left and right by one; each step is a place to tap as well, and
## a tap on the year itself is JUMP. Android's Back closes the app, as from
## the page after this one.

signal answered()

const REPEAT_DELAY := 0.17
const TAP_HOLD := 0.42
const STEPS: Array[int] = [-10, -1, 1, 10]
## Each step's place, from the middle: centres, and the size of a thumb.
const STEP_X: Array[float] = [-94.0, -54.0, 54.0, 94.0]
const STEP_SIZE := Vector2(34.0, 26.0)

var _year := PlayerAge.this_year()
var _moved := false
var _repeat := 0.0
var _hold := 0.0
## Where each step, and last the year, can be tapped, as last drawn.
var _rects: Array[Rect2] = []


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	get_viewport().size_changed.connect(queue_redraw)
	# As the settings page: shown before it is laid out, drawn again once it is.
	resized.connect(queue_redraw)
	visibility_changed.connect(queue_redraw)


func year() -> int:
	return _year


func step(by: int) -> void:
	_year = clampi(_year + by, PlayerAge.EARLIEST, PlayerAge.this_year())
	_moved = true
	GameAudio.cue("ui_move")
	queue_redraw()


func confirm() -> void:
	if not _moved:
		GameAudio.cue("ui_back")
		return
	var err := PlayerAge.answer(_year)
	if err != OK:
		push_warning("age: could not save the answer: %s" % error_string(err))
	GameAudio.cue("ui_confirm")
	visible = false
	answered.emit()


func tap(at: Vector2) -> bool:
	if not visible or TouchControls.claims(get_parent(), at):
		return false
	for i: int in _rects.size():
		if not _rects[i].has_point(at):
			continue
		_hold = TAP_HOLD
		if i < STEPS.size():
			step(STEPS[i])
		else:
			confirm()
		return true
	return false


## Where STEPS[i] can be tapped, or the year for STEPS.size().
func rect_of(i: int) -> Rect2:
	return _rects[i] if i < _rects.size() else Rect2()


func _input(event: InputEvent) -> void:
	if visible:
		TouchControls.tapped(self, event, tap)


func _process(delta: float) -> void:
	if not visible:
		return
	_repeat = maxf(0.0, _repeat - delta)
	_hold = maxf(0.0, _hold - delta)
	TouchControls.label(get_parent(), "OK", "OK")
	var tens := Input.get_axis("move_up", "move_down")
	var ones := Input.get_axis("move_left", "move_right")
	if absf(tens) <= 0.5 and absf(ones) <= 0.5:
		_repeat = 0.0
	elif is_zero_approx(_hold) and is_zero_approx(_repeat):
		step(-int(signf(tens)) * 10 if absf(tens) > 0.5 else int(signf(ones)))
		_repeat = REPEAT_DELAY
	if Input.is_action_just_pressed("jump") or Input.is_action_just_pressed("attack"):
		confirm()


func _draw() -> void:
	var view := size if size.x > 0.0 else get_viewport_rect().size
	if view.x <= 0.0:
		return
	UiPage.ground(self, view)
	var cx := roundf(view.x * 0.5)
	var top := UiPage.top(view) + 26.0
	UiType.draw_text(self, "WHAT YEAR WERE YOU BORN?", Vector2(cx, top), UiFont.Cut.TEXT,
		UiTone.text, UiFont.Align.CENTER)

	var middle := top + 42.0
	_rects.clear()
	for i: int in STEPS.size():
		var plate := Rect2(Vector2(cx + STEP_X[i], middle) - STEP_SIZE * 0.5, STEP_SIZE)
		_rects.append(plate)
		draw_rect(plate, UiTone.panel)
		UiType.draw_text(self, "%+d" % STEPS[i], Vector2(plate.get_center().x, middle - 3.0),
			UiFont.Cut.TEXT, UiTone.text, UiFont.Align.CENTER)
	_rects.append(Rect2(cx - 34.0, middle - 13.0, 68.0, 26.0))
	UiType.draw_text(self, str(_year), Vector2(cx, middle - 7.0), UiFont.Cut.DISPLAY,
		UiTone.lit if _moved else UiTone.with_alpha(UiTone.dim, 0.7),
		UiFont.Align.CENTER)
	UiType.draw_text(self, "KEPT ON THIS DEVICE, SENT TO NOBODY", Vector2(cx, middle + 25.0),
		UiFont.Cut.MICRO, UiTone.dim, UiFont.Align.CENTER)

	UiPage.hint(self, view, PackedStringArray([
		"UP / DOWN  10 YEARS   ·   LEFT / RIGHT  1   ·   JUMP WHEN IT IS RIGHT",
		"SET THE YEAR, THEN JUMP",
		"SET THE YEAR",
	]), UiPage.thumbs_up(get_parent()))
