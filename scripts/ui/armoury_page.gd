class_name ArmouryPage
extends Control
## The armoury: seven swords, bought with coins and worn one at a time (docs/loop.md).
##
## A page of the title screen, like the cabinet. The swords lie in a row under the title;
## the chosen one is shown large below them, and under it what it gives and what it takes.
## Both are always said, before and after it is paid for, because a sword is a trade and
## not a prize. JUMP buys it, and once it is owned, wears it.
##
## The large one is SwordArt's, the same drawing he then has in his hand. It hangs a
## little, and now and then the light runs along it; nothing else on the page moves.

signal closed()

const COLUMN_WIDTH := 300.0
const RACK_TOP := 24.0
const RACK_HEIGHT := 23.0
const STAGE_HEIGHT := 52.0
## What the pause and sound buttons take of the top right, on a phone.
const CORNER := 48.0
const REPEAT_DELAY := 0.24
## How long the light takes along the blade, and how long until it comes again.
const GLINT_TIME := 1.1
const GLINT_EVERY := 4.2
const WORDS_WIDTH := 184.0
const LABEL_WIDTH := 42.0
const ARRIVE_TIME := 0.22
## In the hand a blade is drawn far thicker than it is, or it would be a hair. Here it need
## not be: how thick it is for its length, against the one in his hand.
const SLENDER := 0.52

var _index := 0
var _repeat := 0.0
var _opening := false
var _rects: Array[Rect2] = []
## Said once, after a press that could not be answered.
var _refused := false
var _time := 0.0
var _since_chosen := 0.0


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
	_since_chosen = 0.0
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
	_since_chosen = 0.0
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


## What a press will do, or why it would do nothing.
func offer() -> String:
	var sword := chosen()
	if Purse.worn() == sword:
		return "YOU WEAR IT"
	if Purse.owns(sword):
		return "JUMP TO WEAR IT"
	var short := Swords.price(sword) - Purse.balance()
	if short > 0:
		return "%d %s SHORT" % [short, Coins.noun(short)]
	return "JUMP TO BUY IT"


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
	TouchControls.label(get_parent(), "WEAR" if Purse.owns(chosen()) else "BUY", "BACK")
	_time += delta
	_since_chosen += delta
	queue_redraw()
	if _opening:
		_opening = false
		return
	_repeat = maxf(0.0, _repeat - delta)
	var axis := Input.get_axis("move_left", "move_right")
	if absf(axis) <= 0.5:
		axis = Input.get_axis("move_up", "move_down")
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
	draw_rect(Rect2(Vector2.ZERO, view), Palette.with_alpha(Palette.ink, 0.8))
	var content := UiLayout.content(view)
	var column := UiLayout.column(view, COLUMN_WIDTH)
	var top := content.position.y + 3.0
	UiFont.draw_text(self, "THE ARMOURY", Vector2(column.position.x, top),
		UiFont.Cut.DISPLAY, Palette.paper, UiFont.Align.LEFT, 0.8)
	var thumbs := _has_thumbs()
	var end := minf(column.end.x, view.x - CORNER) if thumbs else column.end.x
	UiFont.draw_text(self, str(Purse.balance()), Vector2(end - 11.0, top + 4.0),
		UiFont.Cut.TEXT, Palette.paper, UiFont.Align.RIGHT, 0.7)
	Coins.draw_one(self, Vector2(end - 4.0, top + 11.5), 1.15)
	var y := top + RACK_TOP
	_draw_rack(Rect2(column.position.x, y, column.size.x, RACK_HEIGHT))
	y += RACK_HEIGHT + 3.0
	# As high as the swords are at this width, so that a narrow screen has room below.
	var high := minf(STAGE_HEIGHT, column.size.x * 0.18)
	_draw_stage(Rect2(column.position.x, y, column.size.x, high))
	# The thumbs have the right of the page.
	_draw_words(column.position.x + 1.0 if thumbs else column.get_center().x - WORDS_WIDTH * 0.5,
		y + high + 4.0)
	_draw_hint(content, view, thumbs)


func _draw_rack(rack: Rect2) -> void:
	_rects.clear()
	var ids := Swords.ALL.keys()
	var wide := rack.size.x / ids.size()
	for i: int in ids.size():
		var cell := Rect2(rack.position.x + wide * i, rack.position.y, wide, rack.size.y)
		_rects.append(cell)
		var here := i == _index
		var plate := cell.grow_individual(-1.0, 0.0, -1.0, 0.0)
		draw_rect(plate, Palette.with_alpha(Palette.light_soft if here else Palette.mid,
			0.26 if here else 0.1))
		if here:
			draw_rect(Rect2(plate.position.x, plate.end.y - 1.0, plate.size.x, 1.0), Palette.light)
		_draw_one_of_them(ids[i], cell, here)


