class_name TippingPanel
extends Mechanism
## A panel standing on its edge at the lip of a gutter, taller than anybody can
## climb. Lean on it, or cut it, and it goes over and lies across the gutter: a
## bridge exactly as long as it was high.
##
## It is a deed and not a trap: down once, it stays down through a respawn
## (EntitySite.memory), and the proof says the same, a latch on standing beside it.
## It falls away from whoever pushes it and is stone nowhere while it falls, so it
## can crush nobody and nobody can ride it.
##
## `;! mark T tipping`, one column of them; it falls to the right.

const LEAN_TIME := 0.22
const FALL_TIME := 0.55
const HEIGHT_OF_LINE := 2.4

enum Stand { UP, FALLING, DOWN }

var stand: Stand = Stand.UP

var _memory: Dictionary = {}
var _pushed := 0.0
var _fall := 0.0
var _standing: Array[Vector2i] = []


func place(site: EntitySite) -> void:
	_memory = site.memory
	super(site)


func _setup() -> void:
	_standing = cells.duplicate()
	stand = Stand.DOWN if bool(_memory.get("down", false)) else Stand.UP
	_fall = 1.0 if stand == Stand.DOWN else 0.0
	if stand == Stand.DOWN:
		_lie_down()
	else:
		set_kind(Tiles.Kind.SOLID)


## The cells it covers once it is down: its own height, level with the floor it
## stood on.
static func bridge(from: Array[Vector2i]) -> Array[Vector2i]:
	var foot := from[0]
	for cell: Vector2i in from:
		if cell.y > foot.y:
			foot = cell
	var out: Array[Vector2i] = []
	for i: int in from.size():
		out.append(foot + Vector2i(1 + i, 1))
	return out


func meet(contact: Contact) -> void:
	if stand != Stand.UP:
		return
	var foot := bridge(_standing)[0] - Vector2i(1, 1)
	var box := Rect2(Vector2(foot.x, foot.y - _standing.size() + 1) * TILE,
		Vector2(TILE, _standing.size() * TILE))
	var against := contact.grounded and contact.facing > 0 \
		and absf(contact.body.end.x - box.position.x) < 1.5 \
		and contact.body.end.y > box.position.y
	_pushed = _pushed + 1.0 / 60.0 if against else 0.0
	if _pushed >= LEAN_TIME or (contact.has_blade() and contact.blade.intersects(box)):
		tip()


func tip() -> void:
	stand = Stand.FALLING
	_memory["down"] = true
	set_kind(Tiles.Kind.EMPTY)
	cue.emit(&"masonry", {"pitch": 0.8})


func _physics_process(delta: float) -> void:
	if stand != Stand.FALLING:
		return
	_fall = minf(1.0, _fall + delta / FALL_TIME)
	queue_redraw()
	if _fall >= 1.0:
		stand = Stand.DOWN
		_lie_down()
		cue.emit(&"land_hard", {"pitch": 0.6})
		impact.emit(Vector2(cells[0]) * TILE + Vector2(cells.size() * TILE * 0.5, 0.0), 3, 2.4, 0.8)


## Its stone is where it lies now. A body is built for the cells it has, so the old
## one goes with the old cells.
func _lie_down() -> void:
	cells = bridge(_standing)
	if _body != null:
		remove_child(_body)
		_body.free()
		_body = null
	set_kind(Tiles.Kind.SOLID)


static func reach(mark: Dictionary, model: ReachModel) -> void:
	var up := Mechanism.mark_cells(mark)
	var across := bridge(up)
	var wire := StringName("tipping@%d,%d" % [across[0].x, across[0].y])
	model.switch_cells(up, wire, Tiles.Kind.SOLID, Tiles.Kind.EMPTY)
	model.switch_cells(across, wire, Tiles.Kind.EMPTY, Tiles.Kind.SOLID)
	model.latch_on_stand([across[0] + Vector2i(-2, -1)] as Array[Vector2i], wire)


## About its lower right corner, and down by its own thickness: it stood on the
## floor and comes to lie in it.
func _draw() -> void:
	var foot := bridge(_standing)[0]
	var pivot := Vector2(foot) * TILE - position
	var eased := _fall * _fall
	var tall := _standing.size() * TILE
	draw_set_transform(pivot + Vector2(0.0, TILE * eased), PI * 0.5 * eased)
	var box := Rect2(-TILE, -tall, TILE, tall)
	draw_rect(box, Palette.shadow_warm)
	draw_rect(Rect2(-TILE, -tall, TILE * 0.36, tall), Palette.cloth_dark)
	for i: int in range(1, _standing.size()):
		var y := -float(i) * TILE
		draw_line(Vector2(-TILE, y - 3.0), Vector2(0.0, y + 3.0), Palette.ink, 1.2)
	for i: int in _standing.size() * 3:
		draw_circle(Vector2(-3.4 - 3.6 * float(i % 2), -3.6 - i * 5.2), 1.2, Palette.light_soft)
	draw_rect(box, Palette.ink, false, HEIGHT_OF_LINE)
	if stand == Stand.UP:
		# It has been leaning for a while.
		for i: int in 3:
			draw_arc(Vector2(6.0 + 3.0 * i, -tall + 10.0), 8.0, -0.7, 0.5, 8, Palette.ink, 1.0)
	draw_set_transform(Vector2.ZERO)
