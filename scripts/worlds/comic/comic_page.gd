class_name ComicPage
extends Node2D
## The page: its panels, the ground at the foot of each, and the white between.
##
## The level says where its panels are, one line each:
##
##     ;! panel x=0-17 y=5-16 look=dawn MEANWHILE, FAR FROM HOME
##
## `x` and `y` are the first and last column and row, the ground included; `look`
## is a row of themes/comic/looks.json; the rest is the caption. A cell of stone
## outside every panel takes the colours of the nearest. What is between two panels
## is paper, and nothing holds anybody up on paper: that is the level's pit.
##
## One line round everything, `LINE` wide, and one flat shade, no third
## (docs/art-direction.md, "The Comic, 2006").
##
## This is the first of six pages. The others are made otherwise -- a sheet to be cut up,
## a tower, a pencil drawing -- and each is a script of its own over this one, which the
## level asks for with `;! page cutout` (PAGES). What a page does not say, it takes from
## here.

const LOOKS := "res://themes/comic/looks.json"
const SHADER := preload("res://themes/comic/panel.gdshader")
## The pages there are, by the word after `;! page`.
const PAGES := {
	"strip": "res://scripts/worlds/comic/comic_page.gd",
	"cutout": "res://scripts/worlds/comic/cutout_page.gd",
	"tower": "res://scripts/worlds/comic/tower_page.gd",
	"pencil": "res://scripts/worlds/comic/pencil_page.gd",
	"plates": "res://scripts/worlds/comic/plates_page.gd",
	"last": "res://scripts/worlds/comic/last_page.gd",
}
const TILE := 16.0
const LINE := 2.4
const BURST_TIME := 0.55
## How far a frame's upper corners lean.
const LEAN := 7.0
## Before the picture and behind everything there is to stand on, fight or take.
const LIFE_Z := WorldDesign.BACKDROP_Z + 3

class Frame:
	var cells := Rect2i()
	var look := "dawn"
	var caption := ""
	## Printed large in it, and what of: for a page that does that.
	var head := ""
	var picture := ""
	var outline := PackedVector2Array()
	var sky: Node2D
	var material: ShaderMaterial
	var burst := 0.0

var design: WorldDesign
## Which way the page is read, where it is not to the right.
var order: ReadingOrder
var panels: Array[Frame] = []
## What moves on it and matters to nobody.
var life: PageLife
var _looks: Dictionary = {}
var _seconds := 0.0


static func for_level(data: AsciiLevel) -> ComicPage:
	var args: PackedStringArray = data.directive("page").get("args", PackedStringArray())
	var called := args[0] if args.size() == 1 else "strip"
	return (load(String(PAGES.get(called, PAGES["strip"]))) as GDScript).new() as ComicPage


func setup(for_design: WorldDesign) -> void:
	design = for_design
	order = ReadingOrder.of(design.level.data)
	_looks = Worlds.tones(LOOKS)
	for directive: Dictionary in design.level.data.directives:
		if String(directive["name"]) == "panel":
			_add(directive)
	var paper := design.painter("Paper", WorldDesign.BACKDROP_Z - 1, _draw_paper)
	paper.show_behind_parent = true
	for panel: Frame in panels:
		_make_sky(panel)
	design.painter("Ground", WorldDesign.TERRAIN_Z, _draw_ground)
	_hang_captions()
	life = _make_life()
	if life != null:
		life.name = "Life"
		life.z_index = LIFE_Z
		design.add_child(life)
		life.open(self)


## Each on an item of its own, so that a page pays for the ones on the screen and not for
## all it has.
func _hang_captions() -> void:
	for i: int in panels.size():
		design.painter("Caption%d" % i, WorldDesign.TERRAIN_Z + 1,
			func(on: Node2D) -> void: _draw_caption(on, panels[i]))
	for directive: Dictionary in design.level.data.directives:
		if String(directive["name"]) != "note":
			continue
		var cell := String((directive["params"] as Dictionary)["at"]).split(",")
		var at := Vector2(int(cell[0]), int(cell[1])) * TILE
		var said := " ".join(directive["args"] as PackedStringArray)
		design.painter("Note", WorldDesign.TERRAIN_Z + 1,
			func(on: Node2D) -> void: _draw_note(on, at, said))


## Who moves about on this page, or null.
func _make_life() -> PageLife:
	return StripLife.new()


