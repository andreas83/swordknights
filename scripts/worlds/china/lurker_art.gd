class_name LurkerArt
extends WorldFoeArt
## The one in the leaves: a knot of ink round a stem until he moves, then a stroke straight
## down. On the ground he is drawn like every other guard.


func _lurker() -> Lurker:
	return _guard as Lurker


func _draw() -> void:
	var lurker := _lurker()
	if lurker == null or lurker.hang == Lurker.Hang.DOWN:
		super()
		return
	match lurker.hang:
		Lurker.Hang.CLING, Lurker.Hang.TELL:
			_draw_clinging(lurker)
		Lurker.Hang.FALL:
			_draw_falling(0.0)
		Lurker.Hang.STUCK:
			_draw_falling(clampf(lurker.hang_time / 0.12, 0.0, 1.0))


## The bough he sits in, the leaves that hide him, and what the tell shakes out of it.
func _draw_clinging(lurker: Lurker) -> void:
	var told := 0.0
	if lurker.hang == Lurker.Hang.TELL:
		told = clampf(lurker.hang_time / lurker.windup_time(), 0.0, 1.0)
	var shake := sin(lurker.hang_time * 60.0) * 1.3 * told
	var body := Vector2(shake, 4.0 * told)
	draw_line(Vector2(-34.0, -17.0), Vector2(30.0, -22.0), style.ink, 2.4)
	style.stroke(self, [body + Vector2(-4.0, -19.0), body + Vector2(-6.0, -12.0),
		body + Vector2(0.0, -10.0)] as Array[Vector2], style.trunk, style.body, style.body)
	style.stroke(self, [body + Vector2(0.0, -10.0), body + Vector2(5.0, -14.0),
		body + Vector2(5.0, -20.0)] as Array[Vector2], style.limb, style.body, style.body)
	style.draw_head(self, body + Vector2(1.0, -5.0), 1.0, true, 0.0, PI * 0.5)
	for i: int in 16:
		var luck := ChinaSheet.die(i * 5.1)
		var from := Vector2(-30.0 + 4.0 * i + shake, -21.0 + 5.0 * luck)
		_leaf(from, Vector2((luck - 0.5) * 9.0, 9.0 + 9.0 * luck), style.ink)
	if told <= 0.0:
		return
	# The blade comes out first, and the leaves are already on their way down.
	var hand := body + Vector2(3.0, -3.0)
	style.draw_sword(self, hand, Vector2(0.0, 1.0), BLADE_LEN * told, false)
	star(hand + Vector2(0.0, BLADE_LEN * told), 2.0 + 3.0 * sin(told * PI))
	for i: int in 9:
		var luck := ChinaSheet.die(i * 2.3 + 1.0)
		var down := maxf(0.0, lurker.hang_time - 0.03 * i) * (70.0 + 50.0 * luck)
		if down > 0.0:
			_leaf(Vector2(-16.0 + 4.0 * i + sin(down * 0.12 + i) * 5.0, -8.0 + down),
				Vector2(5.0 * cos(down * 0.1 + i), 2.4), style.ink)


func _leaf(from: Vector2, along: Vector2, tone: Color) -> void:
	var across := Vector2(-along.y, along.x).normalized() * 1.4
	draw_colored_polygon(PackedVector2Array([from, from + along * 0.4 + across, from + along,
		from + along * 0.4 - across]), tone)


## `down` 0 in the air, everything over the blade; 1 on his knees behind it.
func _draw_falling(down: float) -> void:
	var hand := Vector2(0.0, lerpf(-4.0, -9.0, down))
	var chest := Vector2(-3.0 * down, lerpf(-14.0, -11.0, down))
	var hip := Vector2(-6.0 * down, lerpf(-22.0, -5.5, down))
	style.draw_sword(self, hand, Vector2(0.12 * down, 1.0).normalized(), BLADE_LEN, down <= 0.0)
	for side: float in [-1.0, 1.0]:
		style.stroke(self, [hip, hip + Vector2(side * 3.0 - 1.0, lerpf(-5.0, 3.0, down)),
			hip + Vector2(side * lerpf(2.0, 5.0, down) - 2.0, lerpf(-11.0, 5.0, down))] as Array[Vector2],
			style.limb, style.body, style.body)
	style.stroke(self, [hip, chest] as Array[Vector2], style.trunk, style.body, style.body, _white())
	style.stroke(self, [chest, hand] as Array[Vector2], style.limb, style.body, style.body)
	style.draw_head(self, chest + Vector2(1.0, lerpf(1.5, -5.0, down)), 1.0, true, _white(),
		lerpf(PI * 0.5, 0.35, down))
	if down < 1.0:
		for x: float in [-6.0, 0.0, 5.0]:
			draw_line(Vector2(x, -30.0), Vector2(x * 0.8, -46.0 - absf(x)),
				Palette.with_alpha(style.ink, 0.3 * (1.0 - down)), 1.0)
