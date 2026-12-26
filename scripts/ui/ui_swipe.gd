class_name UiSwipe
extends RefCounted
## One finger on a page, and what it meant: a tap, a swipe along, or a drag up and down.
##
## The pages used to answer a finger as it came down. A swipe comes down too, on whatever is
## there, so whoever wanted the next world opened the one he was pushing away. Which of the
## three it is can only be known afterwards: a tap is told when the finger is lifted where it
## came down, a swipe when it is lifted far enough to the side, and a drag goes through a list
## as it moves, a row for the height of a row. Once it is one of them it is none of the others.
##
## A page that listens to this has no floating stick (TouchControls.has_stick), or the same
## finger would be a stick as well.

## How far a finger wobbles in a tap, and how far to the side is a swipe, in canvas units: two
## millimetres and seven on a phone.
const WOBBLE := 6.0
const FAR := 20.0

enum Way { NONE, ALONG, DOWN }

## What to tell: `tap.call(at)`, `along.call(by)` with 1 for the next one and -1 for the one
## before, and `down.call(by)` with rows.
var tap := Callable()
var along := Callable()
var down := Callable()
## How tall a row is, for a drag.
var pitch := 22.0

var _finger := -1
var _from := Vector2.ZERO
var _at := Vector2.ZERO
var _way := Way.NONE
var _rows := 0


## How far to the side the page is being pushed now.
func pull() -> float:
	return _at.x - _from.x if _way == Way.ALONG else 0.0


## A page's whole `_input()`. A finger on a thumb button is the button's.
func feed(page: CanvasItem, event: InputEvent) -> void:
	var touch := event as InputEventScreenTouch
	var drag := event as InputEventScreenDrag
	if touch != null:
		var at := (page.make_input_local(touch) as InputEventScreenTouch).position
		if touch.pressed:
			if _finger < 0 and not TouchControls.claims(page, at):
				_finger = touch.index
				_from = at
				_at = at
				_way = Way.NONE
				_rows = 0
		elif touch.index == _finger:
			_move_to(at)
			_lift(page, touch.canceled)
	elif drag != null and drag.index == _finger:
		_move_to((page.make_input_local(drag) as InputEventScreenDrag).position)


func _move_to(at: Vector2) -> void:
	_at = at
	var off := _at - _from
	if _way == Way.NONE and off.length() > WOBBLE:
		_way = Way.ALONG if absf(off.x) > absf(off.y) else Way.DOWN
	if _way == Way.DOWN:
		var rows := int(off.y / pitch)
		if rows != _rows and down.is_valid():
			down.call(rows - _rows)
		_rows = rows


func _lift(page: CanvasItem, called_off: bool) -> void:
	var was := _way
	var off := _at.x - _from.x
	_finger = -1
	_way = Way.NONE
	if called_off:
		return
	# Before the call: it may open another scene, and then this page has no viewport to tell.
	page.get_viewport().set_input_as_handled()
	if was == Way.NONE and tap.is_valid():
		tap.call(_from)
	elif was == Way.ALONG and absf(off) >= FAR and along.is_valid():
		along.call(-signi(int(signf(off))))
