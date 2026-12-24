class_name TowerPage
extends ComicPage
## The third page: one picture, as tall as the house in it, at night and in the rain. It is
## read from the street up.
##
## The first page is colour on white and the second red and green on newsprint; this one is
## black, with the tones a brush leaves out of it: a wall, a pale line along every ledge,
## and the yellow of whoever is still up. What they shout out of the window is the way
## (SpeechBalloon), so nothing on the page is as white as a balloon.

const NOIR := preload("res://themes/comic/noir.gdshader")
const STOREY := 7.0 * 16.0
const LINES: Array[String] = ["KEEP IT DOWN!", "SOME OF US SLEEP", "WHICH FLOOR?", "IT IS LATE",
	"I LIVE HERE", "WIPE YOUR FEET"]

var _tones: Dictionary = {}


func on_sight() -> Array[String]:
	return LINES


## A white shirt: the wall is as blue as a guard's coat.
func dress(foe: Foe, style: FigureStyle) -> void:
	if foe is Inker or foe is Crier:
		return
	style.body = Palette.paper
	style.body_shade = Palette.steel_dark
	style.hat_tone = Palette.shadow_warm
	style.hat_shade = Palette.ink


func _make_sky(panel: Frame) -> void:
	_tones = _looks["noir"]
	var data := design.level.data
	var size := design.level.world_size()
	panel.material = ShaderMaterial.new()
	panel.material.shader = NOIR
	for key: String in _tones:
		panel.material.set_shader_parameter(key, _tones[key])
	panel.material.set_shader_parameter("house", Vector4(2.0 * TILE, size.x - 2.0 * TILE,
		_roof(data) * TILE, _street(data) * TILE))
	panel.material.set_shader_parameter("storey", STOREY)
	panel.material.set_shader_parameter("moon", Vector2(size.x * 0.68, 66.0))
	panel.sky = design.painter("Night", WorldDesign.BACKDROP_Z, func(on: Node2D) -> void:
		on.draw_rect(Rect2(Vector2.ZERO, size).grow(400.0), Color.WHITE))
	panel.sky.material = panel.material


## The first row from the top with a floor across most of it, and the last.
static func _roof(data: AsciiLevel) -> int:
	for y: int in data.rows:
		if _across(data, y) * 3 > data.cols * 2:
			return y
	return 0


static func _street(data: AsciiLevel) -> int:
	for y: int in range(data.rows - 1, 0, -1):
		if _across(data, y - 1) * 2 < data.cols:
			return y
	return data.rows


static func _across(data: AsciiLevel, y: int) -> int:
	var stone := 0
	for x: int in data.cols:
		stone += int(data.is_solid(x, y))
	return stone


func _draw_paper(_on: Node2D) -> void:
	pass


## Ledges, black with a pale edge, printed a storey to a sheet.
func _draw_ground(_on: Node2D) -> void:
	var data := design.level.data
	var pale: Color = _tones["pale"]
	var night: Color = _tones["night"]
	var sheets: Array[InkSheet] = []
	for i: int in ceili(data.rows / 7.0):
		sheets.append(InkSheet.one(design, "Storey%d" % i, WorldDesign.TERRAIN_Z))
	for y: int in data.rows:
		var on := sheets[y / 7]
		for x: int in data.cols:
			var at := Vector2(x, y) * TILE
			match data.kind_at(x, y):
				Tiles.Kind.SOLID:
					on.rect(Rect2(at, Vector2(TILE, TILE)).grow(0.05), night)
				Tiles.Kind.PLATFORM:
					_print_grating(on, at, pale, night)
				Tiles.Kind.SPIKES:
					_print_railing(on, at, pale, night)
	for y: int in data.rows:
		var on := sheets[y / 7]
		for x: int in data.cols:
			if data.is_solid(x, y):
				_print_edges(on, data, x, y)
	order.print_on(InkSheet.one(design, "Signs", WorldDesign.BACKDROP_Z + 1), _tones["pane"], night)


