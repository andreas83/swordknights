class_name GiftPage
extends PauseMenu
## Between two ruins: three gifts, take one (Gifts, GeneratedGame).
##
## The pause menu's list with other rows. How a list is moved, tapped and chosen from is
## settled there and is the same under the thumb here; this draws its rows with a mark
## and what the thing does, and SWORD, which there goes back, here goes on without one.
## There is no game behind it, so it has the wall to itself.

const NONE := &"none"
const GIFT_HEIGHT := 27.0
const LAST_HEIGHT := 18.0
const TERMS := "THEY LAST UNTIL YOU DIE"

## What he has already, along the foot.
var held: Array[StringName] = []


static func make(offered: Array[StringName], has: Array[StringName],
		touch: TouchControls) -> GiftPage:
	var page := GiftPage.new()
	page.name = "GiftPage"
	page.controls = touch
	page.held = has
	page.title = "TAKE ONE"
	page.back_id = NONE
	page._rows = []
	for gift: StringName in offered:
		page._rows.append({"id": gift, "title": Gifts.NAMES[gift], "enabled": true})
	page._rows.append({"id": NONE, "title": "NOTHING, THANKS", "enabled": true})
	return page


func _ready() -> void:
	super()
	open(_rows)


func _draw() -> void:
	var view := size if size.x > 0.0 else get_viewport_rect().size
	if view.x <= 0.0:
		return
	UiPage.ground(self, view)
	var top := UiPage.top(view)
	UiPage.heading(self, view, title)
	UiType.draw_text(self, TERMS, Vector2(UiPage.left(view), top + 18.0), UiFont.Cut.MICRO,
		UiTone.dim)
	var y := top + 30.0
	_row_rects.clear()
	for row: int in _rows.size():
		var tall := LAST_HEIGHT if StringName(_rows[row]["id"]) == NONE else GIFT_HEIGHT
		var rect := Rect2(0.0, y, UiPage.column(view).size.x, tall)
		_row_rects.append(rect)
		y += tall
		_draw_row(row, rect)
	_draw_held(view)
	_draw_hint(view)


func _draw_row(row: int, rect: Rect2) -> void:
	var here := row == _index
	var gift := StringName(_rows[row]["id"])
	if here:
		UiPage.mark(self, rect)
	var at := Vector2(UiPage.left(size), rect.position.y)
	if gift == NONE:
		UiType.draw_text(self, _rows[row]["title"], at + Vector2(16.0, 6.0), UiFont.Cut.TEXT,
			UiPage.ink(here))
		return
	Gifts.draw_mark(self, gift, at + Vector2(0.0, 8.0), UiTone.text)
	UiType.draw_text(self, _rows[row]["title"], at + Vector2(16.0, 6.0), UiFont.Cut.TEXT,
		UiPage.ink(here))
	UiType.draw_text(self, Gifts.words(gift), at + Vector2(16.0, 17.0), UiFont.Cut.MICRO,
		UiTone.dim)


## In the wall's place, down its left edge.
func _draw_held(view: Vector2) -> void:
	for i: int in held.size():
		Gifts.draw_mark(self, held[i], Vector2(UiPage.wall(view).position.x + 14.0,
			UiPage.top(view) + 34.0 + i * 13.0), UiTone.text)


func _draw_hint(view: Vector2) -> void:
	if _thumbs_up():
		return # the buttons are lettered, and one more line would be under them
	UiPage.hint(self, view, PackedStringArray([
		"UP / DOWN TO CHOOSE   ·   JUMP TO TAKE IT   ·   SWORD FOR NONE",
		"JUMP TO TAKE IT  ·  SWORD FOR NONE",
	]), false)