## Something the level has put down that this page may want to dress, or to hear from:
## a piece of the page that comes down, a balloon that bursts.
func meet_prop(node: Node) -> void:
	if node.has_signal(&"took"):
		node.connect(&"took", _on_took)
	if life != null and node.has_signal(&"impact"):
		node.connect(&"impact", func(at: Vector2, frames: int, _s: float, _w: float) -> void:
			if frames > 0:
				life.thud(at))


## The level starts over: the page is as it was printed.
func start_over() -> void:
	if life != null:
		life.start_over()


## Whoever stood on it, or under it. All his hearts, whatever he is.
func _on_took(foe: Foe, way: KillWays.Way) -> void:
	for _heart: int in 8:
		if foe.is_alive():
			design.game.ways.strike_as(way, foe, foe.global_position.x + 4.0)


## Somebody on this page, in the clothes it is printed in.
func dress(_foe: Foe, _style: FigureStyle) -> void:
	pass


## What a guard says here the first time he sees him, or nothing for what they all say.
func on_sight() -> Array[String]:
	return []


## How far the upper corners of panel `i` lean.
func _lean(i: int) -> float:
	return LEAN * (1.0 if i % 2 == 0 else -1.0)


## What is printed in a panel of this page.
func _shader() -> Shader:
	return SHADER


## A panel's rectangle in world units.
static func box_of(panel: Frame) -> Rect2:
	return Rect2(Vector2(panel.cells.position) * TILE, Vector2(panel.cells.size) * TILE)


func _add(directive: Dictionary) -> void:
	var params: Dictionary = directive["params"]
	var panel := Frame.new()
	panel.cells = ReadingOrder.span(params)
	panel.head = String(params.get("head", "")).replace("_", " ")
	panel.picture = String(params.get("art", ""))
	panel.look = String(params.get("look", "dawn"))
	panel.caption = " ".join(directive["args"] as PackedStringArray)
	var box := box_of(panel)
	var lean := _lean(panels.size())
	panel.outline = PackedVector2Array([
		box.position + Vector2(1.0 + maxf(lean, 0.0) * 0.4, 3.0 - lean * 0.5),
		Vector2(box.end.x - 1.0 + minf(lean, 0.0) * 0.4, box.position.y + 3.0 + lean * 0.5),
		box.end - Vector2(1.0, 1.0), Vector2(box.position.x + 1.0, box.end.y - 1.0),
	])
	panels.append(panel)


func _make_sky(panel: Frame) -> void:
	var tones := look_of(panel)
	panel.material = ShaderMaterial.new()
	panel.material.shader = _shader()
	for key: Array in [["top", "top"], ["dot_tone", "dot"], ["far", "far"], ["near", "near"],
			["pane", "pane"], ["disc", "disc"], ["line_tone", "line"]]:
		panel.material.set_shader_parameter(String(key[0]), tones[key[1]])
	var i := panels.find(panel)
	panel.material.set_shader_parameter("corner", Vector2(panel.cells.position) * TILE)
	panel.material.set_shader_parameter("span", Vector2(panel.cells.size.x,
		ground_row(panel) - panel.cells.position.y) * TILE)
	panel.material.set_shader_parameter("seed", float(i + 1))
	panel.material.set_shader_parameter("disc_at",
		Vector3(0.2 + 0.23 * float(i % 3), 0.3, 22.0 + 6.0 * float(i % 2)))
	panel.sky = design.painter("Panel%d" % i, WorldDesign.BACKDROP_Z,
		func(on: Node2D) -> void:
			on.draw_colored_polygon(panel.outline, Color.WHITE))
	panel.sky.material = panel.material


## The first row of a panel's ground, where most of it is.
func ground_row(panel: Frame) -> int:
	var data := design.level.data
	for y: int in range(panel.cells.position.y, panel.cells.end.y):
		var stone := 0
		for x: int in range(panel.cells.position.x, panel.cells.end.x):
			stone += int(data.is_solid(x, y))
		if stone * 2 >= panel.cells.size.x:
			return y
	return panel.cells.end.y


func look_of(panel: Frame) -> Dictionary:
	return _looks.get(panel.look, _looks["dawn"])


