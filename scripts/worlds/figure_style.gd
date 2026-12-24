class_name FigureStyle
extends RefCounted
## How a world draws a person: how thick, in how many tones, under which hat.
##
## The rig is not a world's to change. The prince is posed by PlayerArt and a
## guard by PatrolArt, everywhere, so a raise is the same raise at the same frame
## in every world; what a world owns is the brush. This is the brush, used by both
## (WorldCostume, WorldFoeArt), so that the two people in a fight are always out of
## the same book.

enum Hat { NONE, CONE, STRAW, BUBBLE, RABBIT }
## What a blade leaves in the air: a white shape with a line round it, a stroke of a
## brush that ran dry, or nothing but its outline.
enum Trail { INKED, BRUSHED, LINED }

const BRUSH_HAIRS := 7

var ink := Color.BLACK
## The line round every part, in world units; 0 for none.
var casing := 1.0
var skin := Color.WHITE
var skin_shade := Color.WHITE
var body := Color.WHITE
var body_shade := Color.WHITE
var hat_tone := Color.WHITE
var hat_shade := Color.WHITE
var steel := Color.WHITE
var steel_shade := Color.WHITE
var limb := 3.0
var trunk := 5.0
var head := 3.4
var hat := Hat.NONE
## Bare hands and arms, or sleeves.
var sleeves := false
## A robe to the ankles in place of a pair of trousers.
var robe := false
## A box on the back: what one breathes out of.
var pack := false
## Width of the sword at the hilt.
var blade := 2.6
var trail := Trail.INKED


## A limb or a trunk: the line, the shade, and the lit side over it.
func stroke(on: CanvasItem, points: Array[Vector2], width: float, lit: Color,
		shade: Color, white: float = 0.0) -> void:
	if casing > 0.0:
		_line(on, points, width + casing * 2.0, ink)
	if lit == shade:
		_line(on, points, width, lit.lerp(Color.WHITE, white))
		return
	_line(on, points, width, shade.lerp(Color.WHITE, white))
	# The light is the world's and from the left, whichever way he faces.
	var moved: Array[Vector2] = []
	for point: Vector2 in points:
		moved.append(point - Vector2(width * 0.17, width * 0.1))
	_line(on, moved, width * 0.66, lit.lerp(Color.WHITE, white))


static func _line(on: CanvasItem, points: Array[Vector2], width: float, tone: Color) -> void:
	for i: int in points.size() - 1:
		if points[i].distance_squared_to(points[i + 1]) > 0.0001:
			on.draw_line(points[i], points[i + 1], tone, width)
	for point: Vector2 in points:
		on.draw_circle(point, width * 0.5, tone)


func plane(on: CanvasItem, points: PackedVector2Array, tone: Color) -> void:
	if points.size() < 3 or Geometry2D.triangulate_polygon(points).is_empty():
		return
	on.draw_colored_polygon(points, tone)
	if casing > 0.0:
		var closed := points.duplicate()
		closed.append(points[0])
		on.draw_polyline(closed, ink, casing)
		for point: Vector2 in points:
			on.draw_circle(point, casing * 0.5, ink)


## The head at `at`, looking the way of `look` (-1 to 1). `turn` tips it.
func draw_head(on: CanvasItem, at: Vector2, look: float, open: bool, white: float = 0.0,
		turn: float = 0.0) -> void:
	on.draw_circle(at, head + casing, ink)
	on.draw_circle(at, head, skin.lerp(Color.WHITE, white))
	if skin != skin_shade:
		var chin := PackedVector2Array()
		for i: int in 9:
			var a := 0.12 + (PI - 0.24) * float(i) / 8.0
			chin.append(at + Vector2(cos(a), sin(a)).rotated(turn) * head)
		on.draw_colored_polygon(chin, skin_shade.lerp(Color.WHITE, white))
	if hat != Hat.BUBBLE:
		for side: float in [-1.0, 1.0]:
			var eye := at + Vector2(head * (0.36 * look + 0.24 * side), -head * 0.06).rotated(turn)
			if open:
				on.draw_circle(eye, head * 0.15, ink)
			else:
				on.draw_line(eye - Vector2(0.6, 0.0), eye + Vector2(0.6, 0.0), ink, 0.5)
	_draw_hat(on, at, look, turn)


func _draw_hat(on: CanvasItem, at: Vector2, look: float, turn: float) -> void:
	match hat:
		Hat.CONE:
			_hat(on, at, turn, [Vector2(-1.25, -0.42), Vector2(1.25, -0.42), Vector2(0.18, -2.5)],
				hat_tone)
			_hat(on, at, turn, [Vector2(0.35, -0.5), Vector2(1.12, -0.5), Vector2(0.2, -2.2)],
				hat_shade, false)
		Hat.STRAW:
			_hat(on, at, turn, [Vector2(-2.1, -0.2), Vector2(2.1, -0.2), Vector2(0.0, -1.5)],
				hat_tone)
		Hat.RABBIT:
			for side: float in [-1.0, 1.0]:
				_hat(on, at, turn, [Vector2(0.1 * side, -0.8), Vector2(0.75 * side, -0.7),
					Vector2(0.95 * side, -2.3), Vector2(0.35 * side, -2.4)], hat_tone)
		Hat.BUBBLE:
			# A visor, dark, with the light of something round in it.
			var middle := at + Vector2(head * 0.28 * look, 0.0)
			on.draw_circle(middle, head * 0.66, ink)
			on.draw_circle(middle + Vector2(-head * 0.24, -head * 0.26), head * 0.16, skin)


