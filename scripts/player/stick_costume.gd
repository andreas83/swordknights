class_name StickCostume
extends Costume
## The stick: a round head on a line of a body, the pose and nothing else.
##
## It is the rig with nothing on it. Every joint it strokes is one PlayerArt
## already placed -- hip, knee, foot, shoulder, elbow, hand -- so it shows a
## pose's argument itself, and a pose that reads badly reads badly here first.
## That makes it as much a tool for judging poses as a look.
##
## ## What it keeps of the art direction
##
## A line one pixel wide vanishes against terrain that is itself lit gold and
## crimson, so every stroke is a core of colour inside an ink casing: the near
## limbs in the lit cloth, the far limbs in the shade cloth, ink around
## everything -- tones in a fixed relationship, as everywhere in the game. In
## a duel the cloth is the seat's team colour; the head is the skin its player
## chose, or the team's too if they chose none (`team_head`).
##
## The head is large on purpose -- a fifth of the height -- because at 22 px a
## stick figure is a head and a gesture. It is split lit and shade down the
## world's vertical, and one ink eye on the facing side tells front from back.
##
## ## Nothing trails
##
## There is no scarf or streamer. A trailing line from the neck read as hair,
## and the figure is the head and the body, nothing hung off them.

## The head's colours, lit and shade. A look sets them (CharacterLook.dress);
## until one does, the head is the body's colour, as it always was.
var head_lit: Color = Palette.cloth
var head_shade: Color = Palette.cloth_dark
## Whether that colour is a side's and not a skin. Crimson is the adventure's
## side; in a duel the side is the seat, so a seat repaints a head like this
## one in its own colour and leaves a skin alone (FighterArt.wear_seat). Kept
## here, beside the colours it is about, because a look replaces the costume
## whole and the seat is put on after it, sometimes twice.
var team_head := true
## What is on the head, by its id (CharacterLook.HATS).
var hat := "none"

const CORE := 1.3 ## Width of a stroke's colour.
const CASING := 0.65 ## Ink on each side of it.
const HEAD_R := 2.3
## The head sits on the neck rather than on the shoulder line.
const HEAD_DROP := 0.5
const NECK := 0.6


func draw_leg(art: PlayerArt, knee: Vector2, foot: Vector2, back: bool) -> void:
	var colour := art.cloth_dark if back else art.cloth
	var toe := foot + Vector2(1.4 * art._f, 0.0)
	_stroke(art, [art._hip, knee, foot, toe], colour)


func draw_arm(art: PlayerArt, hand: Vector2, back: bool) -> void:
	var colour := art.cloth_dark if back else art.cloth
	_stroke(art, [art._shoulder, art._elbow(hand), hand], colour)


## The spine through the rig's own torso points, so a lean or a tilt bends it
## where a body bends, then the neck.
func draw_body(art: PlayerArt, _pose: Dictionary) -> void:
	var neck := art._shoulder.lerp(_head_centre(art), NECK)
	_stroke(art, [art._hip, art._waist, art._chest, art._shoulder, neck], art.cloth)


func draw_head(art: PlayerArt, pose: Dictionary) -> void:
	var c := _head_centre(art)
	_disc(art, c, HEAD_R + CASING, art.ink)
	_disc(art, c, HEAD_R, head_lit)
	# The shade half, split down the world's vertical like every other plane:
	# the light is the world's, not the figure's.
	var shade := PackedVector2Array()
	for i: int in 9:
		var a := -PI * 0.5 + PI * float(i) / 8.0
		shade.append(c + Vector2(cos(a), sin(a)) * HEAD_R)
	_poly(art, shade, head_shade)
	var look: float = float(pose["face"])
	var fdir: float = art._f * signf(look) * maxf(absf(look), 0.3)
	var eye := c + Vector2(HEAD_R * 0.5 * fdir, -HEAD_R * 0.12)
	if float(pose["glint"]) > 0.0:
		_disc(art, eye, 0.6, art.ink)
	else:
		_poly(art, PackedVector2Array([
			eye + Vector2(-0.8, -0.2), eye + Vector2(0.8, -0.2),
			eye + Vector2(0.8, 0.3), eye + Vector2(-0.8, 0.3),
		]), art.ink)
	if hat == "guard":
		_draw_helm(art, c)
	elif hat == "goose":
		_draw_goose(art, c)


