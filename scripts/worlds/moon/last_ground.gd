class_name LastGround
extends MoonGround
## The last part: up out of the shadow, terrace by terrace, to where the Earth stands over the
## edge, larger than from anywhere else.
##
## It comes up as he does, and that is the whole picture. Everything else goes round: specks
## and splinters, one after the other, always the same way and always as fast, some near and
## some far, because that is what is asked of him here. The gates that never closed on the
## plain are closed.

const CROWD := 26
const GATE := 19

var _air: Node2D
var _things: Node2D
var _gates: Node2D
var _stones: Array[GoesRound] = []
var _walls: Array[Brittle] = []
var _blades: Array[KeeperBlade] = []
var _whole := {}
## Pieces of a wall that has gone: {at, v, turn, size}
var _rubble: Array[Dictionary] = []


func paint() -> void:
	greeting = ["WHAT LEAVES HERE COMES BACK."]
	tall = true
	space("earth_size", 58.0)
	space("dark", 0.66)
	var size := design.level.world_size()
	_gates = design.painter("Gates", WorldDesign.TERRAIN_Z - 1, _draw_gates)
	var far := behind("Peaks", 0.72, func(on: Node2D) -> void:
		hills(on, -300.0, size.x * 0.3 + 300.0, 30.0, _crest, 0.2))
	far.material = dust()
	var near := behind("Shoulders", 0.45, func(on: Node2D) -> void:
		hills(on, -300.0, size.x * 0.6 + 300.0, 26.0, _shoulder, 0.3))
	near.material = dust()
	var shadow := (design.level.data.spawn_point.y - 11.0) * TILE
	for node: Node in design.get_children():
		if node.name == &"Dust":
			((node as Node2D).material as ShaderMaterial).set_shader_parameter("shadow_from", shadow)
	_things = design.painter("Things", WorldDesign.TERRAIN_Z + 2, _draw_things)
	_air = design.painter("Air", WorldDesign.BACKDROP_Z + 2, _draw_air)
	_leave_things()


static func _crest(x: float) -> float:
	return 30.0 + 34.0 * absf(sin(x * 0.012 + 0.7)) + 7.0 * absf(sin(x * 0.05)) + 2.0 * sin(x * 0.21)


static func _shoulder(x: float) -> float:
	return 14.0 + 22.0 * absf(sin(x * 0.009 + 2.0)) + 5.0 * absf(sin(x * 0.045 + 1.0)) \
		+ 1.4 * sin(x * 0.24)


func _leave_things() -> void:
	var stones := dried("Stones", WorldDesign.TERRAIN_Z + 1)
	var left := dried("Left", WorldDesign.TERRAIN_Z - 1)
	for run: Dictionary in floors():
		var y := float(run["y"]) * TILE
		for x: int in range(int(run["x0"]) + 1, int(run["x1"])):
			var luck := die(x * 4.1 + y)
			if luck > 0.7:
				pebble(stones, Vector2((x + die(x + 3.0)) * TILE, y + 3.0 + 8.0 * die(x + 0.5)),
					1.3 + 2.0 * die(x + 0.2))
			elif luck < 0.09:
				_empty_frame(left, Vector2((x + 0.5) * TILE, y), die(x + 0.6))
		# Dust that hangs under the edge of a terrace, where it has run over.
		for x: int in range(int(run["x0"]), int(run["x1"]) + 1):
			if not _rock.has(Vector2i(x, int(run["y"]) + 2)) and die(x * 1.3 + y) > 0.6:
				var foot := Vector2((x + die(x + 0.8)) * TILE, y + 2.0 * TILE)
				left.piece(foot - Vector2(1.6, 0.0), foot + Vector2(1.6, 0.0),
					foot + Vector2(0.3, 4.0 + 9.0 * die(x + 0.1)),
					foot + Vector2(-0.3, 4.0 + 9.0 * die(x + 0.1)), Palette.paper)


## A mirror's frame with nothing in it. There were more of them once.
func _empty_frame(on: Daub, foot: Vector2, luck: float) -> void:
	var lean := (luck - 0.5) * 0.5
	var before := Vector2.ZERO
	var missing := int(luck * 8.0)
	for i: int in 15:
		var a := TAU * i / 14.0
		var at := foot + (Vector2(cos(a) * 8.5, sin(a) * 14.0 - 14.0)).rotated(lean)
		if i > 0 and i % 9 != missing:
			line(on, before, at, 1.0, Palette.paper)
		before = at


