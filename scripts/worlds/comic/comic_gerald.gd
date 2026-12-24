class_name ComicGerald
extends WorldGerald
## Gerald at the end of a page. Where the last row is read to the left (ReadingOrder), he
## waits on the other side of the mirror, which is the side somebody comes from.

var _side := 1.0


func wait_on_the_right() -> void:
	_side = -1.0
	position.x = WAITS_AT
	_art.loose_facing = 1.0


func _roll(delta: float) -> void:
	super(delta)
	_art.position.x *= _side
	_art.rotation *= _side
