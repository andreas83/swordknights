class_name ReadingOrder
extends RefCounted
## Which way a page is read, where it is not from left to right.
##
## A comic whose rows run back and forth has to say so, and says it with an arrow. The
## level has one line for each stretch:
##
##     ;! arrow x=2-47 y=9-13 way=left at=45,10
##
## and the page prints the arrow at `at`. It is a sign and nothing else: it moves nobody,
## and the proof does not read it. The machine player does (tests/comic_runner.gd), as a
## person would.

const WAYS := {
	"right": Vector2i.RIGHT, "left": Vector2i.LEFT, "up": Vector2i.UP, "down": Vector2i.DOWN,
}

## {cells: Rect2i, way: Vector2i, at: Vector2i}
var arrows: Array[Dictionary] = []


static func of(data: AsciiLevel) -> ReadingOrder:
	var made := ReadingOrder.new()
	for directive: Dictionary in data.directives:
		if String(directive["name"]) != "arrow":
			continue
		var params: Dictionary = directive["params"]
		var cells := span(params)
		var at := String(params.get("at", "")).split(",")
		made.arrows.append({
			"cells": cells, "way": WAYS.get(String(params.get("way", "right")), Vector2i.RIGHT),
			"at": Vector2i(int(at[0]), int(at[1])) if at.size() == 2 else Vector2i(-1, -1),
		})
	return made


## The cells of a directive's `x=2-47 y=9-13`.
static func span(params: Dictionary) -> Rect2i:
	var x := String(params.get("x", "0-0")).split("-")
	var y := String(params.get("y", "0-0")).split("-")
	return Rect2i(int(x[0]), int(y[0]), int(x[-1]) - int(x[0]) + 1, int(y[-1]) - int(y[0]) + 1)


## The way the page is read at `cell`: the first arrow whose stretch it is in, or right.
func way_at(cell: Vector2i) -> Vector2i:
	for arrow: Dictionary in arrows:
		if (arrow["cells"] as Rect2i).has_point(cell):
			return arrow["way"]
	return Vector2i.RIGHT


## Every arrow with a place, on `on`: a fat one, filled, with a side to it.
func print_on(on: InkSheet, fill: Color, ink: Color) -> void:
	for arrow: Dictionary in arrows:
		var at: Vector2i = arrow["at"]
		if at.x < 0:
			continue
		var turn := Vector2(arrow["way"] as Vector2i).angle()
		var middle := (Vector2(at) + Vector2(0.5, 0.5)) * 16.0
		var points := PackedVector2Array()
		for p: Vector2 in [Vector2(-13.0, -4.0), Vector2(1.0, -4.0), Vector2(1.0, -9.0),
				Vector2(14.0, 0.0), Vector2(1.0, 9.0), Vector2(1.0, 4.0), Vector2(-13.0, 4.0)]:
			points.append(middle + p.rotated(turn))
		on.poly(Transform2D(0.0, Vector2(2.4, 3.0)) * points, ink)
		on.poly(points, fill)
		on.outline(points, ink, 1.8)
