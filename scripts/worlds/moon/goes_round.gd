class_name GoesRound
extends Mechanism
## A stone at the height of a man's chest that a blow sends round the Moon.
##
## Up here nothing slows a thing down and the ground curves away as fast as it falls, so what
## is struck hard enough leaves the picture on one side and comes back into it on the other,
## at the height it left. It breaks what is brittle on the side it comes from (Brittle), it
## goes through whoever stands in its way, and he is somebody too: he ducks, or jumps, or
## strikes it again, and then it goes round the other way.
##
## Before it comes it is told, for a second, at the edge it will come in by. When it has met
## stone, or been round, it is back on its stand after a while.
##
## `;! mark = orbit channel=a`, one cell, over the floor its stand is on, and the brittle wall
## on the same wire. With `runs=right` or `left` nobody has to strike it: it is on its way
## since before he came. The proof strikes it from beside its stand; a running one from
## wherever it stands in his way, which is its whole floor.

enum Goes { STANDS, OUT, AWAY, COMES, SPENT }

const SPEED := 250.0
const AWAY_TIME := 1.0
const SPENT_TIME := 1.8
const HIGH := 18.0
const SIZE := Vector2(9.0, 8.0)
const HEARTS := 1

var goes := Goes.STANDS
var way := 1
var at := Vector2.ZERO
var clock := 0.0

var _stand := Vector2.ZERO
var _met: Array[int] = []
## A swing sends it once.
var _swing := false


static func reach(mark: Dictionary, model: ReachModel) -> void:
	var cell: Vector2i = mark["cell"]
	var wire := Mechanism.mark_channel(mark)
	var from: Array[Vector2i] = [cell, cell + Vector2i.LEFT, cell + Vector2i.RIGHT]
	if (mark.get("params", {}) as Dictionary).has("runs"):
		for side: int in [-1, 1]:
			var next := cell + Vector2i(side, 0)
			while next.x > 0 and next.x < model.level.cols - 1 \
					and not model.level.is_solid(next.x, next.y):
				from.append(next)
				next.x += side
	model.latch_on_stand(from, wire)


func _setup() -> void:
	_stand = Vector2((cells[0].x + 0.5) * TILE, (cells[0].y + 1.0) * TILE - HIGH)
	at = _stand
	if params.has("runs"):
		way = -1 if String(params["runs"]) == "left" else 1
		_leave_by(way)


func rect() -> Rect2:
	return Rect2(at - SIZE * 0.5, SIZE)


func stand() -> Vector2:
	return _stand


func is_flying() -> bool:
	return goes == Goes.OUT or goes == Goes.COMES


## The x it comes in at, a little way out of the level.
func edge_it_comes_by() -> float:
	return -24.0 if way > 0 else level.world_size().x + 24.0


func _leave_by(side: int) -> void:
	way = side
	at.x = edge_it_comes_by()
	goes = Goes.AWAY
	clock = 0.0


func meet(contact: Contact) -> void:
	clock += 1.0 / 60.0
	var struck := contact.alive and contact.has_blade() \
		and contact.blade.intersects(rect().grow(3.0))
	if struck and not _swing and goes != Goes.AWAY and goes != Goes.SPENT:
		_send(contact.facing)
	_swing = contact.has_blade()
	match goes:
		Goes.AWAY:
			if clock >= warn(AWAY_TIME):
				goes = Goes.COMES
				_met.clear()
		Goes.SPENT:
			if clock >= SPENT_TIME:
				at = _stand
				goes = Goes.STANDS
				if params.has("runs"):
					_leave_by(-1 if String(params["runs"]) == "left" else 1)
		Goes.OUT, Goes.COMES:
			_fly(contact)


func _send(side: int) -> void:
	way = side
	goes = Goes.OUT
	_met.clear()
	# It has just left his blade.
	_met.append(0)
	cue.emit(&"sword_hit", {"pitch": 0.7})
	impact.emit(at, 3, 0.15, 0.5)


func _fly(contact: Contact) -> void:
	var before := at.x
	at.x += way * SPEED / 60.0
	if goes == Goes.COMES and not params.has("runs") and (before - _stand.x) * way < 0.0 \
			and (at.x - _stand.x) * way >= 0.0:
		at = _stand
		goes = Goes.STANDS
		cue.emit(&"land_soft", {"pitch": 1.3})
		return
	_hit_people(contact)
	var nose := at + Vector2(way * SIZE.x * 0.5, 0.0)
	var wide := level.world_size().x
	if (nose.x < -20.0 and way < 0) or (nose.x > wide + 20.0 and way > 0):
		_leave_by(way)
	elif nose.x > 0.0 and nose.x < wide and level.is_solid_at(nose):
		_meet_stone(nose)


func _meet_stone(nose: Vector2) -> void:
	for node: Node in get_parent().get_children():
		var wall := node as Brittle
		if wall != null and wall.level == level and wall.gives_to(nose, way):
			bus.latch(wall.channel)
			wall.give()
			impact.emit(nose, 4, 0.5, 0.8)
			cue.emit(&"masonry", {"pitch": 0.6, "volume_db": -2.0})
	goes = Goes.SPENT
	clock = 0.0
	cue.emit(&"masonry", {"pitch": 1.4, "volume_db": -10.0})


func _hit_people(contact: Contact) -> void:
	if contact.alive and not _met.has(0) and rect().intersects(contact.body):
		_met.append(0)
		contact.harm(HEARTS, at.x - way * 10.0)
	for foe: Foe in Weight.foes(self):
		var id := foe.get_instance_id()
		if foe.level == level and not _met.has(id) and rect().intersects(foe.bounds()):
			_met.append(id)
			for _heart: int in 2:
				if foe.is_alive():
					foe.strike(Foe.Blow.SHOT, at.x - way * 10.0)
