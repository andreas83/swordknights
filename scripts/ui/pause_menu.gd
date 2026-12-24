class_name PauseMenu
extends Control
## The way out of a game, and the way back into it: a short list over the
## stopped world, shared by every mode that plays -- the adventure's levels,
## Endless, the campaign's chapters and the boss (scripts/core/game.gd), and
## the duel's three ways (scripts/duel/match_scene.gd).
##
## Pause used to stop the game and print PAUSE TO RESUME · SWORD TO QUIT in
## the band, and SWORD quit at once, with nothing in between. That made the
## only way out a press of the button the player had been swinging with a
## second before, and the only way to start a level again a death. A list
## asks what you meant, and it can offer the things a player pauses to do:
## go back to the last torch, start over, leave.
##
## ## What it is, and what it is not
##
## A page, not an overlay. The reserved band (docs/ui.md) is a promise to the
## level art that nothing is written over the floor while it is being read;
## a list of four rows does not fit in its 48 units, and while this is open
## nothing is being read but this. So it is set as every page is (UiPage): the
## list on the wall at the left, and where a page has a picture, the game itself,
## stopped and a little darker, so the player can see where they left off.
##
## The rows come from the mode (`open()`), because what "start again" means
## is the mode's: the torch and the chapter in the campaign, the ruin in
## Endless, the match in a duel. A row that would do nothing -- RESTART FROM
## TORCH before any torch is taken -- is dimmed and skipped, not hidden, as
## the wardrobe's are, so the list does not change shape under the thumb.
##
## ## Driven like every page
##
## Up and down choose, JUMP chooses the row, SWORD goes back into the game
## (`back_id`), and the owner reads PAUSE as the same back. The owner calls
## `step()` from its own physics frame, so the menu is read in the same tick
## as the game it stopped and never in a frame the game has already stepped.
## Rows can be tapped: a tap selects, a tap on the selected row chooses it,
## as on the chapter select. With the thumb buttons up the list keeps out of
## JUMP's corner and the caption out of SWORD's reach, so no tap on a row is
## a tap on a button.
##
## It decides nothing: `chosen(id)` says which row, and the owner does it.

signal chosen(id: StringName)

const ROW_HEIGHT := 20.0
const REPEAT_FIRST := 0.42
## How long each of the gifts is told.
const GIFT_TIME := 1.8
## Over the HUD's layer, under the touch controls' (50).
const LAYER := 40

## The heading: PAUSED, or what the screen is when the game does not stop.
var title := "PAUSED"
## One line under the list: where you are and how long you have been there.
var caption := ""
## What he holds in Endless, told one at a time under the caption: a mark in the corner
## of the ruin says that he has it, and not what it does.
var gifts: Array[StringName] = []
## How solid the wall is over the world, and half as much of it over the rest. An
## online duel, which cannot stop, keeps more of the fight in view.
var scrim := 0.74
## What SWORD and PAUSE choose: the row that goes back into the game.
var back_id: StringName = &"resume"
## The thumb buttons, if the screen has them: the list keeps clear of them.
var controls: TouchControls

## Each `{"id": StringName, "title": String, "enabled": bool}`.
var _rows: Array[Dictionary] = []
var _index := 0
var _repeat := 0.0
var _hold := 0.0
var _time := 0.0
var _row_rects: Array[Rect2] = []


## A menu on its own layer over `host`: above the world and its HUD, below
## the thumb buttons, whose words it sets. Added as the host's last child, so
## a tap on a row reaches it before the touch controls start a stick with it.
static func install(host: Node) -> PauseMenu:
	var layer := CanvasLayer.new()
	layer.name = "PauseLayer"
	layer.layer = LAYER
	var menu := PauseMenu.new()
	menu.name = "PauseMenu"
	menu.controls = TouchControls.of(host)
	layer.add_child(menu)
	host.add_child(layer)
	return menu


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	get_viewport().size_changed.connect(queue_redraw)


## Shows the menu with `rows`, the cursor on the first that can be chosen.
func open(rows: Array[Dictionary]) -> void:
	_rows = rows
	_index = 0
	for i: int in _rows.size():
		if bool(_rows[i].get("enabled", true)):
			_index = i
			break
	# A stick still held from play is not a move on the list.
	_hold = REPEAT_FIRST
	_repeat = 0.0
	visible = true
	queue_redraw()


func close() -> void:
	visible = false


func is_open() -> bool:
	return visible


func rows() -> Array[Dictionary]:
	return _rows


func index() -> int:
	return _index


## The id of the row under the cursor.
func selected() -> StringName:
	return StringName(_rows[_index]["id"]) if _index < _rows.size() else &""


## Whether the row `id` is there and can be chosen.
func is_enabled(id: StringName) -> bool:
	for row: Dictionary in _rows:
		if StringName(row["id"]) == id:
			return bool(row.get("enabled", true))
	return false


