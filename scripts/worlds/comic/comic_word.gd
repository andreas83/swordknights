class_name ComicWord
extends Node2D
## The word for a kill, standing where he fell: two tiles high, and a block.
##
## It holds feet and stops nothing else: one-way, like every floor in the game that
## a body may be standing inside of when it appears. So it can never wall anybody
## in, and it can be climbed from every side -- two tiles is a hop -- which is what
## makes a kill worth placing. The word stays where it is for as long as the dead
## stay dead: through a respawn, until the level starts over.
##
## A shout that stuck to a wall (Crier) is one too, but nobody died of it: it fades, and
## shakes for the length of a warning first.
##
## The proof does not know of it (docs/level-generation.md): no way through a level
## may need a word, because a word is wherever he happened to fall. What is up there
## may be a relic, and the level's own test says how high.

## Every one that is on the page.
const WORDS := &"comic_words"
const TALL := 2
const TILE := 16.0
const POP := 0.16
## How far under him there may be floor for a word to stand on.
const DROP := 5

var word := ""
var cells: Array[Vector2i] = []
## How much of it somebody has rubbed out, 0 to 1 (PenHand).
var rubbed := 0.0:
	set(value):
		rubbed = value
		modulate.a = 1.0 - 0.75 * value

var _level: Level
var _age := 0.0
## Seconds it has left, or INF.
var _left := INF


## Puts `text` where a body stood at `feet`. Null when there is no floor for it, or
## no room.
static func write(design: WorldDesign, text: String, feet: Vector2) -> ComicWord:
	var level := design.level
	var wide := clampi(roundi(text.length() * 0.78), 3, 7)
	var column := floori(feet.x / TILE)
	var row := floori((feet.y - 1.0) / TILE)
	var under := 0
	while under < DROP and not level.kind_at_cell(Vector2i(column, row + 1)) \
			in [Tiles.Kind.SOLID, Tiles.Kind.PLATFORM]:
		row += 1
		under += 1
	if under >= DROP:
		return null
	var top := row - TALL + 1
	var first := _room(level, column, top, wide)
	if first < 0:
		return null
	var made := ComicWord.new()
	made.name = "Word"
	made.word = text
	made._level = level
	made.position = Vector2(first, top) * TILE
	for x: int in wide:
		made.cells.append(Vector2i(first + x, top))
	design.add_child(made)
	return made


## The first column of `wide` free ones round `column`, the nearest to the middle, or
## -1. Free is free of stone in the word's own two rows, and of another word.
static func _room(level: Level, column: int, top: int, wide: int) -> int:
	var middle := column - wide / 2
	for off: int in [0, -1, 1, -2, 2, -3, 3]:
		var free := true
		for x: int in wide:
			for y: int in TALL:
				var cell := Vector2i(middle + off + x, top + y)
				free = free and cell.x >= 0 and cell.x < level.data.cols \
					and level.kind_at_cell(cell) == Tiles.Kind.EMPTY
		if free:
			return middle + off
	return -1


func _ready() -> void:
	z_index = -1
	add_to_group(WORDS)
	var body := StaticBody2D.new()
	body.collision_layer = Tiles.MASK_ONE_WAY
	body.collision_mask = 0
	body.disable_mode = CollisionObject2D.DISABLE_MODE_KEEP_ACTIVE
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(cells.size() * TILE, TILE)
	shape.shape = rect
	shape.one_way_collision = true
	shape.position = rect.size * 0.5
	body.add_child(shape)
	add_child(body)
	for cell: Vector2i in cells:
		_level.set_overlay(cell, Tiles.Kind.PLATFORM, self)


func _exit_tree() -> void:
	_level.clear_overlay(self)


## Gone, with what it held up, now and not at the end of the frame.
func erase() -> void:
	get_parent().remove_child(self)
	queue_free()


## The middle of what one stands on.
func middle() -> Vector2:
	return position + Vector2(cells.size() * TILE * 0.5, 0.0)


func fade_after(seconds: float) -> void:
	_left = seconds


## Shaking: on its way out.
func is_going() -> bool:
	return _left <= Patrol.WINDUP_TIME * Assist.warning_scale()


func _physics_process(delta: float) -> void:
	if (get_parent() as WorldDesign).game.phase == Game.Phase.PAUSED:
		return
	_left -= delta
	if _left <= 0.0:
		erase()


func _process(delta: float) -> void:
	if is_going():
		queue_redraw()
	if _age < POP:
		_age += delta
		queue_redraw()


## Letter by letter, so that they jostle: a side of dark yellow, a line of ink round
## everything, and the face over it. Fitted to the block, so the top of the letters is
## the floor.
func _draw() -> void:
	const SIZE := 32
	const SIDE := Vector2(3.0, 4.6)
	var font := Lettering.face(Lettering.Cut.SHOUT)
	var room := Vector2(cells.size() * TILE - 5.0, TALL * TILE - 5.6)
	var natural := Lettering.width(word, Lettering.Cut.SHOUT, SIZE)
	var caps := SIZE * 0.72
	var fit := Vector2(room.x / natural, room.y / caps)
	var pop := 1.0 + 0.35 * sin(clampf(_age / POP, 0.0, 1.0) * PI)
	var shake := Vector2(sin(_left * 70.0) * 1.4, 0.0) if is_going() else Vector2.ZERO
	var sharp := Lettering.pixels(self) * maxf(fit.x, fit.y)
	for layer: int in 4:
		var pen := 0.0
		for i: int in word.length():
			var wide := font.get_string_size(word[i], HORIZONTAL_ALIGNMENT_LEFT, -1.0, SIZE).x
			var at := Vector2(1.6 + (pen + wide * 0.5) * fit.x, 1.6 + room.y)
			var tilt := (0.05 if i % 2 == 0 else -0.045)
			pen += wide
			for step: int in (4 if layer < 2 else 1):
				var off := SIDE * (float(step) / 3.0) if layer < 2 else Vector2.ZERO
				draw_set_transform(at + off + shake, tilt, fit * pop)
				var from := Vector2(-wide * 0.5, 0.0)
				match layer:
					0:
						draw_char_outline(font, from, word[i], SIZE, 7, Palette.ink, sharp)
					1:
						draw_char_outline(font, from, word[i], SIZE, 2, Palette.shadow_warm
							if step < 1 else Palette.light_warm.darkened(0.45), sharp)
					2:
						draw_char_outline(font, from, word[i], SIZE, 4, Palette.paper, sharp)
					3:
						draw_char(font, from, word[i], SIZE, Palette.light, sharp)
	draw_set_transform(Vector2.ZERO)
