class_name Scissors
extends Mechanism
## A pair of scissors standing at the end of a dotted line. Hit them and they run along it
## (CutPiece), and what the line goes round is no longer part of the page.
##
## Only a sword sets them off: a page is cut on purpose. What was cut stays cut, through a
## respawn too -- a latched wire, like a plate's -- so the proof reads them as a plate that
## is pressed by standing within a sword's length of it.
##
##     ;! channel a latch
##     ;! mark C scissors channel=a

const IDLE_SNAP := 2.6

var _time := 0.0


func _setup() -> void:
	_time = float(cells[0].x % 7) * 0.4


static func wired() -> bool:
	return false


## Where a blade has to be.
func box() -> Rect2:
	return Rect2(Vector2(cells[0]) * TILE + Vector2(1.0, -5.0), Vector2(14.0, TILE + 5.0))


func is_used() -> bool:
	return bus != null and bus.is_on(channel)


func meet(contact: Contact) -> void:
	if is_used() or not contact.has_blade() or not contact.blade.intersects(box()):
		return
	cue.emit(&"sword_hit", {"pitch": 1.7, "volume_db": -6.0})
	bus.press(channel, self)


static func reach(mark: Dictionary, model: ReachModel) -> void:
	var at := Mechanism.mark_cells(mark)[0]
	var near: Array[Vector2i] = [at + Vector2i.LEFT, at, at + Vector2i.RIGHT]
	model.latch_on_stand(near, Mechanism.mark_channel(mark))


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


## Points down on the line, handles up, and every now and then they cannot help it. Used,
## they are gone: they went with the line.
func _draw() -> void:
	if is_used():
		return
	var at := fposmod(_time, IDLE_SNAP)
	var snap := maxf(0.0, sin(at * 14.0)) if at < 0.45 else 0.0
	draw_pair(self, Vector2(0.0, -1.0), PI * 0.5, 0.2 + 0.3 * snap, 1.05)


## A pair of scissors with its points at `tip`, looking along `way`, `open` in radians.
static func draw_pair(on: CanvasItem, tip: Vector2, way: float, open: float, size: float) -> void:
	var pivot := tip - Vector2.from_angle(way) * 11.0 * size
	for pass_no: int in 2:
		for side: float in [-1.0, 1.0]:
			var along := Vector2.from_angle(way + open * side)
			var ring := pivot - Vector2.from_angle(way + (0.5 + open * 0.5) * side) * 9.0 * size
			var point := pivot + along * 11.5 * size
			if pass_no == 0:
				on.draw_line(pivot, point, Palette.ink, 5.0 * size)
				on.draw_line(ring, pivot, Palette.ink, 4.4 * size)
				on.draw_circle(ring, 5.2 * size, Palette.ink)
				continue
			on.draw_line(pivot, point - along * 1.4, Palette.steel, 2.6 * size)
			on.draw_line(ring, pivot, Palette.cloth, 2.0 * size)
			on.draw_circle(ring, 4.0 * size, Palette.cloth)
			on.draw_circle(ring, 2.1 * size, Palette.light_soft)
	on.draw_circle(pivot, 1.4 * size, Palette.ink)
