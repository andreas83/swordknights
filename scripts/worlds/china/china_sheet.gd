class_name ChinaSheet
extends Node2D
## A sheet of paper with one part of China on it. Every part is painted in the same ink by
## the same hand and composed anew (docs/journey.md, "What China settled"): the level names
## its sheet, `;! sheet river`, and one of these draws it.
##
## What they share is here: the paper that covers the view, the runs of floor the level
## has, one stroke of the brush, and the wind. A sheet answers paint(), and draws what
## never moves into Daubs: a long level is then a handful of draw calls and not a thousand
## (docs/feel.md; the owner's phone found out).

const TILE := 16.0
## Static ink is cut into pieces this wide, so that what is off the screen costs nothing.
const PIECE := 512.0
## The one colour there is besides blood (docs/art-direction.md, "China, 2014").
const ACCENT := "res://themes/china/accent.json"

var design: WorldDesign
## How the grass leans: -1 to 1, set by the gusts of the level.
var lean := 0.0
## Runs of floor: {x0, x1, y} in cells, x1 the last.
var runs: Array[Dictionary] = []
var seconds := 0.0
## The one red thing on a sheet, a seal's red: brighter than blood, and never wet.
var accent := Color.WHITE
## How far over the resting place the camera sits, for where this sheet has its horizon.
var rise := 24.0
## What Gerald says at the end of this part.
var farewell: Array[String] = ["IT IS QUIET HERE.", "THIS IS NOT MY HOME.",
	"I GO ON. FOLLOW ME."]

## What is thrown up and comes down again.
var motes: InkMotes

var _paper: Node2D
var _sheet: ShaderMaterial
## Everything thin that gives in the wind.
var _reeds: Array[InkReeds] = []
var _bunches: Dictionary = {}
## What lies further back than he does: {node, pace, rises}.
var _far: Array[Dictionary] = []
## Whatever moves, near and far, painted again in every frame.
var _life: WetInk
var _shock := Vector4(-9999.0, 0.0, 9.0, 0.0)


## The sheet a level asks for.
static func of(level: AsciiLevel) -> ChinaSheet:
	var words: PackedStringArray = level.directive("sheet").get("args", PackedStringArray())
	match words[0] if words.size() == 1 else "":
		"river":
			return RiverSheet.new()
		"bamboo":
			return BambooSheet.new()
		"scroll":
			return HangingSheet.new()
		"rain":
			return RainSheet.new()
		"snow":
			return SnowSheet.new()
	return ChinaScroll.new()


func setup(for_design: WorldDesign) -> void:
	design = for_design
	accent = red()
	runs = _find_runs()
	paint()
	motes = InkMotes.new()
	motes.z_index = WorldDesign.TERRAIN_Z + 1
	add_child(motes)


## --- for a sheet to answer ------------------------------------------------------

func paint() -> void:
	pass


## Something fell, over there.
func startle(at: Vector2) -> void:
	shake(at, 1.0)


## He came down on something at `at`, from high up when `hard` is near 1.
func land(at: Vector2, hard: float) -> void:
	shake(at, 0.35 + 0.4 * hard)


## What moves and nobody touches: painted anew into `_on` every frame, for who has asked for
## it with lively().
func live(_on: WetInk, _seen: Rect2) -> void:
	pass


## Where the frame may go, asked every drawn frame: anywhere in the level, unless a sheet
## has edges of its own.
func frame(_camera: GameCamera) -> void:
	pass


## --- what they share ---------------------------------------------------------------

func _process(delta: float) -> void:
	seconds += delta
	if _paper == null:
		return
	var seen := design.shown(0.0)
	_paper.position = seen.get_center()
	_sheet.set_shader_parameter("cam", seen.get_center())
	_sheet.set_shader_parameter("view", seen.size)
	_sheet.set_shader_parameter("seconds", seconds)
	for layer: Dictionary in _far:
		(layer["node"] as Node2D).position = _behind(seen, layer["pace"], layer["rises"])
	_sway(delta)
	motes.wind = lean * 70.0
	if _life != null:
		_life.wipe()
		live(_life, seen)


## Where a layer that goes past at `pace` of his own speed has to stand.
func _behind(seen: Rect2, pace: float, rises: float = 0.8) -> Vector2:
	var home := Vector2(design.level.data.spawn_point) * TILE
	return Vector2(seen.get_center().x - home.x, (seen.get_center().y - home.y) * rises) \
		* (1.0 - pace)


func _sway(delta: float) -> void:
	_shock.z += delta
	var him := design.game.player
	var feet := Vector3(him.position.x, him.position.y, him.velocity.x / Tuning.RUN_SPEED)
	for reeds: InkReeds in _reeds:
		reeds.blow(lean, seconds)
		reeds.stir(feet, _shock)


## Something goes through the grass from `at`: it lies down away from it, further and further.
func shake(at: Vector2, how_hard: float) -> void:
	_shock = Vector4(at.x, at.y, 0.0, how_hard)


## The thin things of one length of the level, at depth `z`: one draw call, and none off the
## screen.
func bunch(x: float, z: int) -> InkReeds:
	var which := Vector2i(floori(x / PIECE), z)
	if not _bunches.has(which):
		var made := InkReeds.new()
		made.z_index = z
		add_child(made)
		_bunches[which] = made
		_reeds.append(made)
	return _bunches[which]


## Ink that has dried further back than he is, and goes past him at `pace` (0 stands with the
## eye, 1 with the ground). It is laid out in its own measure: where it would be if he
## stood at the start. `rises` 0 is for what stands on something that is drawn in place, as a
## river's line is.
func afar(called: String, pace: float, rises: float = 0.8) -> Callable:
	var node := Node2D.new()
	node.name = called
	node.z_index = WorldDesign.BACKDROP_Z + 1
	add_child(node)
	_far.append({"node": node, "pace": pace, "rises": rises})
	var pieces := {}
	return func(x: float) -> Daub:
		var which := floori(x / PIECE)
		if not pieces.has(which):
			var daub := WetInk.new()
			node.add_child(daub)
			pieces[which] = daub
		return pieces[which]


