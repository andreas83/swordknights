class_name Brittle
extends Mechanism
## A wall that has gone brittle on one side, where the sun has been at it for longer than there
## have been people. From the other side it is a wall.
##
## `;! mark = brittle side=right channel=a`: what comes in from the right breaks it, for good
## (`;! channel a latch`). Only a stone that has been round comes from there (GoesRound).


static func reach(mark: Dictionary, model: ReachModel) -> void:
	model.switch_cells(Mechanism.mark_cells(mark), Mechanism.mark_channel(mark),
		Tiles.Kind.SOLID, Tiles.Kind.EMPTY)


static func wired() -> bool:
	return true


func _setup() -> void:
	set_kind(Tiles.Kind.EMPTY if bus != null and bus.is_on(channel) else Tiles.Kind.SOLID)


func is_whole() -> bool:
	return current_kind() == Tiles.Kind.SOLID


func area() -> Rect2:
	var out := cell_rect(cells[0])
	for cell: Vector2i in cells:
		out = out.merge(cell_rect(cell))
	return out


## 1 where its bad side is the right one.
func bad_side() -> int:
	return -1 if String(params.get("side", "right")) == "left" else 1


func gives_to(nose: Vector2, way: int) -> bool:
	return is_whole() and way == -bad_side() and area().grow(3.0).has_point(nose)


func give() -> void:
	set_kind(Tiles.Kind.EMPTY)


func _on_channel(on: bool) -> void:
	if on:
		give()
