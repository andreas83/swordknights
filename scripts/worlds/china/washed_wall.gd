class_name WashedWall
extends Mechanism
## A wall painted with ink that has not dried: in the way while it is dry, and a way while
## it rains (Rain).
##
## It never closes on anybody: whoever is in it when the rain stops has it wait for him. The
## proof takes it for nothing, because it always opens.

const RUNS := 22.0

## 1 while it stands, 0 when it has run off.
var ink := 1.0

var _raining := false


static func reach(mark: Dictionary, model: ReachModel) -> void:
	model.fixed_cells(Mechanism.mark_cells(mark), Tiles.Kind.EMPTY)


static func wired() -> bool:
	return true


func _setup() -> void:
	set_kind(Tiles.Kind.SOLID)


func _on_channel(on: bool) -> void:
	_raining = on


func meet(contact: Contact) -> void:
	var was := ink
	if _raining:
		ink = maxf(0.0, ink - 1.0 / RUNS)
		if ink < 0.4 and current_kind() == Tiles.Kind.SOLID:
			set_kind(Tiles.Kind.EMPTY)
	elif current_kind() == Tiles.Kind.SOLID or not _is_in_it(contact.body):
		if current_kind() != Tiles.Kind.SOLID:
			set_kind(Tiles.Kind.SOLID)
		ink = minf(1.0, ink + 1.0 / RUNS)
	if ink != was:
		queue_redraw()


func _is_in_it(body: Rect2) -> bool:
	return body.intersects(_box().grow(1.0))


func _box() -> Rect2:
	var out := cell_rect(cells[0])
	for cell: Vector2i in cells:
		out = out.merge(cell_rect(cell))
	return out


## A tall wash, darkest where the brush began. Running, it is so many strings, and between
## them one sees through.
func _draw() -> void:
	var box := _box()
	var at := box.position - position
	var many := roundi(box.size.x / 2.6)
	for i: int in many:
		var luck := ChinaSheet.die(i * 3.3 + cells[0].x)
		var here := clampf(ink * 1.5 - luck * 0.5, 0.0, 1.0)
		if here <= 0.0:
			continue
		var x := at.x + box.size.x * i / many
		var from := at.y - 5.0 * luck + (1.0 - here) * box.size.y * 0.7
		var top := Palette.with_alpha(Palette.ink, 0.98 * here)
		var low := Palette.with_alpha(Palette.shadow_deep, 0.92 * here)
		var wide := box.size.x / many * (0.35 + 0.65 * here)
		draw_primitive(PackedVector2Array([Vector2(x, from), Vector2(x + wide, from),
			Vector2(x + wide, at.y + box.size.y), Vector2(x, at.y + box.size.y)]),
			PackedColorArray([top, top, low, low]), PackedVector2Array())
