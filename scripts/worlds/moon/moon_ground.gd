class_name MoonGround
extends Node2D
## A place on the Moon: the space over it, the rock, and the things that build themselves as
## somebody comes near. The level names its place, `;! sheet sea`, and one of these draws it
## (docs/journey.md, "Its six parts, on the Moon"). What all of them share is here.
##
## Rock is whatever hangs together with an edge of the level, or is large, and always there. Any
## other stone, and every one-way floor, is made of cubes that arrive: far off they drift, near him
## they are a wall. They are whole before he can reach them (WHOLE_AT), and they are stone the
## whole time, so what is drawn late is never what holds him up.
##
## White is solid. What stands behind is only edges, or a few grains, and that is the whole
## difference between a thing to stand on and a thing to look at (docs/art-direction.md,
## "The Moon, 3000").

const SPACE := preload("res://themes/moon/space.gdshader")
const DUST := preload("res://themes/moon/dust.gdshader")
const ONE_BIT := preload("res://themes/moon/one_bit.gdshader")
const TILE := 16.0
## Whole when he is this near, in world units, and scattered beyond the other.
const WHOLE_AT := 132.0
const LOOSE_AT := 215.0
const ISLAND := 40
## Rock is drawn this many tiles deep; what is under that no light reaches.
const DEEP := 7
## Rock turned away from the one light starts this many tiles down in the dark.
const TURNED_AWAY := 1.1
## Depths are handed to the shader in a colour, as parts of this many units.
const DEPTHS := 128.0
const PASS_Z := 900

var design: WorldDesign
## What the voice says on the way in, and what Gerald says on the way out.
var greeting: Array[String] = []
var farewell: Array[String] = ["I GO ON.", "FOLLOW ME."]
## How far over his resting place the frame sits.
var rise := 26.0
## A place that goes up or down: the frame stands still in both directions.
var tall := false
## Which way it goes, there: -1 up, 1 down.
var heading := -1
var seconds := 0.0
## What he leaves in the dust, and what flies up from it.
var trace: MoonTrace

var _home := Vector2.ZERO
var _space: Node2D
var _sheet: ShaderMaterial
var _pass: Node2D
var _cubes: Node2D
## Cells of stone that is not rock.
var _built: Array[Vector2i] = []
## Cells of rock, each with its depth in tiles.
var _rock := {}
## The squares of this frame's cubes, until they are drawn.
var _corners := PackedVector2Array()
var _tones := PackedColorArray()
var _order := PackedInt32Array()
## What moves with the frame, at a part of its pace: {node, part}.
var _far: Array[Dictionary] = []


## The place a level asks for.
static func of(level: AsciiLevel) -> MoonGround:
	var words: PackedStringArray = level.directive("sheet").get("args", PackedStringArray())
	match words[0] if words.size() == 1 else "":
		"sea":
			return SeaGround.new()
		"shaft":
			return ShaftGround.new()
		"evening":
			return EveningGround.new()
		"far":
			return FarGround.new()
		"last":
			return LastGround.new()
		_:
			return PlainGround.new()


## Whether the journey ends behind this level's mirror: `;! sheet peak ends=1`.
static func is_the_end(level: AsciiLevel) -> bool:
	return (level.directive("sheet").get("params", {}) as Dictionary).has("ends")


func setup(for_design: WorldDesign) -> void:
	design = for_design
	_home = Vector2(0.0, (design.level.data.spawn_point.y + 1.0) * TILE)
	_sheet = ShaderMaterial.new()
	_sheet.shader = SPACE
	_space = _cover("Space", WorldDesign.BACKDROP_Z, _sheet)
	_sort_the_stone()
	var rock := design.painter("Dust", WorldDesign.TERRAIN_Z, _draw_rock)
	rock.material = dust()
	_cubes = design.painter("Cubes", WorldDesign.TERRAIN_Z, _draw_cubes)
	trace = MoonTrace.new()
	trace.name = "Trace"
	trace.ground = self
	trace.z_index = WorldDesign.TERRAIN_Z + 1
	design.add_child(trace)
	paint()
	var last := ShaderMaterial.new()
	last.shader = ONE_BIT
	_pass = _cover("OneBit", PASS_Z, last)