func _print_edges(on: InkSheet, data: AsciiLevel, x: int, y: int) -> void:
	var at := Vector2(x, y) * TILE
	var pale: Color = _tones["pale"]
	var dim: Color = _tones["far"]
	if y > 0 and not data.is_solid(x, y - 1):
		on.line(at + Vector2(0.0, 1.0), at + Vector2(TILE, 1.0), pale, 2.4)
		on.line(at + Vector2(0.0, 5.0), at + Vector2(TILE, 5.0), dim, 1.0)
	if y < data.rows - 1 and not data.is_solid(x, y + 1):
		on.line(at + Vector2(0.0, TILE), at + Vector2(TILE, TILE), dim, 1.2)
		if x % 3 == 0 and data.kind_at(x, y + 1) == Tiles.Kind.EMPTY:
			on.poly(PackedVector2Array([at + Vector2(4.0, TILE), at + Vector2(12.0, TILE),
				at + Vector2(10.0, TILE + 7.0), at + Vector2(6.0, TILE + 4.0)]), _tones["night"])
	for side: int in [-1, 1]:
		if x + side >= 0 and x + side < data.cols and not data.is_solid(x + side, y):
			var edge := at + Vector2(0.0 if side < 0 else TILE, 0.0)
			on.line(edge, edge + Vector2(0.0, TILE), pale if side > 0 else dim, 1.4)


## A fire escape: a rail, a grid, and nothing one could not fall through but feet.
func _print_grating(on: InkSheet, at: Vector2, pale: Color, night: Color) -> void:
	on.rect(Rect2(at, Vector2(TILE, 6.0)), night)
	on.line(at + Vector2(0.0, 0.8), at + Vector2(TILE, 0.8), pale, 2.0)
	on.line(at + Vector2(0.0, 5.6), at + Vector2(TILE, 5.6), pale, 1.0)
	for i: int in 4:
		on.line(at + Vector2(2.0 + 4.0 * i, 1.0), at + Vector2(2.0 + 4.0 * i, 5.6), pale, 0.8)


## The railing of a front garden.
func _print_railing(on: InkSheet, at: Vector2, pale: Color, night: Color) -> void:
	on.line(at + Vector2(0.0, 11.0), at + Vector2(TILE, 11.0), night, 3.6)
	for i: int in 2:
		var foot := at + Vector2(4.0 + 8.0 * i, TILE)
		on.shape(PackedVector2Array([foot + Vector2(-1.4, 0.0), foot + Vector2(-1.4, -9.0),
			foot + Vector2(-3.2, -9.0), foot + Vector2(0.0, -15.6), foot + Vector2(3.2, -9.0),
			foot + Vector2(1.4, -9.0), foot + Vector2(1.4, 0.0)]), pale, night, 1.2)
	on.line(at + Vector2(0.0, 11.0), at + Vector2(TILE, 11.0), pale, 1.4)


## What the narrator says, on a strip of yellow, where the level puts it.
func _draw_captions(on: Node2D) -> void:
	for directive: Dictionary in design.level.data.directives:
		if String(directive["name"]) != "note":
			continue
		var cell := String((directive["params"] as Dictionary)["at"]).split(",")
		var said := " ".join(directive["args"] as PackedStringArray)
		var wide := Lettering.width(said, Lettering.Cut.SPEECH, 7) + 9.0
		var box := Rect2(Vector2(int(cell[0]), int(cell[1])) * TILE, Vector2(wide, 12.0))
		on.draw_rect(Rect2(box.position + Vector2(2.0, 2.4), box.size), Palette.ink)
		on.draw_rect(box, Palette.light_soft)
		on.draw_rect(box, Palette.ink, false, 1.2)
		Lettering.write(on, said, box.position + Vector2(4.5, 8.7), Lettering.Cut.SPEECH, 7,
			Palette.ink)