## Asks for live(), at depth `z`.
func lively(z: int) -> void:
	_life = WetInk.new()
	_life.name = "Life"
	_life.z_index = z
	add_child(_life)


## The paper itself, behind everything and always over the whole view.
func cover(shader: Shader) -> void:
	_sheet = material_of(shader)
	_sheet.set_shader_parameter("home", (float(design.level.data.spawn_point.y) + 1.0) * TILE)
	_paper = design.painter("Paper", WorldDesign.BACKDROP_Z, func(on: Node2D) -> void:
		on.draw_rect(Rect2(-600.0, -500.0, 1200.0, 1000.0), Color.WHITE))
	_paper.material = _sheet


func material_of(shader: Shader) -> ShaderMaterial:
	var out := ShaderMaterial.new()
	out.shader = shader
	out.set_shader_parameter("paper", Palette.paper)
	out.set_shader_parameter("ink", Palette.ink)
	out.set_shader_parameter("wash", Palette.shadow_warm)
	return out


func _find_runs() -> Array[Dictionary]:
	return rows_where(func(data: AsciiLevel, x: int, y: int) -> bool:
		return data.is_solid(x, y) and not data.is_solid(x, y - 1))


## One-way floors, as runs.
func planks() -> Array[Dictionary]:
	return rows_where(func(data: AsciiLevel, x: int, y: int) -> bool:
		return data.kind_at(x, y) == Tiles.Kind.PLATFORM)


## Every unbroken piece of a row whose cells `holds` says yes to.
func rows_where(holds: Callable) -> Array[Dictionary]:
	var data := design.level.data
	var out: Array[Dictionary] = []
	for y: int in data.rows:
		var from := -1
		for x: int in data.cols + 1:
			var here: bool = x < data.cols and bool(holds.call(data, x, y))
			if here and from < 0:
				from = x
			elif not here and from >= 0:
				out.append({"x0": from, "x1": x - 1, "y": y})
				from = -1
	return out


## Ink that never moves, at depth `z`, in pieces: call the answer with an x to get the
## Daub that has it.
func dried(called: String, z: int) -> Callable:
	var over := design.painter(called, z, func(_on: Node2D) -> void: pass)
	var pieces := {}
	return func(x: float) -> Daub:
		var which := floori(x / PIECE)
		if not pieces.has(which):
			var daub := WetInk.new()
			over.add_child(daub)
			pieces[which] = daub
		return pieces[which]


## One stroke, thick where the brush was pressed.
static func brush(on: CanvasItem, points: PackedVector2Array, wide: float, tone: Color,
		taper: float) -> void:
	for i: int in points.size() - 1:
		var t := float(i) / float(points.size() - 1)
		var r := wide * (1.0 - taper * t) * (0.9 + 0.2 * sin(float(i) * 2.3))
		on.draw_line(points[i], points[i + 1], tone, maxf(r, 0.4))
		on.draw_circle(points[i], maxf(r * 0.5, 0.2), tone)


## The same stroke, dried: one ribbon with no seams, `from` wide at its start and `to` at
## its end.
static func stroke(on: Daub, points: PackedVector2Array, from: float, to: float,
		tone: Color) -> void:
	var last := points.size() - 1
	var before := Vector2.ZERO
	for i: int in last + 1:
		var way := (points[mini(i + 1, last)] - points[maxi(i - 1, 0)]).normalized()
		var press := 0.92 + 0.16 * sin(float(i) * 2.3 + points[0].x)
		var side := Vector2(-way.y, way.x) * maxf(0.2,
			lerpf(from, to, float(i) / maxf(1.0, last)) * press) * 0.5
		if i > 0:
			on.piece(points[i - 1] - before, points[i - 1] + before, points[i] + side,
				points[i] - side, tone)
		before = side


## The points of a stroke through `through`, without its corners.
static func curve(through: PackedVector2Array, steps: int = 5) -> PackedVector2Array:
	var out := PackedVector2Array()
	var last := through.size() - 1
	for i: int in last:
		for step: int in steps:
			out.append(through[i].cubic_interpolate(through[i + 1], through[maxi(i - 1, 0)],
				through[mini(i + 2, last)], float(step) / steps))
	out.append(through[last])
	return out


## A number between 0 and 1 that is always the same for the same `at`.
static func die(at: float) -> float:
	return fposmod(sin(at * 78.233) * 43758.5453, 1.0)


## What a painter signs with, pressed small into the paper: a frame, and a path that turns in
## it, which is no word.
static func seal(on: Daub, at: Vector2, size: float, tone: Color) -> void:
	on.piece(at, at + Vector2(size, 0.3), at + Vector2(size - 0.2, size),
		at + Vector2(0.2, size - 0.3), tone)
	var way := PackedVector2Array([Vector2(0.2, 0.82), Vector2(0.2, 0.2), Vector2(0.8, 0.2),
		Vector2(0.8, 0.8), Vector2(0.42, 0.8), Vector2(0.42, 0.45), Vector2(0.6, 0.45)])
	for i: int in way.size() - 1:
		var a := at + way[i] * size
		var b := at + way[i + 1] * size
		var side := (b - a).normalized().orthogonal() * size * 0.045
		on.piece(a - side, a + side, b + side, b - side, Palette.paper)


## A seal's red. Read from its file: ask once, and keep it for the life of a node.
static func red() -> Color:
	return Worlds.tones(ACCENT)["accent"]["seal"]