## The panel `at` (world units) is in, or the nearest one along the page.
func panel_at(at: Vector2) -> Frame:
	var best: Frame = null
	var nearest := INF
	for panel: Frame in panels:
		var box := Rect2(Vector2(panel.cells.position) * TILE, Vector2(panel.cells.size) * TILE)
		var off := maxf(0.0, maxf(box.position.x - at.x, at.x - box.end.x)) \
			+ maxf(0.0, maxf(box.position.y - at.y, at.y - box.end.y))
		if off < nearest:
			nearest = off
			best = panel
	return best


## A blow at `at`: its panel is lines for a moment.
func shout(at: Vector2) -> void:
	var panel := panel_at(at)
	if panel == null:
		return
	panel.burst = 1.0
	panel.material.set_shader_parameter("burst_at", at)


func _process(delta: float) -> void:
	_seconds += delta
	var seen := design.shown()
	for panel: Frame in panels:
		panel.burst = maxf(0.0, panel.burst - delta / BURST_TIME)
		var middle := (float(panel.cells.position.x) + panel.cells.size.x * 0.5) * TILE
		panel.sky.visible = seen.intersects(
			Rect2(Vector2(panel.cells.position) * TILE, Vector2(panel.cells.size) * TILE))
		panel.material.set_shader_parameter("burst", panel.burst)
		panel.material.set_shader_parameter("seconds", _seconds)
		panel.material.set_shader_parameter("cam", (seen.get_center().x - middle))


## --- drawing ----------------------------------------------------------------

## Paper, and the number of the page. What else is on it is StripLife's.
func _draw_paper(on: Node2D) -> void:
	var size := design.level.world_size()
	on.draw_rect(Rect2(-400.0, -400.0, size.x + 800.0, size.y + 1000.0), Palette.paper)
	Lettering.write(on, number("PAGE 1 OF 6"), Vector2(size.x - 100.0, size.y - 10.0),
		Lettering.Cut.SPEECH, 7, Palette.steel_dark)


## What is printed at the foot of the page: `of_six` on one of the six, and on one made up
## for Endless how many it is the last of.
func number(of_six: String) -> String:
	var no := WorldGrammar.number_of(design.level.data)
	return "PAGE %d" % no if no > 0 else of_six


## Printed on sheets (InkSheet): a level of this page is as long as any there is, and drawn
## a line at a time its ground was nine hundred draw calls a frame.
func _draw_ground(_on: Node2D) -> void:
	var data := design.level.data
	var sheets := InkSheet.for_columns(design, "Sheet", WorldDesign.TERRAIN_Z, data.cols)
	for panel: Frame in panels:
		sheets[panel.cells.position.x / InkSheet.WIDE].outline(panel.outline, Palette.ink, LINE)
	for y: int in data.rows:
		for x: int in data.cols:
			var on := sheets[x / InkSheet.WIDE]
			match data.kind_at(x, y):
				Tiles.Kind.SOLID:
					_draw_stone(on, data, x, y)
				Tiles.Kind.PLATFORM:
					_draw_strip(on, data, x, y)
				Tiles.Kind.SPIKES:
					_draw_nibs(on, x, y)
	for y: int in data.rows:
		for x: int in data.cols:
			if data.is_solid(x, y):
				_draw_edges(sheets[x / InkSheet.WIDE], data, x, y)


## One flat colour, the shade under it, and the hatching a lazy inker gives a floor.
func _draw_stone(on: InkSheet, data: AsciiLevel, x: int, y: int) -> void:
	var at := Vector2(x, y) * TILE
	var tones := look_of(panel_at(at + Vector2(8.0, 8.0)))
	on.rect(Rect2(at, Vector2(TILE + 0.1, TILE + 0.1)), tones["ground"])
	var depth := 0
	while depth < 3 and data.is_solid(x, y - depth - 1):
		depth += 1
	if depth == 1:
		# The edge of the shade is torn, not ruled.
		var teeth := PackedVector2Array([at + Vector2(0.0, TILE), at + Vector2(TILE, TILE)])
		for i: int in range(4, -1, -1):
			teeth.append(at + Vector2(TILE * 0.25 * i, 8.0 + 4.0 * float((i + x) % 2)))
		on.poly(teeth, tones["under"])
	elif depth > 1:
		on.rect(Rect2(at, Vector2(TILE + 0.1, TILE + 0.1)), tones["under"])
	if depth == 0 and (x * 7 + y) % 5 != 0:
		var from := at + Vector2(5.0 + float((x * 5) % 6), 4.0)
		on.line(from, from + Vector2(-3.6, 6.4), Palette.ink, 0.9)


