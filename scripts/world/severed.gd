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

## Kicked heads, for a plate to find, and how many frames one holds it down.
const KICKED := &"kicked_heads"
const PRESS_FRAMES := 120

## Sent off again since it came off (fly_again()): it leaves no more marks.
var dry := false
## On its way from a foot, and nobody hit yet (LooseHeads).
var live := false
## Frames of holding a plate down it has left.
var weight := 0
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
			speed.y = minf(speed.y + GRAVITY * Realm.share() * DT, MAX_FALL)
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


## Off again at `velocity` from where it is on frame `now`, turned as it is.
func fly_again(kind_at: Callable, now: int, velocity: Vector2) -> void:
	var i := mini(_age, points.size() - 1)
	var turned := turns[i]
	fly(kind_at, points[i], velocity, velocity.x / float(RADIUS[part]))
	for frame: int in turns.size():
		turns[frame] += turned
	born = now
	_age = 0
	dry = true
	queue_redraw()


## Lifts what is drawn `by` pixels off where the piece is: a head that talks.
func nod(by: float) -> void:
	if _art != null:
		_art.position.y = -by


func age() -> int:
	return _age


## Pixels a second, along the flight, on the frame shown.
func velocity() -> Vector2:
	if _age + 1 >= points.size():
		return Vector2.ZERO
	return (points[_age + 1] - points[_age]) / DT


func rect() -> Rect2:
	var radius: float = RADIUS[part]
	return Rect2(global_position - Vector2(radius, radius), Vector2(radius, radius) * 2.0)


## On the surface `[x0, x1)` at height `top`, not in the air over it.
func rests_on(top: float, x0: float, x1: float) -> bool:
	var at := global_position
	return absf(at.y + float(RADIUS[part]) - top) < 0.5 and at.x >= x0 and at.x < x1


## One more frame of holding a plate down. False once it has none left.
func press() -> bool:
	weight -= 1
	return weight >= 0


func lies_still() -> bool:
	return _age >= points.size() - 1


## What it has left on the stone by now: a smear at every touch, longer the
## later, and a small pool where it came to lie.
func marks() -> Array[Rect2]:
	var out: Array[Rect2] = []
	if dry:
		return out
	for i: int in touches.size():
		if touches[i] > _age or touches[i] >= points.size():
			break
		out.append(_mark(points[touches[i]], 5.0 - minf(2.0, float(i))))
	if lies_still() and not gone:
		out.append(_mark(points[points.size() - 1], 8.0 if part != Part.HALF else 14.0))
	return out


func _mark(at: Vector2, width: float) -> Rect2:
	return Rect2(roundf(at.x - width * 0.5), roundf(at.y + float(RADIUS[part])), width, 2.0)


## Two tones to a mark, as every mark of the ramp.
func _draw() -> void:
	for mark: Rect2 in marks():
		var at := (mark.position - position).round()
		draw_rect(Rect2(at, Vector2(mark.size.x, 1.0)), Palette.blood)
		draw_rect(Rect2(at + Vector2(1.0, 1.0), Vector2(mark.size.x - 2.0, 1.0)),
			Palette.blood_dried)


## The cut end, on `canvas`: of the piece, and of the body it came off.
static func stump(canvas: CanvasItem, at: Vector2, width: float = 2.6) -> void:
	canvas.draw_circle(at, width * 0.5, Palette.blood)
	canvas.draw_rect(Rect2(at - Vector2(0.5, 0.5), Vector2.ONE), Palette.blood_wet)
