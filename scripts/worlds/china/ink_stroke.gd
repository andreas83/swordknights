class_name InkStroke
extends FoeProjectile
## A stroke of the Master's brush, let go of: it flies at the height of a standing man's
## chest, so whoever is down is under it, and a parry sends it back.

const SPEED := 240.0
const LONG := 18.0
const HIGH := 17.0


static func make(feet: Vector2, way: int) -> InkStroke:
	var out := InkStroke.new()
	out.position = feet + Vector2(way * 14.0, -HIGH)
	out.velocity = Vector2(way * SPEED, 0.0)
	out.size = Vector2(LONG, 3.0)
	return out


func _draw() -> void:
	var way := signf(velocity.x)
	var points := PackedVector2Array()
	for i: int in 9:
		var t := i / 8.0
		points.append(Vector2(way * (LONG * 0.5 - LONG * 1.7 * t), 1.6 * sin(t * 5.0)))
	for i: int in 8:
		draw_line(points[i], points[i + 1], Palette.with_alpha(Palette.ink, 1.0 - i * 0.1),
			4.4 * (1.0 - i / 8.5))
	draw_circle(points[0], 2.2, Palette.ink)