## --- for a place to answer -------------------------------------------------------

## Everything that stands in this place and nowhere else.
func paint() -> void:
	pass


## Once a drawn frame.
func live(_delta: float) -> void:
	pass


## Somebody died, over there.
func startle(at: Vector2) -> void:
	trace.ring(at)


## Whether something here is carrying him up through the air now.
func is_lifted() -> bool:
	return false


## Somebody came down at `feet`, `fell` units a second, on something that is not rock.
func splash(_feet: Vector2, _fell: float) -> void:
	pass


## Whether the ground at a cell takes a print: dust does and a cube does not.
func is_dust(cell: Vector2i) -> bool:
	return _rock.has(cell)


## --- what they share --------------------------------------------------------------

func _cover(called: String, z: int, with: ShaderMaterial) -> Node2D:
	var node := design.painter(called, z, func(on: Node2D) -> void:
		on.draw_rect(Rect2(-700.0, -500.0, 1400.0, 1000.0), Color.WHITE))
	node.material = with
	return node


static func dust() -> ShaderMaterial:
	var out := ShaderMaterial.new()
	out.shader = DUST
	return out


## A number between 0 and 1 that is always the same for the same `at`.
static func die(at: float) -> float:
	return fposmod(sin(at * 78.233) * 43758.5453, 1.0)


func space(called: String, value: Variant) -> void:
	_sheet.set_shader_parameter(called, value)


## 0 far off, 1 whole, for a thing at `at`.
func arrived(at: Vector2) -> float:
	var off := design.game.player.position.distance_to(at)
	return clampf(1.0 - (off - WHOLE_AT) / (LOOSE_AT - WHOLE_AT), 0.0, 1.0)


## Something behind it all that moves with the frame, at `part` of its pace: 0 stands in the
## level, 1 on the screen. Its own zero is the foot of the first step he takes.
func behind(called: String, part: float, draw_with: Callable) -> Node2D:
	var node := design.painter(called, WorldDesign.BACKDROP_Z + 1, draw_with)
	_far.append({"node": node, "part": part})
	return node


func _process(delta: float) -> void:
	seconds += delta
	var seen := design.shown(0.0)
	var middle := seen.get_center()
	_space.position = middle
	_pass.position = middle
	_sheet.set_shader_parameter("cam", middle)
	_sheet.set_shader_parameter("view", seen.size)
	_sheet.set_shader_parameter("seconds", seconds)
	for far: Dictionary in _far:
		(far["node"] as Node2D).position = _home.lerp(middle, float(far["part"]))
	_cubes.queue_redraw()
	live(delta)


## Inside the Moon there is no sky: from this row down everything stands before the back wall
## of a cave, where only a few grains catch what light there is, and which is gone at the foot
## of the level, where nothing is.
func close_the_caves(row: float, bright: float, void_rows: float = 9.0) -> void:
	var size := design.level.world_size()
	var foot := size.y - void_rows * TILE
	var wall := design.painter("Caves", WorldDesign.BACKDROP_Z + 2, func(on: Node2D) -> void:
		quad(on, Rect2(-900.0, row * TILE, size.x + 1800.0, foot - row * TILE), 0.1, 0.1, bright)
		on.draw_rect(Rect2(-900.0, foot, size.x + 1800.0, 900.0), Palette.ink))
	wall.material = dust()


