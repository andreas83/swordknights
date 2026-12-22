class_name Severed
extends Node2D
## One piece of somebody: a head, an arm, a leg or everything above the belt,
## off the body, through the air and onto the floor, where it stays.
##
## ## Drawn by the figure it came off
##
## Nothing here knows what a head looks like. The figure's own art draws the
## loose part with the code that drew it attached (FoeArt.loose(), LooseLimb),
## so the wardrobe's head that rolls is the head that was worn, and a figure
## redrawn next year loses the new one. This node moves it, turns it, and
## draws what it leaves on the stone.
##
## ## The whole flight is worked out at the blow
##
## flight() flies the piece against the tiles once and keeps where it is on
## every frame until it lies still. What is drawn is a pure function of the
## frames since the death, as the duel's droplets are (scripts/duel/gore.gd):
## a correction that moves a death two frames picks the piece up at the right
## age, and one that takes the death back takes the piece with it.
##
## A head is round and rolls. The rest is not: it skids, and comes to lie flat.
##
## This file is the third that may draw in the blood ramp, for the cut end of
## a piece and of the body it left, and for the smear where it lands
## (tests/unit/test_blood_ramp.gd).

enum Part { NONE, HEAD, ARM, LEG, HALF }

const DT := 1.0 / 60.0
const GRAVITY := 560.0
const MAX_FALL := 420.0
## Longest a piece is followed. One still falling by then is out of the world.
const FRAMES := 420
## How much of a fall a bounce gives back, and the slowest fall that bounces.
const BOUNCE := 0.42
const BOUNCE_FROM := 70.0
const BOUNCE_KEEPS := 0.72
## What a frame on the floor leaves of the speed: a head rolls, the rest skids.
const ROLL_KEEPS := 0.965
const SKID_KEEPS := 0.86
const STILL := 5.0
## Centre to floor, lying: a head's radius, half a limb's thickness.
const RADIUS := {Part.HEAD: 3.4, Part.ARM: 1.4, Part.LEG: 1.4, Part.HALF: 2.6}

## Where the piece was on each frame of its flight, and how far turned.
var points := PackedVector2Array()
var turns := PackedFloat32Array()
## Frames it touched down on.
var touches := PackedInt32Array()
## It fell into water, or out of the world: nothing is left of it.
var gone := false
var part: Part = Part.NONE
## Whose death, for whoever has to take it back.
var death := Vector2i.ZERO
var born := 0

var _art: Node2D
var _age := 0


## `kind_at` answers the Tiles.Kind at a point. Fills in the flight.
func fly(kind_at: Callable, from: Vector2, velocity: Vector2, spin: float) -> void:
	points.clear()
	turns.clear()
	touches.clear()
	gone = false
	var radius: float = RADIUS[part]
	var at := from
	var speed := velocity
	var turn := 0.0
	var turning := spin
	for frame: int in FRAMES:
		points.append(at)
		turns.append(turn)
		if kind_at.call(at) == Tiles.Kind.WATER:
			gone = true
			return
		var resting := speed.y >= 0.0 and _floor_under(kind_at, at, at, radius) < INF
		if resting and speed.y < BOUNCE_FROM:
			speed.y = 0.0
			speed.x *= ROLL_KEEPS if part == Part.HEAD else SKID_KEEPS
			if part == Part.HEAD:
				turning = speed.x / radius
			else:
				turning = 0.0
				turn = lerp_angle(turn, _flat(turn), 0.3)
			if absf(speed.x) < STILL:
				if part == Part.HEAD or absf(angle_difference(turn, _flat(turn))) < 0.03:
					return
				speed.x = 0.0
		else:
			speed.y = minf(speed.y + GRAVITY * DT, MAX_FALL)
		var next := at + speed * DT
		var side := signf(speed.x) * radius
		if speed.x != 0.0 and kind_at.call(Vector2(next.x + side, at.y)) == Tiles.Kind.SOLID:
			next.x = at.x
			speed.x *= -0.5
			turning *= -0.6
		if speed.y < 0.0 and kind_at.call(next - Vector2(0.0, radius)) == Tiles.Kind.SOLID:
			next.y = at.y
			speed.y = 0.0
		if speed.y > 0.0:
			var top := _floor_under(kind_at, at, next, radius)
			if top < INF:
				next.y = top - radius
				touches.append(frame + 1)
				speed.y = -speed.y * BOUNCE if speed.y > BOUNCE_FROM else 0.0
				speed.x *= BOUNCE_KEEPS
				turning *= 0.7
		turn += turning * DT
		at = next
	gone = speed.y > 0.0


## The top of the floor a piece going `from` one point `to` another comes down
## on, or INF. A one-way platform counts only when it is crossed from above.
func _floor_under(kind_at: Callable, from: Vector2, to: Vector2, radius: float) -> float:
	var foot := to.y + radius + 0.01
	var top := floorf(foot / Level.TILE) * Level.TILE
	match kind_at.call(Vector2(to.x, foot)):
		Tiles.Kind.SOLID:
			return top
		Tiles.Kind.PLATFORM:
			if from.y + radius <= top + 0.01:
				return top
	return INF


## The nearest way for something long, drawn upright, to lie flat.
static func _flat(turn: float) -> float:
	return roundf((turn - PI * 0.5) / PI) * PI + PI * 0.5


## Takes `art`, which draws the piece about its own middle, as the look of it.
func wear(art: Node2D) -> void:
	_art = art
	add_child(art)


func _ready() -> void:
	# A piece has no pose to advance: it is drawn once and moved.
	if _art != null:
		_art.set_process(false)


## Puts the piece where it was `now - born` frames after the blow.
func show_at(now: int) -> void:
	if points.is_empty():
		return
	var was := _age
	_age = maxi(0, now - born)
	var i := mini(_age, points.size() - 1)
	position = points[i]
	if _art != null:
		_art.rotation = turns[i]
		_art.visible = now >= born and not (gone and _age >= points.size())
	if was != _age and was <= points.size():
		queue_redraw()


func lies_still() -> bool:
	return _age >= points.size() - 1


## What it leaves on the stone: a smear at every touch, longer the later, and
## a small pool where it came to lie. Two tones, as every mark of the ramp.
func _draw() -> void:
	for i: int in touches.size():
		if touches[i] > _age or touches[i] >= points.size():
			break
		var under := points[touches[i]] + Vector2(0.0, RADIUS[part]) - position
		_smear(under, 5.0 - minf(2.0, float(i)))
	if lies_still() and not gone:
		_smear(points[points.size() - 1] + Vector2(0.0, RADIUS[part]) - position,
			8.0 if part != Part.HALF else 14.0)


func _smear(under: Vector2, width: float) -> void:
	var left := roundf(under.x - width * 0.5)
	var top := roundf(under.y)
	draw_rect(Rect2(left, top, width, 1.0), Palette.blood)
	draw_rect(Rect2(left + 1.0, top + 1.0, width - 2.0, 1.0), Palette.blood_dried)


## The cut end, on `canvas`: of the piece, and of the body it came off.
static func stump(canvas: CanvasItem, at: Vector2, width: float = 2.6) -> void:
	canvas.draw_circle(at, width * 0.5, Palette.blood)
	canvas.draw_rect(Rect2(at - Vector2(0.5, 0.5), Vector2.ONE), Palette.blood_wet)
