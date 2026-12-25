class_name Daylit
extends Mechanism
## A floor that is there while the light is on it (Evening). In the dark there is only its
## edge to be seen, and an edge holds nobody.
##
## It goes and comes cell by cell, as the light does. Whoever lives here keeps off it
## (CrumblingStone.FLEETING), and whoever is on it when it goes falls with it.
##
## `;! mark = daylit` on its cells. The proof takes it for a one-way floor wherever an Evening
## passes over it, for its light comes by for everybody who does not stand about; without one
## nothing ever lights it, and it is air.

var _lit: Array[bool] = []
var _evening: Evening


static func reach(mark: Dictionary, model: ReachModel) -> void:
	var cell: Vector2i = mark["cell"]
	for other: Dictionary in model.level.entities if model.level != null else []:
		if String(other["kind"]) == "evening" and cell.x >= (other["cell"] as Vector2i).x \
				and cell.x < int((other["params"] as Dictionary).get("to", 0)):
			model.fixed_cells(Mechanism.mark_cells(mark), Tiles.Kind.PLATFORM)
			return


func _setup() -> void:
	add_to_group(CrumblingStone.FLEETING)
	set_kind(Tiles.Kind.PLATFORM)
	_lit.resize(cells.size())
	_lit.fill(true)


func is_lit(index: int) -> bool:
	return _lit[index]


func meet(_contact: Contact) -> void:
	if not is_instance_valid(_evening):
		_evening = Evening.over(level, cells[0].x * TILE, get_parent())
	var changed := false
	for i: int in cells.size():
		var now := _evening != null and _evening.is_lit((cells[i].x + 0.5) * TILE)
		if now != _lit[i]:
			_lit[i] = now
			changed = true
	if changed:
		_hold_where_it_is_lit()


func _hold_where_it_is_lit() -> void:
	level.clear_overlay(self)
	for i: int in cells.size():
		(_body.get_child(i) as CollisionShape2D).disabled = not _lit[i]
		if _lit[i]:
			level.set_overlay(cells[i], Tiles.Kind.PLATFORM, self)
