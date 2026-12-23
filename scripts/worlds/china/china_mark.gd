class_name ChinaMark
extends Node2D
## A torch and a relic in ink: a stone lantern that is lit once he has been there, and a
## ring drawn in one stroke that closes when it is taken.

const TAKE_TIME := 0.5

var of: Node

var _seconds := 0.0
var _closed := 0.0


func _process(delta: float) -> void:
	_seconds += delta
	var relic := of as Relic
	if relic != null and relic.is_taken():
		_closed = minf(1.0, _closed + delta / TAKE_TIME)
	queue_redraw()


func _draw() -> void:
	if of is Relic:
		_draw_ring()
	else:
		_draw_lantern((of as Torch).claimed)


func _draw_ring() -> void:
	if _closed >= 1.0:
		return
	var turn := 5.2 + 1.1 * minf(1.0, _closed * 2.0)
	var points := PackedVector2Array()
	for i: int in 25:
		var a := -0.9 + turn * float(i) / 24.0
		points.append(Vector2(cos(a), sin(a)) * (5.0 + 9.0 * _closed)
			+ Vector2(0.0, sin(_seconds * 1.6)))
	ChinaScroll.brush(self, points, 1.9, Palette.with_alpha(Palette.ink, 1.0 - _closed), 0.8)


func _draw_lantern(lit: bool) -> void:
	var tone := Palette.shadow_deep
	draw_rect(Rect2(-1.6, -11.0, 3.2, 11.0), tone)
	draw_rect(Rect2(-4.0, -1.6, 8.0, 1.6), tone)
	draw_rect(Rect2(-3.6, -12.4, 7.2, 1.6), tone)
	draw_colored_polygon(PackedVector2Array([Vector2(-6.4, -18.0), Vector2(6.4, -18.0),
		Vector2(1.2, -22.6), Vector2(-1.2, -22.6)]), tone)
	draw_rect(Rect2(-3.0, -18.0, 0.9, 6.0), tone)
	draw_rect(Rect2(2.1, -18.0, 0.9, 6.0), tone)
	if lit:
		for i: int in 4:
			draw_circle(Vector2(0.0, -15.0), 4.0 + 5.0 * i + sin(_seconds * 5.0) * 0.6,
				Palette.with_alpha(Palette.paper, 0.35))
		draw_circle(Vector2(sin(_seconds * 9.0) * 0.3, -14.6), 1.5, Palette.ink)
