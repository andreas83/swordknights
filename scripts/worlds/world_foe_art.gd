class_name WorldFoeArt
extends PatrolArt
## A guard as a world draws him: PatrolArt's poses and rig, so every raise is the
## raise the player has learned, under that world's brush (FigureStyle).

## Set before he enters; a loose part is made by loose(), which hands it on.
var style := FigureStyle.new()
## Drawn over the figure last, by whoever has something to add: an exclamation
## mark, a hammer.
var extra := Callable()


func loose(part: Severed.Part, facing: float) -> FoeArt:
	var copy := super(part, facing) as WorldFoeArt
	copy.style = style
	return copy


func _white() -> float:
	return _flash * 0.85


func _draw() -> void:
	super()
	if extra.is_valid():
		extra.call(self)


func _draw_tail(_pose_now: Dictionary) -> void:
	if not style.pack or _guard == null:
		return
	var back := _chest + Vector2(-style.trunk * 0.85 * _f, 0.4)
	style.plane(self, PackedVector2Array([
		back + Vector2(-1.9, -3.6), back + Vector2(1.9, -3.6),
		back + Vector2(1.9, 3.6), back + Vector2(-1.9, 3.6),
	]), style.body)


func _draw_leg(knee: Vector2, foot: Vector2, lit: Color, _shade: Color) -> void:
	var tone := style.body if lit == armour else style.body_shade
	var points: Array[Vector2] = [_hip, knee, foot + Vector2(0.9 * _f, -style.limb * 0.45)]
	style.stroke(self, points, style.limb, tone, style.body_shade, _white())


func _draw_arm(hand: Vector2, lit: Color, _shade: Color) -> void:
	var bare := not style.sleeves
	var tone := style.skin if bare else style.body
	var dark := style.skin_shade if bare else style.body_shade
	var elbow := _shoulder.lerp(hand, 0.5) + Vector2(-0.4 * _f, 0.9)
	var points: Array[Vector2] = [_shoulder, elbow, hand]
	style.stroke(self, points, style.limb * 0.82, tone if lit == armour else dark, dark, _white())


func _draw_coat(_pose_now: Dictionary) -> void:
	if style.robe:
		style.draw_robe(self, _shoulder, _hip, minf(-2.6, _hip.y + 6.0), 3.4, -_sway.x * _f,
			_white())
		return
	var points: Array[Vector2] = [_hip, _belt, _chest, _shoulder + Vector2(0.0, 0.8)]
	style.stroke(self, points, style.trunk, style.body, style.body_shade, _white())


func _draw_skirt() -> void:
	var points: Array[Vector2] = [_hip, _belt]
	style.stroke(self, points, style.trunk, style.body, style.body_shade, _white())
	Severed.stump(self, _belt, 3.0)


func _draw_pauldrons() -> void:
	pass


## The eyes go wide in a raise: the tell every guard has, in every world.
func _draw_head(pose: Dictionary) -> void:
	var at := _head + Vector2(0.0, -(style.head - 3.0))
	style.draw_head(self, at, float(pose["look"]) * head_way * _f, true, _white(), _tilt * _f)
	var burn := float(pose["burn"])
	if burn > 0.0:
		var eye := at + Vector2(style.head * 0.4 * _f, -style.head * 0.1)
		draw_circle(eye, 0.6 + burn * 1.3, style.ink)
		draw_circle(eye, 0.2 + burn * 1.0, Palette.paper)


func _sabre(hand: Vector2, angle: float, hot: float, glint: float) -> void:
	var dir := Vector2(cos(angle) * _f, sin(angle))
	var hilt := hand + dir * 1.0
	style.draw_sword(self, hilt, dir, BLADE_LEN, hot > 0.0)
	if glint > 0.0:
		star(hilt + dir * BLADE_LEN * clampf(glint, 0.0, 1.0),
			2.0 + 3.0 * sin(clampf(glint, 0.0, 1.0) * PI))


func _paint_swoosh(outer: PackedVector2Array, inner: PackedVector2Array) -> void:
	style.draw_swoosh(self, outer, inner)


## The light that runs up a blade about to come down.
func star(at: Vector2, reach: float) -> void:
	var points := PackedVector2Array()
	for i: int in 8:
		var a := PI * 0.25 * float(i)
		points.append(at + Vector2(cos(a), sin(a)) * (reach if i % 2 == 0 else reach * 0.28))
	style.plane(self, points, Palette.paper)
