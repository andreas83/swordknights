class_name DryFloor
extends Mechanism
## The way from one length of the hanging scroll into the next: he comes up through it, and
## it is floor from then on. Nobody drops back through it, so nobody who is up here falls
## further than to it, and a part that is meant to be rested in cannot be lost by a step.
##
## `;! mark = upward channel=a`, on the wire of the first seal over it. The wire is for the
## proof alone, which knows one-way floors and stone and nothing between: it takes the
## floor for one-way until that seal is down and for stone after, so a length once left is
## behind him there too, and the proof of a picture this high stays a second's work instead
## of eight. The real floor lets him up at any time, whatever a respawn has kept latched.


static func reach(mark: Dictionary, model: ReachModel) -> void:
	model.switch_cells(Mechanism.mark_cells(mark), Mechanism.mark_channel(mark),
		Tiles.Kind.PLATFORM, Tiles.Kind.SOLID)


static func wired() -> bool:
	return true


func _setup() -> void:
	set_kind(Tiles.Kind.PLATFORM)
	_body.collision_layer = Tiles.MASK_SOLID


## Drawn like the ground to both sides of it, but for the wash: that is where he came up.
func _draw() -> void:
	var at := Vector2(cells[0]) * TILE - position
	var many := cells.size() * 5
	for i: int in many:
		var a := at + Vector2(cells.size() * TILE * i / many, 0.0)
		var b := at + Vector2(cells.size() * TILE * (i + 1) / many, 0.0)
		draw_primitive(PackedVector2Array([a, b,
			b + Vector2(0.0, 3.0 + 1.8 * ChinaSheet.die(b.x + position.x)),
			a + Vector2(0.0, 3.0 + 1.8 * ChinaSheet.die(a.x + position.x))]),
			PackedColorArray([Palette.ink, Palette.ink, Palette.ink, Palette.ink]),
			PackedVector2Array())
