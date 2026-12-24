class_name UiPage
extends RefCounted
## The frame every page shares: a heading at the top left, a list under it, the mark
## on the chosen row, a hint at the foot, and the wall on the right for a picture.
##
## Each page used to draw these for itself, in the title screen's architecture, and
## a change to the look was a change to nine files. What a page still owns is its
## rows and what they say.

## How far in from the safe area's left edge the words start, and how wide the list is
## before the wall begins: the widest thing on it is the game's name.
const INSET := 10.0
const SPLIT := 184.0
## From the top of the safe area to a heading.
const HEAD_TOP := 10.0
## The bar in front of the chosen row.
const BAR := 3.0
## The corner JUMP fills with its hit padding, and how far SWORD beside it reaches in
## from the right edge and up from the bottom (TouchControls).
const JUMP_CORNER := 66.0
const SWORD_REACH := Vector2(110.0, 50.0)


## Where words start.
static func left(view: Vector2) -> float:
	return UiLayout.safe(view).position.x + INSET


static func top(view: Vector2) -> float:
	return UiLayout.safe(view).position.y + HEAD_TOP


## The list's column: from the screen's edge to the wall, all of it to tap, and clear
## of the thumb buttons on the narrowest screen.
static func column(view: Vector2) -> Rect2:
	var safe := UiLayout.safe(view)
	return Rect2(0.0, safe.position.y, minf(safe.position.x + SPLIT, view.x - JUMP_CORNER),
		safe.size.y)


## Where the picture hangs: everything right of the list, to the edges of the screen.
static func wall(view: Vector2) -> Rect2:
	var from := column(view).end.x
	return Rect2(from, 0.0, maxf(0.0, view.x - from), view.y)


static func ground(into: CanvasItem, view: Vector2) -> void:
	into.draw_rect(Rect2(Vector2.ZERO, view), UiTone.ground)


static func heading(into: CanvasItem, view: Vector2, words: String) -> void:
	UiType.draw_text(into, words, Vector2(left(view), top(view)), UiFont.Cut.DISPLAY,
		UiTone.text)


## The chosen row: a plate, and the red bar at its near end.
static func mark(into: CanvasItem, rect: Rect2) -> void:
	into.draw_rect(rect, UiTone.panel)
	into.draw_rect(Rect2(rect.position, Vector2(BAR, rect.size.y)), UiTone.mark)


## What a row's words are drawn in.
static func ink(chosen: bool, open: bool = true) -> Color:
	if not open:
		return UiTone.with_alpha(UiTone.dim, 0.5)
	return UiTone.text if chosen else UiTone.dim


## Whether `screen` has thumb buttons and they are up.
static func thumbs_up(screen: Node) -> bool:
	var controls := TouchControls.of(screen)
	if controls == null:
		return false
	var surface := controls.get_node_or_null(^"Surface") as Control
	return surface != null and surface.visible


## The instructions, at the foot. With the thumb buttons up they have half the page
## and say less: the buttons are lettered.
static func hint(into: CanvasItem, view: Vector2, phrasings: PackedStringArray,
		thumbs: bool, room: float = INF) -> void:
	var wide := UiLayout.content(view).size.x * (0.5 if thumbs else 1.0) - INSET
	UiType.draw_text(into, UiType.fit(phrasings, minf(wide, room), UiFont.Cut.MICRO),
		Vector2(left(view), UiLayout.rail(view)), UiFont.Cut.MICRO,
		UiTone.with_alpha(UiTone.dim, 0.8))
