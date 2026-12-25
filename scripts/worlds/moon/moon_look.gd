class_name MoonLook
extends RefCounted
## Where the camera of the Moon stands: on a tripod somebody left there.
##
## It does not follow him. He goes through the picture, and when there is too little of it
## left before him it turns, once and slowly, until he has most of it before him again, and
## then it stands. In a place where nothing moves, what does is him.

## How much of the picture he needs before him, in units: a jump here is eight tiles.
const BEFORE := 136.0
## Where it puts him: this far behind the middle.
const BEHIND := 84.0
## Turning round to look is not going back.
const TURNED := 0.45
const PACE := 3.2
## A move is over when it is this near its end.
const THERE := 1.5

var at := 0.0
var before := BEFORE
var behind := BEHIND
var pace := PACE

var _goal := 0.0
var _going := 0.0
var _facing := 1
var _turned := 0.0
var _half := 0.0
var _most := 0.0


## The one for up and down: the frame is half as high as it is wide, so he gets less of it,
## and a fall is quicker than a run, so it hurries.
static func upright() -> MoonLook:
	var out := MoonLook.new()
	out.before = 74.0
	out.behind = 34.0
	out.pace = 5.5
	return out


## `half` of what the frame shows, across, in a level `wide` units long.
func setup(x: float, facing: int, half: float, wide: float) -> void:
	_facing = facing
	_most = wide
	_half = half
	_goal = _inside(x + behind * facing)
	at = _goal
	_going = 0.0


## One step. True for a cut: he is somewhere else altogether, at a torch or behind a door.
func step(delta: float, x: float, facing: int, half: float) -> bool:
	if absf(x - clampf(at, half, maxf(half, _most - half))) > half * 1.1:
		setup(x, facing, half, _most)
		return true
	_half = half
	_turned = 0.0 if facing == _facing else _turned + delta
	if _turned >= TURNED:
		_facing = facing
		_turned = 0.0
	if half - (x - _goal) * _facing < before:
		_goal = _inside(x + behind * _facing)
	var now := LakeLook.glide(at, _going, _goal, pace, delta)
	at = now.x
	_going = now.y
	if absf(at - _goal) < THERE and absf(_going) < THERE:
		at = _goal
		_going = 0.0
	# However he got there, he is in it.
	at = _inside(clampf(at, x - half * 0.75, x + half * 0.75))
	return false


func is_still() -> bool:
	return _going == 0.0 and at == _goal


func _inside(x: float) -> float:
	return clampf(x, _half, maxf(_half, _most - _half))
