class_name CutPiece
extends Mechanism
## A piece of the page with a dotted line round it. Its scissors (Scissors, on the same
## wire) run round the line, and then it falls.
##
## Until then it is paper like the rest: a wall, a floor, a lid. `falls=out` and it is
## gone, and where it was there is a hole; `falls=4` and it comes down four rows and lies
## there, a floor or a step.
##
## The line takes SNIP_TIME to go round, the game's one length of a warning, and the piece
## is stone for all of it: whoever is under it, or on it, has seen it coming. A guard who
## stands on a piece goes with it, and one who stands under it is under it. The prince,
## under one, loses a heart and it waits over him until he has moved.
##
## A cut is a deed (Scissors): it is still cut after a death, and lies where it fell.

## `foe` was on it, or under it.
signal took(foe: Foe, way: KillWays.Way)

enum Stand { PRINTED, SNIPPED, FALLING, DOWN, GONE }

const SNIP_TIME := Patrol.WINDUP_TIME
const GRAVITY := 620.0
const LINE := 1.6
## How far a piece that leaves the page is followed.
const OUT := 260.0

var stand: Stand = Stand.PRINTED
## How many rows it comes down; 0 when it leaves the page.
var falls := 0

var _printed: Array[Vector2i] = []
var _clock := 0.0
var _drop := 0.0
var _speed := 0.0
var _hole: Node2D
var _hit := false
var _met := Contact.new()


func _setup() -> void:
	_printed = cells.duplicate()
	falls = int(params.get("falls", "0")) if String(params.get("falls", "out")) != "out" else 0
	z_index = -1
	if bus != null and bus.is_on(channel):
		_settle()
	else:
		set_kind(Tiles.Kind.SOLID)


static func wired() -> bool:
	return false


