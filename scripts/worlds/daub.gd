class_name Daub
extends Node2D
## Paint that has dried: any number of flat shapes, handed to the renderer as one.
##
## What a world leaves on its paper stays for as long as the level does (WorldBlood). Drawn
## a line and a circle at a time, one kill's ink was five hundred draw calls in every frame
## from then on, and the ninth kill cost a phone more than the whole rest of China. Here it
## is one, however much there is of it, and none once it is off the screen.
##
## Shapes appear in the order they were added; `reveal()` shows only the first of them.
## Knows no tone: whoever paints brings it.

const ROUND := 10

var _points := PackedVector2Array()
var _colours := PackedColorArray()
var _indices := PackedInt32Array()
## Where each shape ends in _indices and in _points.
var _index_ends := PackedInt32Array()
var _point_ends := PackedInt32Array()
var _shown := -1


func shapes() -> int:
	return _index_ends.size()


## A piece of a stroke, from a line across its start to a line across its end.
func piece(a: Vector2, b: Vector2, c: Vector2, d: Vector2, tone: Color) -> void:
	var from := _points.size()
	_points.append_array(PackedVector2Array([a, b, c, d]))
	_colours.append_array(PackedColorArray([tone, tone, tone, tone]))
	_indices.append_array(PackedInt32Array([from, from + 1, from + 2, from, from + 2, from + 3]))
	_close()


func dab(at: Vector2, radii: Vector2, tone: Color) -> void:
	var from := _points.size()
	for i: int in ROUND:
		_points.append(at + Vector2.from_angle(TAU * float(i) / ROUND) * radii)
		_colours.append(tone)
	for i: int in range(1, ROUND - 1):
		_indices.append_array(PackedInt32Array([from, from + i, from + i + 1]))
	_close()


func _close() -> void:
	_index_ends.append(_indices.size())
	_point_ends.append(_points.size())
	queue_redraw()


## Only the first `many` shapes; all of them when negative.
func reveal(many: int) -> void:
	if many != _shown:
		_shown = many
		queue_redraw()


## Takes the oldest `many` shapes away again.
func forget(many: int) -> void:
	if many <= 0:
		return
	many = mini(many, shapes())
	var points := _point_ends[many - 1]
	var indices := _index_ends[many - 1]
	_points = _points.slice(points)
	_colours = _colours.slice(points)
	_indices = _indices.slice(indices)
	for i: int in _indices.size():
		_indices[i] -= points
	_index_ends = _index_ends.slice(many)
	_point_ends = _point_ends.slice(many)
	for i: int in _index_ends.size():
		_index_ends[i] -= indices
		_point_ends[i] -= points
	queue_redraw()


func _draw() -> void:
	var many := shapes() if _shown < 0 else mini(_shown, shapes())
	if many == 0:
		return
	var last := _index_ends[many - 1]
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(),
		_indices if last == _indices.size() else _indices.slice(0, last), _points, _colours)
