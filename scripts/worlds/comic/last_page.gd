class_name LastPage
extends ComicPage
## The sixth page: one picture over the whole of it, with no frame and no gutter, and the
## man who drew the other five leaning over it.
##
## The ground is what he has done today, sheet on sheet. Behind it is he: two ears, two
## eyes, and more of him as soon as anybody is on his page. Each phase of PenHand is another
## picture, and runs out over the last from the point of the pen; the third is black, and
## on black everything is white line.

const PICTURE := preload("res://themes/comic/last.gdshader")
const SPREAD := 620.0
const LINES: Array[String] = ["HE IS LOOKING", "I WAS A GOOD PAGE ONCE", "DO NOT WAKE THE HAND"]
## How far he sits behind his page until he is wanted, and how fast he comes up.
const HIDES := 74.0

var _tones: Array[Dictionary] = []
var _picture: ShaderMaterial
var _hand: PenHand
var _him: Node2D
var _light: Array[InkSheet] = []
var _dark: Array[InkSheet] = []
var _phase := 0
var _reach := 9000.0
var _up := 0.0
var _middle := Vector2.ZERO


func setup(for_design: WorldDesign) -> void:
	for key: String in ["last_pen", "last_pencil", "last_ink", "last_end"]:
		_tones.append(Worlds.tones(LOOKS)[key])
	for mark: Dictionary in for_design.level.data.entities:
		if String(mark["kind"]) == "pen_hand":
			_middle = for_design.level.entity_world_position(mark["cell"])
	_picture = ShaderMaterial.new()
	_picture.shader = PICTURE
	_picture.set_shader_parameter("out_of", _middle - Vector2(0.0, 96.0))
	super(for_design)
	_him = design.painter("Him", WorldDesign.BACKDROP_Z + 1, _draw_him)
	_turn_to(0, false)


func on_sight() -> Array[String]:
	return LINES


func start_over() -> void:
	_turn_to(0, false)


func phase() -> int:
	return _phase


func _turn_to(next: int, runs: bool) -> void:
	var was: Dictionary = _tones[_phase if runs else next]
	var now: Dictionary = _tones[next]
	for key: String in ["base", "ray", "dot"]:
		_picture.set_shader_parameter("old_" + key, was[key])
		_picture.set_shader_parameter("dots" if key == "dot" else key, now[key])
	_phase = next
	_reach = 0.0 if runs else 9000.0
	if runs:
		_picture.set_shader_parameter("from", _hand.global_position)
	_show_sheets()


func _show_sheets() -> void:
	for sheet: InkSheet in _light:
		sheet.visible = _phase != PenHand.Phase.INK
	for sheet: InkSheet in _dark:
		sheet.visible = _phase == PenHand.Phase.INK


func _process(delta: float) -> void:
	super(delta)
	if not is_instance_valid(_hand):
		_hand = get_tree().get_first_node_in_group(PenHand.HAND) as PenHand
		if _hand != null:
			_hand.phase_begun.connect(func(next: int) -> void:
				if next != _phase:
					_turn_to(next, true))
	_reach = minf(9000.0, _reach + SPREAD * delta)
	_picture.set_shader_parameter("reach", _reach)
	var awake := is_instance_valid(_hand) and _hand.is_engaged()
	_up = move_toward(_up, 1.0 if awake else 0.0, delta * 0.9)
	_him.queue_redraw()


## --- drawing ------------------------------------------------------------------

func _draw_paper(on: Node2D) -> void:
	on.material = _picture
	on.draw_rect(Rect2(Vector2(-400.0, -400.0), design.level.world_size() + Vector2(800.0, 900.0)),
		Color.WHITE)


func _draw_ground(_on: Node2D) -> void:
	var data := design.level.data
	_light = InkSheet.for_columns(design, "Light", WorldDesign.TERRAIN_Z, data.cols)
	_dark = InkSheet.for_columns(design, "Dark", WorldDesign.TERRAIN_Z, data.cols)
	for y: int in data.rows:
		for x: int in data.cols:
			var i := x / InkSheet.WIDE
			match data.kind_at(x, y):
				Tiles.Kind.SOLID:
					_stack(_light[i], data, Vector2i(x, y), Palette.paper, Palette.ink)
					_stack(_dark[i], data, Vector2i(x, y), Palette.ink, Palette.paper)
				Tiles.Kind.PLATFORM:
					for sheet: InkSheet in [_light[i], _dark[i]]:
						var at := Vector2(x, y) * TILE
						sheet.rect(Rect2(at - Vector2(0.0, 1.4), Vector2(TILE, 8.0)), Palette.ink)
						sheet.rect(Rect2(at + Vector2(0.0, 0.8), Vector2(TILE, 3.6)), Palette.paper)
	_show_sheets()