func live(delta: float) -> void:
	# From under the edge to over it, as he climbs.
	var size := design.level.world_size()
	var up := 1.0 - clampf(design.shown(0.0).get_center().y / (size.y * 0.86), 0.0, 1.0)
	space("earth", Vector2(0.21, lerpf(0.62, -0.34, minf(1.0, up * 1.35))))
	_stones.clear()
	_walls.clear()
	_blades.clear()
	for node: Node in design.game.entities().get_children():
		if node.is_queued_for_deletion():
			continue
		if node is GoesRound:
			_stones.append(node as GoesRound)
		elif node is Brittle:
			_walls.append(node as Brittle)
		elif node is KeeperBlade:
			_blades.append(node as KeeperBlade)
	for wall: Brittle in _walls:
		var id := wall.get_instance_id()
		if bool(_whole.get(id, false)) and not wall.is_whole():
			_break(wall)
		_whole[id] = wall.is_whole()
	for i: int in range(_rubble.size() - 1, -1, -1):
		var bit := _rubble[i]
		bit["v"] = (bit["v"] as Vector2) + Vector2(0.0, 120.0 * delta)
		bit["at"] = (bit["at"] as Vector2) + (bit["v"] as Vector2) * delta
		bit["turn"] = float(bit["turn"]) + (bit["v"] as Vector2).x * 0.02 * delta
		if (bit["v"] as Vector2).y > 0.0 and design.level.is_solid_at((bit["at"] as Vector2)
				+ Vector2(0.0, float(bit["size"]))):
			bit["v"] = Vector2.ZERO
			bit["old"] = float(bit.get("old", 0.0)) + delta
			if float(bit["old"]) > 5.0:
				_rubble.remove_at(i)
	_air.queue_redraw()
	_things.queue_redraw()
	_gates.queue_redraw()


func _break(wall: Brittle) -> void:
	for cell: Vector2i in wall.cells:
		for i: int in 3:
			var luck := die(cell.x * 3.0 + cell.y * 7.0 + i)
			_rubble.append({"at": (Vector2(cell) + Vector2(0.2 + 0.3 * i, luck)) * TILE,
				"v": Vector2(-wall.bad_side() * (20.0 + 70.0 * luck), -50.0 * die(luck * 9.0)),
				"turn": luck * 3.0, "size": 1.6 + 3.4 * die(luck * 5.0)})


## The same way, always, and never slower: what has left once.
func _draw_air(on: Node2D) -> void:
	var seen := design.shown(10.0)
	for i: int in CROWD:
		var near := 0.25 + 0.75 * die(i + 0.1)
		var x := fposmod(die(i) * 700.0 + seconds * 26.0 * near - seen.position.x * 0.2 * near,
			seen.size.x + 20.0) + seen.position.x - 10.0
		var y := seen.position.y + fposmod(die(i + 0.5) * 300.0 - seen.position.y * 0.3 * near,
			seen.size.y)
		square(Vector2(x, y), 0.4 + 1.0 * near * die(i + 0.7), seconds * near + i, Palette.paper)
		if i % 6 == 0:
			bar(Vector2(x - 5.0, y), Vector2(x + 5.0, y + 2.0 * sin(seconds * near + i)), 0.7,
				Palette.paper)
	flush(on)


## Three of them stand on the way up, whole.
func _draw_gates(on: Node2D) -> void:
	var seen := design.shown(90.0)
	for run: Dictionary in floors():
		var wide := (int(run["x1"]) + 1 - int(run["x0"])) * TILE
		if wide < 20.0 * TILE:
			continue
		var foot := Vector2(int(run["x0"]) * TILE + wide * 0.45, int(run["y"]) * TILE)
		if not seen.has_point(foot):
			continue
		for i: int in GATE:
			var a := PI + PI * float(i) / (GATE - 1)
			cube(foot + Vector2(cos(a) * 58.0, sin(a) * 74.0 - 4.0), 9.5, 1.0, i, false)
	flush(on)


