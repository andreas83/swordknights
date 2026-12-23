class_name ChinaScroll
extends Node2D
## The scroll: paper, mountains, cliffs, pines, grass and birds.
##
## Two thirds of it is nothing, and that is the picture (docs/art-direction.md, "China,
## 2014"). Near is dark, far is pale, no line is ruled. The grass is drawn every frame,
## because the grass is how the wind is seen (Gust).

const SCROLL := preload("res://themes/china/scroll.gdshader")
const CLIFF := preload("res://themes/china/cliff.gdshader")
const TILE := 16.0
const REACH := 4096.0
const FLARE := 14.0
const BLADE_STEP := 4.6

var design: WorldDesign
## How the grass leans: -1 to 1, set by the gusts of the level.
var lean := 0.0

var _paper: Node2D
var _sheet: ShaderMaterial
var _grass: Node2D
var _birds: Node2D
## Runs of floor: {x0, x1, y} in cells, x1 the last.
var _runs: Array[Dictionary] = []
var _seconds := 0.0
## {at, phase, scared}
var _flock: Array[Dictionary] = []


func setup(for_design: WorldDesign) -> void:
	design = for_design
	_runs = _find_runs()
	_sheet = _material(SCROLL)
	_sheet.set_shader_parameter("home", (float(design.level.data.spawn_point.y) + 1.0) * TILE)
	_paper = design.painter("Paper", WorldDesign.BACKDROP_Z, func(on: Node2D) -> void:
		on.draw_rect(Rect2(-600.0, -500.0, 1200.0, 1000.0), Color.WHITE))
	_paper.material = _sheet
	var cliffs := design.painter("Cliffs", WorldDesign.TERRAIN_Z, _draw_cliffs)
	cliffs.material = _material(CLIFF)
	design.painter("Pines", WorldDesign.TERRAIN_Z - 1, _draw_pines)
	_grass = design.painter("Grass", WorldDesign.TERRAIN_Z + 1, _draw_grass)
	_birds = design.painter("Birds", WorldDesign.BACKDROP_Z + 1, _draw_birds)
	var from := Vector2(design.level.data.spawn_point) * TILE
	for i: int in 9:
		_flock.append({"at": from + Vector2(70.0 + 17.0 * i + 9.0 * (i % 3),
			-58.0 - 9.0 * float((i * 5) % 4)), "phase": float(i) * 1.7, "scared": 0.0})


func _material(shader: Shader) -> ShaderMaterial:
	var out := ShaderMaterial.new()
	out.shader = shader
	out.set_shader_parameter("paper", Palette.paper)
	out.set_shader_parameter("ink", Palette.ink)
	out.set_shader_parameter("wash", Palette.shadow_warm)
	return out


func _find_runs() -> Array[Dictionary]:
	var data := design.level.data
	var out: Array[Dictionary] = []
	for y: int in data.rows:
		var from := -1
		for x: int in data.cols + 1:
			var top := x < data.cols and data.is_solid(x, y) and not data.is_solid(x, y - 1)
			if top and from < 0:
				from = x
			elif not top and from >= 0:
				out.append({"x0": from, "x1": x - 1, "y": y})
				from = -1
	return out


## Something fell, over there.
func startle(at: Vector2) -> void:
	for bird: Dictionary in _flock:
		if (bird["at"] as Vector2).distance_to(at) < 420.0:
			bird["scared"] = 1.0


func _process(delta: float) -> void:
	_seconds += delta
	var seen := design.shown(0.0)
	_paper.position = seen.get_center()
	_sheet.set_shader_parameter("cam", seen.get_center())
	_sheet.set_shader_parameter("view", seen.size)
	_sheet.set_shader_parameter("seconds", _seconds)
	for bird: Dictionary in _flock:
		var scared: float = bird["scared"]
		bird["at"] += Vector2(5.0 + 95.0 * scared, sin(_seconds * 0.7 + bird["phase"]) * 1.5
			- 34.0 * scared) * delta
		bird["scared"] = maxf(0.0, scared - delta * 0.3)
		# There are always birds, a little ahead of him.
		if (bird["at"] as Vector2).x > seen.end.x + 60.0 and scared <= 0.0:
			bird["at"] = Vector2(seen.position.x - 20.0 - 13.0 * bird["phase"],
				seen.position.y + 20.0 + 4.0 * bird["phase"])
	_grass.queue_redraw()
	_birds.queue_redraw()


## --- drawing -----------------------------------------------------------------

func _draw_cliffs(on: Node2D) -> void:
	for run: Dictionary in _runs:
		var x0 := float(run["x0"]) * TILE - FLARE
		var x1 := float(run["x1"] + 1) * TILE + FLARE
		var y := float(run["y"]) * TILE
		var wide := (x1 - x0) / REACH
		var deep := 140.0
		on.draw_polygon(PackedVector2Array([Vector2(x0, y - 2.0), Vector2(x1, y - 2.0),
			Vector2(x1, y + deep), Vector2(x0, y + deep)]),
			PackedColorArray([Color(0.0, wide, 0.0), Color(wide, 0.0, 0.0),
				Color(wide, 0.0, 0.0), Color(0.0, wide, 0.0)]),
			PackedVector2Array([Vector2(x0, -2.0), Vector2(x1, -2.0), Vector2(x1, deep),
				Vector2(x0, deep)]))


