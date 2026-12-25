class_name LateThrust
extends RefCounted
## Shows a thrust that was over before this screen heard of it.
##
## Online the guest runs ahead of the host, so that its input arrives in time. The price
## is that whatever the host does reaches the guest inside a correction, already several
## frames old: six on a perfect line, ten at 50 ms each way, and at 100 ms a thrust can
## begin and end inside one correction. A sword is out for four. So the guest was cut down
## by a sword it never saw go out, while the host, who gets the guest's input in time, saw
## everything: one direction, every time (docs/netplay.md, "The late sword").
##
## So a thrust first seen late is drawn from its beginning -- the reach for as long as it
## always is, then the way back in what is left of the recovery, and never in less than
## SETTLE. The picture is then behind the match for a moment and says so nowhere, which is
## the honest half of the bargain: that blade was out, and has already done what it did.
## Whatever the fighter does next that has a picture of its own ends it.
##
## Presentation only. DuelMatch.thrusts is where it learns of a thrust; nothing here is
## read by a step, and a thrust seen in time is not touched.

## A thrust first seen on a later frame than this is late. Two is a match that stepped
## twice to catch up, and has lost one frame of four.
const IN_TIME := 2
## And one that began longer ago than this is history, not something to act out.
const FORGOTTEN := 30
## The least frames the figure takes to come back from the reach.
const SETTLE := 5
## Two thrusts by one seat begin at least a whole thrust apart. Nearer than this it is one
## thrust that a correction moved.
const SAME_THRUST := 7

const STANDING: Array[Fighter.State] = [
	Fighter.State.THRUSTING, Fighter.State.IDLE, Fighter.State.RUNNING, Fighter.State.JUMPING,
]

var _began: Array[int] = [-1, -1]
## Frames of the late thrust drawn so far, or -1 while none is; and how many it has.
var _drawn: Array[int] = [-1, -1]
var _whole: Array[int] = [0, 0]
var _clock := -1


## Call once after every step, as the scene does.
func follow(fight: DuelMatch) -> void:
	var moved := fight.clock != _clock # a held match holds the picture too
	_clock = fight.clock
	for slot: int in fight.seats.size():
		var fighter := fight.seats[slot].node as Fighter
		if fighter == null:
			continue
		_look(slot, fight.thrusts[slot], fighter, moved)
		var art := fighter.get_node_or_null(^"FighterArt") as FighterArt
		if art != null:
			art.swing = _frame(slot, fighter.tuning)
			art.swing_stance = fight.thrusts[slot].y


func _look(slot: int, thrust: Vector3i, fighter: Fighter, moved: bool) -> void:
	var tuning := fighter.tuning
	if thrust.x < 0:
		_drawn[slot] = -1
	elif _began[slot] < 0 or absi(thrust.x - _began[slot]) >= SAME_THRUST:
		var age := _clock - thrust.x
		var late := age > IN_TIME and age <= FORGOTTEN
		_drawn[slot] = 0 if late else -1
		_whole[slot] = maxi(tuning.thrust_frames - age + 1, tuning.thrust_active + SETTLE)
	elif _drawn[slot] >= 0 and moved:
		_drawn[slot] += 1
	_began[slot] = thrust.x
	if _drawn[slot] >= _whole[slot] or not _can_show(fighter, thrust.z):
		_drawn[slot] = -1


## Only on a figure that could still be the one that made it: on its feet, sword in hand,
## and turned the same way.
static func _can_show(fighter: Fighter, facing: int) -> bool:
	return STANDING.has(fighter.state) and fighter.is_armed() \
		and fighter.facing == facing and fighter.posture() != DuelTuning.DUCKED


## The frame of a thrust to draw, or 0 for whatever the fighter itself is doing.
func _frame(slot: int, tuning: DuelTuning) -> int:
	var at := _drawn[slot]
	if at < 0:
		return 0
	if at < tuning.thrust_active:
		return at + 1
	var back := float(at + 1 - tuning.thrust_active) / float(_whole[slot] - tuning.thrust_active)
	return roundi(lerpf(tuning.thrust_active, tuning.thrust_frames, back))
