class_name SpeechBalloon
extends Mechanism
## Something somebody says out of a window. It hangs in front of them, and it is lighter
## than air: whoever steps on it is carried up while it lasts.
##
##     ;! mark b balloon says=LOUDER!
##
## The mark covers the way it goes: its bottom row is where it is said, its top row as far
## as it gets, and its width the balloon's. It waits at the bottom until somebody has stood
## on it for DEPART frames, rises, hangs for HANG, shudders for the length of a warning and
## bursts; and then they say it again. A sword bursts one at once, which is worth knowing
## while a guard is on it. So does a ceiling.
##
## It carries him as a lift's slab does (scripts/mechanisms/lift.gd), and like the slab it
## is floor in the level's overlay only while it rests. Unlike the slab it is one-way, a
## floor from above and air from below, so it closes on nobody.
##
## To the proof it is a ladder with a floor at its foot. It comes back by itself, always at
## the bottom, so nothing about it can be used up.

## `foe` was on it when it burst, high enough to matter.
signal took(foe: Foe, way: KillWays.Way)

enum Stand { SAID, RISING, HANGING, SHUDDERING, BURST }

const RATE := 60.0
const SPEED := 52.0
const DEPART := 16
const HANG := 100
const SHUDDER_TIME := Patrol.WINDUP_TIME
const SILENCE := 40
## How far a guard has to fall for it to be the end of him.
const DEADLY := 2.5 * 16.0
const TALL := 13.0

var stand: Stand = Stand.SAID
## The top edge, in world units.
var top := 0.0
var clock := 0

var _home := 0.0
var _far := 0.0
var _left := 0.0
var _wide := 0.0
var _slab: AnimatableBody2D
var _shape: CollisionShape2D
var _shards: Array[Vector2] = []


func _setup() -> void:
	var box := cell_rect(cells[0])
	for cell: Vector2i in cells:
		box = box.merge(cell_rect(cell))
	_left = box.position.x
	_wide = box.size.x
	_far = box.position.y
	_home = box.end.y - TILE
	top = _home
	_slab = AnimatableBody2D.new()
	_slab.name = "Balloon"
	_slab.sync_to_physics = false
	_slab.collision_layer = Tiles.MASK_ONE_WAY
	_slab.collision_mask = 0
	_slab.disable_mode = CollisionObject2D.DISABLE_MODE_KEEP_ACTIVE
	_shape = CollisionShape2D.new()
	var slab := RectangleShape2D.new()
	slab.size = Vector2(_wide, 8.0)
	_shape.shape = slab
	_shape.one_way_collision = true
	_slab.add_child(_shape)
	add_child(_slab)
	_move_to(_home)
	_rest(true)


static func reach(mark: Dictionary, model: ReachModel) -> void:
	var at := Mechanism.mark_cells(mark)
	var low := at[0].y
	var high := at[0].y
	for cell: Vector2i in at:
		low = maxi(low, cell.y)
		high = mini(high, cell.y)
	var ladder: Array[Vector2i] = []
	var foot: Array[Vector2i] = []
	for cell: Vector2i in at:
		if cell.y == low:
			foot.append(cell)
		if cell.y == high:
			ladder.append(cell + Vector2i.UP)
		if cell.y < low:
			ladder.append(cell)
	model.fixed_cells(ladder, Tiles.Kind.LADDER)
	model.fixed_cells(foot, Tiles.Kind.PLATFORM)


func rect() -> Rect2:
	return Rect2(_left, top, _wide, TALL)


## Where it waits, in world units.
func home() -> float:
	return _home


func meet(contact: Contact) -> void:
	clock += 1
	if stand == Stand.BURST:
		if clock >= SILENCE:
			_enter(Stand.SAID)
			_move_to(_home)
			_rest(true)
			cue.emit(&"mutter", {"pitch": 1.5, "volume_db": -8.0})
		return
	if contact.has_blade() and contact.blade.intersects(rect()):
		burst()
		return
	match stand:
		Stand.SAID:
			if not Weight.anyone_on(self, contact, top, _left, _left + _wide):
				clock = 0
			elif clock >= DEPART:
				_enter(Stand.RISING)
				_rest(false)
				cue.emit(&"cloth", {"pitch": 1.5})
		Stand.RISING:
			_rise(contact)
		Stand.HANGING:
			if clock >= HANG:
				_enter(Stand.SHUDDERING)
				cue.emit(&"cloth", {"pitch": 2.0})
		Stand.SHUDDERING:
			if clock >= roundi(warn(SHUDDER_TIME) * RATE):
				burst()


func _rise(contact: Contact) -> void:
	var next := move_toward(top, _far, SPEED / RATE)
	for body: Rect2 in Weight.bodies(self, contact):
		if absf(body.end.y - top) <= Weight.TOLERANCE and body.position.x < _left + _wide \
				and body.end.x > _left and level.rect_hits_solid(
					Rect2(body.position + Vector2(0.0, next - top), body.size)):
			burst()
			return
	_move_to(next)
	if is_equal_approx(top, _far):
		_enter(Stand.HANGING)
		_rest(true)