func _draw_things(on: Node2D) -> void:
	var seen := design.shown(40.0)
	for wall: Brittle in _walls:
		if wall.is_whole() and wall.area().intersects(seen):
			_draw_wall(wall)
	for stone_there: GoesRound in _stones:
		_draw_stone(stone_there, seen)
	for blade: KeeperBlade in _blades:
		_draw_edge_of(blade.position.y, blade.way(), blade.is_away(),
			blade.position.x, seen)
	for bit: Dictionary in _rubble:
		square(bit["at"], float(bit["size"]) + 0.6, float(bit["turn"]), Palette.ink)
		square(bit["at"], float(bit["size"]), float(bit["turn"]), Palette.paper)
	flush(on)


## White, and on its bad side eaten away and split.
func _draw_wall(wall: Brittle) -> void:
	var box := wall.area()
	var bad := wall.bad_side()
	bar(Vector2(box.get_center().x, box.position.y), Vector2(box.get_center().x, box.end.y),
		box.size.x, Palette.paper)
	var edge := box.end.x if bad > 0 else box.position.x
	var steps := int(box.size.y / 8.0)
	for i: int in steps:
		var y := box.position.y + (i + 0.5) * 8.0
		var deep := 3.0 + 8.0 * die(i + box.position.x)
		var from := Vector2(edge, y)
		var tip := from + Vector2(-bad * deep, (die(i * 1.9) - 0.5) * 9.0)
		bar(from, tip, 2.6, Palette.ink)
		bar(tip, tip + Vector2(-bad * deep * 0.9, (die(i * 2.3) - 0.5) * 12.0), 1.1, Palette.ink)
	var good := box.position.x if bad > 0 else box.end.x
	bar(Vector2(good, box.position.y), Vector2(good, box.end.y), 1.4, Palette.ink)


func _draw_stone(there: GoesRound, seen: Rect2) -> void:
	var stand := there.stand()
	var foot := stand + Vector2(0.0, GoesRound.HIGH)
	if seen.has_point(stand):
		bar(foot, stand + Vector2(0.0, 5.5), 1.1, Palette.paper)
		bar(foot + Vector2(-5.0, -0.5), foot + Vector2(5.0, -0.5), 1.2, Palette.paper)
		bar(stand + Vector2(-4.0, 5.0), stand + Vector2(4.0, 5.0), 1.2, Palette.paper)
	if there.goes == GoesRound.Goes.SPENT:
		return
	if there.goes == GoesRound.Goes.AWAY or there.is_flying():
		_draw_edge_of(there.at.y, there.way, there.goes == GoesRound.Goes.AWAY, there.at.x, seen)
	if there.goes == GoesRound.Goes.AWAY or not seen.has_point(there.at):
		return
	if there.is_flying():
		for i: int in 5:
			var back := there.at - Vector2(there.way * (7.0 + i * 9.0), 0.0)
			bar(back, back - Vector2(there.way * 5.0, 0.0), 2.2 - i * 0.4, Palette.paper)
	var turn := seconds * 3.0 if there.is_flying() else 0.3
	for k: int in 2:
		square(there.at, 5.2, turn + k * PI * 0.25, Palette.ink)
	for k: int in 2:
		square(there.at, 4.2, turn + k * PI * 0.25, Palette.paper)


## Where it will come in: at the edge of the picture, at its height, a light that beats faster
## the nearer it is.
func _draw_edge_of(y: float, way: int, away: bool, x: float, seen: Rect2) -> void:
	var frame := design.shown(0.0)
	var edge := frame.position.x + 5.0 if way > 0 else frame.end.x - 5.0
	if y < seen.position.y or y > seen.end.y:
		return
	var off := (edge - x) * way
	if not away and off < 0.0:
		return
	var near := 0.2 if away else clampf(1.0 - off / 500.0, 0.2, 1.0)
	if fposmod(seconds * lerpf(3.0, 9.0, near), 1.0) > 0.6:
		return
	for i: int in 3:
		var tip := Vector2(edge + way * i * 5.0, y)
		bar(tip + Vector2(-way * 4.0, -5.0), tip, 1.7, Palette.paper)
		bar(tip + Vector2(-way * 4.0, 5.0), tip, 1.7, Palette.paper)

