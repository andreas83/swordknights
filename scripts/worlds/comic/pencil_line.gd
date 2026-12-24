class_name PencilLine
extends Mechanism
## Ground that has been sketched and not drawn. It is a pale blue line and holds nothing,
## until the ink reaches it.
##
##     ;! mark a pencil channel=a from=14,15 as=rainbow
##
## Its well (InkWell) is on the same wire. The ink starts at the cell nearest `from` and
## runs along at STEP frames a tile, which is a little faster than he does: he can be right
## behind it. Several marks on one wire, all `from` the same place, are reached one after
## the other. A cell is stone when the ink has got to it and not before, and it never comes
## up round anybody: a cell he is standing in waits for him to leave.
##
## To the proof it is air while the wire is off and stone while it is on. The wire is
## latched, so it is never off again.

## The ink is at `cell`.
signal inked(cell: Vector2i)

const STEP := 8

## The cells in the order the ink reaches them.
var order: Array[Vector2i] = []
## How many of them it has.
var done := 0

var _clock := 0
var _bodies: StaticBody2D
var _here := Rect2()
var _at: Dictionary = {}


func _setup() -> void:
	var from := cells[0]
	var said := String(params.get("from", "")).split(",")
	if said.size() == 2:
		from = Vector2i(int(said[0]), int(said[1]))
	order = cells.duplicate()
	order.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return _far(a, from) < _far(b, from) or (_far(a, from) == _far(b, from) and a < b))
	for cell: Vector2i in order:
		_at[cell] = _far(cell, from)
	_bodies = StaticBody2D.new()
	_bodies.collision_layer = Tiles.MASK_SOLID
	_bodies.collision_mask = 0
	_bodies.disable_mode = CollisionObject2D.DISABLE_MODE_KEEP_ACTIVE
	add_child(_bodies)
	if is_on():
		while done < order.size():
			_ink(order[done])


static func _far(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)


static func reach(mark: Dictionary, model: ReachModel) -> void:
	model.switch_cells(Mechanism.mark_cells(mark), Mechanism.mark_channel(mark),
		Tiles.Kind.EMPTY, Tiles.Kind.SOLID)


func is_on() -> bool:
	return bus != null and bus.is_on(channel)


## The ink is on its way along it.
func is_running() -> bool:
	return is_on() and done < order.size()


func meet(contact: Contact) -> void:
	_here = contact.body if contact.alive else Rect2()


func _physics_process(_delta: float) -> void:
	if not is_running():
		return
	_clock += 1
	while done < order.size() and _clock >= int(_at[order[done]]) * STEP:
		if _here.size != Vector2.ZERO and cell_rect(order[done]).intersects(_here):
			return
		_ink(order[done])
	if done == order.size():
		cue.emit(&"cloth", {"pitch": 1.2})


func _ink(cell: Vector2i) -> void:
	done += 1
	var shape := CollisionShape2D.new()
	var slab := RectangleShape2D.new()
	slab.size = Vector2(TILE, TILE)
	shape.shape = slab
	shape.position = cell_rect(cell).get_center() - position
	_bodies.add_child(shape)
	level.set_overlay(cell, Tiles.Kind.SOLID, self)
	if done % 3 == 1 and is_inside_tree():
		cue.emit(&"cloth", {"pitch": 1.5 + 0.04 * done, "volume_db": -10.0})
	inked.emit(cell)
	queue_redraw()


func has(cell: Vector2i) -> bool:
	return cells.has(cell) and order.find(cell) < done


## --- drawing ------------------------------------------------------------------

## The pencil under everything, and the pen over it as far as it has got.
func _draw() -> void:
	var tones := Worlds.tones(ComicPage.LOOKS)
	var blue: Color = tones["pencil"]["line"]
	for i: int in order.size():
		var cell := order[i]
		var at := Vector2(cell) * TILE - position
		if i >= done:
			_draw_plan(cell, at, blue)
			continue
		if String(params.get("as", "")) == "rainbow":
			_draw_bow(at, tones["rainbow"], cell)
		else:
			draw_rect(Rect2(at, Vector2(TILE, TILE)).grow(0.05), tones["pencil"]["wood"])
			draw_line(at + Vector2(3.0, 9.0), at + Vector2(12.0, 8.4), tones["pencil"]["deep"], 0.9)
		for side: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			if not has(cell + side) and level.data.kind_at(cell.x + side.x, cell.y + side.y) \
					!= Tiles.Kind.SOLID:
				_draw_side(at, side, Palette.ink, 2.4)


func _draw_plan(cell: Vector2i, at: Vector2, blue: Color) -> void:
	for side: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		if not cells.has(cell + side):
			_draw_side(at, side, blue, 1.1)
			_draw_side(at + Vector2(side) * 1.8, side, Color(blue, 0.5), 0.7)
	draw_line(at + Vector2(0.0, TILE), at + Vector2(TILE, 0.0), Color(blue, 0.45), 0.7)


func _draw_side(at: Vector2, side: Vector2i, tone: Color, wide: float) -> void:
	var middle := at + Vector2(8.0, 8.0) + Vector2(side) * 8.0
	var along := Vector2(side).orthogonal() * (8.0 + wide * 0.4)
	draw_line(middle - along, middle + along, tone, wide)


func _draw_bow(at: Vector2, tones: Dictionary, cell: Vector2i) -> void:
	var deep := 0
	while cells.has(cell + Vector2i.UP * (deep + 1)):
		deep += 1
	var keys := ["a", "b", "c", "d", "e", "f"]
	for i: int in 3:
		draw_rect(Rect2(at + Vector2(0.0, i * TILE / 3.0), Vector2(TILE, TILE / 3.0)).grow(0.05),
			tones[keys[(deep * 3 + i) % 6]])
