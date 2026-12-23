class_name MoonGround
extends Node2D
## The Moon: space, dust, and the things that build themselves as somebody comes near.
##
## What stands on the bottom of the level is ground, and always there. Any other stone, and
## every one-way floor, is made of cubes that arrive: far off they drift, near him they are
## a wall. They are whole before he can reach them (WHOLE_AT), and they are stone the whole
## time, so what is drawn late is never what holds him up.
##
## White is solid. The arches behind are only edges, and that is the whole difference
## between a thing to stand on and a thing to look at (docs/art-direction.md, "The Moon,
## 3000").

const SPACE := preload("res://themes/moon/space.gdshader")
const DUST := preload("res://themes/moon/dust.gdshader")
const ONE_BIT := preload("res://themes/moon/one_bit.gdshader")
const TILE := 16.0
## Whole when he is this near, in world units, and scattered beyond the other.
const WHOLE_AT := 132.0
const LOOSE_AT := 215.0
const DEEP := 200.0
const PASS_Z := 900

var design: WorldDesign

var _space: Node2D
var _sheet: ShaderMaterial
var _pass: Node2D
var _cubes: Node2D
var _arches: Node2D
var _seconds := 0.0
## Cells of stone that is not ground.
var _built: Array[Vector2i] = []


func setup(for_design: WorldDesign) -> void:
	design = for_design
	_sheet = ShaderMaterial.new()
	_sheet.shader = SPACE
	_space = _cover("Space", WorldDesign.BACKDROP_Z, _sheet)
	_find_cubes()
	var dust := design.painter("Dust", WorldDesign.TERRAIN_Z, _draw_dust)
	var material := ShaderMaterial.new()
	material.shader = DUST
	dust.material = material
	design.painter("Lip", WorldDesign.TERRAIN_Z + 1, _draw_lip)
	_arches = design.painter("Arches", WorldDesign.TERRAIN_Z - 1, _draw_arches)
	_cubes = design.painter("Cubes", WorldDesign.TERRAIN_Z, _draw_cubes)
	var last := ShaderMaterial.new()
	last.shader = ONE_BIT
	_pass = _cover("OneBit", PASS_Z, last)


func _cover(called: String, z: int, with: ShaderMaterial) -> Node2D:
	var node := design.painter(called, z, func(on: Node2D) -> void:
		on.draw_rect(Rect2(-700.0, -500.0, 1400.0, 1000.0), Color.WHITE))
	node.material = with
	return node


func _find_cubes() -> void:
	var data := design.level.data
	for x: int in data.cols:
		var on_ground := true
		for y: int in range(data.rows - 1, -1, -1):
			var kind := data.kind_at(x, y)
			on_ground = on_ground and kind == Tiles.Kind.SOLID
			if kind == Tiles.Kind.PLATFORM or (kind == Tiles.Kind.SOLID and not on_ground):
				_built.append(Vector2i(x, y))


## 0 far off, 1 whole, for a thing at `at`.
func arrived(at: Vector2) -> float:
	var off := design.game.player.position.distance_to(at)
	return clampf(1.0 - (off - WHOLE_AT) / (LOOSE_AT - WHOLE_AT), 0.0, 1.0)


func _process(delta: float) -> void:
	_seconds += delta
	var seen := design.shown(0.0)
	_space.position = seen.get_center()
	_pass.position = seen.get_center()
	_sheet.set_shader_parameter("cam", seen.get_center())
	_sheet.set_shader_parameter("view", seen.size)
	_sheet.set_shader_parameter("seconds", _seconds)
	_cubes.queue_redraw()
	_arches.queue_redraw()


## --- drawing -----------------------------------------------------------------

func _tops() -> Array[Dictionary]:
	var data := design.level.data
	var out: Array[Dictionary] = []
	var from := -1
	var row := -1
	for x: int in data.cols + 1:
		var top := -1
		if x < data.cols:
			var y := data.rows
			while y > 0 and data.is_solid(x, y - 1):
				y -= 1
			top = y if y < data.rows else -1
		if top != row:
			if from >= 0 and row >= 0:
				out.append({"x0": from, "x1": x, "y": row})
			from = x
			row = top
	return out


