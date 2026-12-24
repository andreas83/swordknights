class_name DentistPage
extends Control
## The dentist: he buys teeth, sells swords, and asks no questions (docs/loop.md).
##
## A page of the title screen, like the cabinet, and read the same way: the wall on the left
## with what hangs on it, and a card on the right that says what the chosen one gives and
## what it takes. Both are always said, before and after it is paid for, because a sword is
## a trade and not a prize. JUMP buys it, and once it is owned, wears it.

signal closed()

const COLUMN_WIDTH := 280.0
const WALL_WIDTH := 132.0
const ROW := 21.0
const TOP := 26.0
const REPEAT_DELAY := 0.24
## What he says; which one depends on how many swords somebody owns.
const SAYS := ["OPEN WIDE.", "I NEVER ASK WHOSE.", "BUSINESS IS GOOD.", "DO YOU FLOSS?",
	"THAT WAS THE LAST."]

var _index := 0
var _repeat := 0.0
var _opening := false
var _rects: Array[Rect2] = []
## Said once, after a press that could not be answered.
var _refused := false


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	get_viewport().size_changed.connect(queue_redraw)
	resized.connect(queue_redraw)


func open() -> void:
	_index = maxi(0, Swords.ALL.keys().find(Purse.worn()))
	_repeat = REPEAT_DELAY * 2.0
	_opening = true
	_refused = false
	visible = true
	queue_redraw()


func back() -> void:
	GameAudio.cue("ui_back")
	visible = false
	closed.emit()


func chosen() -> StringName:
	return Swords.ALL.keys()[_index]


func move(by: int) -> void:
	_index = wrapi(_index + by, 0, Swords.ALL.size())
	_refused = false
	GameAudio.cue("ui_move")
	queue_redraw()


## Wears the chosen sword, and buys it first if it is not his. True when it is worn now.
func take() -> bool:
	var sword := chosen()
	if not Purse.owns(sword) and not Purse.buy(sword, Swords.price(sword)):
		_refused = true
		GameAudio.cue("ui_back")
		queue_redraw()
		return false
	Purse.wear(sword)
	GameAudio.cue(&"disarm", {"volume_db": -8.0})
	queue_redraw()
	return true


## What is under the card: what a press will do, or why it did nothing.
func offer() -> String:
	var sword := chosen()
	if Purse.worn() == sword:
		return "YOU WEAR IT"
	if Purse.owns(sword):
		return "JUMP TO WEAR IT"
	var short := Swords.price(sword) - Purse.balance()
	if short > 0:
		return "%d TEETH SHORT" % short if _refused else "%d TEETH" % Swords.price(sword)
	return "JUMP: %d TEETH" % Swords.price(sword)


## A tap chooses, and a tap on the chosen one is JUMP.
func tap(at: Vector2) -> bool:
	if not visible or TouchControls.claims(get_parent(), at):
		return false
	for i: int in _rects.size():
		if not _rects[i].has_point(at):
			continue
		if i == _index:
			take()
		else:
			move(i - _index)
		return true
	return false


func _input(event: InputEvent) -> void:
	if visible:
		TouchControls.tapped(self, event, tap)


func _process(delta: float) -> void:
	if not visible:
		return
	TouchControls.label(get_parent(), "TAKE", "BACK")
	if _opening:
		_opening = false
		return
	_repeat = maxf(0.0, _repeat - delta)
	var axis := Input.get_axis("move_up", "move_down")
	if absf(axis) <= 0.5:
		_repeat = 0.0
	elif is_zero_approx(_repeat):
		move(signi(int(signf(axis))))
		_repeat = REPEAT_DELAY
	if Input.is_action_just_pressed("jump"):
		take()
	elif Input.is_action_just_pressed("attack") or Input.is_action_just_pressed("pause"):
		back()


## --- drawing ------------------------------------------------------------------

func _draw() -> void:
	var view := size if size.x > 0.0 else get_viewport_rect().size
	if view.x <= 0.0:
		return
	draw_rect(Rect2(Vector2.ZERO, view), Palette.with_alpha(Palette.ink, 0.66))
	var content := UiLayout.content(view)
	var column := UiLayout.column(view, COLUMN_WIDTH)
	var top := content.position.y + 5.0
	UiFont.draw_text(self, "THE DENTIST", Vector2(column.position.x, top),
		UiFont.Cut.DISPLAY, Palette.paper, UiFont.Align.LEFT, 0.8)
	var teeth := str(Purse.balance())
	UiFont.draw_text(self, teeth, Vector2(column.end.x - 12.0, top + 4.0), UiFont.Cut.TEXT,
		Palette.paper, UiFont.Align.RIGHT, 0.7)
	molar(self, Vector2(column.end.x - 4.0, top + 7.5), 0.8)
	_rects.clear()
	var y := top + TOP
	for i: int in Swords.ALL.size():
		var rect := Rect2(column.position.x, y + i * ROW, WALL_WIDTH, ROW - 2.0)
		_rects.append(rect)
		_draw_sword(Swords.ALL.keys()[i], rect, i == _index)
	_draw_card(Rect2(column.position.x + WALL_WIDTH + 10.0, y,
		column.size.x - WALL_WIDTH - 10.0, ROW * Swords.ALL.size() - 2.0))
	_draw_hint(content, view)


