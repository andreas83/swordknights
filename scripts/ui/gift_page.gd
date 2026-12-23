class_name GiftPage
extends PauseMenu
## Between two ruins: three gifts, take one (Gifts, GeneratedGame).
##
## The pause menu's list with other rows. How a list is moved, tapped and chosen from is
## settled there and is the same under the thumb here; this draws its rows with a mark
## and what the thing does, and SWORD, which there goes back, here goes on without one.
## There is no game behind it, so it stands on its own ground instead of a scrim.

const NONE := &"none"
const GIFT_HEIGHT := 25.0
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
	draw_rect(Rect2(Vector2.ZERO, view), Palette.ink)
	draw_rect(Rect2(Vector2.ZERO, view), Palette.with_alpha(Palette.shadow_deep, 0.6))
	var column := list_column(view)
	var cx := roundf(column.position.x + column.size.x * 0.5)
	var top := column.position.y + 2.0
	UiFont.draw_text(self, title, Vector2(cx, top), UiFont.Cut.DISPLAY, Palette.paper,
		UiFont.Align.CENTER, 0.85)
	UiFont.draw_text(self, TERMS, Vector2(cx, top + UiFont.cap(UiFont.Cut.DISPLAY) + 5.0),
		UiFont.Cut.MICRO, Palette.light_soft, UiFont.Align.CENTER, 0.6)
	var y := top + UiFont.cap(UiFont.Cut.DISPLAY) + 17.0
	_row_rects.clear()
	for row: int in _rows.size():
		var tall := ROW_HEIGHT if StringName(_rows[row]["id"]) == NONE else GIFT_HEIGHT
		var rect := Rect2(column.position.x, y, column.size.x, tall)
		_row_rects.append(rect)
		y += tall + 1.0
		_draw_row(row, rect)
	_draw_held(view)
	_draw_hint(view, cx)


func _draw_row(row: int, rect: Rect2) -> void:
	var here := row == _index
	var gift := StringName(_rows[row]["id"])
	if here:
		draw_rect(rect, Palette.with_alpha(Palette.light_soft, 0.17 + sin(_time * 3.4) * 0.05))
		UiMarks.caret(self, Vector2(rect.position.x - 6.0, rect.get_center().y), 4.0,
			Palette.light)
	var ink := Palette.paper if here else Palette.with_alpha(Palette.paper, 0.74)
	if gift == NONE:
		UiFont.draw_text(self, _rows[row]["title"], Vector2(rect.position.x + 24.0,
			rect.position.y + 4.0), UiFont.Cut.MICRO, ink, UiFont.Align.LEFT, 0.6)
		return
	Gifts.draw_mark(self, gift, rect.position + Vector2(8.0, 7.0),
		Palette.light if here else Palette.light_soft)
	UiFont.draw_text(self, _rows[row]["title"], rect.position + Vector2(24.0, 4.0),
		UiFont.Cut.TEXT, ink, UiFont.Align.LEFT, 0.6)
	UiFont.draw_text(self, Gifts.WORDS[gift], rect.position + Vector2(24.0, 15.0),
		UiFont.Cut.MICRO, Palette.with_alpha(Palette.light_soft, 1.0 if here else 0.7),
		UiFont.Align.LEFT, 0.6)


func _draw_held(view: Vector2) -> void:
	var content := UiLayout.content(view)
	for i: int in held.size():
		Gifts.draw_mark(self, held[i],
			Vector2(content.position.x, content.position.y + i * 13.0), Palette.light_soft)


func _draw_hint(view: Vector2, cx: float) -> void:
	if _thumbs_up():
		return # the buttons are lettered, and one more line would be under them
	var content := UiLayout.content(view)
	UiFont.draw_text(self, UiFont.fit(PackedStringArray([
		"UP / DOWN TO CHOOSE   ·   JUMP TO TAKE IT   ·   SWORD FOR NONE",
		"JUMP TO TAKE IT  ·  SWORD FOR NONE",
	]), content.size.x, UiFont.Cut.MICRO),
		Vector2(cx, content.end.y - UiFont.cap(UiFont.Cut.MICRO)), UiFont.Cut.MICRO,
		Palette.with_alpha(Palette.paper, 0.66), UiFont.Align.CENTER)