## Gone, and everybody on it with nothing under them.
func burst() -> void:
	var fall := _home - top
	for foe: Foe in Weight.foes(self):
		if foe.level == level and Weight.foe_on(foe, top, _left, _left + _wide) \
				and _drop_under() >= DEADLY:
			took.emit(foe, KillWays.Way.FALL)
	_rest(false)
	_enter(Stand.BURST)
	_shape.set_deferred(&"disabled", true)
	_shards.clear()
	for i: int in 12:
		_shards.append(Vector2.from_angle(TAU * i / 12.0) * Vector2(_wide * 0.5, 8.0))
	impact.emit(rect().get_center(), 0, 0.8 if fall > 0.0 else 0.4, 0.2)
	cue.emit(&"bonk", {"pitch": 1.9, "volume_db": -5.0})


## How far down it is to a floor from here.
func _drop_under() -> float:
	var at := Vector2(_left + _wide * 0.5, top + TILE)
	var down := 0.0
	while down < 12.0 * TILE:
		var kind := level.kind_at_world(at + Vector2(0.0, down))
		if kind == Tiles.Kind.SOLID or kind == Tiles.Kind.PLATFORM:
			return down + TILE
		if kind == Tiles.Kind.SPIKES:
			return INF
		down += TILE
	return INF


func _enter(next: Stand) -> void:
	stand = next
	clock = 0


## In the overlay at rest and out of it on the way.
func _rest(on: bool) -> void:
	level.clear_overlay(self)
	_shape.set_deferred(&"disabled", false)
	if not on:
		return
	for x: int in roundi(_wide / TILE):
		level.set_overlay(level.cell_of(Vector2(_left + (x + 0.5) * TILE, top + 2.0)),
			Tiles.Kind.PLATFORM, self)


func _move_to(y: float) -> void:
	top = y
	_slab.position = Vector2(_left + _wide * 0.5, top + 4.0) - position


## --- drawing ------------------------------------------------------------------

func _process(_delta: float) -> void:
	queue_redraw()


## A flat-topped oval: what stands on it stands on a line. The tail hangs to whoever
## said it, and stretches as it goes.
func _draw() -> void:
	_draw_neighbour(Vector2(_left + _wide * 0.5 - 8.0, _home + TILE) - position)
	var middle := Vector2(_left + _wide * 0.5, top + TALL * 0.5) - position
	if stand == Stand.BURST:
		_draw_burst(middle)
		return
	if stand == Stand.SHUDDERING:
		middle += Vector2(sin(clock * 2.3) * 1.3, 0.0)
	var grown := clampf(float(clock) / 8.0, 0.4, 1.0) if stand == Stand.SAID and clock < 8 \
		and _shards.size() > 0 else 1.0
	var half := Vector2(_wide * 0.5 + 1.0, TALL * 0.5) * grown
	var oval := PackedVector2Array()
	for i: int in 32:
		var a := TAU * i / 32.0
		var p := Vector2(cos(a), sin(a))
		# Squarer than an oval: the power is under one.
		oval.append(middle + Vector2(signf(p.x) * pow(absf(p.x), 0.55) * half.x,
			signf(p.y) * pow(absf(p.y), 0.7) * half.y))
	var foot := Vector2(_left + _wide * 0.5 - 5.0, _home + TALL + 7.0) - position
	var tail := PackedVector2Array([middle + Vector2(-7.0, half.y - 2.0), foot,
		middle + Vector2(1.0, half.y - 2.0)])
	var closed := oval.duplicate()
	closed.append(oval[0])
	draw_polyline(closed, Palette.ink, 4.0)
	draw_polyline(tail, Palette.ink, 4.0)
	draw_colored_polygon(oval, Palette.paper)
	draw_colored_polygon(tail, Palette.paper)
	var said := String(params.get("says", "HEY")).replace("_", " ")
	var size := 7
	if Lettering.width(said, Lettering.Cut.SPEECH, size) > _wide - 5.0:
		size = 6
	Lettering.write(self, said, middle + Vector2(
		-Lettering.width(said, Lettering.Cut.SPEECH, size) * 0.5, 2.8),
		Lettering.Cut.SPEECH, size, Palette.ink if stand != Stand.SHUDDERING else Palette.cloth)


## Whoever says it, looking out at the foot of the wall: a head, and a mouth that is open
## while there is something to say.
func _draw_neighbour(foot: Vector2) -> void:
	var up := -3.0 if stand != Stand.BURST or clock > SILENCE - 14 else 0.0
	draw_circle(foot + Vector2(0.0, up), 6.2, Palette.ink)
	draw_circle(foot + Vector2(0.0, up), 5.0, Palette.light_soft.lerp(Palette.mid, 0.36))
	for side: float in [-1.0, 1.0]:
		draw_circle(foot + Vector2(1.6 * side, up - 2.2), 0.8, Palette.ink)
	if stand == Stand.SAID and clock < 20 or stand == Stand.BURST:
		draw_circle(foot + Vector2(0.4, up + 0.6), 1.3, Palette.ink)
	draw_rect(Rect2(foot + Vector2(-7.0, 0.0), Vector2(14.0, 6.0)), Palette.ink)


func _draw_burst(middle: Vector2) -> void:
	var t := clock / 14.0
	if t > 1.0:
		return
	for shard: Vector2 in _shards:
		var from := middle + shard * (0.7 + t)
		draw_line(from, from + shard.normalized() * 6.0 * (1.0 - t), Palette.ink, 3.6)
		draw_line(from, from + shard.normalized() * 6.0 * (1.0 - t), Palette.paper, 1.8)
