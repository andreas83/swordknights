class_name Breath
extends Mechanism
## A crack in the rock that the Moon breathes through: whatever is over it goes where the
## breath goes, for as long as it lasts.
##
## One breath is REST, TOLD, OUT. For a second before it comes grains rise out of the crack,
## all the way along where it will reach, slow and thin; then they stream, and whoever is in
## them is weightless: his own rise and fall are over, and he goes with them, while he still
## walks to either side as he likes. A jump that is faster than the breath is a jump. Everybody
## else in it goes too: a guard on a crack is a guard on the ceiling, and then he comes down.
##
## `way=up` lifts, `left` and `right` carry across, `down` comes from the roof and presses.
## `phase=` sets one off later than another, in seconds: the Moon has more than one lung.
##
## `;! mark = breath way=up` on every cell it reaches. The proof climbs `up` like a ladder and
## walks over the lowest row of `left` and `right`; to `down` it says nothing, because who
## waits for the end of it is where he was.

enum Air { REST, TOLD, OUT }

const REST_TIME := 1.35
const TOLD_TIME := 1.0
const OUT_TIME := 2.25
## Units a second.
const LIFT := 104.0
const ACROSS := 84.0
const PRESS := 150.0
## He settles this much while he is carried across.
const SINKS := 14.0

var air := Air.REST
## Which way it goes.
var way := Vector2.UP

var _clock := 0.0


static func way_of(params: Dictionary) -> Vector2:
	match String(params.get("way", "up")):
		"left":
			return Vector2.LEFT
		"right":
			return Vector2.RIGHT
		"down":
			return Vector2.DOWN
	return Vector2.UP


static func reach(mark: Dictionary, model: ReachModel) -> void:
	var goes := way_of(mark.get("params", {}))
	var over := Mechanism.mark_cells(mark)
	if goes == Vector2.UP:
		model.fixed_cells(over, Tiles.Kind.LADDER)
	elif goes != Vector2.DOWN:
		var lowest := 0
		for cell: Vector2i in over:
			lowest = maxi(lowest, cell.y)
		model.fixed_cells(over.filter(func(cell: Vector2i) -> bool: return cell.y == lowest),
			Tiles.Kind.PLATFORM)


func _setup() -> void:
	way = way_of(params)
	_clock = float(params.get("phase", 0.0))
	_look_at_the_clock()


static func period() -> float:
	return REST_TIME + OUT_TIME + TOLD_TIME * Assist.warning_scale()


## Where it reaches, in world units.
func area() -> Rect2:
	var out := cell_rect(cells[0])
	for cell: Vector2i in cells:
		out = out.merge(cell_rect(cell))
	return out


## 0 to 1 through what it is doing now.
func through() -> float:
	match air:
		Air.TOLD:
			return (_clock - REST_TIME) / warn(TOLD_TIME)
		Air.OUT:
			return (_clock - REST_TIME - warn(TOLD_TIME)) / OUT_TIME
	return _clock / REST_TIME


func _look_at_the_clock() -> void:
	_clock = fposmod(_clock, period())
	if _clock < REST_TIME:
		air = Air.REST
	elif _clock < REST_TIME + warn(TOLD_TIME):
		air = Air.TOLD
	else:
		air = Air.OUT


func meet(contact: Contact) -> void:
	var before := air
	_clock += 1.0 / 60.0
	_look_at_the_clock()
	var over := area()
	if air == Air.OUT and before != Air.OUT and over.grow(150.0).has_point(contact.feet):
		cue.emit(&"wind", {"pitch": 0.42, "volume_db": -9.0})
	if air != Air.OUT:
		return
	if contact.alive and contact.lifted.is_valid() and holds(contact.feet) \
			and (contact.velocity.y > -LIFT or way == Vector2.DOWN):
		for by: Vector2 in _by():
			contact.lifted.call(by)
	for foe: Foe in Weight.foes(self):
		if foe.level == level and holds(foe.global_position):
			foe.velocity.y = 0.0
			for by: Vector2 in _by():
				foe.move_and_collide(by)


## Whether somebody whose feet are at `feet` is in it.
func holds(feet: Vector2) -> bool:
	return area().grow_individual(1.0, 0.0, 1.0, 1.0).has_point(feet)


## In a frame, one step after the other: a floor under him stops his sinking and not his way.
func _by() -> Array[Vector2]:
	if way == Vector2.UP:
		return [Vector2(0.0, -LIFT / 60.0)]
	if way == Vector2.DOWN:
		return [Vector2(0.0, PRESS / 60.0)]
	return [Vector2(way.x * ACROSS / 60.0, 0.0), Vector2(0.0, SINKS / 60.0)]