func move(by: int) -> void:
	if _rows.is_empty():
		return
	var next := _index
	for _step: int in _rows.size():
		next = wrapi(next + by, 0, _rows.size())
		if bool(_rows[next].get("enabled", true)):
			break
	_index = next
	GameAudio.cue("ui_move")
	queue_redraw()


## Puts the cursor on `id` (for a test, or a mode that knows better).
func select(id: StringName) -> void:
	for i: int in _rows.size():
		if StringName(_rows[i]["id"]) == id:
			_index = i


func confirm() -> void:
	if _rows.is_empty() or not visible:
		return
	if not bool(_rows[_index].get("enabled", true)):
		GameAudio.cue("ui_back")
		return
	GameAudio.cue("ui_confirm")
	chosen.emit(selected())


func back() -> void:
	if not visible:
		return
	chosen.emit(back_id)


## One frame of the menu, from its owner's physics frame: the stick, JUMP and
## SWORD. PAUSE is the owner's.
func step(delta: float) -> void:
	if not visible:
		return
	_time += delta
	_repeat = maxf(0.0, _repeat - delta)
	_hold = maxf(0.0, _hold - delta)
	var vertical := Input.get_axis("move_up", "move_down")
	if _hold > 0.0:
		pass
	elif absf(vertical) > 0.5:
		if is_zero_approx(_repeat):
			move(signi(int(signf(vertical))))
			_repeat = REPEAT_FIRST
	else:
		_repeat = 0.0
	if Input.is_action_just_pressed("jump"):
		confirm()
	elif Input.is_action_just_pressed("attack"):
		back()
	queue_redraw()


## A tap at `at`, in this control's coordinates: selects a row, or chooses the
## one already selected. True if it landed on a row.
func tap(at: Vector2) -> bool:
	if not visible:
		return false
	for row: int in _row_rects.size():
		if not _row_rects[row].has_point(at):
			continue
		if row == _index:
			confirm()
		elif bool(_rows[row].get("enabled", true)):
			_index = row
			GameAudio.cue("ui_move")
			queue_redraw()
		# The same thumb is now on the floating stick: a wobble in the tap is
		# not a second move.
		_hold = REPEAT_FIRST
		return true
	return false


## Where row `row` can be tapped; empty until the menu has been drawn once.
func row_rect(row: int) -> Rect2:
	return _row_rects[row] if row < _row_rects.size() else Rect2()


func _input(event: InputEvent) -> void:
	if visible:
		TouchControls.tapped(self, event, tap)


## --- drawing ----------------------------------------------------------------

func _thumbs_up() -> bool:
	return controls != null and UiPage.thumbs_up(controls.get_parent())


func _draw() -> void:
	var view := size if size.x > 0.0 else get_viewport_rect().size
	if view.x <= 0.0:
		return
	var column := UiPage.column(view)
	var left := UiPage.left(view)
	draw_rect(UiPage.wall(view), UiTone.with_alpha(UiTone.ground, scrim * 0.5))
	draw_rect(Rect2(0.0, 0.0, column.size.x, view.y),
		UiTone.with_alpha(UiTone.ground, minf(1.0, scrim + 0.26)))
	UiPage.heading(self, view, title)

	var y := UiPage.top(view) + 24.0
	_row_rects.clear()
	for row: int in _rows.size():
		var rect := Rect2(0.0, y, column.size.x, ROW_HEIGHT)
		_row_rects.append(rect)
		_draw_row(row, rect)
		y += ROW_HEIGHT

	y += 7.0
	if caption != "" and UiType.width(caption, UiFont.Cut.MICRO) <= column.end.x - left:
		UiType.draw_text(self, caption, Vector2(left, y), UiFont.Cut.MICRO, UiTone.dim)
	if not gifts.is_empty():
		_draw_gift(gifts[int(_time / GIFT_TIME) % gifts.size()], Vector2(left, y + 12.0))
	UiPage.hint(self, view, PackedStringArray([
		"UP / DOWN  ·  JUMP SELECT  ·  SWORD BACK", "JUMP TO SELECT",
	]), _thumbs_up(), column.end.x - left)


func _draw_gift(gift: StringName, at: Vector2) -> void:
	Gifts.draw_mark(self, gift, at + Vector2(0.0, 2.0), UiTone.text)
	UiType.draw_text(self, Gifts.NAMES[gift], at + Vector2(16.0, 0.0), UiFont.Cut.MICRO,
		UiTone.text)
	UiType.draw_text(self, Gifts.words(gift), at + Vector2(16.0, 9.0), UiFont.Cut.MICRO,
		UiTone.dim)


func _draw_row(row: int, rect: Rect2) -> void:
	if row == _index:
		UiPage.mark(self, rect)
	UiType.draw_text(self, String(_rows[row]["title"]), Vector2(UiPage.left(size),
		rect.get_center().y - 3.5), UiFont.Cut.TEXT,
		UiPage.ink(row == _index, bool(_rows[row].get("enabled", true))))
