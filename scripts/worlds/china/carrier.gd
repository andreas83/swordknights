class_name Carrier
extends Mechanism
## Something that takes along whoever stands on it: a raft, a stem of bamboo that bends.
##
## It is a floor and never a wall: a plank on the solid layer whose cells read as a one-way
## floor to every question the character asks, so nothing hangs from its edge while it
## leaves. It moves its riders itself, by exactly what it moved (Contact.carried), instead
## of lending them its speed: a jump off it is the jump a jump is on stone, which is what
## the proof knows.
##
## A subclass moves `top_left` and calls travel(); this carries, and keeps the overlay.

## How much of a cell has to be over the plank for a foot to trust it.
const TRUST := 12.0
const THICK := 8.0

## The plank now, in world units: its upper left corner, and how long it is.
var top_left := Vector2.ZERO
var span := 2.0 * TILE

var _plank: StaticBody2D
var _covered := Vector3i(-1, -1, -1)


## Where the plank is, as a rectangle.
func plank() -> Rect2:
	return Rect2(top_left, Vector2(span, THICK))


## Whether it has somebody on it and is not yet where it takes him: what somebody who rides
## it can feel (tests/world_runner.gd).
func is_under_way() -> bool:
	return false


## Every cell it is ever over: what a player sees it go along.
func path() -> Rect2:
	var out := cell_rect(cells[0])
	for cell: Vector2i in cells:
		out = out.merge(cell_rect(cell))
	return out


## --- for a subclass ------------------------------------------------------------------

func build_plank() -> void:
	_plank = StaticBody2D.new()
	_plank.name = "Plank"
	_plank.collision_layer = Tiles.MASK_SOLID
	_plank.collision_mask = 0
	_plank.disable_mode = CollisionObject2D.DISABLE_MODE_KEEP_ACTIVE
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2(span, THICK)
	shape.shape = box
	shape.position = box.size * 0.5
	# Coming back up empty it meets nobody's head.
	shape.one_way_collision = true
	_plank.add_child(shape)
	add_child(_plank)
	_settle()


func carries(contact: Contact) -> bool:
	return Weight.prince_on(contact, top_left.y, top_left.x, top_left.x + span)


## Moves the plank to `to`, and everybody who stands on it with it. Somebody on his way up
## goes first, or he would be inside it.
func travel(to: Vector2, contact: Contact) -> void:
	var by := to - top_left
	if by == Vector2.ZERO:
		return
	var riders: Array[Foe] = []
	for foe: Foe in Weight.foes(self):
		if Weight.foe_on(foe, top_left.y, top_left.x, top_left.x + span):
			riders.append(foe)
	var aboard := carries(contact) and contact.carried.is_valid()
	if by.y > 0.0:
		top_left = to
		_settle()
	# Along and then down: a slant into the plank he stands on would stop at the touch.
	for part: Vector2 in [Vector2(by.x, 0.0), Vector2(0.0, by.y)]:
		if aboard:
			contact.carried.call(part)
		for foe: Foe in riders:
			foe.move_and_collide(part)
	if by.y <= 0.0:
		top_left = to
		_settle()


## Whether anybody can stand on it: a plank that is not there holds nobody up.
func hold(on: bool) -> void:
	_plank.collision_layer = Tiles.MASK_SOLID if on else 0
	_covered = Vector3i(-1, -1, -1)
	_settle()


func _settle() -> void:
	if _plank == null:
		return
	_plank.position = top_left - position
	queue_redraw()
	if level == null:
		return
	var row := roundi(top_left.y / TILE)
	var from := ceili((top_left.x - (TILE - TRUST)) / TILE)
	var to := floori((top_left.x + span + (TILE - TRUST)) / TILE)
	var now := Vector3i(row, from, to)
	if now == _covered:
		return
	_covered = now
	level.clear_overlay(self)
	if _plank.collision_layer == 0:
		return
	for x: int in range(from, to):
		level.set_overlay(Vector2i(x, row), Tiles.Kind.PLATFORM, self)