## Sheets of paper, and not all of them laid down straight.
func _stack(on: InkSheet, data: AsciiLevel, cell: Vector2i, paper: Color, ink: Color) -> void:
	var at := Vector2(cell) * TILE
	on.rect(Rect2(at, Vector2(TILE, TILE)).grow(0.05), paper)
	for i: int in 4:
		var y := at.y + 4.0 * i
		if i == 0 and not data.is_solid(cell.x, cell.y - 1):
			on.line(Vector2(at.x, y), Vector2(at.x + TILE, y), ink, 2.8)
		elif (cell.x * 7 + cell.y * 5 + i * 3) % 6 != 0:
			on.line(Vector2(at.x, y), Vector2(at.x + TILE, y), Color(ink, 0.2 + 0.1 * (i % 2)), 0.8)
	for side: int in [-1, 1]:
		if cell.x + side < 0 or cell.x + side >= data.cols or data.is_solid(cell.x + side, cell.y):
			continue
		var edge := at.x + (0.0 if side < 0 else TILE)
		for i: int in 4:
			var out := side * float((cell.y * 3 + i * 5) % 4) * 0.8
			on.rect(Rect2(minf(edge, edge + out), at.y + 4.0 * i, absf(out), 4.0), paper)
			on.line(Vector2(edge + out, at.y + 4.0 * i), Vector2(edge + out, at.y + 4.0 * i + 4.0),
				ink, 1.8)


## The narrator's boxes, stuck on.
func _draw_captions(on: Node2D) -> void:
	for directive: Dictionary in design.level.data.directives:
		if String(directive["name"]) != "note":
			continue
		var cell := String((directive["params"] as Dictionary)["at"]).split(",")
		var text := " ".join(directive["args"] as PackedStringArray)
		var at := Vector2(int(cell[0]), int(cell[1])) * TILE
		var box := Rect2(at, Vector2(Lettering.width(text, Lettering.Cut.SPEECH, 8) + 10.0, 13.0))
		on.draw_rect(Rect2(box.position + Vector2(2.0, 2.4), box.size), Palette.ink)
		on.draw_rect(box, Palette.light_soft)
		on.draw_rect(box, Palette.ink, false, 1.3)
		Lettering.write(on, text, at + Vector2(5.0, 9.4), Lettering.Cut.SPEECH, 8, Palette.ink)


## He looks at whoever is on his page. Behind everything, and never quite in one place.
func _draw_him(on: Node2D) -> void:
	var tone: Color = _tones[_phase]["him"]
	var line: Color = _tones[_phase]["line"]
	var prince := design.game.player
	if prince == null:
		return
	var seen := design.shown(0.0).get_center().x
	var beaten := is_instance_valid(_hand) and not _hand.is_alive() or _up > 0.0 \
		and not is_instance_valid(_hand)
	var hides := HIDES * (1.0 - smoothstep(0.0, 1.0, _up))
	var at := Vector2(lerpf(_middle.x, seen, 0.55), _middle.y - 74.0 + hides + 2.0 * sin(_seconds))
	for side: int in [-1, 1]:
		var ear := at + Vector2(24.0 * side, -34.0)
		var tip := ear + Vector2((13.0 + 3.0 * sin(_seconds * 1.3 + side)) * side, -70.0)
		on.draw_line(ear, tip, tone, 24.0)
		on.draw_circle(tip, 12.0, tone)
		on.draw_line(ear.lerp(tip, 0.25), ear.lerp(tip, 0.95), line, 3.0)
	on.draw_circle(at, 52.0, tone)
	on.draw_colored_polygon(PackedVector2Array([at + Vector2(-40.0, 30.0), at + Vector2(40.0, 30.0),
		at + Vector2(150.0, 110.0), at + Vector2(150.0, 200.0), at + Vector2(-150.0, 200.0),
		at + Vector2(-150.0, 110.0)]), tone)
	var look := (prince.global_position - at).normalized() * Vector2(8.0, 7.0)
	for side: int in [-1, 1]:
		var eye := at + Vector2(21.0 * side, -4.0)
		if beaten:
			for turn: int in [-1, 1]:
				on.draw_line(eye - Vector2(9.0, 9.0 * turn), eye + Vector2(9.0, 9.0 * turn), line, 5.0)
			continue
		on.draw_circle(eye, 17.0, line)
		on.draw_circle(eye, 14.6, Palette.paper)
		on.draw_circle(eye + look, 5.0, Palette.ink)
		on.draw_line(eye + Vector2(-19.0 * side, -9.0 + 4.0 * _phase * 0.5),
			eye + Vector2(17.0 * side, -20.0), line, 5.0)
	on.draw_arc(at + Vector2(0.0, 38.0 if beaten else 44.0), 17.0, PI * 1.15, PI * 1.85, 14, line, 3.4)
