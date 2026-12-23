class_name WorldMirror
extends Node2D
## The way out of a world: a standing mirror, broken, with the next place in it.
##
## It is drawn over an ExitDoor, which stays what it is -- the rectangle that ends
## a level and the end the proof runs to. The frame is in the world's own tones and
## under its own line; what is in the glass is not of this world, and moves.

const HALF := 9.0
const TALL := 36.0

var design: WorldDesign
var tone := Palette.light_warm
var glass := Palette.water
var line := 1.4

var _time := 0.0


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	var middle := Vector2(0.0, -TALL * 0.5)
	_oval(middle, Vector2(HALF + 2.6 + line, TALL * 0.5 + 1.0 + line), Palette.ink)
	_oval(middle, Vector2(HALF + 2.6, TALL * 0.5 + 1.0), tone)
	_oval(middle, Vector2(HALF + line * 0.7, TALL * 0.5 - 1.6 + line * 0.7), Palette.ink)
	_oval(middle, Vector2(HALF, TALL * 0.5 - 1.6), glass)
	# The next place, going round.
	for i: int in 3:
		var reach := 1.0 - fposmod(_time * 0.22 + float(i) / 3.0, 1.0)
		var ring := PackedVector2Array()
		for step: int in 19:
			var a := TAU * float(step) / 18.0 + _time * 0.5
			ring.append(middle + Vector2(cos(a) * (HALF - 1.0),
				sin(a) * (TALL * 0.5 - 2.8)) * reach)
		draw_polyline(ring, Palette.paper, 0.8)
	# Where a head has been through it.
	var hole := middle + Vector2(1.0, -5.0)
	for i: int in 9:
		var a := TAU * float(i) / 9.0 + 0.3
		var out := Vector2(cos(a), sin(a))
		var far := 6.0 + 5.0 * fposmod(sin(float(i) * 7.7) * 91.3, 1.0)
		var bend := out.rotated(0.35) * far * 0.55
		draw_polyline(PackedVector2Array([hole + out * 2.8, hole + bend, hole + out * far]),
			Palette.ink, 0.7)
	draw_circle(hole, 3.0, Palette.ink)


func _oval(at: Vector2, half: Vector2, fill: Color) -> void:
	var points := PackedVector2Array()
	for i: int in 28:
		var a := TAU * float(i) / 28.0
		points.append(at + Vector2(cos(a) * half.x, minf(sin(a) * half.y, -at.y)))
	draw_colored_polygon(points, fill)
