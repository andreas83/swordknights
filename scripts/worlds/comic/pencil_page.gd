class_name PencilPage
extends ComicPage
## The fourth page, which nobody has finished: pencil on white, and the colour comes with
## him.
##
## There are no panels on it and no gutters. One landscape was going to go right across,
## and it is all there in pale blue: hills, trees, a house, a guard or two. Where ink has
## run (PencilLine) the water colour runs after it, and what it has reached stays painted.
##
## It is the page to breathe on. Nothing on it kills him but a sword: every hollow has a
## floor and a way back up.

const FLOOD := preload("res://themes/comic/flood.gdshader")
## How far round a cell of ink the colour runs, in tiles.
const RUNS := 6.0
## Tiles of colour a second.
const SPEED := 5.0
const LINES: Array[String] = ["AM I DONE?", "WHERE ARE MY FEET", "I HAD A COFFEE HERE",
	"IS IT MONDAY?"]

var _tones: Dictionary = {}
## Where the colour comes from: {at: Vector2 in tiles, r: how far it has run, to: how far it will}
var _springs: Array[Dictionary] = []
var _wet: Image
var _shown: ImageTexture
var _material: ShaderMaterial
var _tick := 0


func setup(for_design: WorldDesign) -> void:
	var data := for_design.level.data
	_tones = Worlds.tones(LOOKS)["pencil"]
	_wet = Image.create_empty(data.cols, data.rows, false, Image.FORMAT_L8)
	_shown = ImageTexture.create_from_image(_wet)
	_material = ShaderMaterial.new()
	_material.shader = FLOOD
	_material.set_shader_parameter("wet", _shown)
	_material.set_shader_parameter("page_size", for_design.level.world_size())
	_material.set_shader_parameter("paper", _tones["paper"])
	super(for_design)
	PencilScene.new(self, _tones).draw_all()


func on_sight() -> Array[String]:
	return LINES


## A sheet that shows only where the colour has been.
func painted(called: String, z: int) -> InkSheet:
	var sheet := InkSheet.one(design, called, z)
	sheet.material = _material
	return sheet


func meet_prop(node: Node) -> void:
	super(node)
	var line := node as PencilLine
	if line == null:
		return
	line.inked.connect(func(cell: Vector2i) -> void: spring(Vector2(cell), RUNS))
	if line.is_on():
		for cell: Vector2i in line.cells:
			spring(Vector2(cell), RUNS)


## Colour starts running at `at` (in tiles), `reach` tiles far.
func spring(at: Vector2, reach: float) -> void:
	for other: Dictionary in _springs:
		if (other["at"] as Vector2).distance_to(at) < 2.0 and float(other["to"]) >= reach:
			return
	_springs.append({"at": at, "r": 0.0, "to": reach})


## A blow is a blot, and a blot is colour.
func shout(at: Vector2) -> void:
	spring(at / TILE, RUNS * 0.8)


func start_over() -> void:
	_springs.clear()
	_wet.fill(Color.BLACK)
	_shown.update(_wet)


func is_painted(cell: Vector2i) -> bool:
	return _wet.get_pixelv(cell).r > 0.5


## Four times a second is as fast as anybody sees colour run.
func _process(delta: float) -> void:
	_tick += 1
	var changed := false
	for item: Dictionary in _springs:
		if float(item["r"]) < float(item["to"]):
			item["r"] = minf(float(item["to"]), float(item["r"]) + SPEED * delta)
			changed = true
			if _tick % 6 == 0 or float(item["r"]) >= float(item["to"]):
				_soak(item)
	if changed and _tick % 6 == 0 or changed and _springs.size() == 1:
		_shown.update(_wet)
	elif not changed and _tick % 30 == 0:
		_shown.update(_wet)


func _soak(item: Dictionary) -> void:
	var at: Vector2 = item["at"]
	var r := float(item["r"])
	var out := ceili(r) + 1
	for y: int in range(maxi(0, int(at.y) - out), mini(_wet.get_height(), int(at.y) + out + 1)):
		for x: int in range(maxi(0, int(at.x) - out), mini(_wet.get_width(), int(at.x) + out + 1)):
			var wet := clampf((r - at.distance_to(Vector2(x, y))) * 0.5 + 0.5, 0.0, 1.0)
			if wet > _wet.get_pixel(x, y).r:
				_wet.set_pixel(x, y, Color(wet, wet, wet))


