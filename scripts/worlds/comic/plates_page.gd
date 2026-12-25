class_name PlatesPage
extends ComicPage
## The fifth page, from a book that is read the other way: from right to left, in black and
## white, with frames that lean like somebody running. And the press has slipped.
##
## What is black is there. The two inks are there by turns (InkPlate), and the page keeps
## their time: whatever is cyan in the pictures goes pale when the cyan floors go, so the
## beat is in the whole of the screen and not only under his feet.

const PLATES := preload("res://themes/comic/plates.gdshader")
## How far the side of a frame leans, foot to head.
const SLANT := 26.0
const LINES: Array[String] = ["WRONG WAY ROUND!", "I AM SEEING TWO", "WHICH OF ME?",
	"THIS IS THE END, NO?", "MY GOOD SIDE!", "BLURRED, MOI?"]

var _tones: Dictionary = {}
var _plate: InkPlate


func setup(for_design: WorldDesign) -> void:
	_tones = Worlds.tones(LOOKS)["plates"]
	super(for_design)


func _make_life() -> PageLife:
	return PlatesLife.new()


func on_sight() -> Array[String]:
	return LINES


func meet_prop(node: Node) -> void:
	super(node)
	if node is InkPlate:
		_plate = node as InkPlate


func tones() -> Dictionary:
	return _tones


## How much of the cyan and of the magenta there is on the page just now.
func inks() -> Vector2:
	var at := _plate.clock if is_instance_valid(_plate) else 0
	return Vector2(strength(true, at), strength(false, at))


## Black and white, like everything here that is not misprinted.
func dress(foe: Foe, style: FigureStyle) -> void:
	if foe is Inker or foe is Crier or foe is Double:
		return
	style.body = _tones["paper"]
	style.body_shade = _tones["grey"]
	style.skin = _tones["paper"]
	style.skin_shade = _tones["grey"]
	style.hat_tone = _tones["ink"]
	style.hat_shade = _tones["ink"]


func _shader() -> Shader:
	return PLATES


func _add(directive: Dictionary) -> void:
	super(directive)
	var panel := panels[-1]
	var box := box_of(panel)
	panel.outline = PackedVector2Array([box.position + Vector2(SLANT + 3.0, 2.0),
		Vector2(box.end.x + SLANT - 3.0, box.position.y + 2.0),
		Vector2(box.end.x - SLANT - 3.0, box.end.y), Vector2(box.position.x - SLANT + 3.0, box.end.y)])


func _make_sky(panel: Frame) -> void:
	super(panel)
	for key: String in ["paper", "ink", "grey", "cyan", "magenta"]:
		panel.material.set_shader_parameter(key, _tones[key])


func _process(delta: float) -> void:
	super(delta)
	var there := inks()
	for panel: Frame in panels:
		panel.sky.visible = design.shown().intersects(box_of(panel).grow_individual(SLANT, 0.0,
			SLANT, 0.0))
		panel.material.set_shader_parameter("cyan_there", there.x)
		panel.material.set_shader_parameter("magenta_there", there.y)


## How much of one ink there is on the page at frame `at`: all of it, and none while its
## floors are away, with a few frames between.
static func strength(cyan: bool, at: int) -> float:
	var phase := InkPlate.phase(cyan, at)
	if phase >= InkPlate.THERE:
		return clampf(1.0 - (phase - InkPlate.THERE) / 8.0, 0.0, 1.0)
	return clampf(phase / 6.0, 0.0, 1.0)


func _draw_paper(on: Node2D) -> void:
	var size := design.level.world_size()
	on.draw_rect(Rect2(-400.0, -400.0, size.x + 800.0, size.y + 1000.0), Palette.paper)
	Lettering.write(on, number("PAGE 5 OF 6"), Vector2(24.0, size.y - 8.0),
		Lettering.Cut.SPEECH, 7, _tones["grey"])


## Black, with the white of the paper left along the top, and speed in it.
func _draw_ground(_on: Node2D) -> void:
	var data := design.level.data
	var sheets := InkSheet.for_columns(design, "Sheet", WorldDesign.TERRAIN_Z, data.cols)
	for panel: Frame in panels:
		sheets[panel.cells.position.x / InkSheet.WIDE].outline(panel.outline, _tones["ink"], 3.0)
	for y: int in data.rows:
		for x: int in data.cols:
			var on := sheets[x / InkSheet.WIDE]
			var at := Vector2(x, y) * TILE
			match data.kind_at(x, y):
				Tiles.Kind.SOLID:
					_print_block(on, data, x, y)
				Tiles.Kind.PLATFORM:
					on.rect(Rect2(at, Vector2(TILE, 6.0)), _tones["ink"])
					on.rect(Rect2(at + Vector2(0.0, 2.0), Vector2(TILE, 2.0)), _tones["paper"])
	order.print_on(InkSheet.one(design, "Arrows", WorldDesign.BACKDROP_Z + 1), _tones["paper"],
		_tones["ink"])


func _print_block(on: InkSheet, data: AsciiLevel, x: int, y: int) -> void:
	var at := Vector2(x, y) * TILE
	var paper: Color = _tones["paper"]
	on.rect(Rect2(at, Vector2(TILE, TILE)).grow(0.05), _tones["ink"])
	if not data.is_solid(x, y - 1):
		on.line(at + Vector2(0.0, 3.6), at + Vector2(TILE, 3.6), paper, 1.3)
	elif (x * 5 + y * 3) % 4 != 0:
		var from := at + Vector2(float((x * 7) % 9), 3.0 + float((x * 3 + y) % 10))
		on.line(from, from + Vector2(11.0, 0.0), Color(paper, 0.34), 0.8)
	for side: int in [-1, 1]:
		if x + side >= 0 and x + side < data.cols and not data.is_solid(x + side, y):
			var edge := at + Vector2(3.6 if side < 0 else TILE - 3.6, 0.0)
			on.line(edge + Vector2(0.0, 3.6 if not data.is_solid(x, y - 1) else 0.0),
				edge + Vector2(0.0, TILE), paper, 1.1)


## White on the black of the ground.
func _draw_caption(on: Node2D, panel: Frame) -> void:
	if panel.caption == "":
		return
	var wide := Lettering.width(panel.caption, Lettering.Cut.SPEECH, 8) + 10.0
	var at := Vector2(panel.cells.end.x * TILE - wide - 30.0, ground_row(panel) * TILE + 12.0)
	on.draw_rect(Rect2(at, Vector2(wide, 13.0)), _tones["paper"])
	Lettering.write(on, panel.caption, at + Vector2(5.0, 9.4), Lettering.Cut.SPEECH, 8,
		_tones["ink"])
