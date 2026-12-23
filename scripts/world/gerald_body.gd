class_name GeraldBody
extends Patrol
## The rest of Gerald (scripts/world/gerald.gd): a sentinel without a head, who
## goes home without it.
##
## A Patrol so that he is drawn by the art every guard is drawn by, and nothing
## else of one. He is not among the level's entities, so no referee, plate or
## respawn meets him; his own thinking is switched off; and he is on no foe's
## list. He goes where Gerald sends him, along a way laid out beforehand,
## because he cannot see where he is going and it would be odd if he fell in.

enum Doing { STUNNED, WALKING, HOPPING, WAITING, SEEKING, FITTING, SALUTING, STANDING }

## How long he stands there before he has understood.
const STUNNED_TIME := 1.1
const PACE := 40.0
const SEEK_PACE := 26.0
## A hop: its shortest time, the seconds a pixel adds, and how high.
const HOP_TIME := 0.38
const HOP_PER_PX := 0.0026
const HOP_HEIGHT := 20.0
## Close enough to bend down for it.
const ARM := 7.0
const FIT_TIME := 1.5
## When in it the head is in his hands, and when it is on.
const PICKED_AT := 0.55
const SALUTE_TIME := 2.6

var doing: Doing = Doing.STUNNED
var since := 0.0

## What is left of the way home: each point, and whether it is hopped to.
var _way: Array[Vector2] = []
var _hops: Array[bool] = []
var _from := Vector2.ZERO


func _ready() -> void:
	super()
	remove_from_group(Foe.GROUP)
	set_physics_process(false)
	art().lost = Severed.Part.HEAD
	_pose_for()


func art() -> PatrolArt:
	return get_node(^"Art") as PatrolArt


func has_weight() -> bool:
	return false


## Nobody is home. Nothing here can be fought.
func is_alive() -> bool:
	return false


## His head on, the wrong way round. It was the best that could be done.
func wear_head() -> void:
	art().lost = Severed.Part.NONE
	art().head_way = -1.0


func has_head() -> bool:
	return art().lost == Severed.Part.NONE


func send_home(way: Array[Vector2], hops: Array[bool]) -> void:
	_way = way
	_hops = hops


## Home, and with nothing else to do.
func is_waiting() -> bool:
	return doing == Doing.WAITING


## Goes to `x`, on this floor, where something has just come to lie.
func seek(x: float) -> void:
	if doing != Doing.WAITING and doing != Doing.SEEKING:
		return
	if doing != Doing.SEEKING:
		_do(Doing.SEEKING)
	var off := x - position.x
	if absf(off) > ARM:
		facing = 1 if off > 0.0 else -1


func wait() -> void:
	if doing != Doing.WAITING:
		_do(Doing.WAITING)


func is_beside(x: float) -> bool:
	return absf(x - position.x) <= ARM


func fit() -> void:
	_do(Doing.FITTING)


func salute() -> void:
	_do(Doing.SALUTING)


func stand() -> void:
	_do(Doing.STANDING)


func step(delta: float) -> void:
	since += delta
	state_time += delta
	velocity = Vector2.ZERO
	match doing:
		Doing.STUNNED:
			if since >= STUNNED_TIME:
				_next()
		Doing.WALKING:
			_walk(_way[0].x, PACE, delta)
			if is_equal_approx(position.x, _way[0].x):
				_arrive()
		Doing.HOPPING:
			_hop()
		Doing.SEEKING:
			_walk(position.x + facing * ARM, SEEK_PACE, delta)
		Doing.SALUTING:
			if since >= SALUTE_TIME:
				_do(Doing.STANDING)
	_pose_for()


func _walk(to_x: float, pace: float, delta: float) -> void:
	var was := position.x
	position.x = move_toward(was, to_x, pace * delta)
	if not is_equal_approx(position.x, was):
		facing = 1 if position.x > was else -1
	velocity.x = (position.x - was) / delta


## One hop, wherever it goes: a gap, or down off a wall.
func _hop() -> void:
	var to := _way[0]
	var length := HOP_TIME + HOP_PER_PX * absf(to.x - _from.x)
	var share := clampf(since / length, 0.0, 1.0)
	position = _from.lerp(to, share) - Vector2(0.0, HOP_HEIGHT * 4.0 * share * (1.0 - share))
	velocity.x = (to.x - _from.x) / length
	if share >= 1.0:
		cue.emit(&"land_soft", {"volume_db": -4.0})
		_arrive()


func _arrive() -> void:
	position = _way.pop_front()
	_hops.pop_front()
	_next()


## The next point of the way that is still ahead of him, or home.
func _next() -> void:
	while _way.size() > 1 and _way[0].x > position.x:
		_way.pop_front()
		_hops.pop_front()
	if _way.is_empty():
		_do(Doing.WAITING)
		return
	_from = position
	facing = 1 if _way[0].x > position.x else -1
	var level_with := absf(_way[0].y - position.y) < 1.0
	_do(Doing.HOPPING if _hops[0] or not level_with else Doing.WALKING)


func _do(what: Doing) -> void:
	doing = what
	since = 0.0
	state_time = 0.0
	_pose_for()


## The march is the guard's own. The rest only he needs.
func _pose_for() -> void:
	var t := since
	var pose := {}
	var armed := true
	match doing:
		Doing.STUNNED:
			# Swaying, and by the end of it a hand going up to where it was.
			var up := smoothstep(0.45, 0.8, t)
			pose = {"lean": sin(t * 5.0) * 0.8, "arm_b": lerpf(1.5, -1.25, up)}
		Doing.HOPPING:
			pose = {"stride": 3.0, "knee": 2.0, "hem_spread": 1.4, "arm_b": 2.6}
		Doing.WAITING, Doing.SEEKING:
			# Feeling his way with both hands.
			armed = false
			var feel := sin(t * 4.0)
			pose = {
				"arm_a": 0.15 + feel * 0.35, "arm_a_len": 6.4, "arm_b": 0.1 - feel * 0.35,
				"lean": 1.4, "blade_front": false,
			}
			if doing == Doing.SEEKING:
				var c := sin(t * 7.5)
				pose["stride"] = c * 1.6
				pose["bob"] = -absf(c) * 0.5
		Doing.FITTING:
			armed = false
			var down := smoothstep(0.0, 0.4, t) * (1.0 - smoothstep(PICKED_AT, 0.95, t))
			var up := smoothstep(PICKED_AT, 0.95, t)
			var twist := sin(t * 26.0) * 0.12 if t > 0.95 else 0.0
			pose = {
				"sink": 3.6 * down, "lean": 4.4 * down, "stance": 2.2,
				"arm_a": lerpf(1.1, -1.15 + twist, up), "arm_b": lerpf(1.2, -1.45 - twist, up),
				"arm_a_len": 5.4,
			}
		Doing.SALUTING:
			# The blade upright before the face, which is on the other side.
			var up := smoothstep(0.0, 0.25, t) * (1.0 - smoothstep(SALUTE_TIME - 0.4, SALUTE_TIME, t))
			pose = {
				"stance": lerpf(1.4, 0.5, up), "bob": -0.6 * up,
				"arm_a": lerpf(1.0, -0.35, up), "arm_a_len": lerpf(4.6, 4.2, up),
				"blade": lerpf(-1.95, -1.57, up), "blade_front": true,
			}
		Doing.STANDING:
			pose = {"bob": sin(t * 2.2) * 0.25}
	art().posed = pose
	art().armed = armed
