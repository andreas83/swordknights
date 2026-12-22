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
	draw_rect(Rect2(Vector2.ZERO, view), Palette.with_alpha(Palette.ink, 0.42))
	var content := UiLayout.content(view)
	var cx := roundf(view.x * 0.5)
	var top := content.position.y + 28.0
	UiFont.draw_text(self, "WHAT YEAR WERE YOU BORN?", Vector2(cx, top), UiFont.Cut.TEXT,
		Palette.paper, UiFont.Align.CENTER, 0.7)
	UiMarks.rule(self, Vector2(cx, top + 15.0), 54.0, Palette.with_alpha(Palette.light_soft, 0.8))

	var middle := top + 42.0
	_rects.clear()
	for i: int in STEPS.size():
		var plate := Rect2(Vector2(cx + STEP_X[i], middle) - STEP_SIZE * 0.5, STEP_SIZE)
		_rects.append(plate)
		draw_rect(plate, Palette.with_alpha(Palette.light_soft, 0.12))
		UiFont.draw_text(self, "%+d" % STEPS[i], Vector2(plate.get_center().x, middle - 3.0),
			UiFont.Cut.TEXT, Palette.with_alpha(Palette.paper, 0.8), UiFont.Align.CENTER, 0.6)
	_rects.append(Rect2(cx - 34.0, middle - 13.0, 68.0, 26.0))
	UiFont.draw_text(self, str(_year), Vector2(cx, middle - 7.0), UiFont.Cut.DISPLAY,
		Palette.light if _moved else Palette.with_alpha(Palette.paper, 0.45),
		UiFont.Align.CENTER, 0.85)
	UiFont.draw_text(self, "KEPT ON THIS DEVICE, SENT TO NOBODY", Vector2(cx, middle + 25.0),
		UiFont.Cut.MICRO, Palette.with_alpha(Palette.light_soft, 0.85), UiFont.Align.CENTER, 0.6)

	# Cut into the rail, and moved to its left end under the thumb buttons, as
	# every page's hint is.
	var surface := get_parent().get_node_or_null(^"TouchControls/Surface") as Control
	var thumbs := surface != null and surface.visible
	var hint := UiFont.fit(PackedStringArray([
		"UP / DOWN  10 YEARS   ·   LEFT / RIGHT  1   ·   JUMP WHEN IT IS RIGHT",
		"SET THE YEAR, THEN JUMP",
		"SET THE YEAR",
	]), content.size.x * (0.5 if thumbs else 1.0), UiFont.Cut.MICRO)
	UiFont.draw_text(self, hint,
		Vector2(content.position.x if thumbs else cx, UiLayout.rail(view) + 1.0),
		UiFont.Cut.MICRO, Palette.with_alpha(Palette.paper, 0.66),
		UiFont.Align.LEFT if thumbs else UiFont.Align.CENTER)
