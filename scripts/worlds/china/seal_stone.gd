class_name SealStone
extends Mechanism
## A seal, the red stone a painter signs with, lying on the picture where it was left. He
## steps on it, it prints, and what was missing is painted: everything on its wire
## (PaintedFloor, ScrollRoller). It prints once and stays down.
##
## `;! mark = seal channel=a` on the cells of the floor it lies on, and `;! channel a latch`:
## a picture once finished is not unfinished by a death.

const SINK := 3.0

## The red, from whoever paints this world.
var red := Color.TRANSPARENT

var _sink := 0.0


static func reach(mark: Dictionary, model: ReachModel) -> void:
	var own := Mechanism.mark_cells(mark)
	model.fixed_cells(own, Tiles.Kind.PLATFORM)
	model.latch_on_stand(Mechanism.cells_above(own), Mechanism.mark_channel(mark))


static func wired() -> bool:
	return true


func _setup() -> void:
	set_kind(Tiles.Kind.PLATFORM)
	if bus.is_on(channel):
		_sink = SINK


func meet(contact: Contact) -> void:
	var over := cell_rect(cells[0]).merge(cell_rect(cells[-1]))
	if not bus.is_on(channel) and Weight.prince_on(contact, over.position.y, over.position.x,
			over.end.x):
		bus.press(channel, self)
		cue.emit(&"masonry", {"pitch": 1.5, "volume_db": -5.0})
	if bus.is_on(channel) and _sink < SINK:
		_sink = minf(SINK, _sink + 0.5)
		queue_redraw()


## A block of red stone, no edge of it straight; and once it is down, what it printed: a
## frame and a path that turns in it, which is no word.
func _draw() -> void:
	var wide := cells.size() * TILE
	var at := Vector2(cells[0]) * TILE - position + Vector2(0.0, _sink * 0.4)
	_block(Rect2(at + Vector2(1.0, 0.0), Vector2(wide - 2.0, 8.0)))
	draw_line(at + Vector2(3.0, 5.4), at + Vector2(wide - 4.0, 5.0),
		Palette.with_alpha(Palette.ink, 0.35), 0.8)
	if _sink < SINK:
		return
	var from := Vector2(at.x + wide * 0.5 - 8.0, at.y + 13.0)
	_block(Rect2(from, Vector2(16.0, 16.0)))
	var path := PackedVector2Array()
	for turn: Vector2 in [Vector2(3.0, 13.0), Vector2(3.0, 3.2), Vector2(13.0, 3.0),
			Vector2(13.2, 13.0), Vector2(6.2, 13.0), Vector2(6.0, 6.4), Vector2(10.0, 6.2),
			Vector2(10.1, 10.0)]:
		path.append(from + turn)
	draw_polyline(path, Palette.paper, 1.3)


func _block(box: Rect2) -> void:
	var edge := PackedVector2Array()
	var corners: Array[Vector2] = [box.position, Vector2(box.end.x, box.position.y), box.end,
		Vector2(box.position.x, box.end.y)]
	for side: int in 4:
		for k: int in 6:
			var on := corners[side].lerp(corners[(side + 1) % 4], k / 6.0)
			# Its top is a floor, and stays one.
			var off := 0.0 if side == 0 else 1.5 * (ChinaSheet.die(on.x + on.y * 3.0) - 0.5)
			edge.append(on + Vector2(off, off * 0.7))
	draw_colored_polygon(edge, red)
