class_name PaintedFloor
extends Mechanism
## A floor that is not painted yet. When its seal is stepped on (SealStone) the brush lays it
## down cell by cell, from the end nearer to the seal, and what is wet already holds.
##
## The brush is a little slower than he runs, so he walks behind it up into a place that was
## bare paper: that is the whole of this part (docs/journey.md, "What China settled"). Until
## then a dry line shows where it will be, so nobody has to guess.
##
## `;! mark = painted channel=a`. For the proof its cells are nothing, and a one-way
## floor once the seal is down; the brush always finishes.

## Frames the brush takes to a cell, and to a tile of the way to its first one.
const PACE := 4

var _on := false
var _frames := 0
## The cells in the order they are painted, and how many are.
var _order: Array[Vector2i] = []
var _done := 0
var _late := 0
var _from_right := false


static func reach(mark: Dictionary, model: ReachModel) -> void:
	model.switch_cells(Mechanism.mark_cells(mark), Mechanism.mark_channel(mark),
		Tiles.Kind.EMPTY, Tiles.Kind.PLATFORM)


static func wired() -> bool:
	return true


func _setup() -> void:
	_order = cells.duplicate()
	var stone := _seal()
	_from_right = absi(cells[-1].x - stone.x) < absi(cells[0].x - stone.x)
	if _from_right:
		_order.reverse()
	_late = (absi(_order[0].x - stone.x) + absi(_order[0].y - stone.y)) * PACE
	_on = bus.is_on(channel)
	if _on:
		_done = _order.size()
	_hold()


func _seal() -> Vector2i:
	for mark: Dictionary in level.data.entities:
		if String(mark["kind"]) == "seal" and Mechanism.mark_channel(mark) == channel:
			return mark["cell"]
	return cells[0]


func _on_channel(on: bool) -> void:
	_on = _on or on


## Whether all of it is there.
func is_finished() -> bool:
	return _done == _order.size()


func meet(_contact: Contact) -> void:
	if not _on or is_finished():
		return
	_frames += 1
	var wet := clampi((_frames - _late) / PACE, 0, _order.size())
	if wet > _done:
		if _done == 0:
			cue.emit(&"cloth", {"pitch": 0.55, "volume_db": -9.0})
		_done = wet
		_hold()
	if _frames > _late:
		queue_redraw()


## What is painted holds, and nothing else does.
func _hold() -> void:
	set_kind(Tiles.Kind.PLATFORM if _done > 0 else Tiles.Kind.EMPTY)
	if _done == 0:
		return
	level.clear_overlay(self)
	for i: int in cells.size():
		var here := _order.find(cells[i]) < _done
		(_body.get_child(i) as CollisionShape2D).disabled = not here
		if here:
			level.set_overlay(cells[i], Tiles.Kind.PLATFORM, self)


func _draw() -> void:
	var wide := cells.size() * TILE
	var at := Vector2(cells[0]) * TILE - position
	var part := clampf(float(_frames - _late) / (PACE * _order.size()), 0.0, 1.0)
	if is_finished():
		part = 1.0
	if part < 1.0:
		for i: int in ceili(wide / 9.0):
			draw_line(at + Vector2(9.0 * i + 1.0, 2.0), at + Vector2(9.0 * i + 4.0, 2.2),
				Palette.with_alpha(Palette.light_warm, 0.8), 0.7)
	if part <= 0.0:
		return
	var many := maxi(2, ceili(wide * part / 5.0))
	var top := PackedVector2Array()
	var under := PackedVector2Array()
	for i: int in many + 1:
		var t := float(i) / many * part
		var x := wide * (1.0 - t if _from_right else t)
		var press := 5.6 + 2.2 * sin(t * PI) + 1.1 * sin(x * 0.21 + at.y) \
			+ 1.4 * ChinaSheet.die(floorf(x / 5.0) + at.y)
		if part >= 1.0 and i == many:
			press = 1.4
		top.append(at + Vector2(x, 0.0))
		under.append(at + Vector2(x, press))
	for i: int in many:
		draw_primitive(PackedVector2Array([top[i], top[i + 1], under[i + 1], under[i]]),
			PackedColorArray([Palette.ink, Palette.ink, Palette.ink, Palette.ink]),
			PackedVector2Array())
	if part < 1.0:
		# The brush itself: a wet drop where it is.
		draw_circle(top[many] + Vector2(0.0, 3.6), 4.6, Palette.ink)
