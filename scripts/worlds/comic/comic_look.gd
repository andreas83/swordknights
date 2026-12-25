class_name ComicLook
extends RefCounted
## Where the camera of the Comic stands. A page has no camera: it has panels, and between one
## and the next there is a gutter and no way across it. So it never moves nearer and never
## moves back. It is there, or it is not.
##
##     on his way    PAGE
##     a fight       PAIR, on the middle of the two
##     the kill      BLOW, for a moment, when nobody else is left to fight
##
## A cut in the middle of a parry is a parry missed, so a panel is held for HOLD before the
## next, and somebody has to go well out of a fight's reach before the page is whole again.

const PAGE := 1.25
const PAIR := 1.6
const BLOW := 2.0
## How near somebody has to come to be in a panel with him, and how far off he is out of it.
const NEAR := 54.0
const GONE := 92.0
## Seconds a panel is held at least, one with nobody left in it, and the last blow.
const HOLD := 0.7
const LINGER := 0.6
const LAST := 0.55

var zoom := PAGE
var aside := 0.0

var _held := HOLD
var _empty := 0.0
var _last := 0.0


## Somebody died `off` beside him; `next` is how far off the nearest of the others is, or INF.
## One who is not in the picture is not left to fight. True for a cut.
func killed(off: float, next: float) -> bool:
	if absf(next) < GONE or absf(off) > GONE:
		return false
	_last = LAST
	return _cut(BLOW, off * 0.5)


## One step. `foe` is how far off whoever he fights is, or INF for nobody. True for a cut.
func step(delta: float, foe: float) -> bool:
	_held += delta
	if _last > 0.0:
		_last -= delta
		if _last > 0.0:
			return false
		return _cut(PAIR if absf(foe) < NEAR else PAGE, foe * 0.5 if absf(foe) < NEAR else 0.0)
	_empty = 0.0 if absf(foe) < GONE else _empty + delta
	if zoom == PAIR:
		if absf(foe) < GONE:
			aside = lerpf(aside, foe * 0.5, 1.0 - exp(-5.0 * delta))
		if _empty >= LINGER and _held >= HOLD:
			return _cut(PAGE, 0.0)
	elif absf(foe) < NEAR and _held >= HOLD:
		return _cut(PAIR, foe * 0.5)
	return false


func _cut(to: float, beside: float) -> bool:
	var cut := to != zoom
	zoom = to
	aside = beside
	_held = 0.0
	return cut
