class_name MonkArt
extends WorldFoeArt
## The monk: no hat, a pale robe, and a staff held across him.

const STAFF := 24.0


func _monk() -> Monk:
	return _guard as Monk


func _sabre(hand: Vector2, angle: float, _hot: float, _glint: float) -> void:
	var monk := _monk()
	var up := angle
	if monk != null and monk.state == Patrol.State.LOOK:
		up = -PI * 0.42
	elif monk != null and monk.state == Patrol.State.RECOVER:
		# Once round, and it is over.
		up = -PI * 0.42 + TAU * clampf(monk.state_time / Monk.THROW_STAGGER, 0.0, 1.0)
	var dir := Vector2(cos(up) * _f, sin(up))
	ChinaScroll.brush(self, PackedVector2Array([hand - dir * STAFF * 0.45, hand,
		hand + dir * STAFF * 0.55]), 1.5, style.ink, 0.1)
	if monk != null and monk.state == Patrol.State.RECOVER:
		var points := PackedVector2Array()
		for i: int in 14:
			var a := up - 1.9 * float(i) / 13.0
			points.append(hand + Vector2(cos(a) * _f, sin(a)) * STAFF * 0.55)
		draw_polyline(points, Palette.with_alpha(style.ink, 0.35), 1.6)