## Columns the Moon stands on, far back in a cave between two heights: thick at both ends,
## seen by a little of the light on their left side.
func pillars(called: String, part: float, box: Rect2, every: float, bright: float) -> void:
	var on_them := func(on: Node2D) -> void:
		var points := PackedVector2Array()
		var tones := PackedColorArray()
		var order := PackedInt32Array()
		var x := box.position.x
		while x < box.end.x:
			var wide := every * (0.12 + 0.16 * die(x + 0.3))
			for i: int in 13:
				var t := i / 12.0
				var out := wide * (0.62 + 1.5 * pow(absf(t - 0.5) * 2.0, 3.0)) + 1.6 * sin(t * 17.0 + x)
				var at := Vector2(x + 5.0 * sin(t * 3.0 + x), lerpf(box.position.y, box.end.y, t))
				points.append_array(PackedVector2Array([at - Vector2(out, 0.0),
					at + Vector2(out, 0.0)]))
				tones.append_array(PackedColorArray([Color(0.0, 1.0, bright),
					Color(0.85, 1.0, bright)]))
				if i > 0:
					var last := points.size() - 1
					order.append_array(PackedInt32Array([last - 3, last - 2, last, last - 3, last,
						last - 1]))
			x += every * (0.7 + 0.6 * die(x))
		RenderingServer.canvas_item_add_triangle_array(on.get_canvas_item(), order, points,
			tones, points)
	var node := behind(called, part, on_them)
	node.z_index = WorldDesign.BACKDROP_Z + 2
	node.material = dust()


## A piece for the dust shader to fill: `deep` parts of the light gone at its top and its foot.
func quad(on: Node2D, box: Rect2, top: float, foot: float, light: float) -> void:
	var points := PackedVector2Array([box.position, Vector2(box.end.x, box.position.y), box.end,
		Vector2(box.position.x, box.end.y)])
	on.draw_polygon(points, PackedColorArray([Color(top, 1.0, light), Color(top, 1.0, light),
		Color(foot, 1.0, light), Color(foot, 1.0, light)]), points)


## --- rock and cubes ---------------------------------------------------------------

## Rock is what hangs together in a lump; what is no more than ISLAND cells builds itself.
func _sort_the_stone() -> void:
	var data := design.level.data
	var seen := {}
	for y: int in data.rows:
		for x: int in data.cols:
			if seen.has(Vector2i(x, y)) or not data.is_solid(x, y):
				continue
			var lump: Array[Vector2i] = [Vector2i(x, y)]
			seen[lump[0]] = true
			var at := 0
			var held := false
			while at < lump.size():
				var cell := lump[at]
				at += 1
				held = held or cell.x == 0 or cell.y == 0 or cell.x == data.cols - 1 \
					or cell.y == data.rows - 1
				for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
					var next := cell + step
					if not seen.has(next) and not _is_outside(next) and data.is_solid(next.x, next.y):
						seen[next] = true
						lump.append(next)
			if held or lump.size() > ISLAND:
				for cell: Vector2i in lump:
					_rock[cell] = 0.0
	for y: int in data.rows:
		for x: int in data.cols:
			var kind := data.kind_at(x, y)
			if kind == Tiles.Kind.PLATFORM or (kind == Tiles.Kind.SOLID
					and not _rock.has(Vector2i(x, y))):
				_built.append(Vector2i(x, y))
	_measure()


## How deep in the rock each cell is: from above and from the left, where the light is, or
## from the two sides it does not reach.
func _measure() -> void:
	var cells := _rock.keys()
	cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return a.y < b.y or (a.y == b.y and a.x < b.x))
	for cell: Vector2i in cells:
		_rock[cell] = 1.0 + minf(_depth_at(cell + Vector2i.UP), _depth_at(cell + Vector2i.LEFT))
	cells.reverse()
	for cell: Vector2i in cells:
		var turned := minf(_far_side(cell + Vector2i.DOWN), _far_side(cell + Vector2i.RIGHT))
		_rock[cell] = minf(float(_rock[cell]), 1.0 + turned)


func _depth_at(cell: Vector2i) -> float:
	return float(_rock.get(cell, DEEP if _is_outside(cell) else 0))


func _far_side(cell: Vector2i) -> float:
	return float(_rock.get(cell, DEEP if _is_outside(cell) else TURNED_AWAY))


func _is_outside(cell: Vector2i) -> bool:
	var data := design.level.data
	return cell.x < 0 or cell.y < 0 or cell.x >= data.cols or cell.y >= data.rows


