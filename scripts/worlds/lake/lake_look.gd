class_name LakeLook
extends RefCounted
## Where the camera of the Lake stands: the one world that is a film moves it like one.
##
##     on his way   HOME, over his shoulder's height
##     a fight      NEAR, low, and on the middle of the two rather than on him
##     the kill     nearer still for a moment, when nobody else is left to fight
##     the ice      FAR and level with the water: he is small, the mountain is not, and
##                  the picture is the same upside down
##
## On a few stretches it also goes some way round him (SWINGS), and once round the last man
## to fall. That is a matter of where he is and not of when, so it goes as he goes and stands
## when he stands; and it is square to the level again before anybody can reach him. A fight
## is read from the side.
##
## What it does is worked out from where
## people stand, not marked in the level. Stepped on the simulation's clock, because a foe
## acts only while the camera shows him (CameraView).

const HOME := 1.5
const NEAR := 2.0
const NEAREST := 2.25
const FAR := 1.0
## How near a fight has to be, and how level.
const FIGHT := 78.0
const FIGHT_HIGH := 40.0
## What a frame around two people shows beside them, in units, both sides together.
const AROUND := 62.0
## Seconds the camera stays with a fight that is over, and with the last man down.
const LINGER := 0.9
const LAST := 1.3
## The ice: how far from its edge the camera has gone all the way back, and how much land
## between two sheets of it still counts as the ice.
const SHORE := 56.0
const ROCK := 140.0
## How far over him the frame sits, and how far the horizon is let down, in a fight.
const FIGHT_RISE := 13.0
const FIGHT_LOW := 7.0
const ICE_RISE := -3.0
## From which column to which it goes round him, and how far, in degrees. Over nothing is
## behind him: the way ahead runs off into the picture and all of it is seen, which it is
## not from in front of him, so on his way there is only the one.
const SWINGS: Array[Vector3] = [Vector3(3, 24, 24), Vector3(40, 60, 24), Vector3(76, 96, 20),
	Vector3(122, 152, 27)]
## And round the last man down, from in front.
const ROUND := -19.0

## A camera has weight: it starts slowly and it stops slowly (glide()).
const PACE_NEAR := 4.4
const PACE_BACK := 2.3
const PACE_ICE := 2.0
const PACE_ROUND := 2.6
const PACE_SQUARE := 6.0

var zoom := HOME
var aside := 0.0
var low := 0.0
## 0 on land to 1 far out on the ice, as the frame has it now.
var out := 0.0
## How far round him it has gone, in radians.
var turn := 0.0

var _sheets: Array[Vector2] = []
var _linger := 0.0
var _last := 0.0
var _held := HOME
## How fast zoom, aside and low are going.
var _going := Vector3.ZERO
var _turning := 0.0


## The ice of a level, from the cells of its crumbling stones: from where to where, in units.
static func sheets_of(cells: Array[Vector2i]) -> Array[Vector2]:
	var columns: Array[int] = []
	for cell: Vector2i in cells:
		if not columns.has(cell.x):
			columns.append(cell.x)
	columns.sort()
	var sheets: Array[Vector2] = []
	for column: int in columns:
		var from := column * Tuning.TILE
		if not sheets.is_empty() and from - sheets[-1].y <= ROCK:
			sheets[-1].y = from + Tuning.TILE
		else:
			sheets.append(Vector2(from, from + Tuning.TILE))
	return sheets


## How far out on the ice somebody at `x` is, 0 to 1. A sheet too short to be out on is not.
static func out_on(sheets: Array[Vector2], x: float) -> float:
	var most := 0.0
	for sheet: Vector2 in sheets:
		var inside := minf(x - sheet.x, sheet.y - x)
		if sheet.y - sheet.x > SHORE * 2.0:
			most = maxf(most, smoothstep(-SHORE * 0.5, SHORE, inside))
	return most


## How far round somebody at `x` is seen from, in radians.
static func round_at(x: float) -> float:
	for swing: Vector3 in SWINGS:
		var along := (x / Tuning.TILE - swing.x) / (swing.y - swing.x)
		if along > 0.0 and along < 1.0:
			return deg_to_rad(swing.z) * sin(PI * along) ** 2
	return 0.0


## The zoom that has two people `apart` in a frame 180 units tall and `wide` across.
static func around(apart: float, wide: float) -> float:
	return clampf(wide / (absf(apart) + AROUND), HOME, NEAR)


## One step of something heavy on its way to `goal` without going past it: where it is then,
## and how fast it goes.
static func glide(now: float, going: float, goal: float, pace: float, delta: float) -> Vector2:
	var off := now - goal
	var push := (going + pace * off) * delta
	var left := exp(-pace * delta)
	return Vector2(goal + (off + push) * left, (going - pace * push) * left)


func setup(cells: Array[Vector2i]) -> void:
	_sheets = sheets_of(cells)


## Far off, for the end of the opening: it comes to him out of the mist.
func arrive() -> void:
	zoom = FAR
	_going = Vector3.ZERO


## Somebody died; `more` says whether anybody is left to fight.
func killed(more: bool) -> void:
	if not more:
		_last = LAST


## One step. `foe` is how far off whoever he fights is, or INF for nobody.
func step(delta: float, x: float, foe: float, wide: float) -> void:
	_last = maxf(0.0, _last - delta)
	var fighting := foe != INF
	_linger = LINGER if fighting else maxf(0.0, _linger - delta)
	var near := fighting or _linger > 0.0 or _last > 0.0
	if fighting:
		_held = around(foe, wide)
	var goal := _held
	if _last > 0.0:
		goal = minf(NEAREST, _held + NEAREST - NEAR)
	elif not near:
		goal = lerpf(HOME, FAR, out_on(_sheets, x))
	var pace := PACE_NEAR if near else (PACE_ICE if goal < zoom and zoom <= HOME else PACE_BACK)
	var now := glide(zoom, _going.x, goal, pace, delta)
	zoom = now.x
	_going.x = now.y
	if absf(zoom - goal) < 0.002 and absf(_going.x) < 0.01:
		zoom = goal
		_going.x = 0.0
	out = clampf((HOME - zoom) / (HOME - FAR), 0.0, 1.0)
	now = glide(aside, _going.y, foe * 0.5 if fighting else 0.0, PACE_NEAR, delta)
	aside = now.x
	_going.y = now.y
	now = glide(low, _going.z, FIGHT_LOW if near else 0.0, PACE_NEAR, delta)
	low = now.x
	_going.z = now.y


## How far over him the frame sits, where on land it would be `usual`.
func rise(usual: float) -> float:
	return lerpf(lerpf(usual, FIGHT_RISE, low / FIGHT_LOW), ICE_RISE, out)


## One step of the way round him; `foe` is anybody at all who could soon be at him, or INF.
func swing(delta: float, x: float, foe: float) -> void:
	var square := foe != INF
	var goal := 0.0
	if not square:
		goal = deg_to_rad(ROUND) if _last > 0.0 else round_at(x)
	var now := glide(turn, _turning, goal, PACE_SQUARE if square else PACE_ROUND, delta)
	turn = now.x
	_turning = now.y
	if goal == 0.0 and absf(turn) < 0.002 and absf(_turning) < 0.01:
		turn = 0.0
		_turning = 0.0
