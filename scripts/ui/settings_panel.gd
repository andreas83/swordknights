class_name SettingsPanel
extends Control
## Two short pages of what a player can set: SOUND -- volume, and the one
## switch that silences the game -- and GAME, everything that is not a sound.
##
## Two since the blood row made nine, which do not fit (docs/ui.md,
## "Settings"). The first row of both is the pages' names, side by side: left
## and right turn the page, JUMP turns it, and a tap on a name goes to it. A
## page is not a way in, so BACK and SWORD leave from either.
##
## A sub-screen of the menu rather than a mode: it is not something you play,
## and ModeRegistry is the list of things you play.
##
## LONGER WARNINGS is here because this is where a player looks for anything
## they can set, and a page of its own for one switch would be a page nobody
## opens. It writes through Assist.set_longer_warnings(), which saves for
## itself (scripts/core/assist.gd). HAPTICS is here for the same reason: the
## buzz on a landing or a hit (Flow.haptic()) was on by default on a phone and
## could not be switched off anywhere. It writes through
## Flow.set_haptics_enabled(), which saves for itself, and buzzes once when
## switched on, so the switch is felt as well as read.
##
## The blood row is Gore's three levels (scripts/core/gore.gd), saved as they are
## stepped through; it is the same choice the first start asks for.
##
## The SOUND page already existed — AudioDirector persists master, music, SFX
## and mute to user://audio.cfg — and only a keyboard `M` could reach any of
## it. This panel is the rest of that feature. It writes through
## `AudioDirector.set_volume()` and `AudioDirector.toggle_mute()`, which save
## for themselves, and it listens to `AudioDirector.settings.changed` so a
## change made elsewhere (the mute key, the touch button) is on screen
## immediately.
##
## Driven by the same four actions as the menu, so a keyboard, a gamepad and
## the on-screen stick all work: up/down to choose, left/right to set, jump to
## confirm, sword to go back. Rows can be tapped, as on every page: a tap
## selects, a tap on the selected row does what JUMP would -- flips a switch,
## goes BACK -- and a tap on a gauge's cells sets the volume there.
##
## Under the list, small and dim, the build that is running: its name, build
## number and commit. Here rather than on the title screen because only the
## person reporting a bug needs it, and they will look for it where the
## settings are; the title screen says the version, and when there is a newer one.
##
## It draws words only. The wall behind it is the title screen's (MenuScene._hang()),
## with the picture still on it, in the theme that THEME stands on: a theme is chosen
## by looking at it.

signal closed()

const BuildStamp := preload("res://scripts/core/build_stamp.gd")

const REPEAT_DELAY := 0.22
const REPEAT_FIRST := 0.42
const STEP := 0.1
const GAUGE_CELLS := 10
## Six rows at the most on a page: as tall as they go with the build line still clear of
## the hint. The rows meet, so a tap has no gap to fall in.
const ROW_HEIGHT := 20.0
## From the heading's cap line to the first row.
const LIST_DROP := 22.0
## The gauge's cells, as drawn and as tapped.
const GAUGE_CELL := Vector2(4.0, 7.0)
## How long the stick is ignored after a tap: the same thumb is now on the
## floating stick, and a wobble in the tap is not a second move.
const TAP_HOLD := 0.42

enum Kind { GAUGE, TOGGLE, ACTION, CHOICE, PAGES }

const PAGE_NAMES: Array[String] = ["SOUND", "GAME"]
const SOUND := 0
const GAME := 1

## Test seam: set before _ready to drive a panel without the autoload.
var audio: Node

