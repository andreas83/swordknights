class_name LakeIce
extends Node2D
## Crumbling stone as the Lake has it: the first ice of the winter. Every rule is
## CrumblingStone's -- the fuse, the chain, what comes back after a death; this shows it.
##
## Whole, it is one sheet with the frost on it. The frame a foot lights a piece, the cracks
## are there: the same picture of the same ice, broken. Then the plates tip and go in.

const WHOLE := preload("res://themes/lake/ice0.webp")
const BROKEN := preload("res://themes/lake/ice1.webp")
const TILE := 16.0
## The picture is so many cells long, and its upper edge lies this far over the floor.
const PICTURE_CELLS := 12
const PICTURE_TALL := 12.0
const ABOVE := 3.0
const SINKS_BY := 14.0

var stone: CrumblingStone
var place: LakePlace

var _went: Array[bool] = []


static func over(of: CrumblingStone, on_place: LakePlace) -> LakeIce:
	var made := LakeIce.new()
	made.name = "Ice"
	made.stone = of
	made.place = on_place
	made.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	of.self_modulate.a = 0.0
	of.add_child(made)
	return made


func _process(_delta: float) -> void:
	if stone._stone != null:
		stone._stone.visible = false
	_went.resize(stone.cells.size())
	for index: int in stone.cells.size():
		var gone := stone._state[index] >= CrumblingStone.Slab.FALLING
		if gone and not _went[index]:
			place.splash((stone.cells[index].x + 0.5) * TILE, 0.6)
		_went[index] = gone
	queue_redraw()


func _draw() -> void:
	for index: int in stone.cells.size():
		_draw_cell(index)


func _draw_cell(index: int) -> void:
	var state := stone._state[index]
	var drop := stone._drop[index]
	if state == CrumblingStone.Slab.GONE or drop > SINKS_BY:
		return
	var cell := stone.cells[index]
	var whole := state == CrumblingStone.Slab.WHOLE
	var sheet := WHOLE if whole else BROKEN
	var wide := sheet.get_width() / float(PICTURE_CELLS)
	var from := Rect2(posmod(cell.x, PICTURE_CELLS) * wide, 0.0, wide, sheet.get_height())
	var at := Vector2(cell) * TILE - stone.position
	var give := 0.0
	if state == CrumblingStone.Slab.LIT:
		give = 0.5 + 0.35 * sin(float(Engine.get_physics_frames()) * 1.3 + index)
	var turn := drop * 0.03 * (1.0 if index % 2 == 0 else -1.0)
	draw_set_transform(at + Vector2(TILE * 0.5, give + drop), turn)
	draw_texture_rect_region(sheet, Rect2(-TILE * 0.5, -ABOVE, TILE, PICTURE_TALL), from,
		Color(1.0, 1.0, 1.0, 1.0 - drop / SINKS_BY))
	draw_set_transform(Vector2.ZERO)