## A palace guard's helm, back to front, as its last owner wears it: the cloth
## that should hang behind hangs over the brow.
func _draw_helm(art: PlayerArt, c: Vector2) -> void:
	var f := art._f
	_poly(art, PackedVector2Array([
		c + Vector2(1.6 * f, -1.6), c + Vector2(3.3 * f, -1.4),
		c + Vector2(4.4 * f, 2.2), c + Vector2(3.0 * f, 2.6),
	]), PatrolArt.cloth)
	var dome := PackedVector2Array()
	for i: int in 9:
		var a := PI + PI * float(i) / 8.0
		dome.append(c + Vector2(cos(a) * 3.2, -1.0 + sin(a) * 3.0))
	_poly(art, dome, PatrolArt.armour)
	_poly(art, PackedVector2Array([
		c + Vector2(-3.5, -1.7), c + Vector2(3.5, -1.7),
		c + Vector2(3.5, -0.8), c + Vector2(-3.5, -0.8),
	]), PatrolArt.trim)
	_poly(art, PackedVector2Array([
		c + Vector2(-0.9, -3.7), c + Vector2(0.0, -7.0), c + Vector2(0.9, -3.7),
	]), PatrolArt.trim)


## The goose, sitting. It looks where he looks.
func _draw_goose(art: PlayerArt, c: Vector2) -> void:
	var f := art._f
	_poly(art, PackedVector2Array([
		c + Vector2(-5.4 * f, -5.2), c + Vector2(-1.0 * f, -5.4), c + Vector2(3.4 * f, -5.0),
		c + Vector2(4.0 * f, -3.0), c + Vector2(2.4 * f, -1.4), c + Vector2(-2.8 * f, -1.4),
	]), GooseArt.white)
	_poly(art, PackedVector2Array([
		c + Vector2(-3.4 * f, -2.4), c + Vector2(3.6 * f, -2.4),
		c + Vector2(2.4 * f, -1.2), c + Vector2(-2.8 * f, -1.2),
	]), GooseArt.shade)
	_polyline(art, [c + Vector2(2.6 * f, -4.0), c + Vector2(3.4 * f, -8.2)], GooseArt.white, 1.7)
	_disc(art, c + Vector2(3.6 * f, -8.6), 1.3, GooseArt.white)
	_poly(art, PackedVector2Array([
		c + Vector2(4.4 * f, -9.2), c + Vector2(7.0 * f, -8.2), c + Vector2(4.4 * f, -7.7),
	]), GooseArt.bill)
	_disc(art, c + Vector2(3.9 * f, -8.8), 0.4, art.ink)


## --- the pieces -------------------------------------------------------------

func _head_centre(art: PlayerArt) -> Vector2:
	return art._head + Vector2(0.0, HEAD_DROP)


## A polyline in ink, then the same polyline in colour over it, with round
## joints, so the casing closes around every bend and the far end.
func _stroke(art: PlayerArt, points: Array, colour: Color) -> void:
	_polyline(art, points, art.ink, CORE + CASING * 2.0)
	_polyline(art, points, colour, CORE)


func _polyline(art: PlayerArt, points: Array, colour: Color, width: float) -> void:
	for i: int in points.size() - 1:
		var a: Vector2 = points[i]
		var b: Vector2 = points[i + 1]
		if a.distance_squared_to(b) > 0.0001:
			art.draw_line(a, b, art._c(colour), width)
	for p: Vector2 in points:
		_disc(art, p, width * 0.5, colour)


func _disc(art: PlayerArt, at: Vector2, radius: float, colour: Color) -> void:
	drawn = drawn.expand(at - Vector2(radius, radius)).expand(at + Vector2(radius, radius))
	art.draw_circle(at, radius, art._c(colour))


func _poly(art: PlayerArt, points: PackedVector2Array, colour: Color) -> void:
	for p: Vector2 in points:
		drawn = drawn.expand(p)
	art.draw_colored_polygon(points, art._c(colour))
