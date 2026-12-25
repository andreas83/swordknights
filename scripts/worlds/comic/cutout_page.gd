class_name CutoutPage
extends ComicPage
## The second page: the one with the coupons and the paper knights, to be cut out along the
## dotted line. It lies on a cutting mat.
##
## Everything the first page says is turned round. There, white is a hole; here the whole
## page is one sheet and the white between two pictures bears him. The holes are where
## somebody has been at it with scissors, and what shows through them is the mat.
##
## Two inks on cheap paper. The ground is the paper itself, with the words under each
## picture printed on it, and the pictures are small and stand in rows. The rows are read to
## and fro, and between them there is no way down until one is cut (CutPiece).

const MAT := preload("res://themes/comic/mat.gdshader")
const COUPON := preload("res://themes/comic/coupon.gdshader")
const RIM := 14.0
const LINES: Array[String] = ["CUT ME OUT OF THIS", "I COST TWO TOKENS", "NOT THE SCISSORS!",
	"ALLOW SIX WEEKS", "BATTERIES NOT INCLUDED", "I HAVE TABS ON YOU"]

static var _mat: ShaderMaterial


## The mat, for whoever makes a hole in the page.
static func mat() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = MAT
		var tones := Worlds.tones(LOOKS)["mat"] as Dictionary
		for key: String in tones:
			_mat.set_shader_parameter(key + "_tone", tones[key])
	return _mat


func setup(for_design: WorldDesign) -> void:
	super(for_design)
	var table := design.painter("Mat", WorldDesign.BACKDROP_Z - 2, func(on: Node2D) -> void:
		var size := design.level.world_size()
		on.draw_rect(Rect2(-500.0, -500.0, size.x + 1000.0, size.y + 1000.0), Color.WHITE))
	table.material = mat()
	var art := InkSheet.one(design, "Pictures", WorldDesign.BACKDROP_Z + 1)
	for panel: Frame in panels:
		var box := box_of(panel)
		box.size.y = ground_row(panel) * TILE - box.position.y
		AdArt.draw(art, panel.picture, box, look_of(panel))
		if panel.cells.position.x > 2:
			# The white between two pictures, which here is only paper.
			art.rect(Rect2(box.position - Vector2(3.0, 0.0), Vector2(6.0, box.size.y)),
				_tone("ground"))
			for x: float in [-3.0, 3.0]:
				art.line(box.position + Vector2(x, 0.0), box.position + Vector2(x, box.size.y),
					Palette.ink, 1.4)


func _make_life() -> PageLife:
	return CutoutLife.new()


func meet_prop(node: Node) -> void:
	super(node)
	if node is CutPiece:
		(life as CutoutLife).meet(node as CutPiece)


func on_sight() -> Array[String]:
	return LINES


func _shader() -> Shader:
	return COUPON


## A coupon is square. Nobody took the trouble to lean a frame.
func _lean(_i: int) -> float:
	return 0.0


## The sheet, its shadow on the mat, and the holes for the ring binder.
func _draw_paper(on: Node2D) -> void:
	var size := design.level.world_size()
	var sheet := Rect2(Vector2.ZERO, size).grow(RIM)
	var paper := _tone("ground")
	on.draw_rect(Rect2(sheet.position + Vector2(5.0, 7.0), sheet.size), Color(Palette.ink, 0.45))
	on.draw_rect(sheet, paper)
	on.draw_rect(sheet, Palette.ink, false, 1.2)


func _tone(called: String) -> Color:
	return (_looks["ad_plain"] as Dictionary)[called]