var _page := SOUND
## On the first row under the pages' names: what most visits are for.
var _index := 1
var _repeat := 0.0
var _hold := 0.0
var _settings: AudioSettings
var _theme: StringName = GameTheme.current
## Where each row, and each gauge's cells, can be tapped, as last drawn.
var _row_rects: Array[Rect2] = []
var _gauge_rects: Dictionary = {}
var _pages: Array[Array] = [
	[
		{"id": "page", "label": "", "kind": Kind.PAGES, "bus": &""},
		{"id": "master", "label": "MASTER", "kind": Kind.GAUGE, "bus": &"Master"},
		{"id": "music", "label": "MUSIC", "kind": Kind.GAUGE, "bus": &"Music"},
		{"id": "sfx", "label": "SWORDS", "kind": Kind.GAUGE, "bus": &"SFX"},
		{"id": "mute", "label": "MUTE", "kind": Kind.TOGGLE, "bus": &""},
		{"id": "back", "label": "BACK", "kind": Kind.ACTION, "bus": &""},
	],
	[
		{"id": "page", "label": "", "kind": Kind.PAGES, "bus": &""},
		{"id": "gore", "label": "BLOOD", "kind": Kind.CHOICE, "bus": &""},
		{"id": "haptics", "label": "HAPTICS", "kind": Kind.TOGGLE, "bus": &""},
		{"id": "warnings", "label": "LONGER WARNINGS", "kind": Kind.TOGGLE, "bus": &""},
		{"id": "theme", "label": "THEME", "kind": Kind.CHOICE, "bus": &""},
		{"id": "back", "label": "BACK", "kind": Kind.ACTION, "bus": &""},
	],
]
var _rows: Array[Dictionary] = []


func _init() -> void:
	_rows.assign(_pages[_page])


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if audio == null:
		audio = get_tree().root.get_node_or_null(^"AudioDirector")
	_settings = audio.settings if audio != null else AudioSettings.new()
	if not _settings.changed.is_connected(queue_redraw):
		_settings.changed.connect(queue_redraw)
	get_viewport().size_changed.connect(queue_redraw)
	# A hidden Control is not laid out, so the frame it is shown on its rect is
	# still zero. Redraw once it has one.
	resized.connect(queue_redraw)
	visibility_changed.connect(queue_redraw)


## The rows of the page that is open.
func rows() -> Array[Dictionary]:
	return _rows


func page() -> int:
	return _page


## Opens page `to`, SOUND or GAME, on the row the cursor is on or the last.
func turn_to(to: int) -> void:
	if to == _page:
		return
	_page = to
	_rows.assign(_pages[to])
	_index = mini(_index, _rows.size() - 1)
	# The old page's places are not this one's: nothing to tap until it is drawn.
	_row_rects.clear()
	_gauge_rects.clear()
	queue_redraw()


## The running build, as this page prints it.
func build_line() -> String:
	return DevUpdate.running_label(BuildStamp.NAME, BuildStamp.CODE, BuildStamp.SHA)


func index() -> int:
	return _index


## The theme the THEME row stands on. Not yet the theme in use: a theme is set
## before a scene is built and never under one (GameTheme.use()), and this
## page is drawn over a standing title. So the row only chooses, and the title
## is built again in the choice when the page closes
## (MenuScene._close_settings()).
func chosen_theme() -> StringName:
	return _theme


## The value a row shows, 0..1 for a gauge and 0/1 for the switch. Public so a
## test can read the panel without reading pixels.
func value_of(row: Dictionary) -> float:
	match int(row["kind"]):
		Kind.GAUGE:
			return _settings.linear_for(row["bus"])
		Kind.TOGGLE:
			return 1.0 if is_on(row) else 0.0
		_:
			return 0.0


## Whether a toggle row is switched on: MUTE when the game is silent, LONGER
## WARNINGS when the assist is on, HAPTICS when the phone buzzes.
func is_on(row: Dictionary) -> bool:
	match String(row["id"]):
		"warnings":
			return Assist.longer_warnings()
		"haptics":
			return Flow.haptics_enabled()
		_:
			return _settings.muted


func move(by: int) -> void:
	_index = wrapi(_index + by, 0, _rows.size())
	_play("ui_move")
	queue_redraw()


## Left/right on the selected row. `by` is -1 or 1.
func adjust(by: int) -> void:
	var row := _rows[_index]
	match int(row["kind"]):
		Kind.GAUGE:
			var next := snappedf(
				clampf(value_of(row) + float(by) * STEP, 0.0, 1.0), STEP
			)
			if is_equal_approx(next, value_of(row)):
				return
			_set_volume(row["bus"], next)
			_play("ui_move")
		Kind.TOGGLE:
			# Right turns the switch on, left turns it off; on the MUTE row
			# "on" is silence.
			if (by > 0) != is_on(row):
				_flip(row)
		Kind.CHOICE:
			if String(row["id"]) == "gore":
				_choose_gore(Gore.next(by))
			else:
				_theme = GameTheme.step(_theme, by)
			_play("ui_move")
		Kind.PAGES:
			turn_to(wrapi(_page + by, 0, _pages.size()))
			_play("ui_move")
		_:
			return
	queue_redraw()


