class_name WorldCostume
extends Costume
## The prince as a world draws him: PlayerArt's rig under that world's brush
## (FigureStyle).

var style: FigureStyle
## Hearts lost, for a world that has no display: a red mark each, on him.
var wounds := 0
## The marks are cracks in this tone, where a world's blood would not show on him.
var crack := Color.TRANSPARENT


static func dress(art: PlayerArt, with: FigureStyle) -> WorldCostume:
	var costume := WorldCostume.new()
	costume.style = with
	art.costume = costume
	return costume


func draw_leg(art: PlayerArt, knee: Vector2, foot: Vector2, back: bool) -> void:
	drawn = drawn.expand(foot).expand(knee)
	var lit := style.body_shade if back else style.body
	var points: Array[Vector2] = [art._hip, knee, foot + Vector2(0.9 * art._f, -style.limb * 0.45)]
	style.stroke(art, points, style.limb, lit, style.body_shade, _white(art))


func draw_arm(art: PlayerArt, hand: Vector2, back: bool) -> void:
	drawn = drawn.expand(hand)
	var bare := not style.sleeves
	var lit := style.skin if bare else style.body
	var shade := style.skin_shade if bare else style.body_shade
	var points: Array[Vector2] = [art._shoulder, art._elbow(hand), hand]
	style.stroke(art, points, style.limb * 0.82, shade if back else lit, shade, _white(art))


func draw_body(art: PlayerArt, pose: Dictionary) -> void:
	if style.pack:
		var back := art._chest + Vector2(-style.trunk * 0.85 * art._f, 0.4)
		style.plane(art, PackedVector2Array([
			back + Vector2(-1.9, -3.6), back + Vector2(1.9, -3.6),
			back + Vector2(1.9, 3.6), back + Vector2(-1.9, 3.6),
		]), style.body)
	if style.robe:
		var drag := -clampf(art._player.velocity.x * 0.03, -3.4, 3.4) if art._player != null else 0.0
		style.draw_robe(art, art._shoulder, art._hip, minf(art._foot_y - 2.2, art._hip.y + 7.2),
			3.6 + absf(float(pose["stride"])) * 0.4, drag, _white(art))
	else:
		var points: Array[Vector2] = [art._hip, art._waist, art._chest,
			art._shoulder + Vector2(0.0, 0.8)]
		style.stroke(art, points, style.trunk, style.body, style.body_shade, _white(art))
	drawn = drawn.expand(art._hip).expand(art._shoulder)
	for i: int in wounds:
		if crack.a > 0.0:
			_draw_crack(art, art._chest + Vector2(0.6 - 1.2 * i, 0.4 + 2.8 * i))
			continue
		Severed.stump(art, art._chest + Vector2(0.4 - 1.4 * i, 1.0 + 2.6 * i))


func _draw_crack(art: PlayerArt, at: Vector2) -> void:
	art.draw_circle(at, 1.1, crack)
	for i: int in 5:
		var out := Vector2.from_angle(TAU * float(i) / 5.0 + 0.4)
		art.draw_line(at, at + out * (2.6 if i % 2 == 0 else 1.9), crack, 0.7)


func draw_head(art: PlayerArt, pose: Dictionary) -> void:
	var at := art._head + Vector2(0.0, 0.5 - (style.head - 2.6))
	drawn = drawn.expand(at - Vector2.ONE * style.head).expand(at + Vector2.ONE * style.head)
	style.draw_head(art, at, float(pose["face"]) * art._f, float(pose["glint"]) > 0.0, _white(art))


func draw_blade(art: PlayerArt, hilt: Vector2, dir: Vector2, length: float, hot: bool,
		furious: bool) -> bool:
	style.draw_sword(art, hilt, dir, length, hot, Palette.light if furious else Color.TRANSPARENT)
	return true


func draw_swoosh(art: PlayerArt, outer: PackedVector2Array, inner: PackedVector2Array) -> void:
	style.draw_swoosh(art, outer, inner)


static func _white(art: PlayerArt) -> float:
	return art._flash * 0.85