func _hat(on: CanvasItem, at: Vector2, turn: float, points: Array, tone: Color,
		lined := true) -> void:
	var out := PackedVector2Array()
	for point: Vector2 in points:
		out.append(at + (point * head).rotated(turn))
	if lined:
		plane(on, out, tone)
	else:
		on.draw_colored_polygon(out, tone)


## The same hand's way with a prince's sword (SwordArt). A world of one tone cuts its lines
## into the steel in the other one; a world without a line round things draws the hilt in ink.
func sword_brush() -> SwordBrush:
	var brush := SwordBrush.plain()
	brush.steel = steel
	brush.steel_shade = steel_shade
	brush.ink = ink
	brush.casing = casing * 0.7
	brush.girth = 1.1
	if steel != steel_shade:
		return brush
	brush.shine = steel
	if casing > 0.0:
		brush.cut = ink
		brush.metal = steel
		brush.metal_shade = steel
		brush.grip = ink
		brush.binding = steel
		return brush
	brush.cut = Palette.light_soft
	brush.metal = ink
	brush.metal_shade = ink
	brush.grip = ink
	brush.binding = Palette.light
	return brush


## A straight sword as `length` long as whoever fights with it says.
func draw_sword(on: CanvasItem, hilt: Vector2, dir: Vector2, length: float,
		hot: bool, glow: Color = Color.TRANSPARENT) -> void:
	var side := Vector2(-dir.y, dir.x)
	var tip := hilt + dir * length
	var shoulder := hilt + dir * (length - blade * 1.1)
	var half := blade * 0.5
	var outline := PackedVector2Array([
		hilt + side * half, shoulder + side * half, tip, shoulder - side * half,
		hilt - side * half,
	])
	var tone := steel if glow.a <= 0.0 else glow
	plane(on, outline, tone if not hot else tone.lerp(Color.WHITE, 0.6))
	if blade > 1.6:
		on.draw_line(hilt + dir * 1.2, shoulder, steel_shade, blade * 0.24)
	on.draw_line(hilt - side * (half + 1.3), hilt + side * (half + 1.3), ink, 1.0 + casing * 0.7)
	on.draw_line(hilt - dir * 2.0, hilt, ink, 1.4)


## A robe from the shoulders to near the feet, its hem dragged by `drag`.
func draw_robe(on: CanvasItem, shoulder: Vector2, hip: Vector2, hem_y: float, spread: float,
		drag: float, white: float = 0.0) -> void:
	var half := trunk * 0.5
	var hem := Vector2(hip.x + drag * 0.5, hem_y)
	plane(on, PackedVector2Array([
		shoulder + Vector2(-half * 0.8, -0.6), shoulder + Vector2(half * 0.8, -0.6),
		hip + Vector2(half * 0.9, 0.0),
		hem + Vector2(spread + maxf(drag, 0.0), 0.0),
		hem + Vector2(-spread + minf(drag, 0.0), 0.0),
		hip + Vector2(-half * 0.9, 0.0),
	]), body.lerp(Color.WHITE, white))


## What a stroke leaves (Costume.draw_swoosh()): the point's way through the air and the
## part of the blade behind it, oldest first.
func draw_swoosh(on: CanvasItem, outer: PackedVector2Array, inner: PackedVector2Array) -> void:
	var last := outer.size() - 1
	match trail:
		Trail.INKED:
			var edge := outer.duplicate()
			for i: int in range(last, -1, -1):
				edge.append(inner[i])
			on.draw_polyline(edge, ink, casing * 1.8)
			Costume.ribbon(on, outer, inner, Color.WHITE, 1.0)
			# Speed, as it is drawn on paper: a few lines inside the shape, along it.
			var line := PackedVector2Array()
			for i: int in range(int(last * 0.5), last + 1):
				line.append(outer[i].lerp(inner[i], 0.55))
			on.draw_polyline(line, ink, 0.5)
		Trail.BRUSHED:
			for hair: int in BRUSH_HAIRS:
				var across := float(hair) / BRUSH_HAIRS
				# The outer hairs carry the most ink and so get furthest.
				var from := int(last * across * 0.55)
				for i: int in range(from, last):
					# Dry, it skips.
					if (i * 7 + hair * 5) % 11 < hair - 2:
						continue
					on.draw_line(outer[i].lerp(inner[i], across),
						outer[i + 1].lerp(inner[i + 1], across),
						Color(ink, 0.8 - across * 0.5), 0.35 + 0.95 * float(i) / last)
		Trail.LINED:
			on.draw_polyline(outer, ink, 2.0)
			on.draw_polyline(outer, body, 0.9)
			for i: int in range(3, last, 3):
				var in_front := outer[i].lerp(inner[i], 0.8)
				on.draw_line(outer[i], in_front, ink, 1.4)
				on.draw_line(outer[i], in_front, body, 0.5)
