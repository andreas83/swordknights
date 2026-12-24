class_name SnippedStrip
extends CrumblingStone
## Paper that is being cut from under him: crumbling stone in every rule it has, its fuse,
## its chain and its proof, and paper to look at. A pair of scissors comes along the line
## behind whoever is on it.


func _ready() -> void:
	super()
	# The city's stone is lit through a shader; paper is not.
	_stone.material = null


func _draw_stone() -> void:
	for index: int in cells.size():
		if _state[index] == Slab.GONE:
			continue
		var box := _slab_rect(index)
		box.size.y = 7.0
		if _state[index] == Slab.FALLING:
			var turn := _drop[index] * 0.012 * (1.0 if index % 2 == 0 else -1.0)
			_stone.draw_set_transform(box.get_center(), turn)
			box.position = -box.size * 0.5
		_stone.draw_rect(Rect2(box.position + Vector2(1.5, 2.5), box.size), Palette.ink)
		_stone.draw_rect(box, Palette.light_soft.lerp(Palette.paper, 0.35))
		_stone.draw_line(box.position, Vector2(box.end.x, box.position.y), Palette.ink, 1.6)
		_stone.draw_dashed_line(Vector2(box.position.x, box.end.y), box.end, Palette.ink, 2.0, 4.0)
		_stone.draw_set_transform(Vector2.ZERO)


## The scissors are where the cut is: under the slab that goes next.
func _draw_crack(index: int, box: Rect2) -> void:
	if _state[index] != Slab.LIT:
		return
	for other: int in cells.size():
		if _state[other] == Slab.LIT and frames_left(other) < frames_left(index):
			return
	var done := 1.0 - float(frames_left(index)) / float(maxi(1, fuse_frames()))
	Scissors.draw_pair(self, box.position + Vector2(TILE * done, 8.0), 0.0,
		0.12 + 0.4 * absf(sin(float(_frame) * 0.7)), 0.8)


func _shed_grit(_index: int) -> void:
	pass


func _burst(_at: Vector2) -> void:
	pass
