class_name ChinaLook
extends RefCounted
## Where the camera of China stands: a scroll is not looked at, it is rolled past the eye.
##
## It begins above him, in the empty paper, and comes down. When he stands and nobody is there
## it goes on by itself, slowly, the way he is looking, until there is more paper than man in
## the frame; and when he goes on, it waits for him. It comes to him for a fight.

const FAR := 1.05
const NEAR := 1.6
## Seconds the camera stays after a fight.
const LINGER := 1.1
## How far above him it begins, in units.
const ABOVE := 46.0
## How long he has to stand, in seconds, and how far on it then goes.
const STANDS := 1.6
const ON := 58.0

const PACE_FIGHT := 3.6
const PACE_DOWN := 1.1
const PACE_ON := 0.8
const PACE_BACK := 1.7

var zoom := FAR
var aside := 0.0
## How far above its usual place the frame is.
var over := 0.0

var _linger := 0.0
var _stood := 0.0
var _going := Vector3.ZERO


func begin() -> void:
	over = ABOVE
	_going.z = 0.0


func step(delta: float, fighting: bool, standing: bool, facing: int) -> void:
	_linger = LINGER if fighting else maxf(0.0, _linger - delta)
	var near := _linger > 0.0
	_stood = _stood + delta if standing and not near else 0.0
	var now := LakeLook.glide(zoom, _going.x, NEAR if near else FAR, PACE_FIGHT, delta)
	zoom = now.x
	_going.x = now.y
	var on := _stood > STANDS
	now = LakeLook.glide(aside, _going.y, ON * facing if on else 0.0,
		PACE_FIGHT if near else (PACE_ON if on else PACE_BACK), delta)
	aside = now.x
	_going.y = now.y
	now = LakeLook.glide(over, _going.z, 0.0, PACE_FIGHT if near else PACE_DOWN, delta)
	over = now.x
	_going.z = now.y