## The page is the ground: its paper, and a line wherever a picture begins.
func _draw_ground(_on: Node2D) -> void:
	var data := design.level.data
	var sheets := InkSheet.for_columns(design, "Sheet", WorldDesign.TERRAIN_Z, data.cols)
	for y: int in data.rows:
		for x: int in data.cols:
			var on := sheets[x / InkSheet.WIDE]
			var at := Vector2(x, y) * TILE
			match data.kind_at(x, y):
				Tiles.Kind.SOLID:
					on.rect(Rect2(at, Vector2(TILE, TILE)).grow(0.05), _tone("ground"))
				Tiles.Kind.PLATFORM:
					on.rect(Rect2(at, Vector2(TILE, 5.0)), Palette.paper)
					on.line(at, at + Vector2(TILE, 0.0), Palette.ink, 2.0)
					on.line(at + Vector2(0.0, 5.0), at + Vector2(TILE, 5.0), Palette.ink, 1.2)
				Tiles.Kind.SPIKES:
					_print_pins(on, at)
	for y: int in data.rows:
		for x: int in data.cols:
			if data.is_solid(x, y):
				_print_edges(sheets[x / InkSheet.WIDE], data, x, y)
	order.print_on(InkSheet.one(design, "Arrows", WorldDesign.TERRAIN_Z), Palette.cloth,
		Palette.ink)


func _print_edges(on: InkSheet, data: AsciiLevel, x: int, y: int) -> void:
	var at := Vector2(x, y) * TILE
	for side: Array in [[0, -1, 0, 0, 1, 0], [0, 1, 0, 1, 1, 1], [-1, 0, 0, 0, 0, 1],
			[1, 0, 1, 0, 1, 1]]:
		var next := Vector2i(x + int(side[0]), y + int(side[1]))
		if next.x < 0 or next.y < 0 or next.x >= data.cols or next.y >= data.rows \
				or data.is_solid(next.x, next.y):
			continue
		var top := int(side[1]) == -1
		on.line(at + Vector2(side[2], side[3]) * TILE, at + Vector2(side[4], side[5]) * TILE,
			Palette.ink, 2.6 if top else 1.4)


## Drawing pins, points up: what holds a page to a mat.
func _print_pins(on: InkSheet, at: Vector2) -> void:
	for i: int in 2:
		var foot := at + Vector2(4.0 + 8.0 * i, TILE)
		on.shape(PackedVector2Array([foot + Vector2(-1.6, -3.0), foot + Vector2(0.0, -15.0),
			foot + Vector2(1.6, -3.0)]), Palette.steel, Palette.ink, 1.0)
		on.shape(PackedVector2Array([foot + Vector2(-3.8, 0.0), foot + Vector2(-2.6, -4.0),
			foot + Vector2(2.6, -4.0), foot + Vector2(3.8, 0.0)]), Palette.cloth, Palette.ink, 1.0)


## A headline over the picture and its text under it, on the paper.
func _draw_caption(on: Node2D, panel: Frame) -> void:
	var box := box_of(panel)
	if panel.head != "":
		var size := 13
		var wide := Lettering.width(panel.head, Lettering.Cut.SHOUT, size)
		if wide > box.size.x - 12.0:
			size = int(size * (box.size.x - 12.0) / wide)
		Lettering.write(on, panel.head, box.position + Vector2(7.0, 15.0),
			Lettering.Cut.SHOUT, size, look_of(panel)["near"], 1.6, Palette.paper)
	if panel.caption != "":
		var under := Vector2(_room_for(panel) * TILE + 4.0, ground_row(panel) * TILE + 13.0)
		Lettering.write(on, panel.caption, under, Lettering.Cut.SPEECH, 7, Palette.ink)


## The first column of a panel's ground with whole paper under all of its caption.
func _room_for(panel: Frame) -> int:
	var row := ground_row(panel)
	var need := ceili((Lettering.width(panel.caption, Lettering.Cut.SPEECH, 7) + 6.0) / TILE)
	var run := 0
	for x: int in range(panel.cells.position.x, panel.cells.end.x):
		run = run + 1 if design.level.data.is_solid(x, row) else 0
		if run >= need:
			return x - run + 1
	return panel.cells.position.x
