class_name SwordArt
extends RefCounted
## What makes each bought sword itself, over the blade that whoever wears it draws.
##
## The plain blade is a costume's: a world draws it in its own line (Costume.draw_blade()).
## So this adds one thing to it, in the palette's own tones, and the sword is known by its
## silhouette in the Comic and on the Moon as well as at home.

static func draw(on: CanvasItem, id: StringName, hilt: Vector2, dir: Vector2,
		length: float) -> void:
	var side := Vector2(-dir.y, dir.x)
	if side.y > 0.0:
		side = -side
	var tip := hilt + dir * length
	match id:
		Swords.RAPIER:
			on.draw_arc(hilt + dir * 0.6, 2.3, 0.0, TAU, 12, Palette.ink, 1.6)
			on.draw_arc(hilt + dir * 0.6, 2.3, 0.0, TAU, 12, Palette.light_warm, 0.8)
		Swords.CLEAVER:
			var slab := PackedVector2Array([hilt + dir * 2.0, hilt + dir * 2.0 - side * 3.4,
				tip - side * 3.4, tip + side * 0.8, hilt + dir * 2.0 + side * 0.8])
			on.draw_colored_polygon(slab, Palette.steel)
			slab.append(slab[0])
			on.draw_polyline(slab, Palette.ink, 0.7)
			on.draw_circle(tip - dir * 1.8 - side * 2.0, 0.7, Palette.ink)
		Swords.CHAIN:
			for i: int in 3:
				var at := hilt - dir * (1.8 + 1.9 * i) + Vector2(0.0, 0.7 * i * i)
				on.draw_arc(at, 1.1, 0.0, TAU, 8, Palette.ink, 1.3)
				on.draw_arc(at, 1.1, 0.0, TAU, 8, Palette.steel, 0.6)
		Swords.UMBRELLA:
			# Furled: fat below the middle, a spike in front, a crook behind.
			var cloth := PackedVector2Array([hilt + dir * 1.5, hilt + dir * length * 0.45
				+ side * 1.9, tip - dir * 1.5, hilt + dir * length * 0.45 - side * 1.9])
			on.draw_colored_polygon(cloth, Palette.cloth)
			cloth.append(cloth[0])
			on.draw_polyline(cloth, Palette.ink, 0.7)
			on.draw_arc(hilt - dir * 2.4 + side * 1.2, 1.5, dir.angle() + PI * 0.5,
				dir.angle() + PI * 1.6, 8, Palette.light_warm, 1.0)
