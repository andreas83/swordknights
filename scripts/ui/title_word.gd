class_name TitleWord
extends Node2D
## The word on the title screen, which is also three secrets.
##
## - **A door.** Holding LEFT pushes it aside, and behind it is the cabinet
##   (`opened`). Once anything has been found it stands a little open, with
##   light in the gap.
## - **An ear.** LEFT RIGHT LEFT LEFT RIGHT, and every blow in the game honks
##   until it is said again or the app is closed (GameAudio.honks).
## - **A ledge.** On a Friday the 13th a cat walks along the top of it, stops at
##   the end, looks at you, and pushes the S off.
##
## LEFT and RIGHT do nothing else on that screen, so nothing here can be hit
## by somebody choosing a mode.

signal opened()

const WORD := "SWORDKNIGHTS"
const WITHOUT := "WORDKNIGHTS"
const PUSH_TIME := 1.1
const SLIDE := 46.0
const AJAR := 4.0
const CODE: Array[String] = [
	"move_left", "move_right", "move_left", "move_left", "move_right",
]
## A pause longer than this and the word has stopped listening.
const PATIENCE := 1.2

## The cat, in seconds from the title being there.
const CAT_COMES := 3.0
const CAT_SPEED := 22.0
const CAT_LOOKS := 1.6
const CAT_PUSHES := 0.5
const FALL := 260.0

## Injected: the date, as Time.get_date_dict_from_system() gives it.
var today: Dictionary = {}

var pushed := 0.0
var letter_gone := false

var _at := Vector2.ZERO
var _rail := 0.0
var _heard := 0
var _since := 0.0
var _spent := false
var _ajar := false
var _time := 0.0
var _cat := 0.0
var _letter_time := 0.0


func _ready() -> void:
	if today.is_empty():
		today = Time.get_date_dict_from_system()
	_ajar = Deeds.ALL.any(func(deed: String) -> bool: return Deeds.has(deed))


static func is_unlucky(date: Dictionary) -> bool:
	return int(date.get("day", 0)) == 13 \
		and int(date.get("weekday", -1)) == Time.WEEKDAY_FRIDAY


## Where the word stands: the middle of its cap line, and the rail under it.
func place(at: Vector2, rail: float) -> void:
	_at = at
	_rail = rail


## One frame with the title screen in the player's hands.
func listen(delta: float) -> void:
	_time += delta
	_since += delta
	_hear()
	# Pushed only by a hold: the code's own taps never get it far.
	if Input.is_action_pressed("move_left") and not _spent:
		pushed = minf(1.0, pushed + delta / PUSH_TIME)
		if pushed >= 1.0:
			_spent = true
			_ajar = true
			opened.emit()
	else:
		if not Input.is_action_pressed("move_left"):
			_spent = false
		pushed = maxf(0.0, pushed - delta * 3.0)
	if is_unlucky(today):
		_walk_the_cat(delta)
	queue_redraw()


func _hear() -> void:
	if _since > PATIENCE:
		_heard = 0
	for action: String in ["move_left", "move_right"]:
		if not Input.is_action_just_pressed(action):
			continue
		_since = 0.0
		if action == CODE[_heard]:
			_heard += 1
		else:
			_heard = 1 if action == CODE[0] else 0
	if _heard == CODE.size():
		_heard = 0
		GameAudio.honks = not GameAudio.honks
		GameAudio.cue(&"honk", {"pitch": 1.0 if GameAudio.honks else 0.7})
		Deeds.record(Deeds.HONK)


## --- the cat -----------------------------------------------------------------

func _width() -> float:
	return UiFont.width(WORD, UiFont.Cut.DISPLAY)


## How long the cat is on its way: from the word's right end to its W.
func _walk_time() -> float:
	return (_width() - 24.0) / CAT_SPEED


func _walk_the_cat(delta: float) -> void:
	_cat += delta
	var push_at := CAT_COMES + _walk_time() + CAT_LOOKS + CAT_PUSHES
	if not letter_gone and _cat >= push_at:
		letter_gone = true
		_letter_time = 0.0
		GameAudio.cue("ui_move", {"pitch": 0.6})
	elif letter_gone and _letter_time >= 0.0:
		var before := _letter_time
		_letter_time += delta
		if before < _fall_time() and _letter_time >= _fall_time():
			GameAudio.cue(&"masonry", {"pitch": 1.7, "volume_db": -6.0})
			Deeds.record(Deeds.FRIDAY)


