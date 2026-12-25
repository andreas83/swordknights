class_name ChinaLook
extends RefCounted
## Where the camera of China stands: far off, and always as far.
##
## It begins above him, in the empty paper, and comes down once. After that it only follows.
## It used to come nearer for every fight and to go on by itself when he stood, and each time
## all the mountains went past somebody who had not taken a step: the owner saw a background
## that moved too fast, and too often. What is far off moves because he does, and less.

const ZOOM := 1.2
## How far above him it begins, in units.
const ABOVE := 46.0
const PACE_DOWN := 1.1

## How far above its usual place the frame is.
var over := 0.0

var _going := 0.0


func begin() -> void:
	over = ABOVE
	_going = 0.0


func step(delta: float) -> void:
	var now := LakeLook.glide(over, _going, 0.0, PACE_DOWN, delta)
	over = now.x
	_going = now.y