func _draw_sword(sword: StringName, rect: Rect2, here: bool) -> void:
	var mine := Purse.owns(sword)
	draw_rect(rect, Palette.with_alpha(Palette.light_soft if here else Palette.mid,
		0.3 if here else 0.14))
	var hilt := Vector2(rect.position.x + 12.0, rect.get_center().y)
	_draw_blade(sword, hilt, 1.0 if mine else 0.45)
	var words := "WORN" if Purse.worn() == sword else ("YOURS" if mine
		else str(Swords.price(sword)))
	UiFont.draw_text(self, words, Vector2(rect.end.x - (6.0 if mine else 15.0),
		rect.get_center().y - 3.0), UiFont.Cut.MICRO,
		Palette.with_alpha(Palette.paper, 1.0 if here else 0.74), UiFont.Align.RIGHT, 0.6)
	if not mine:
		molar(self, Vector2(rect.end.x - 8.0, rect.get_center().y), 0.6)


func _draw_blade(sword: StringName, hilt: Vector2, strength: float) -> void:
	var length := 24.0 * float(Swords.ALL[sword]["length"])
	draw_set_transform(hilt, 0.0, Vector2(1.6, 1.6))
	length /= 1.6
	draw_colored_polygon(PackedVector2Array([Vector2(0.0, -1.0), Vector2(length, -0.25),
		Vector2(length, 0.25), Vector2(0.0, 1.0)]), Palette.with_alpha(Palette.steel, strength))
	draw_rect(Rect2(-0.6, -2.4, 1.2, 4.8), Palette.with_alpha(Palette.light_warm, strength))
	SwordArt.draw(self, sword, Vector2.ZERO, Vector2.RIGHT, length)
	draw_set_transform(Vector2.ZERO)


func _draw_card(rect: Rect2) -> void:
	var about: Dictionary = Swords.ALL[chosen()]
	draw_rect(rect, Palette.with_alpha(Palette.shadow_deep, 0.7))
	draw_rect(Rect2(rect.position, Vector2(rect.size.x, 1.0)), Palette.light_warm)
	var cx := rect.get_center().x
	var y := rect.position.y + 8.0
	UiFont.draw_text(self, String(about["name"]), Vector2(cx, y), UiFont.Cut.TEXT,
		Palette.paper, UiFont.Align.CENTER, 0.6)
	for line: Array in [["IT GIVES", about["gives"], 20.0], ["IT TAKES", about["takes"], 43.0]]:
		UiFont.draw_text(self, line[0], Vector2(cx, y + float(line[2])), UiFont.Cut.MICRO,
			Palette.light_warm, UiFont.Align.CENTER, 0.6)
		UiFont.draw_text(self, line[1], Vector2(cx, y + float(line[2]) + 9.0),
			UiFont.Cut.MICRO, Palette.paper, UiFont.Align.CENTER, 0.6)
	UiFont.draw_text(self, offer(), Vector2(cx, y + 74.0), UiFont.Cut.MICRO, Palette.light,
		UiFont.Align.CENTER, 0.6)
	var owned := 0
	for sword: StringName in Swords.ALL:
		owned += int(Purse.owns(sword))
	UiFont.draw_text(self, SAYS[clampi(owned - 1, 0, SAYS.size() - 1)],
		Vector2(cx, rect.end.y - 9.0), UiFont.Cut.MICRO,
		Palette.with_alpha(Palette.light_soft, 0.7), UiFont.Align.CENTER, 0.6)


## A back tooth, crown up, two roots down.
static func molar(on: CanvasItem, at: Vector2, scale: float) -> void:
	var points := PackedVector2Array()
	for p: Vector2 in [Vector2(-4, -4), Vector2(-2, -5), Vector2(0, -4), Vector2(2, -5),
			Vector2(4, -4), Vector2(4, 0), Vector2(3, 5), Vector2(1.6, 5), Vector2(0, 1.4),
			Vector2(-1.6, 5), Vector2(-3, 5), Vector2(-4, 0)] as Array[Vector2]:
		points.append(at + p * scale)
	on.draw_colored_polygon(points, Palette.paper)
	points.append(points[0])
	on.draw_polyline(points, Palette.shadow_deep, 0.6)


func _draw_hint(content: Rect2, view: Vector2) -> void:
	var surface := get_parent().get_node_or_null(^"TouchControls/Surface") as Control
	var thumbs := surface != null and surface.visible
	var hint := UiFont.fit(PackedStringArray([
		"JUMP TO TAKE IT   ·   SWORD TO GO BACK", "JUMP TO TAKE IT",
	]), content.size.x * (0.5 if thumbs else 1.0), UiFont.Cut.MICRO)
	UiFont.draw_text(self, hint, Vector2(content.position.x if thumbs
		else content.get_center().x, UiLayout.rail(view) + 1.0), UiFont.Cut.MICRO,
		Palette.with_alpha(Palette.paper, 0.66),
		UiFont.Align.LEFT if thumbs else UiFont.Align.CENTER)