## The depth of a corner between four cells, in units.
func _corner(x: int, y: int) -> float:
	var least := float(DEEP)
	for cell: Vector2i in [Vector2i(x - 1, y - 1), Vector2i(x, y - 1), Vector2i(x - 1, y),
			Vector2i(x, y)]:
		if _rock.has(cell):
			least = minf(least, float(_rock[cell]))
		elif not _is_outside(cell):
			# Air over it or to the left of it is where the light comes from.
			least = minf(least, 0.0 if cell.y < y or cell.x < x else TURNED_AWAY)
	return least * TILE


func _draw_rock(on: Node2D) -> void:
	var points := PackedVector2Array()
	var tones := PackedColorArray()
	var order := PackedInt32Array()
	for cell: Vector2i in _rock:
		if float(_rock[cell]) > DEEP:
			continue
		var from := points.size()
		var over := _over(cell)
		for corner: Vector2i in [cell, cell + Vector2i(1, 0), cell + Vector2i(1, 1),
				cell + Vector2i(0, 1)]:
			points.append(Vector2(corner) * TILE)
			tones.append(Color(_corner(corner.x, corner.y) / DEPTHS,
				(over + corner.y - cell.y) * TILE / DEPTHS, 1.0))
		order.append_array(PackedInt32Array([from, from + 1, from + 2, from, from + 2, from + 3]))
	if not order.is_empty():
		RenderingServer.canvas_item_add_triangle_array(on.get_canvas_item(), order, points,
			tones, points)


## How many tiles of rock are over this one, up to the level ground they carry; so many that
## nobody looks for a crater, when there are more than three.
func _over(cell: Vector2i) -> int:
	for up: int in 4:
		var over := cell + Vector2i(0, -up - 1)
		if not _rock.has(over):
			return 7 if _is_outside(over) else up
	return 7


func _draw_cubes(on: Node2D) -> void:
	var seen := design.shown(60.0)
	for cell: Vector2i in _built:
		var middle := (Vector2(cell) + Vector2(0.5, 0.5)) * TILE
		if seen.has_point(middle):
			stone(cell, arrived(middle), design.level.data.is_solid(cell.x, cell.y))
	flush(on)


## A cell of built stone, four small cubes, or two for a floor one can jump up through.
func stone(cell: Vector2i, here: float, whole: bool) -> void:
	for i: int in 2:
		for j: int in (2 if whole else 1):
			var small := TILE / 2.0
			var home := Vector2(cell) * TILE + Vector2(i + 0.5, j + 0.5) * small
			cube(home, small, here, cell.x * 7 + cell.y * 13 + i * 3 + j, true)


## One cube on its way to `home`. `solid` ones are white, the others only edges. They are kept
## until flush(), so that all of them are one draw call however many there are.
func cube(home: Vector2, size: float, here: float, seed_value: int, solid: bool) -> void:
	var luck := fposmod(sin(float(seed_value) * 12.9898) * 43758.5, 1.0)
	var second := fposmod(luck * 17.31, 1.0)
	var t := clampf(here * 1.6 - luck * 0.6, 0.0, 1.0)
	var away := 1.0 - t * t * (3.0 - 2.0 * t)
	var off := Vector2(cos(luck * TAU + seconds * 0.3), sin(second * TAU + seconds * 0.23)) \
		* away * (20.0 + 34.0 * second)
	var turn := away * (luck * 5.0 + seconds * (0.4 + second))
	var half := size * 0.5 * (1.0 - 0.35 * away)
	square(home + off, half, turn, Palette.ink if solid else Palette.paper)
	square(home + off, half - (0.7 if solid else 0.5), turn,
		Palette.paper if solid else Palette.ink)


func square(middle: Vector2, half: float, turn: float, tone: Color) -> void:
	var from := _corners.size()
	var a := Vector2(half, half).rotated(turn)
	var b := Vector2(-half, half).rotated(turn)
	_corners.append_array(PackedVector2Array([middle + a, middle + b, middle - a, middle - b]))
	_tones.append_array(PackedColorArray([tone, tone, tone, tone]))
	_order.append_array(PackedInt32Array([from, from + 1, from + 2, from, from + 2, from + 3]))