func _fall_time() -> float:
	return sqrt(2.0 * maxf(1.0, _rail - _at.y - UiFont.cap(UiFont.Cut.DISPLAY)) / FALL)


## --- drawing -----------------------------------------------------------------

func _draw() -> void:
	var half := _width() * 0.5
	var slide := roundf(maxf(pushed * SLIDE, AJAR if _ajar else 0.0))
	var cap := UiFont.cap(UiFont.Cut.DISPLAY)
	if slide > 0.0:
		# What is behind it: a dark opening, and light at the far edge.
		draw_rect(Rect2(_at.x + half - slide + 1.0, _at.y - 2.0, slide, cap + 4.0), Palette.ink)
		draw_rect(Rect2(_at.x + half, _at.y - 2.0, 1.0, cap + 4.0), Palette.light)
	var end := Vector2(_at.x + half - slide, _at.y)
	UiFont.draw_text(self, WITHOUT if letter_gone else WORD, end, UiFont.Cut.DISPLAY,
		Palette.paper, UiFont.Align.RIGHT, 0.85)
	if not is_unlucky(today):
		return
	if letter_gone:
		_draw_letter(Vector2(_at.x - half, _at.y), cap)
	if _cat > CAT_COMES:
		_draw_cat(Vector2(_at.x + half - slide, _at.y))


func _draw_letter(from: Vector2, cap: float) -> void:
	var t := minf(_letter_time, _fall_time())
	var wide := UiFont.width("S", UiFont.Cut.DISPLAY)
	var middle := from + Vector2(wide * 0.5 - t * 8.0, cap * 0.5 + 0.5 * FALL * t * t)
	# It lands on its side, in quarter turns: a bitmap letter has no others.
	var turns := 1 if t >= _fall_time() else int(t * 9.0) % 4
	draw_set_transform(middle.round(), turns * PI * 0.5)
	UiFont.draw_text(self, "S", Vector2(0.0, -cap * 0.5), UiFont.Cut.DISPLAY, Palette.paper,
		UiFont.Align.CENTER, 0.85)
	draw_set_transform(Vector2.ZERO)


## Black, on the letters, going left. Then sitting, eyes on you. Low: there are
## eight units between the word and the lintel, and black on that is no cat.
func _draw_cat(right_end: Vector2) -> void:
	var t := _cat - CAT_COMES
	var walking := t < _walk_time()
	var at := (right_end - Vector2(minf(t, _walk_time()) * CAT_SPEED, 0.0)).round()
	var ink := Palette.ink
	if walking:
		var step := int(t * 8.0) % 2
		draw_rect(Rect2(at + Vector2(-5.0, -6.0), Vector2(10.0, 3.0)), ink)
		for leg: float in [-5.0 + step, -2.0 - step, 2.0 + step, 4.0 - step]:
			draw_rect(Rect2(at + Vector2(leg, -3.0), Vector2(1.0, 3.0)), ink)
		draw_line(at + Vector2(5.0, -5.5), at + Vector2(9.0, -7.0 - step), ink, 1.0)
		_draw_face(at + Vector2(-7.0, -5.5), false)
		return
	draw_colored_polygon(PackedVector2Array([at + Vector2(-2.5, -5.0), at + Vector2(1.0, -5.0),
		at + Vector2(5.0, 0.0), at + Vector2(-3.0, 0.0)]), ink)
	draw_line(at + Vector2(3.0, -0.5), at + Vector2(8.0, -1.5), ink, 1.0)
	var pushing := t > _walk_time() + CAT_LOOKS and not letter_gone
	draw_line(at + Vector2(-2.0, -3.0), at + Vector2(-8.0 if pushing else -3.0,
		-1.0 if pushing else 0.0), ink, 1.5)
	_draw_face(at + Vector2(-1.0, -5.0), true)


func _draw_face(at: Vector2, at_you: bool) -> void:
	draw_rect(Rect2(at + Vector2(-2.5, -2.0), Vector2(5.0, 4.0)), Palette.ink)
	for ear: float in [-2.5, 1.5]:
		draw_rect(Rect2(at + Vector2(ear, -3.5), Vector2(1.0, 2.0)), Palette.ink)
	if fposmod(_time, 3.1) < 0.12:
		return
	draw_rect(Rect2(at + Vector2(-1.5, -0.5), Vector2(1.0, 1.0)), Palette.light)
	if at_you:
		draw_rect(Rect2(at + Vector2(0.5, -0.5), Vector2(1.0, 1.0)), Palette.light)