func _draw_dust(on: Node2D) -> void:
	for run: Dictionary in _tops():
		var x0 := float(run["x0"]) * TILE
		var x1 := float(run["x1"]) * TILE
		var y := float(run["y"]) * TILE
		on.draw_polygon(PackedVector2Array([Vector2(x0, y), Vector2(x1, y),
			Vector2(x1, y + DEEP), Vector2(x0, y + DEEP)]), PackedColorArray([Color.WHITE]),
			PackedVector2Array([Vector2(x0, 0.0), Vector2(x1, 0.0), Vector2(x1, DEEP),
				Vector2(x0, DEEP)]))


## Where one height meets another, a black seam, or a step would be white on white.
func _draw_lip(on: Node2D) -> void:
	var runs := _tops()
	for i: int in runs.size() - 1:
		if int(runs[i]["x1"]) != int(runs[i + 1]["x0"]):
			continue
		var x := float(runs[i]["x1"]) * TILE
		var low := maxf(float(runs[i]["y"]), float(runs[i + 1]["y"])) * TILE
		on.draw_line(Vector2(x, minf(float(runs[i]["y"]), float(runs[i + 1]["y"])) * TILE),
			Vector2(x, low + 40.0), Palette.ink, 1.6)


func _draw_cubes(on: Node2D) -> void:
	var seen := design.shown(60.0)
	for cell: Vector2i in _built:
		var middle := (Vector2(cell) + Vector2(0.5, 0.5)) * TILE
		if not seen.has_point(middle):
			continue
		var whole := design.level.data.is_solid(cell.x, cell.y)
		for i: int in 2:
			for j: int in (2 if whole else 1):
				var small := TILE / 2.0
				var home := Vector2(cell) * TILE + Vector2(i + 0.5, j + 0.5) * small
				cube(on, home, small, arrived(middle), cell.x * 7 + cell.y * 13 + i * 3 + j, true)


## One cube on its way to `home`. `solid` ones are white, the others only edges.
func cube(on: Node2D, home: Vector2, size: float, here: float, seed_value: int,
		solid: bool) -> void:
	var die := fposmod(sin(float(seed_value) * 12.9898) * 43758.5, 1.0)
	var second := fposmod(die * 17.31, 1.0)
	var t := clampf(here * 1.6 - die * 0.6, 0.0, 1.0)
	var away := 1.0 - t * t * (3.0 - 2.0 * t)
	var off := Vector2(cos(die * TAU + _seconds * 0.3), sin(second * TAU + _seconds * 0.23)) \
		* away * (20.0 + 34.0 * second)
	var turn := away * (die * 5.0 + _seconds * (0.4 + second))
	var half := size * 0.5 * (1.0 - 0.35 * away)
	on.draw_set_transform(home + off, turn)
	var box := Rect2(-half, -half, half * 2.0, half * 2.0)
	if solid:
		on.draw_rect(box, Palette.paper)
		on.draw_rect(box, Palette.ink, false, 0.7)
	else:
		on.draw_rect(box, Palette.ink)
		on.draw_rect(box, Palette.paper, false, 0.5)
	on.draw_set_transform(Vector2.ZERO)


## Gates that go nowhere, behind everything, one every so often along the ground.
func _draw_arches(on: Node2D) -> void:
	var seen := design.shown(60.0)
	var runs := _tops()
	for run: Dictionary in runs:
		var wide := (float(run["x1"]) - float(run["x0"])) * TILE
		if wide < 14.0 * TILE:
			continue
		var foot := Vector2((float(run["x0"]) * TILE) + wide * 0.6, float(run["y"]) * TILE)
		if absf(foot.x - seen.get_center().x) > seen.size.x * 0.5 + 90.0:
			continue
		for i: int in 19:
			var a := PI + PI * float(i) / 18.0
			var at := foot + Vector2(cos(a) * 58.0, sin(a) * 74.0 - 4.0)
			# The far leg never quite gets there.
			var here := arrived(at) * (1.0 if i < 12 else 0.62 - 0.04 * float(i - 12))
			cube(on, at, 9.5, here, i * 5 + int(run["x0"]), false)