## Jump on the selected row.
func confirm() -> void:
	var row := _rows[_index]
	match int(row["kind"]):
		Kind.ACTION:
			_play("ui_back")
			closed.emit()
		Kind.TOGGLE:
			_flip(row)
			queue_redraw()
		_:
			# A gauge has nothing to confirm, so the press nudges it and is
			# felt; a choice steps on to its next option.
			adjust(1)


func back() -> void:
	_play("ui_back")
	closed.emit()


## A tap at `at`, in this control's coordinates: selects a row, or on the
## selected row does what JUMP does there -- except on a gauge's cells, where
## it sets the volume to the cell tapped (the first cell, tapped when it is
## all that is lit, is silence). True if it landed on a row; a tap that is a
## thumb button's is the button's alone (TouchControls.claims()).
func tap(at: Vector2) -> bool:
	if not visible or TouchControls.claims(get_parent(), at):
		return false
	for row: int in _row_rects.size():
		if not _row_rects[row].has_point(at):
			continue
		_hold = TAP_HOLD
		if int(_rows[row]["kind"]) == Kind.PAGES:
			# A name is a place to go, not a row to select first.
			_index = row
			turn_to(SOUND if at.x < _row_rects[row].get_center().x else GAME)
			_play("ui_move")
		elif row != _index:
			_index = row
			_play("ui_move")
		elif _gauge_rects.has(row) and (_gauge_rects[row] as Rect2).has_point(at):
			_set_from_cell(_rows[row], _gauge_rects[row], at.x)
		else:
			confirm()
		queue_redraw()
		return true
	return false


## Where row `row` can be tapped; empty until the panel has been drawn.
func row_rect(row: int) -> Rect2:
	return _row_rects[row] if row < _row_rects.size() else Rect2()


## Where row `row`'s gauge can be tapped; empty for a row with none.
func gauge_rect(row: int) -> Rect2:
	return _gauge_rects.get(row, Rect2())


func _set_from_cell(row: Dictionary, gauge: Rect2, x: float) -> void:
	var cell := clampi(int((x - gauge.position.x) / (GAUGE_CELL.x + 1.0)), 0, GAUGE_CELLS - 1)
	var next := float(cell + 1) * STEP
	if cell == 0 and is_equal_approx(value_of(row), next):
		next = 0.0
	if is_equal_approx(next, value_of(row)):
		return
	_set_volume(row["bus"], next)
	_play("ui_move")


## Touch only, as the title screen listens: the emulated mouse click a real
## touch also makes would be a second tap.
func _input(event: InputEvent) -> void:
	if visible:
		TouchControls.tapped(self, event, tap)


## What JUMP does on the selected row, for the thumb button's word: a gauge
## steps up, a switch flips, BACK goes back.
func jump_word() -> String:
	match int(_rows[_index]["kind"]):
		Kind.GAUGE:
			return "LOUDER|MORE"
		Kind.TOGGLE:
			return "SWITCH"
		Kind.CHOICE:
			return "NEXT"
		Kind.PAGES:
			return "TURN"
		_:
			return "BACK"


func _process(delta: float) -> void:
	if not visible:
		return
	_repeat = maxf(0.0, _repeat - delta)
	_hold = maxf(0.0, _hold - delta)
	# The page draws over the title screen, whose controls these are.
	TouchControls.label(get_parent(), jump_word(), "BACK")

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


func _set_volume(bus: StringName, value: float) -> void:
	if audio != null:
		audio.set_volume(bus, value)
	else:
		match String(bus):
			"Music":
				_settings.music = value
			"SFX":
				_settings.sfx = value
			_:
				_settings.master = value


func _flip(row: Dictionary) -> void:
	match String(row["id"]):
		"warnings":
			var err := Assist.set_longer_warnings(not Assist.longer_warnings())
			if err != OK:
				push_warning("assist: could not save: %s" % error_string(err))
		"haptics":
			Flow.set_haptics_enabled(not Flow.haptics_enabled())
			# Felt as well as read: what HAPTICS ON means, once.
			Flow.haptic(0.6)
		_:
			_toggle_mute()
			return
	_play("ui_confirm")


func _choose_gore(level: Gore.Amount) -> void:
	var err := Gore.choose(level)
	if err != OK:
		push_warning("gore: could not save: %s" % error_string(err))


func _toggle_mute() -> void:
	if audio != null:
		audio.toggle_mute()
	else:
		_settings.muted = not _settings.muted
	_play("ui_confirm")