## A line, for flush() as well.
func bar(a: Vector2, b: Vector2, wide: float, tone: Color) -> void:
	var side := (b - a).normalized().orthogonal() * wide * 0.5
	var from := _corners.size()
	_corners.append_array(PackedVector2Array([a - side, a + side, b + side, b - side]))
	_tones.append_array(PackedColorArray([tone, tone, tone, tone]))
	_order.append_array(PackedInt32Array([from, from + 1, from + 2, from, from + 2, from + 3]))


func flush(on: Node2D) -> void:
	if not _order.is_empty():
		RenderingServer.canvas_item_add_triangle_array(on.get_canvas_item(), _order, _corners,
			_tones)
	_corners.clear()
	_tones.clear()
	_order.clear()


## --- for a place to draw with -------------------------------------------------------

## Runs of floor: {x0, x1, y} in cells, x1 the last.
func floors() -> Array[Dictionary]:
	var data := design.level.data
	var out: Array[Dictionary] = []
	for y: int in range(1, data.rows):
		var from := -1
		for x: int in data.cols + 1:
			var here := _rock.has(Vector2i(x, y)) and not data.is_solid(x, y - 1)
			if here and from < 0:
				from = x
			elif not here and from >= 0:
				out.append({"x0": from, "x1": x - 1, "y": y})
				from = -1
	return out


## The height of the floor under `x`, looked for from row `from` down; INF over a hole.
func floor_under(x: float, from: int = 0) -> float:
	var data := design.level.data
	var column := floori(x / TILE)
	for y: int in range(maxi(from, 0), data.rows):
		if data.is_solid(column, y) or data.kind_at(column, y) == Tiles.Kind.PLATFORM:
			return y * TILE
	return INF


## Hills far off: a few grains of light on them, more at the crest, and nothing under it. A
## `shape` answers an x with a height; `bright` is how many grains, 0 to 1.
func hills(on: Node2D, from: float, to: float, base: float, shape: Callable,
		bright: float) -> void:
	var points := PackedVector2Array()
	var tones := PackedColorArray()
	var order := PackedInt32Array()
	var many := ceili((to - from) / 7.0)
	for i: int in many + 1:
		var x := lerpf(from, to, float(i) / many)
		points.append_array(PackedVector2Array([Vector2(x, base - float(shape.call(x))),
			Vector2(x, 5.0)]))
		tones.append_array(PackedColorArray([Color(0.0, 1.0, bright), Color(0.8, 1.0, bright)]))
		if i > 0:
			var at := i * 2
			order.append_array(PackedInt32Array([at - 2, at, at + 1, at - 2, at + 1, at - 1]))
	RenderingServer.canvas_item_add_triangle_array(on.get_canvas_item(), order, points, tones,
		points)


## A stone that lies about: white where the light falls on it, and its long shadow.
static func pebble(on: Daub, at: Vector2, size: float) -> void:
	on.piece(at + Vector2(-size * 0.4, 0.6), at + Vector2(size * 0.8, -size * 0.2),
		at + Vector2(size * 4.2, 1.2), at + Vector2(size * 2.4, 2.4), Palette.ink)
	on.dab(at + Vector2(0.0, -size * 0.35), Vector2(size * 1.14, size * 0.84), Palette.ink)
	on.dab(at + Vector2(-size * 0.12, -size * 0.42), Vector2(size * 0.86, size * 0.58),
		Palette.paper)


## A line of any thickness into dried paint.
static func line(on: Daub, a: Vector2, b: Vector2, wide: float, tone: Color) -> void:
	var side := (b - a).normalized().orthogonal() * wide * 0.5
	on.piece(a - side, a + side, b + side, b - side, tone)


## A painter's dried paint at depth `z`.
func dried(called: String, z: int) -> Daub:
	var out := Daub.new()
	out.name = called
	out.z_index = z
	design.add_child(out)
	return out
