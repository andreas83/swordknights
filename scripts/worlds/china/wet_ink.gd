class_name WetInk
extends Daub
## Ink that has not dried: a Daub that is wiped and painted again in every drawn frame.
##
## Whatever small thing moves on a sheet -- a bird, a sail, a cord in the wind, needles on
## their way down -- is painted into one of these, so that all of it together is one draw call
## (docs/feel.md; the first sheet's grass and birds alone were three hundred).


func wipe() -> void:
	_points.clear()
	_colours.clear()
	_indices.clear()
	_index_ends.clear()
	_point_ends.clear()
	queue_redraw()


## A piece that runs out: `a` and `b` in one tone, `c` and `d` in another.
func wash(a: Vector2, b: Vector2, c: Vector2, d: Vector2, from: Color, to: Color) -> void:
	piece(a, b, c, d, from)
	_colours[-1] = to
	_colours[-2] = to


## A leaf, a wing, a sail: a lozenge from tail to tip, `wide` across at a third of its length.
func leaf(from: Vector2, to: Vector2, wide: float, tone: Color) -> void:
	var along := to - from
	var side := Vector2(-along.y, along.x).normalized() * wide * 0.5
	var belly := from + along * 0.38
	piece(from, belly + side, to, belly - side, tone)


## A thin line, both ends as given.
func line(from: Vector2, to: Vector2, wide: float, thin: float, tone: Color) -> void:
	var along := (to - from).normalized()
	var side := Vector2(-along.y, along.x) * 0.5
	piece(from - side * wide, from + side * wide, to + side * thin, to - side * thin, tone)


## Two wings and what is between them: a bird far off, `up` how high its wing tips are.
func bird(at: Vector2, span: float, up: float, thick: float, tone: Color) -> void:
	for way: float in [-1.0, 1.0]:
		var bend := at + Vector2(way * span * 0.36, -up * 0.55)
		line(at, bend, thick, thick * 0.8, tone)
		line(bend, at + Vector2(way * span, -up), thick * 0.8, 0.3, tone)


## A ring lying flat, as on water: `half` its two radii.
func ring(at: Vector2, half: Vector2, thick: float, tone: Color) -> void:
	var before := at + Vector2(half.x, 0.0)
	for i: int in 14:
		var here := at + Vector2.from_angle(TAU * (i + 1) / 14.0) * half
		line(before, here, thick, thick, tone)
		before = here
