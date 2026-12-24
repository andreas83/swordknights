class_name CrierArt
extends WorldFoeArt
## The Crier: a peaked cap, and a megaphone where the others have a sword.


## The arm is the guard's, so the raise is the raise; what it lifts goes to his mouth.
func _sabre(hand: Vector2, angle: float, hot: float, glint: float) -> void:
	var up := clampf(-sin(angle) * 0.5 + 0.5, 0.0, 1.0)
	var mouth := _head + Vector2(2.6 * _f, 1.0)
	var crier := _guard as Crier
	var shouting := crier != null and crier.state in [Patrol.State.WINDUP, Patrol.State.STRIKE]
	var at := mouth if shouting else hand
	var dir := Vector2(_f, -0.08) if shouting else Vector2(0.45 * _f, 0.9)
	var side := dir.orthogonal()
	var swell := 1.0 + (0.35 * up if shouting else 0.0) + (0.4 if hot > 0.0 else 0.0)
	style.plane(self, PackedVector2Array([at + side * 1.4, at + dir * 8.0 * swell + side * 5.0 * swell,
		at + dir * 8.0 * swell - side * 5.0 * swell, at - side * 1.4]), Palette.cloth)
	style.plane(self, PackedVector2Array([at + dir * 8.0 * swell + side * 5.4 * swell,
		at + dir * 9.8 * swell + side * 5.4 * swell, at + dir * 9.8 * swell - side * 5.4 * swell,
		at + dir * 8.0 * swell - side * 5.4 * swell]), Palette.paper)
	if glint > 0.0:
		star(at + dir * 11.0, 2.4 + 3.6 * sin(clampf(glint, 0.0, 1.0) * PI))


func _draw_head(pose: Dictionary) -> void:
	super(pose)
	var at := _head + Vector2(0.0, -(style.head - 3.0) - 2.2)
	style.plane(self, PackedVector2Array([at + Vector2(-4.4, 0.4), at + Vector2(-3.8, -3.4),
		at + Vector2(3.8, -3.4), at + Vector2(4.4, 0.4)]), Palette.shadow_warm)
	style.plane(self, PackedVector2Array([at + Vector2(1.0 * _f, 0.2), at + Vector2(6.8 * _f, 1.2),
		at + Vector2(6.4 * _f, 2.2), at + Vector2(1.0 * _f, 1.8)]), Palette.ink)
