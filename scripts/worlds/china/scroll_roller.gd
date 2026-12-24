class_name ScrollRoller
extends Mechanism
## The rod a hanging scroll is rolled up on, lying across all of the picture: over it there
## is no picture yet, only the wall. When its seal is stepped on (SealStone) it rolls on up to
## where the next one lies, and lets the next length of the picture out under it.
##
## `;! mark = roller channel=a up=14` on every cell of the rod; `up` is how many cells to the
## next. It is stone until it goes and nothing after.

const PACE := 2.6
const THICK := 13.0
## Over the figures and everything painted: what is not unrolled is not seen.
const OVER := 8
## How far to both sides the wall is drawn, for the widest screen.
const ASIDE := 240.0

var _on := false
var _gone := 0.0
var _far := 0.0


static func reach(mark: Dictionary, model: ReachModel) -> void:
	model.switch_cells(Mechanism.mark_cells(mark), Mechanism.mark_channel(mark),
		Tiles.Kind.SOLID, Tiles.Kind.EMPTY)


static func wired() -> bool:
	return true


func _setup() -> void:
	z_index = OVER
	_far = float(params.get("up", 12)) * TILE
	_on = bus.is_on(channel)
	if _on:
		_gone = _far
	set_kind(Tiles.Kind.EMPTY if _on else Tiles.Kind.SOLID)


func _on_channel(on: bool) -> void:
	if on and not _on:
		_on = true
		set_kind(Tiles.Kind.EMPTY)
		cue.emit(&"chain", {"pitch": 0.6, "volume_db": -8.0})


func meet(_contact: Contact) -> void:
	if _on and _gone < _far:
		_gone = minf(_far, _gone + PACE)
		queue_redraw()


## The wall over it as far as the next rod, the roll of paper, and the rod's two ends.
func _draw() -> void:
	if _gone >= _far:
		return
	var at := Vector2(cells[0]) * TILE - position
	var wide := cells.size() * TILE
	var y := at.y - _gone + 2.0
	draw_rect(Rect2(at.x - ASIDE, y - _far + _gone - TILE, wide + ASIDE * 2.0,
		_far - _gone + TILE + THICK * 0.5), Palette.light_warm)
	var left := at.x - 30.0
	var long := wide + 60.0
	var tones: Array[Color] = [Palette.light, Palette.paper, Palette.light_soft, Palette.light,
		Palette.mid]
	for i: int in tones.size():
		draw_rect(Rect2(left, y + THICK * i / 5.0, long, THICK / 5.0 + 0.2), tones[i])
	for end: float in [left - 9.0, left + long]:
		draw_rect(Rect2(end, y + 1.5, 9.0, THICK - 3.0), Palette.ink)
	draw_rect(Rect2(at.x - ASIDE, y + THICK, wide + ASIDE * 2.0, 2.4),
		Palette.with_alpha(Palette.ink, 0.12))