## Dark near, pale behind: a tree on every long enough piece of ground, and a branch of one
## wherever the level has a one-way floor.
func _draw_pines(on: Node2D) -> void:
	for run: Dictionary in _runs:
		var wide: int = run["x1"] - run["x0"] + 1
		if wide < 9:
			continue
		var seed_here := int(run["x0"]) * 7 + 3
		var foot := Vector2((float(run["x0"]) + wide * (0.2 + 0.1 * float(seed_here % 3))) * TILE,
			float(run["y"]) * TILE + 1.0)
		pine(on, foot, 58.0 + float(seed_here % 5) * 7.0, 1.0 if seed_here % 2 == 0 else -1.0,
			0.42, seed_here)
		pine(on, Vector2((float(run["x1"]) - 1.4) * TILE, foot.y), 40.0, -1.0, 0.8, seed_here + 5)
	var data := design.level.data
	for y: int in data.rows:
		var from := -1
		for x: int in data.cols + 1:
			var here := x < data.cols and data.kind_at(x, y) == Tiles.Kind.PLATFORM
			if here and from < 0:
				from = x
			elif not here and from >= 0:
				_branch(on, from, x - 1, y)
				from = -1


func _branch(on: Node2D, x0: int, x1: int, y: int) -> void:
	var from := Vector2(x0 * TILE, y * TILE + 2.0)
	var to := Vector2((x1 + 1) * TILE, y * TILE + 2.0)
	var points := PackedVector2Array()
	for i: int in 13:
		var t := float(i) / 12.0
		points.append(from.lerp(to, t) + Vector2(0.0, sin(t * 9.0 + x0) * 0.8))
	brush(on, points, 3.2, Palette.ink, 0.45)
	for i: int in 3:
		_needles(on, from.lerp(to, 0.18 + 0.32 * i), 9.0, Palette.ink, x0 + i)


## One stroke, thick where the brush was pressed.
static func brush(on: CanvasItem, points: PackedVector2Array, wide: float, tone: Color,
		taper: float) -> void:
	for i: int in points.size() - 1:
		var t := float(i) / float(points.size() - 1)
		var r := wide * (1.0 - taper * t) * (0.9 + 0.2 * sin(float(i) * 2.3))
		on.draw_line(points[i], points[i + 1], tone, maxf(r, 0.4))
		on.draw_circle(points[i], maxf(r * 0.5, 0.2), tone)


static func pine(on: CanvasItem, foot: Vector2, size: float, side: float, dark: float,
		seed_value: int) -> void:
	var tone := Palette.paper.lerp(Palette.ink, dark)
	var points := PackedVector2Array()
	for i: int in 9:
		var t := float(i) / 8.0
		points.append(foot + Vector2(side * size * (0.26 * t + 0.10 * sin(t * 7.0)), -size * t))
	brush(on, points, size * 0.09, tone, 0.75)
	for k: int in 6:
		var t := 0.34 + float(k) * 0.125
		var from := points[roundi(t * 8.0)]
		var way := side if k % 2 == 1 else -side
		var reach := size * (0.32 + 0.14 * fposmod(sin(float(seed_value + k) * 5.1) * 9.7, 1.0)) \
			* (1.25 - t * 0.6)
		on.draw_line(from, from + Vector2(way * reach, -size * 0.04), tone, size * 0.03)
		for i: int in 3:
			_needles(on, from + Vector2(way * reach * (0.4 + 0.3 * i), -size * 0.03),
				size * 0.13, tone, seed_value + k * 3 + i)


static func _needles(on: CanvasItem, at: Vector2, size: float, tone: Color,
		seed_value: int) -> void:
	for i: int in 15:
		var a := -PI * (0.04 + 0.92 * float(i) / 14.0)
		var long := size * (0.55 + 0.45 * fposmod(sin(float(seed_value * 31 + i) * 12.9) * 43.7, 1.0))
		var from := at + Vector2(cos(a) * size * 0.45, 0.0)
		on.draw_line(from, from + Vector2(cos(a), sin(a) * 0.62) * long, tone, 0.5)


func _draw_grass(on: Node2D) -> void:
	var seen := design.shown()
	for run: Dictionary in _runs:
		var y := float(run["y"]) * TILE
		var from := maxf(float(run["x0"]) * TILE, seen.position.x)
		var to := minf(float(run["x1"] + 1) * TILE, seen.end.x)
		if y < seen.position.y - 20.0 or y > seen.end.y + 20.0:
			continue
		for i: int in range(ceili(from / BLADE_STEP), floori(to / BLADE_STEP)):
			var die := fposmod(sin(float(i) * 78.233) * 437.58, 1.0)
			if die < 0.25:
				continue
			var x := float(i) * BLADE_STEP + die * 3.0
			var tall := 3.0 + 5.0 * die
			var sway := 0.22 * sin(_seconds * 1.4 + x * 0.05) + lean * (1.15 + 0.2 * sin(
				_seconds * 17.0 + x * 0.3))
			var tip := Vector2(x + tall * (0.35 + sway), y - tall * (1.0 - 0.42 * absf(lean)))
			on.draw_polyline(PackedVector2Array([Vector2(x, y + 1.0),
				Vector2(x + tall * sway * 0.3, y - tall * 0.55), tip]),
				Palette.with_alpha(Palette.shadow_deep, 0.45 + 0.4 * die), 0.6)


func _draw_birds(on: Node2D) -> void:
	for bird: Dictionary in _flock:
		var at: Vector2 = bird["at"]
		var up := 1.6 + 1.7 * sin(_seconds * (3.0 + 9.0 * float(bird["scared"])) + bird["phase"])
		on.draw_polyline(PackedVector2Array([at + Vector2(-4.0, -up), at + Vector2(-1.4, -up * 0.5),
			at, at + Vector2(1.4, -up * 0.5), at + Vector2(4.0, -up)]), Palette.shadow_deep, 0.8)
