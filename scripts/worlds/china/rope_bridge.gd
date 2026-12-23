class_name RopeBridge
extends Node2D
## Crumbling stone as this world has it: planks on two ropes over nothing. Every rule is
## CrumblingStone's -- the fuse, the chain, what comes back after a death; this draws it.
##
## The floor is flat, because the slabs are. What sags is the hand rope, and a plank with
## somebody on it.

const RAIL := 15.0
const SAG := 7.0
const TILE := 16.0

var stone: CrumblingStone

var _run := Vector2i(-1, -1)


static func over(of: CrumblingStone) -> RopeBridge:
	var made := RopeBridge.new()
	made.name = "RopeBridge"
	made.stone = of
	of.self_modulate.a = 0.0
	of.add_child(made)
	return made


func _process(_delta: float) -> void:
	if stone._stone != null:
		stone._stone.visible = false
	queue_redraw()


func _draw() -> void:
	if _run == Vector2i(-1, -1):
		_run = _whole_run()
	if _run.x >= 0:
		_draw_ropes()
	for index: int in stone.cells.size():
		_draw_planks(index)


## First and last column of the bridge this is the first section of, or (-2, -2) for a
## section further on. A level lays a long bridge as several runs side by side, because a
## run goes all at once as far as the proof is concerned; the ropes are one.
func _whole_run() -> Vector2i:
	var held := {}
	for node: Node in get_tree().get_nodes_in_group(CrumblingStone.GROUP):
		var other := node as CrumblingStone
		if other.level == stone.level:
			for cell: Vector2i in other.cells:
				held[cell] = true
	var from := stone.cells[0]
	if held.has(from + Vector2i.LEFT):
		return Vector2i(-2, -2)
	var to := from
	while held.has(to + Vector2i.RIGHT):
		to += Vector2i.RIGHT
	return Vector2i(from.x, to.x)


func _draw_ropes() -> void:
	var row := stone.cells[0].y
	var from := Vector2(_run.x, row) * TILE - stone.position
	var to := Vector2(_run.y + 1, row) * TILE - stone.position
	for foot: Vector2 in [from, to]:
		ChinaScroll.brush(self, PackedVector2Array([foot + Vector2(0.0, 6.0),
			foot + Vector2(0.0, -RAIL * 0.5), foot + Vector2(0.4, -RAIL - 2.0)]), 2.4,
			Palette.ink, 0.2)
	var rail := PackedVector2Array()
	var under := PackedVector2Array()
	for i: int in 33:
		var t := float(i) / 32.0
		rail.append(from.lerp(to, t) + Vector2(0.0, -RAIL + SAG * 4.0 * t * (1.0 - t)))
		under.append(from.lerp(to, t) + Vector2(0.0, 2.6 + sin(t * 40.0) * 0.2))
	draw_polyline(rail, Palette.ink, 0.9)
	draw_polyline(under, Palette.ink, 0.8)
	var many := _run.y - _run.x + 1
	for i: int in range(1, many):
		var t := float(i) / float(many)
		var at := from.lerp(to, t)
		draw_line(at + Vector2(0.0, -RAIL + SAG * 4.0 * t * (1.0 - t)), at + Vector2(0.0, 2.6),
			Palette.with_alpha(Palette.ink, 0.6), 0.5)


func _draw_planks(index: int) -> void:
	var state := stone._state[index]
	if state == CrumblingStone.Slab.GONE:
		return
	var at := Vector2(stone.cells[index]) * TILE - stone.position
	var drop := stone._drop[index]
	var shake := 0.0
	if state == CrumblingStone.Slab.LIT:
		shake = sin(float(Engine.get_physics_frames()) * 1.9 + index) * 0.9
	for i: int in 3:
		var turn := drop * 0.02 * (1.0 if (index + i) % 2 == 0 else -1.4)
		var off := fposmod(sin(float(index * 3 + i) * 12.9) * 43.7, 1.0) - 0.5
		draw_set_transform(at + Vector2(2.8 + 5.2 * i, 1.5 + off * 0.8 + shake * (0.5 + off)
			+ drop * (1.0 + 0.2 * off)), turn + off * 0.12)
		draw_rect(Rect2(-2.2, -1.3, 4.4, 2.6), Palette.ink)
	draw_set_transform(Vector2.ZERO)