## The cells it covers when it has come down `rows`.
static func landed(from: Array[Vector2i], rows: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for cell: Vector2i in from:
		out.append(cell + Vector2i(0, rows))
	return out


static func reach(mark: Dictionary, model: ReachModel) -> void:
	var from := Mechanism.mark_cells(mark)
	var said := String((mark["params"] as Dictionary).get("falls", "out"))
	var to: Array[Vector2i] = []
	if said != "out":
		to = landed(from, int(said))
	var wire := Mechanism.mark_channel(mark)
	var left: Array[Vector2i] = []
	var taken: Array[Vector2i] = []
	left.assign(from.filter(func(cell: Vector2i) -> bool: return not to.has(cell)))
	taken.assign(to.filter(func(cell: Vector2i) -> bool: return not from.has(cell)))
	model.switch_cells(left, wire, Tiles.Kind.SOLID, Tiles.Kind.EMPTY)
	if not taken.is_empty():
		model.switch_cells(taken, wire, Tiles.Kind.EMPTY, Tiles.Kind.SOLID)


## Its rectangle as printed, in world units.
func printed_box() -> Rect2:
	var box := cell_rect(_printed[0])
	for cell: Vector2i in _printed:
		box = box.merge(cell_rect(cell))
	return box


func box_now() -> Rect2:
	var box := printed_box()
	box.position.y += _drop
	return box


func _on_channel(on: bool) -> void:
	if on and stand == Stand.PRINTED:
		stand = Stand.SNIPPED
		cue.emit(&"cloth", {"pitch": 1.9})


## The prince under it is refereed here, where there is something to say it with.
func meet(contact: Contact) -> void:
	_met.body = contact.body if contact.alive else Rect2()
	if stand == Stand.FALLING and falls > 0 and _met.body.size != Vector2.ZERO \
			and box_now().intersects(_met.body):
		# He has jumped, and it goes up with him: it rests on his head and not in it.
		_drop = clampf(_met.body.position.y - printed_box().end.y, 0.0, _drop)
	if _hit:
		_hit = false
		contact.harm(1, box_now().get_center().x)


func _physics_process(delta: float) -> void:
	match stand:
		Stand.SNIPPED:
			_clock += delta
			queue_redraw()
			if _clock >= warn(SNIP_TIME):
				_let_go()
		Stand.FALLING:
			_fall(delta)
			queue_redraw()


func _let_go() -> void:
	stand = Stand.FALLING
	var top := printed_box()
	for foe: Foe in Weight.foes(self):
		if foe.level == level and Weight.foe_on(foe, top.position.y, top.position.x, top.end.x):
			took.emit(foe, KillWays.Way.FALL)
	set_kind(Tiles.Kind.EMPTY)
	_cut_out()
	cue.emit(&"masonry", {"pitch": 1.6, "volume_db": -6.0})


func _fall(delta: float) -> void:
	_speed = minf(_speed + GRAVITY * delta, Tuning.MAX_FALL_SPEED)
	var to := _drop + _speed * delta
	if falls == 0:
		_drop = to
		if _drop > OUT:
			stand = Stand.GONE
		return
	var end := float(falls) * TILE
	var next := printed_box()
	next.position.y += minf(to, end)
	if _met.body.size != Vector2.ZERO and next.intersects(_met.body):
		_hit = _hit or _speed > 30.0
		_speed = 0.0
		return
	for foe: Foe in Weight.foes(self):
		if foe.level == level and next.intersects(foe.bounds()):
			took.emit(foe, KillWays.Way.STOMP)
	_drop = minf(to, end)
	if _drop >= end:
		_settle()
		cue.emit(&"land_hard", {"pitch": 0.6})
		impact.emit(Vector2(next.get_center().x, next.end.y), 3, 2.4, 0.8)


## Cut, and where it belongs.
func _settle() -> void:
	_cut_out()
	if falls == 0:
		stand = Stand.GONE
		set_kind(Tiles.Kind.EMPTY)
		return
	stand = Stand.DOWN
	_drop = float(falls) * TILE
	cells = landed(_printed, falls)
	if _body != null:
		remove_child(_body)
		_body.free()
		_body = null
	set_kind(Tiles.Kind.SOLID)
	queue_redraw()


## What is behind the page, where it was.
func _cut_out() -> void:
	if _hole != null:
		return
	_hole = Node2D.new()
	_hole.name = "Hole"
	_hole.show_behind_parent = true
	_hole.material = CutoutPage.mat()
	var box := printed_box()
	box.position -= position
	_hole.draw.connect(func() -> void: _hole.draw_rect(box, Color.WHITE))
	add_child(_hole)
	var edge := Node2D.new()
	edge.show_behind_parent = true
	edge.draw.connect(func() -> void:
		edge.draw_rect(Rect2(box.position, Vector2(box.size.x, 5.0)), Color(Palette.ink, 0.45))
		edge.draw_rect(Rect2(box.position, Vector2(4.0, box.size.y)), Color(Palette.ink, 0.45))
		edge.draw_rect(box, Palette.ink, false, 1.2))
	add_child(edge)


## --- drawing ----------------------------------------------------------------

func _draw() -> void:
	if stand == Stand.GONE:
		return
	var at := _where()
	draw_set_transform_matrix(at)
	var size := printed_box().size
	var paper := Rect2(-size * 0.5, size)
	var loose := stand != Stand.PRINTED and stand != Stand.SNIPPED
	if loose:
		draw_rect(Rect2(paper.position + Vector2(3.0, 4.0), paper.size), Color(Palette.ink, 0.5))
	draw_rect(paper, Palette.light_soft.lerp(Palette.paper, 0.35))
	_draw_print(paper, at)
	if loose:
		draw_rect(paper, Palette.ink, false, LINE)
	else:
		_draw_dots(paper)
	if stand == Stand.SNIPPED:
		_draw_snip(paper)
	draw_set_transform(Vector2.ZERO)


## Its middle, and how far it has turned: what leaves the page turns over as it goes.
func _where() -> Transform2D:
	var turn := 0.0
	if stand == Stand.FALLING and falls == 0:
		turn = clampf(_drop / 200.0, 0.0, 1.0) * (0.7 if _printed[0].x % 2 == 0 else -0.7)
	return Transform2D(turn, printed_box().get_center() - position + Vector2(0.0, _drop))


## What it is worth, along it, where the level says so.
func _draw_print(paper: Rect2, at: Transform2D) -> void:
	var word := String(params.get("says", "")).replace("_", " ")
	if word == "":
		return
	var tall := paper.size.y > paper.size.x
	var room := maxf(paper.size.x, paper.size.y) - 8.0
	var size := clampi(int(room / maxf(1.0, Lettering.width(word, Lettering.Cut.SPEECH, 10)) * 10.0),
		5, 11)
	var half := Lettering.width(word, Lettering.Cut.SPEECH, size) * 0.5
	draw_set_transform_matrix(at * Transform2D(PI * 0.5 if tall else 0.0, Vector2.ZERO))
	Lettering.write(self, word, Vector2(-half, size * 0.36), Lettering.Cut.SPEECH, size,
		Palette.cloth)
	draw_set_transform_matrix(at)


func _draw_dots(paper: Rect2) -> void:
	var c: Array[Vector2] = [paper.position, Vector2(paper.end.x, paper.position.y), paper.end,
		Vector2(paper.position.x, paper.end.y)]
	for i: int in 4:
		draw_dashed_line(c[i], c[(i + 1) % 4], Palette.ink, 2.2, 5.0)


## The scissors on their way round, and the line behind them, cut.
func _draw_snip(paper: Rect2) -> void:
	var c: Array[Vector2] = [Vector2(paper.position.x, paper.end.y), paper.position,
		Vector2(paper.end.x, paper.position.y), paper.end, Vector2(paper.position.x, paper.end.y)]
	var round_it := (paper.size.x + paper.size.y) * 2.0
	var left := round_it * clampf(_clock / warn(SNIP_TIME), 0.0, 1.0)
	for i: int in 4:
		var side := c[i].distance_to(c[i + 1])
		var to := c[i].move_toward(c[i + 1], left)
		draw_line(c[i], to, Palette.paper, 4.0)
		draw_line(c[i], to, Palette.ink, 1.6)
		if left <= side:
			Scissors.draw_pair(self, to, c[i].angle_to_point(c[i + 1]),
				0.12 + 0.4 * absf(sin(_clock * 40.0)), 0.9)
			return
		left -= side
