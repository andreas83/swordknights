class_name MatchGlide
extends RefCounted
## Draws the fighters between two played frames while the match is slowed.
##
## A held match (MatchSlow) moves a fighter every fourth frame, and a figure that
## steps fifteen times a second is a stutter. So the figure -- its art, never the
## fighter -- is drawn on its way from where it was to where it is, over the
## frames the picture stays up for. At full speed that is one frame, and the
## art is exactly where the fighter is.
##
## Presentation only: nothing reads it back.

## Further than this in a frame is a respawn or a correction, not a stride.
const STRIDE := 24.0

var _was: Array[Vector2] = [Vector2.INF, Vector2.INF]
var _now: Array[Vector2] = [Vector2.INF, Vector2.INF]
var _clock := -1
var _age := 0


## Call once after every step.
func follow(fight: DuelMatch) -> void:
	_age += 1
	if fight.clock != _clock:
		_clock = fight.clock
		_age = 0
		for slot: int in fight.seats.size():
			_was[slot] = _now[slot]
			_now[slot] = fight.fighter_position(slot)
	# `frame` is the next to be stepped: the picture went up `_age` frames before
	# the last one that was.
	var spread := MatchSlow.spread(fight.slow_from, fight.frame - 1 - _age)
	var left := 1.0 - clampf(float(_age + 1) / float(spread), 0.0, 1.0)
	for slot: int in fight.seats.size():
		var art := fight.seats[slot].node.get_node_or_null(^"FighterArt") as Node2D
		if art == null:
			continue
		var back := _was[slot] - _now[slot]
		art.position = back * left if back.length() <= STRIDE else Vector2.ZERO
