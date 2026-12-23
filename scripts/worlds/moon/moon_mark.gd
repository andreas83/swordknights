class_name MoonMark
extends Node2D
## A torch and a relic up here: a lamp on a post, which is white once he has touched it, and
## a stone that turns.

var of: Node

var _seconds := 0.0


func _process(delta: float) -> void:
	_seconds += delta
	queue_redraw()


func _draw() -> void:
	var relic := of as Relic
	if relic != null:
		if not relic.is_taken():
			_draw_stone()
		return
	var lit := (of as Torch).claimed
	draw_rect(Rect2(-2.0, -21.0, 4.0, 21.0), Palette.ink)
	draw_rect(Rect2(-1.0, -21.0, 2.0, 21.0), Palette.paper)
	draw_circle(Vector2(0.0, -24.0), 5.4, Palette.ink)
	draw_circle(Vector2(0.0, -24.0), 4.4, Palette.paper)
	if not lit:
		draw_circle(Vector2(0.0, -24.0), 3.4, Palette.ink)
		return
	for i: int in 8:
		var out := Vector2.from_angle(TAU * float(i) / 8.0 + 0.2)
		var far := 8.0 + 2.0 * float(i % 2)
		draw_line(Vector2(0.0, -24.0) + out * 7.0, Vector2(0.0, -24.0) + out * (far + 2.0),
			Palette.paper, 0.8)


func _draw_stone() -> void:
	var points := PackedVector2Array()
	for i: int in 7:
		var a := TAU * float(i) / 7.0 + _seconds * 0.5
		points.append(Vector2.from_angle(a) * (4.6 + 1.3 * sin(float(i) * 5.0)))
	draw_colored_polygon(points, Palette.paper)
	points.append(points[0])
	draw_polyline(points, Palette.ink, 1.0)
	draw_line(points[0], points[3], Palette.ink, 0.8)
	draw_line(points[1], points[5], Palette.ink, 0.8)
