class_name InkSheet
extends Daub
## Flat shapes and lines that are printed once and never change: what a page's ground,
## its frames and everything standing about in its pictures are made of.
##
## A page drawn a line at a time is a thousand draw calls in every frame of a phone's
## life. Printed on a sheet it is one, and none when the sheet is off the screen, so a
## page is printed on several (`for_columns()`), each as wide as a screen.

const WIDE := 16


## The sheets of a level `cols` wide, side by side under `parent` at depth `z`.
static func for_columns(design: WorldDesign, called: String, z: int, cols: int) -> Array[InkSheet]:
	var out: Array[InkSheet] = []
	for i: int in ceili(float(cols) / WIDE):
		out.append(one(design, "%s%d" % [called, i], z))
	return out


static func one(parent: Node, called: String, z: int) -> InkSheet:
	var sheet := InkSheet.new()
	sheet.name = called
	sheet.z_index = z
	parent.add_child(sheet)
	return sheet


func rect(box: Rect2, tone: Color) -> void:
	piece(box.position, Vector2(box.end.x, box.position.y), box.end,
		Vector2(box.position.x, box.end.y), tone)


## A line with square ends, `wide` across.
func line(from: Vector2, to: Vector2, tone: Color, wide: float) -> void:
	if from.is_equal_approx(to):
		return
	var side := (to - from).normalized().orthogonal() * wide * 0.5
	piece(from + side, to + side, to - side, from - side, tone)


func path(points: PackedVector2Array, tone: Color, wide: float) -> void:
	for i: int in points.size() - 1:
		line(points[i], points[i + 1], tone, wide)
	for i: int in range(1, points.size() - 1):
		dab(points[i], Vector2.ONE * wide * 0.5, tone)


## The line round a shape, with round corners.
func outline(points: PackedVector2Array, tone: Color, wide: float) -> void:
	var closed := points.duplicate()
	closed.append(points[0])
	closed.append(points[1])
	path(closed, tone, wide)


func poly(points: PackedVector2Array, tone: Color) -> void:
	var ears := Geometry2D.triangulate_polygon(points)
	if ears.is_empty():
		return
	var from := _points.size()
	_points.append_array(points)
	for _i: int in points.size():
		_colours.append(tone)
	for ear: int in ears:
		_indices.append(from + ear)
	_close()


## A shape with its line round it.
func shape(points: PackedVector2Array, tone: Color, ink: Color, wide: float) -> void:
	poly(points, tone)
	outline(points, ink, wide)


## Dashes from `from` to `to`.
func dashes(from: Vector2, to: Vector2, tone: Color, wide: float, dash := 4.0,
		gap := 3.0) -> void:
	var far := from.distance_to(to)
	var way := from.direction_to(to)
	var at := 0.0
	while at < far:
		line(from + way * at, from + way * minf(far, at + dash), tone, wide)
		at += dash + gap
