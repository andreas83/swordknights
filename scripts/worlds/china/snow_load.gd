class_name SnowLoad
extends Mechanism
## Snow on a bough or an eave, more than it can carry: he goes under it, and it comes loose. It
## shivers for as long as every blade here is raised, comes down on whatever is still there,
## friend or not, and stays lying: a heap a tile high, to be stood on. Whoever lives here has
## learned to walk softly, or there would be no guard left to meet.
##
## So one thing is a trap, a weapon and a step. Where a wall is one tile higher than he can
## reach, the snow over the foot of it is the tile.
##
## `;! mark = snow` on the cells it lies in, up there. The proof takes the cells under it for
## the trigger and the heap for a floor that is there from then on; a respawn takes the heap
## away and puts the snow back.

enum Lies { UP, TOLD, FALLS, DOWN }

const TOLD_TIME := 0.45
const PULL := 620.0
const FASTEST := 300.0
const HEARTS := 1

var lies: Lies = Lies.UP

var _frames := 0
var _speed := 0.0
## How far it has come down, in world units.
var _fallen := 0.0
var _depth := 0.0
var _heap: Array[Vector2i] = []
var _struck := {}
var _shaken := 0.0


static func wire_of(mark: Dictionary) -> StringName:
	return StringName("snow:%s" % [mark["cell"]])


static func reach(mark: Dictionary, model: ReachModel) -> void:
	var heap := heap_under(model.level, Mechanism.mark_cells(mark))
	var wire := wire_of(mark)
	model.switch_cells(heap, wire, Tiles.Kind.EMPTY, Tiles.Kind.PLATFORM)
	model.latch_on_stand(heap, wire)
	model.resets_on_respawn(wire)


## Where it ends up: the cells over the first floor below the bough it lies on.
static func heap_under(data: AsciiLevel, from: Array[Vector2i]) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for cell: Vector2i in from:
		var at := cell
		if data.kind_at(at.x, at.y + 1) == Tiles.Kind.PLATFORM:
			at.y += 1
		while at.y < data.rows - 1 and not data.kind_at(at.x, at.y + 1) in [Tiles.Kind.SOLID,
				Tiles.Kind.PLATFORM]:
			at.y += 1
		out.append(at)
	return out


func _setup() -> void:
	_heap = heap_under(level.data, cells)
	_depth = (_heap[0].y - cells[0].y) * TILE


## The snow itself, wherever it is.
func body() -> Rect2:
	var top := cells[0].y * TILE + _fallen
	return Rect2(cells[0].x * TILE + 2.0, top + 3.0, cells.size() * TILE - 4.0, TILE - 4.0)


func meet(contact: Contact) -> void:
	_frames += 1
	match lies:
		Lies.UP:
			if contact.alive and _is_under(contact.body):
				_go(Lies.TOLD)
				cue.emit(&"cloth", {"pitch": 1.2, "volume_db": -8.0})
		Lies.TOLD:
			if _frames >= ceili(warn(TOLD_TIME) * 60.0):
				_go(Lies.FALLS)
		Lies.FALLS:
			_fall(contact)
		Lies.DOWN:
			return
	queue_redraw()


func _fall(contact: Contact) -> void:
	_speed = minf(FASTEST, _speed + PULL / 60.0)
	_fallen = minf(_depth, _fallen + _speed / 60.0)
	var over := body()
	if not _struck.has(contact) and contact.alive and over.intersects(contact.body):
		_struck[contact] = true
		contact.harm(HEARTS, over.get_center().x)
	for foe: Foe in Weight.foes(self):
		if not _struck.has(foe) and foe.is_alive() and over.intersects(foe.hurt_rect()):
			_struck[foe] = true
			foe.strike(Foe.Blow.STOMP, over.get_center().x)
			if foe.is_alive():
				# Off his stand as well, if he has one: that is what a monk is open to.
				foe.strike(Foe.Blow.KICK, over.get_center().x)
	if _fallen < _depth:
		return
	_go(Lies.DOWN)
	_fallen = 0.0
	_depth = 0.0
	cells = _heap
	set_kind(Tiles.Kind.PLATFORM)
	cue.emit(&"land_hard", {"pitch": 0.7, "volume_db": -4.0})
	queue_redraw()


func _go(next: Lies) -> void:
	lies = next
	_frames = 0


func _is_under(who: Rect2) -> bool:
	if who.size == Vector2.ZERO:
		return false
	var over := body()
	return who.get_center().x > over.position.x and who.get_center().x < over.end.x \
		and who.position.y > over.end.y and who.end.y <= over.position.y + _depth + TILE + 4.0


## White on white: it is its shadow that is drawn, and the edge of it.
func _draw() -> void:
	var at := Vector2(body().position.x - 2.0, body().position.y + TILE - 3.0) - position
	if lies == Lies.DOWN:
		at.y = cells[0].y * TILE + TILE - position.y
	var wide := cells.size() * TILE
	var shake := sin(_frames * 1.9) * 1.1 if lies == Lies.TOLD else 0.0
	var tall := TILE + (0.0 if lies == Lies.DOWN else 1.0)
	var top := PackedVector2Array()
	for i: int in 15:
		var t := i / 14.0
		var up := tall * pow(sin(PI * clampf(t * 0.96 + 0.02, 0.0, 1.0)), 0.42)
		up -= 1.4 * sin(t * 9.0 + cells[0].x) * sin(PI * t)
		top.append(at + Vector2(wide * t + shake, -minf(up, tall)))
	var full := top.duplicate()
	full.append(at + Vector2(wide, 0.0))
	full.append(at)
	draw_colored_polygon(full, Palette.paper)
	draw_polyline(top, Palette.ink, 1.3)
	for i: int in 5:
		var x := at.x + wide * (0.18 + 0.16 * i)
		draw_line(Vector2(x, at.y - 2.0), Vector2(x + 7.0, at.y - 3.4), Palette.water, 1.1)
	if lies == Lies.TOLD or lies == Lies.FALLS:
		for i: int in 7:
			var luck := ChinaSheet.die(i * 4.1 + cells[0].x)
			var down := fposmod(_frames * (1.2 + luck) + 30.0 * luck, 46.0)
			draw_circle(at + Vector2(wide * luck, down), 1.3, Palette.paper)
