class_name WashedFloor
extends Mechanism
## A floor painted with ink that has not dried: it holds as long as it is dry, and runs
## down the paper when it rains (Rain).
##
## It is told by the rain and by nothing of its own. The proof takes it for a one-way floor,
## because it always comes back; that there is time enough to get across the widest one is
## what tests/unit/test_china_rain.gd holds, by measuring.

## Frames of rain it still holds for: whoever is on his last step makes it.
const HOLDS := 8
const RUNS := 26.0
const COMES := 16.0
const GROUP := &"washed_floors"

## 1 while it is there, 0 when it has run off.
var ink := 1.0

var _raining := false
var _frames := 0
var _drips: Array[Vector2] = []


static func reach(mark: Dictionary, model: ReachModel) -> void:
	model.fixed_cells(Mechanism.mark_cells(mark), Tiles.Kind.PLATFORM)


static func wired() -> bool:
	return true


func _setup() -> void:
	add_to_group(GROUP)
	set_kind(Tiles.Kind.PLATFORM)
	for i: int in cells.size() * 3:
		var x := (i + ChinaSheet.die(i + cells[0].x)) * TILE / 3.0
		_drips.append(Vector2(x, 0.3 + ChinaSheet.die(x + 5.0)))


## Whether the point `at` is on one: the end of a walker's beat, as crumbling stone is. Whoever
## lives here knows better than to stand on it.
static func gives_way(on: Level, at: Vector2) -> bool:
	if on == null or not on.is_inside_tree():
		return false
	var cell := Vector2i((at / TILE).floor())
	for node: Node in on.get_tree().get_nodes_in_group(GROUP):
		var washed := node as WashedFloor
		if washed != null and washed.level == on and washed.cells.has(cell):
			return true
	return false


func _on_channel(on: bool) -> void:
	_raining = on
	_frames = 0


func meet(_contact: Contact) -> void:
	_frames += 1
	var was := ink
	if _raining and _frames > HOLDS:
		if current_kind() != Tiles.Kind.EMPTY:
			set_kind(Tiles.Kind.EMPTY)
		ink = maxf(0.0, ink - 1.0 / RUNS)
	elif not _raining:
		ink = minf(1.0, ink + 1.0 / COMES)
		if current_kind() == Tiles.Kind.EMPTY:
			set_kind(Tiles.Kind.PLATFORM)
	if ink != was:
		queue_redraw()


## One heavy line. Running, it thins from the top and goes down in strings.
func _draw() -> void:
	var at := Vector2(cells[0]) * TILE - position
	var wide := cells.size() * TILE
	var many := cells.size() * 3
	if ink > 0.0:
		var tone := Palette.with_alpha(Palette.ink, minf(1.0, ink * 1.4))
		for i: int in many:
			var a := wide * i / many
			var b := wide * (i + 1) / many
			draw_primitive(PackedVector2Array([at + Vector2(a, 0.0), at + Vector2(b, 0.0),
				at + Vector2(b, _deep(b)), at + Vector2(a, _deep(a))]),
				PackedColorArray([tone, tone, tone, tone]), PackedVector2Array())
	if ink >= 1.0:
		return
	for drip: Vector2 in _drips:
		var down := (1.0 - ink) * 96.0 * drip.y
		var tone := Palette.with_alpha(Palette.shadow_deep, 0.75 * ink + 0.05)
		draw_line(at + Vector2(drip.x, down * 0.45), at + Vector2(drip.x, down + 7.0), tone,
			1.0 + 1.6 * ink)


func _deep(x: float) -> float:
	return (4.6 + 1.6 * sin(x * 0.19 + cells[0].x) + 0.9 * sin(x * 0.53)) * (0.4 + 0.6 * ink)
