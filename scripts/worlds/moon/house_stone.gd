class_name HouseStone
extends Carrier
## A stone as large as a house. It weighs what a sack of flour weighs at home, so one blow
## sends it over, in a slow arc, to the one place it can come to rest.
##
## Where that is stands there in dots from the start, for an edge is what is not there yet. It
## is a step under a cliff, a pier in a gap, or the end of whoever is under it when it comes
## down. It does not hurry: from the blow to the ground is two and a half seconds, and all of
## them can be seen. The prince it puts aside, for a heart.
##
## Sent with `ride=1`, it takes along whoever stands on it, and when he has left it, or never
## came, it swings back, because there is nothing at the far end to hold it. From on top a
## plunge is the blow.
##
## `;! mark = house to=40,7 channel=a` on every cell of it, `to` its upper left cell over
## there, with `;! channel a latch`: where a stone has gone is a deed, and a death keeps it.
## The proof sends it from any stand beside it; the one that is ridden is a way across.

enum Lies { HERE, FLIES, THERE, BACK }

const FLIGHT := 2.5
## As high as this over the line between the two places.
const OVER := 44.0
const WAITS := 2.0
const HEARTS := 1

var lies := Lies.HERE
var size := Vector2(48.0, 48.0)

var _home := Vector2.ZERO
var _goal := Vector2.ZERO
var _t := 0.0
var _left := 0.0
var _hit_him := false


static func goal_of(mark_params: Dictionary) -> Vector2i:
	var words := String(mark_params.get("to", "0,0")).split(",")
	return Vector2i(int(words[0]), int(words[1])) if words.size() == 2 else Vector2i.ZERO


static func _box(over: Array[Vector2i]) -> Rect2i:
	var out := Rect2i(over[0], Vector2i.ONE)
	for cell: Vector2i in over:
		out = out.merge(Rect2i(cell, Vector2i.ONE))
	return out


static func reach(mark: Dictionary, model: ReachModel) -> void:
	var here := Mechanism.mark_cells(mark)
	var box := _box(here)
	var given: Dictionary = mark.get("params", {})
	var goal := goal_of(given)
	if given.has("ride"):
		var way: Array[Vector2i] = []
		for x: int in range(mini(box.position.x, goal.x), maxi(box.end.x, goal.x + box.size.x)):
			way.append(Vector2i(x, box.position.y))
		model.fixed_cells(way, Tiles.Kind.PLATFORM)
		return
	var there: Array[Vector2i] = []
	for cell: Vector2i in here:
		there.append(cell - box.position + goal)
	var wire := Mechanism.mark_channel(mark)
	model.switch_cells(here, wire, Tiles.Kind.SOLID, Tiles.Kind.EMPTY)
	model.switch_cells(there, wire, Tiles.Kind.EMPTY, Tiles.Kind.SOLID)
	var beside: Array[Vector2i] = []
	for y: int in range(box.position.y, box.end.y):
		beside.append_array([Vector2i(box.position.x - 1, y), Vector2i(box.end.x, y)])
	model.latch_on_stand(beside, wire)


func _setup() -> void:
	var box := _box(cells)
	size = Vector2(box.size) * TILE
	span = size.x
	_home = Vector2(box.position) * TILE
	_goal = Vector2(goal_of(params)) * TILE
	top_left = _home
	build_plank()
	if channel != &"" and bus != null and bus.is_on(channel):
		top_left = _goal
		_rest(Lies.THERE)
	else:
		_rest(Lies.HERE)


func body() -> Rect2:
	return Rect2(top_left, size)


func goal() -> Rect2:
	return Rect2(_goal, size)


func rides() -> bool:
	return params.has("ride")


func is_under_way() -> bool:
	return lies == Lies.FLIES


## Stone again, where it is now.
func _rest(as_it_lies: Lies) -> void:
	lies = as_it_lies
	_t = 0.0
	_left = 0.0
	hold(false)
	if _body != null:
		_body.free()
		_body = null
	var from := Vector2i((top_left / TILE).round())
	cells.clear()
	for y: int in roundi(size.y / TILE):
		for x: int in roundi(size.x / TILE):
			cells.append(from + Vector2i(x, y))
	set_kind(Tiles.Kind.SOLID)
	queue_redraw()


func _leave(as_it_flies: Lies) -> void:
	lies = as_it_flies
	_t = 0.0
	_hit_him = false
	set_kind(Tiles.Kind.EMPTY)
	hold(true)


## Where it is, `t` of the way: along evenly, and up and down as a thrown thing goes.
func place_at(t: float) -> Vector2:
	return _home.lerp(_goal, t) - Vector2(0.0, OVER * 4.0 * t * (1.0 - t))


func meet(contact: Contact) -> void:
	match lies:
		Lies.HERE:
			if contact.alive and contact.has_blade() and contact.blade.intersects(body().grow(2.0)):
				cue.emit(&"masonry", {"pitch": 0.8, "volume_db": -6.0})
				impact.emit(contact.blade.get_center(), 3, 0.2, 0.5)
				_leave(Lies.FLIES)
		Lies.FLIES, Lies.BACK:
			_fly(contact)
		Lies.THERE:
			if rides():
				_left = 0.0 if carries(contact) else _left + 1.0 / 60.0
				if _left > WAITS and not body().intersects(contact.body.grow(3.0)):
					_leave(Lies.BACK)


func _fly(contact: Contact) -> void:
	var next := minf(1.0, _t + 1.0 / (FLIGHT * 60.0))
	var to := place_at(next if lies == Lies.FLIES else 1.0 - next)
	var riding := carries(contact) or _comes_down_on_it(contact)
	if not riding and contact.alive and Rect2(to, size).intersects(contact.body):
		_put_aside(contact)
		if next >= 1.0:
			# It does not come to rest on anybody.
			return
	_t = next
	travel(to, contact)
	_crush()
	if _t >= 1.0:
		var landed := lies == Lies.FLIES
		if landed and channel != &"" and not rides():
			bus.latch(channel)
		_rest(Lies.THERE if landed else Lies.HERE)
		cue.emit(&"masonry", {"pitch": 0.55, "volume_db": -3.0})
		impact.emit(body().get_center() + Vector2(0.0, size.y * 0.5), 0, 0.45, 0.8)


## A plunge is faster than the stone: he is a little way into its top before he stands on it.
func _comes_down_on_it(contact: Contact) -> bool:
	var into := contact.feet.y - top_left.y
	if not contact.alive or contact.velocity.y < 0.0 or into < -8.0 or into > 14.0 \
			or contact.body.end.x < top_left.x or contact.body.position.x > top_left.x + size.x:
		return false
	if into > 0.0 and contact.carried.is_valid():
		contact.carried.call(Vector2(0.0, -into))
	return true


func _put_aside(contact: Contact) -> void:
	var middle := top_left.x + size.x * 0.5
	if not _hit_him:
		_hit_him = true
		contact.harm(HEARTS, middle)
	if contact.carried.is_valid():
		contact.carried.call(Vector2(3.0 if contact.feet.x > middle else -3.0, 0.0))


## Whoever lives here and is under it, or in its way.
func _crush() -> void:
	var under := body().grow_individual(-2.0, -4.0, -2.0, 0.0)
	for foe: Foe in Weight.foes(self):
		if foe.level != level or not foe.bounds().intersects(under):
			continue
		for _heart: int in 4:
			if foe.is_alive():
				foe.strike(Foe.Blow.STOMP, under.get_center().x)