func _draw_paper(on: Node2D) -> void:
	var size := design.level.world_size()
	on.draw_rect(Rect2(-500.0, -500.0, size.x + 1000.0, size.y + 1000.0), _tones["paper"])


## The ground: pencil where it was ruled, ink where somebody got to it, colour under both.
func _draw_ground(_on: Node2D) -> void:
	var data := design.level.data
	var fills: Array[InkSheet] = []
	for i: int in ceili(float(data.cols) / InkSheet.WIDE):
		fills.append(painted("Fill%d" % i, WorldDesign.TERRAIN_Z - 1))
	var lines := InkSheet.for_columns(design, "Lines", WorldDesign.TERRAIN_Z, data.cols)
	for y: int in data.rows:
		for x: int in data.cols:
			var at := Vector2(x, y) * TILE
			match data.kind_at(x, y):
				Tiles.Kind.SOLID:
					_fill(fills[x / InkSheet.WIDE], data, x, y)
					_line(lines[x / InkSheet.WIDE], data, x, y)
				Tiles.Kind.PLATFORM:
					_plank(fills[x / InkSheet.WIDE], lines[x / InkSheet.WIDE], at)


func _fill(on: InkSheet, data: AsciiLevel, x: int, y: int) -> void:
	var at := Vector2(x, y) * TILE
	var deep := 0
	while deep < 4 and data.is_solid(x, y - deep - 1):
		deep += 1
	on.rect(Rect2(at, Vector2(TILE, TILE)).grow(0.05), _tones["earth" if deep < 3 else "deep"])
	if deep == 0:
		on.rect(Rect2(at, Vector2(TILE, 5.0)), _tones["grass"])
		for i: int in 4:
			on.poly(PackedVector2Array([at + Vector2(4.0 * i, 4.6), at + Vector2(4.0 * i + 4.0, 4.6),
				at + Vector2(4.0 * i + 2.0, 8.0 + (i * 5 + x * 3) % 4)]), _tones["grass"])


func _line(on: InkSheet, data: AsciiLevel, x: int, y: int) -> void:
	var at := Vector2(x, y) * TILE
	var ink := Palette.ink
	if not data.is_solid(x, y - 1):
		on.line(at, at + Vector2(TILE, 0.0), ink, 2.6)
		if (x * 7 + y) % 4 == 0:
			on.line(at + Vector2(6.0, 5.0), at + Vector2(3.0, 10.0), ink, 0.8)
			on.line(at + Vector2(9.0, 5.0), at + Vector2(7.0, 8.6), ink, 0.8)
	for side: int in [-1, 1]:
		if x + side >= 0 and x + side < data.cols and not data.is_solid(x + side, y):
			var edge := at + Vector2(0.0 if side < 0 else TILE, 0.0)
			on.line(edge, edge + Vector2(0.0, TILE), ink, 2.0)
	if (x + y) % 9 == 0 and data.is_solid(x, y - 1):
		on.line(at + Vector2(2.0, 14.0), at + Vector2(14.0, 2.0), Color(_tones["line"], 0.7), 0.7)


func _plank(fill: InkSheet, on: InkSheet, at: Vector2) -> void:
	fill.rect(Rect2(at, Vector2(TILE, 5.0)), _tones["wood"])
	on.line(at, at + Vector2(TILE, 0.0), Palette.ink, 2.2)
	on.line(at + Vector2(0.0, 5.0), at + Vector2(TILE, 5.0), Palette.ink, 1.2)


## What the draughtsman wrote to himself, in his own hand and slightly uphill.
func _draw_captions(on: Node2D) -> void:
	for directive: Dictionary in design.level.data.directives:
		if String(directive["name"]) != "note":
			continue
		var cell := String((directive["params"] as Dictionary)["at"]).split(",")
		on.draw_set_transform(Vector2(int(cell[0]), int(cell[1])) * TILE, -0.05)
		Lettering.write(on, " ".join(directive["args"] as PackedStringArray), Vector2.ZERO,
			Lettering.Cut.SPEECH, 8, _tones["note"])
	on.draw_set_transform(Vector2.ZERO)
