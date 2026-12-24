class_name InkerArt
extends WorldFoeArt
## The Inker, and whatever he has just drawn.


func _inker() -> Inker:
	return _guard as Inker


func _sabre(hand: Vector2, angle: float, hot: float, glint: float) -> void:
	var inker := _inker()
	var tool := inker.tool if inker != null else Inker.Tool.PEN
	var dir := Vector2(cos(angle) * _f, sin(angle))
	var side := Vector2(-dir.y, dir.x)
	var length := _blade_reach()
	# What is being drawn is not there yet: it grows out of the pen, dashed.
	var done := 1.0
	if inker != null and inker.is_drawing():
		done = clampf(inker.state_time / Inker.DRAW_TIME, 0.0, 1.0)
	match tool:
		Inker.Tool.PEN:
			style.plane(self, PackedVector2Array([hand + side * 1.3, hand + dir * 7.0 + side * 1.3,
				hand + dir * 7.0 - side * 1.3, hand - side * 1.3]), Palette.shadow_warm)
			style.plane(self, PackedVector2Array([hand + dir * 7.0 + side * 1.6,
				hand + dir * length, hand + dir * 7.0 - side * 1.6]), Palette.steel)
		Inker.Tool.HAMMER:
			draw_line(hand - dir * 2.0, hand + dir * length * done, Palette.ink, 2.4)
			if done >= 1.0:
				var head := hand + dir * length
				style.plane(self, PackedVector2Array([
					head + side * 6.0 - dir * 3.4, head + side * 6.0 + dir * 3.4,
					head - side * 6.0 + dir * 3.4, head - side * 6.0 - dir * 3.4,
				]), Palette.light if hot <= 0.0 else Palette.paper)
		Inker.Tool.LONGSWORD:
			if done >= 1.0:
				style.draw_sword(self, hand + dir, dir, length, hot > 0.0)
	if done < 1.0:
		_draw_plan(hand, dir, side, length, done)
	if glint > 0.0:
		star(hand + dir * length * clampf(glint, 0.0, 1.0),
			2.4 + 3.4 * sin(clampf(glint, 0.0, 1.0) * PI))


func _blade_reach() -> float:
	return BLADE_LEN + (_inker().reach() - Patrol.REACH if _inker() != null else 0.0)


func _draw_plan(hand: Vector2, dir: Vector2, side: Vector2, length: float, done: float) -> void:
	for i: int in 7:
		var t := float(i) / 7.0
		if t > done:
			break
		for way: float in [-2.6, 2.6]:
			var from := hand + dir * length * t + side * way
			draw_line(from, from + dir * length * 0.08, Palette.ink, 0.9)
	draw_circle(hand + dir * length * done, 1.6, Palette.ink)
