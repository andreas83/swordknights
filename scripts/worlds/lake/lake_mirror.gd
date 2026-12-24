class_name LakeMirror
extends WorldMirror
## The mirror in the boathouse: a gilded frame, and in the glass a light that is not the
## lake's.

const FRAME := preload("res://themes/lake/mirror.webp")
const SIZE := Vector2(34.0, 46.0)
const FEET := Vector2(17.0, 45.0)
## The glass, inside the frame.
const PANE := Rect2(-12.2, -39.4, 24.4, 38.2)
## How much of its height is the arch.
const ARCH := 6.8


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


func _draw() -> void:
	var glass := _pane_shape()
	draw_colored_polygon(glass, Palette.water_night)
	var middle := PANE.get_center()
	for i: int in 9:
		var t := fposmod(_time * 0.09 + float(i) / 9.0, 1.0)
		var reach := PANE.size * 0.5 * (1.0 - t)
		var ring := PackedVector2Array()
		for step: int in 24:
			var a := TAU * float(step) / 24.0
			ring.append(middle + Vector2(cos(a) * reach.x, sin(a) * reach.y)
				* (0.94 + 0.04 * sin(a * 3.0 + _time + i)))
		draw_colored_polygon(ring, Palette.with_alpha(Palette.light, 0.05 + 0.10 * t))
	draw_texture_rect(FRAME, Rect2(-FEET, SIZE), false)


## Square below and round above, as the frame is.
func _pane_shape() -> PackedVector2Array:
	var points := PackedVector2Array([Vector2(PANE.end.x, PANE.end.y),
		Vector2(PANE.position.x, PANE.end.y)])
	var half := PANE.size.x * 0.5
	for i: int in 17:
		var a := PI + PI * float(i) / 16.0
		points.append(Vector2(cos(a) * half, PANE.position.y + ARCH + sin(a) * ARCH))
	return points