func _play(event: String) -> void:
	if audio != null:
		audio.play(event)


## --- drawing ----------------------------------------------------------------

func _draw() -> void:
	# Measured against the viewport rather than this node's own rect: a panel
	# that was created hidden has no rect until the layout pass after it is
	# shown, and the first frame of a settings screen should not be blank.
	var view := size if size.x > 0.0 else get_viewport_rect().size
	if view.x <= 0.0:
		return
	UiPage.heading(self, view, "SETTINGS")
	var column := UiPage.column(view)
	var y := UiPage.top(view) + LIST_DROP
	_row_rects.clear()
	_gauge_rects.clear()
	for i: int in _rows.size():
		var rect := Rect2(0.0, y + i * ROW_HEIGHT, column.size.x, ROW_HEIGHT)
		_row_rects.append(rect)
		var gauge := _draw_row(_rows[i], rect, UiPage.left(view), i == _index)
		if gauge.has_area():
			_gauge_rects[i] = gauge

	# The person reporting a bug needs all of it, so it stands where no button does.
	UiType.draw_text(self, build_line(), Vector2(UiPage.left(view),
		y + _rows.size() * ROW_HEIGHT + 4.0), UiFont.Cut.MICRO,
		UiTone.with_alpha(UiTone.dim, 0.7))
	UiPage.hint(self, view, PackedStringArray([
		"LEFT / RIGHT TO SET   ·   SWORD TO GO BACK", "SWORD TO GO BACK",
	]), UiPage.thumbs_up(get_parent()), column.size.x - UiPage.INSET)


## Draws one row; returns its gauge's cells, grown to the row's height so a
## thumb need not land on a seven-unit cell, or an empty rect.
func _draw_row(row: Dictionary, rect: Rect2, left: float, selected: bool) -> Rect2:
	var right := rect.end.x - 8.0
	var y := rect.get_center().y - UiType.cap(UiFont.Cut.TEXT) * 0.5
	if selected:
		UiPage.mark(self, rect)
	UiType.draw_text(self, String(row["label"]), Vector2(left, y), UiFont.Cut.TEXT,
		UiPage.ink(selected))

	match int(row["kind"]):
		Kind.GAUGE:
			var wide := GAUGE_CELLS * (GAUGE_CELL.x + 1.0) - 1.0
			var at := Vector2(right - wide - 2.0, y)
			UiMarks.gauge(self, at, GAUGE_CELLS, GAUGE_CELL, value_of(row),
				UiTone.text, selected)
			return Rect2(at.x, rect.position.y, wide, ROW_HEIGHT)
		Kind.TOGGLE:
			var on := is_on(row)
			_draw_word("ON" if on else "OFF", Vector2(right, y),
				UiTone.lit if on else UiTone.dim)
		Kind.PAGES:
			_draw_pages(left, rect.end.x, y)
		Kind.CHOICE when String(row["id"]) == "gore":
			_draw_word(Gore.word(Gore.level()), Vector2(right, y),
				UiTone.lit if selected else UiTone.dim)
		Kind.CHOICE:
			# The choice by name; lit while it differs from the theme the
			# title is standing in, which is the one it will be rebuilt in.
			var waiting := _theme != GameTheme.current
			_draw_word(String(GameTheme.CATALOGUE[_theme]["name"]), Vector2(right, y),
				UiTone.lit if waiting or selected else UiTone.dim)
		_:
			pass
	return Rect2()


## The pages' names, each in the middle of its half of the row, the open one
## lit and underlined.
func _draw_pages(left: float, right: float, y: float) -> void:
	var half := (right - left) * 0.5
	for i: int in PAGE_NAMES.size():
		var at := Vector2(left + half * i, y)
		var wide := UiType.draw_text(self, PAGE_NAMES[i], at, UiFont.Cut.TEXT,
			UiPage.ink(i == _page))
		if i == _page:
			draw_rect(Rect2(at + Vector2(0.0, 10.0), Vector2(wide, 1.0)), UiTone.mark)


## A row's value as a word, set against the row's right end where a gauge's
## last cell would be.
func _draw_word(word: String, row_end: Vector2, tone: Color) -> void:
	UiType.draw_text(self, word, row_end + Vector2(-2.0, 1.0), UiFont.Cut.MICRO, tone,
		UiFont.Align.RIGHT)
