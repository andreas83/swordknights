class_name LakeMark
extends Node2D
## A torch and a relic at the Lake: a lantern on a post, which burns once he has reached it,
## and a piece of amber.

const DARK := preload("res://themes/lake/lantern0.webp")
const LIT := preload("res://themes/lake/lantern1.webp")
const AMBER := preload("res://themes/lake/amber.webp")
const LANTERN_SIZE := Vector2(14.0, 30.0)
const LANTERN_FEET := Vector2(7.0, 29.0)
const FLAME := Vector2(1.6, -19.0)
const AMBER_SIZE := Vector2(8.0, 8.0)

var of: Node

var _seconds := 0.0


static func over(node: Node) -> LakeMark:
	var made := LakeMark.new()
	made.of = node
	made.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	(node as CanvasItem).self_modulate.a = 0.0
	node.add_child(made)
	return made


func _process(delta: float) -> void:
	_seconds += delta
	queue_redraw()


func _draw() -> void:
	var relic := of as Relic
	if relic != null:
		if not relic.is_taken():
			_glow(Vector2.ZERO, 8.0, 0.16 + 0.05 * sin(_seconds * 1.7))
			draw_texture_rect(AMBER, Rect2(-AMBER_SIZE * 0.5
				+ Vector2(0.0, sin(_seconds * 1.4) * 0.6), AMBER_SIZE), false)
		return
	var lit := (of as Torch).claimed
	if lit:
		_glow(FLAME, 26.0, 0.20 + 0.03 * sin(_seconds * 9.0) + 0.02 * sin(_seconds * 23.0))
	draw_texture_rect(LIT if lit else DARK, Rect2(-LANTERN_FEET, LANTERN_SIZE), false)
	if lit:
		_glow(FLAME, 5.0, 0.7)


## Warm light in wet air: strongest where it burns.
func _glow(at: Vector2, reach: float, strength: float) -> void:
	for ring: int in 10:
		var t := 1.0 - float(ring) / 10.0
		draw_circle(at, reach * t, Palette.with_alpha(Palette.light, strength * 0.16), true, -1.0,
			true)