func _draw_edges(on: InkSheet, data: AsciiLevel, x: int, y: int) -> void:
	var at := Vector2(x, y) * TILE
	var out := LINE * 0.5
	if not data.is_solid(x, y - 1):
		on.line(at + Vector2(-out, 0.0), at + Vector2(TILE + out, 0.0), Palette.ink, LINE)
	if not data.is_solid(x, y + 1):
		on.line(at + Vector2(-out, TILE), at + Vector2(TILE + out, TILE), Palette.ink, LINE)
	if not data.is_solid(x - 1, y):
		on.line(at, at + Vector2(0.0, TILE), Palette.ink, LINE)
	if not data.is_solid(x + 1, y):
		on.line(at + Vector2(TILE, 0.0), at + Vector2(TILE, TILE), Palette.ink, LINE)


## A one-way floor is the strip a caption is set on.
func _draw_strip(on: InkSheet, data: AsciiLevel, x: int, y: int) -> void:
	var at := Vector2(x, y) * TILE
	var from := data.kind_at(x - 1, y) != Tiles.Kind.PLATFORM
	var to := data.kind_at(x + 1, y) != Tiles.Kind.PLATFORM
	on.rect(Rect2(at + Vector2(2.0, 3.0), Vector2(TILE, 6.0)), Palette.ink)
	on.rect(Rect2(at, Vector2(TILE + 0.1, 6.0)), Palette.light_soft)
	on.line(at + Vector2(-1.0, 0.0), at + Vector2(TILE + 1.0, 0.0), Palette.ink, LINE)
	on.line(at + Vector2(-1.0, 6.0), at + Vector2(TILE + 1.0, 6.0), Palette.ink, LINE * 0.7)
	if from:
		on.line(at, at + Vector2(0.0, 6.0), Palette.ink, LINE)
	if to:
		on.line(at + Vector2(TILE, 0.0), at + Vector2(TILE, 6.0), Palette.ink, LINE)
	for i: int in 3:
		on.line(at + Vector2(2.5 + 5.0 * i, 3.0), at + Vector2(5.5 + 5.0 * i, 3.0),
			Palette.ink, 0.8)


## What is sharp here is what it was drawn with: pens, points up.
func _draw_nibs(on: InkSheet, x: int, y: int) -> void:
	for i: int in 2:
		var foot := Vector2(x, y) * TILE + Vector2(4.0 + 8.0 * i, TILE)
		var points := PackedVector2Array([foot + Vector2(-2.6, 0.0), foot + Vector2(-3.0, -5.0),
			foot + Vector2(0.0, -15.0), foot + Vector2(3.0, -5.0), foot + Vector2(2.6, 0.0)])
		on.shape(points, Palette.steel, Palette.ink, 1.4)
		on.line(foot + Vector2(0.0, -13.0), foot + Vector2(0.0, -6.0), Palette.ink, 0.8)
		on.dab(foot + Vector2(0.0, -5.4), Vector2.ONE * 0.9, Palette.ink)


## Set into the ground, where nobody stands, nothing flies and no display lies over it.
func _draw_caption(on: Node2D, panel: Frame) -> void:
	if panel.caption != "":
		_draw_box(on, Vector2(panel.cells.position.x * TILE + 26.0, ground_row(panel) * TILE + 24.0),
			panel.caption, 8)


## What a level writes at a place of its own: `;! note at=x,y WORDS`.
func _draw_note(on: Node2D, at: Vector2, said: String) -> void:
	_draw_box(on, at, said, 8)


## The narrator's box: a yellow strip with its shadow, and `said` in it.
func _draw_box(on: Node2D, at: Vector2, said: String, size: int) -> void:
	var tall := size + 5.0
	var wide := Lettering.width(said, Lettering.Cut.SPEECH, size) + 10.0
	on.draw_rect(Rect2(at + Vector2(2.0, 2.4), Vector2(wide, tall)), Palette.ink)
	on.draw_rect(Rect2(at, Vector2(wide, tall)), Palette.light_soft)
	on.draw_rect(Rect2(at, Vector2(wide, tall)), Palette.ink, false, 1.3)
	Lettering.write(on, said, at + Vector2(4.5, tall - 3.6), Lettering.Cut.SPEECH, size,
		Palette.ink)