func _draw_one_of_them(sword: StringName, cell: Rect2, here: bool) -> void:
	var mine := Purse.owns(sword)
	var unit := (cell.size.x - 6.0) / _span(0.72)
	var brush := SwordBrush.plain()
	brush.girth = unit * 0.72
	brush.casing = 0.35
	_lay(sword, Vector2(cell.get_center().x, cell.position.y + 7.5), 0.0, unit, brush)
	if not mine:
		draw_rect(Rect2(cell.position + Vector2(1.0, 0.0), Vector2(cell.size.x - 2.0, 15.0)),
			Palette.with_alpha(Palette.ink, 0.2 if here else 0.45))
	var foot := Vector2(cell.get_center().x, cell.end.y - 7.0)
	var bright := Palette.with_alpha(Palette.paper, 1.0 if here else 0.72)
	if mine:
		var worn := Purse.worn() == sword
		UiFont.draw_text(self, "WORN" if worn else "OWNED", foot, UiFont.Cut.MICRO,
			Palette.light if worn else bright, UiFont.Align.CENTER, 0.6)
		return
	var price := str(Swords.price(sword))
	UiFont.draw_text(self, price, foot + Vector2(-3.5, 0.0), UiFont.Cut.MICRO, bright,
		UiFont.Align.CENTER, 0.6)
	Coins.draw_one(self, foot + Vector2(UiFont.width(price, UiFont.Cut.MICRO) * 0.5 + 1.5, 5.6),
		0.8)


## The chosen one over its own shadow, hung by nothing, on a dark cloth.
func _draw_stage(stage: Rect2) -> void:
	draw_rect(stage, Palette.with_alpha(Palette.shadow_deep, 0.62))
	for y: float in [stage.position.y, stage.end.y - 1.0]:
		draw_rect(Rect2(stage.position.x, y, stage.size.x, 1.0),
			Palette.with_alpha(Palette.light_warm, 0.5))
	var unit := (stage.size.x - 22.0) / _span(SLENDER)
	var arriving := 1.0 - ease(clampf(_since_chosen / ARRIVE_TIME, 0.0, 1.0), 0.3)
	var at := stage.get_center() + Vector2(-14.0 * arriving, 0.9 * sin(_time * 1.1))
	var tilt := -0.045 + 0.012 * sin(_time * 0.7)
	var shade := SwordBrush.new()
	for tone: StringName in [&"steel", &"steel_shade", &"shine", &"cut", &"metal",
			&"metal_shade", &"grip", &"binding", &"ink"] as Array[StringName]:
		shade.set(tone, Palette.shadow_pit)
	shade.girth = unit * SLENDER
	_lay(chosen(), at + Vector2(3.0, 4.0), tilt, unit, shade)
	var brush := SwordBrush.plain()
	brush.girth = unit * SLENDER
	brush.casing = 0.8
	var glint := fposmod(_since_chosen - ARRIVE_TIME, GLINT_EVERY) / GLINT_TIME
	_lay(chosen(), at, tilt, unit, brush, glint if _since_chosen > ARRIVE_TIME else -1.0)


## Units from the longest sword's pommel to its point, `girth` thick for its length.
static func _span(girth: float) -> float:
	var most := 0.0
	for sword: StringName in Swords.ALL:
		most = maxf(most, _long(sword) + SwordArt.hilt_length(sword) * girth)
	return most


static func _long(sword: StringName) -> float:
	return 11.0 * float(Swords.ALL[sword]["length"])


## `sword` with its middle at `at`, a unit of it `unit` long, the edge down.
func _lay(sword: StringName, at: Vector2, tilt: float, unit: float, brush: SwordBrush,
		glint := -1.0) -> void:
	var dir := Vector2.from_angle(tilt)
	var blade := _long(sword) * unit
	var hilt := SwordArt.hilt_length(sword) * brush.girth
	SwordArt.draw(self, sword, at + dir * (hilt - blade) * 0.5, dir, dir.orthogonal() * -1.0,
		blade, brush, glint)


func _has_thumbs() -> bool:
	var surface := get_parent().get_node_or_null(^"TouchControls/Surface") as Control
	return surface != null and surface.visible


func _draw_words(left: float, top: float) -> void:
	var about: Dictionary = Swords.ALL[chosen()]
	UiFont.draw_text(self, String(about["name"]), Vector2(left, top), UiFont.Cut.TEXT,
		Palette.light, UiFont.Align.LEFT, 0.8)
	var y := top + 12.0
	for line: Array in [["GIVES", about["gives"], Palette.light_soft],
			["TAKES", about["takes"], Palette.shadow_warm]]:
		UiFont.draw_text(self, line[0], Vector2(left, y), UiFont.Cut.MICRO, line[2],
			UiFont.Align.LEFT, 0.6)
		UiFont.draw_text(self, line[1], Vector2(left + LABEL_WIDTH, y), UiFont.Cut.MICRO,
			Palette.paper, UiFont.Align.LEFT, 0.6)
		y += 9.0


func _draw_hint(content: Rect2, view: Vector2, thumbs: bool) -> void:
	var hint := UiFont.fit(PackedStringArray([
		offer() + "   ·   SWORD TO GO BACK", offer(),
	]), content.size.x * (0.5 if thumbs else 1.0), UiFont.Cut.MICRO)
	UiFont.draw_text(self, hint, Vector2(content.position.x if thumbs
		else content.get_center().x, UiLayout.rail(view) + 1.0),
		UiFont.Cut.MICRO, Palette.light if _refused else Palette.with_alpha(Palette.paper, 0.72),
		UiFont.Align.LEFT if thumbs else UiFont.Align.CENTER)
