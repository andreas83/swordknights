class_name Rain
extends Mechanism
## Rain in beats: dry, a second of first drops, wet, dry again. Ink that has not dried runs in
## it, so whatever is painted wet in this part comes and goes with it: floors (WashedFloor),
## walls (WashedWall), and one kind of swordsman (Blot).
##
## The beat never changes, and it is seen all the time: the dark over the town comes down
## as the dry runs out, the first drops fall a second before the rain does, and that second
## is longer for whoever asked for longer warnings (Mechanism.warn()). Whatever goes, goes
## on the wire of this one thing, so nothing in the level can be out of step with it.
##
## `;! mark = rain channel=w dry=4.4 wet=2.6` anywhere in the sky, once in a level.

enum Air { DRY, TOLD, WET }

const GROUP := &"china_rain"
const TOLD_TIME := 1.0

var air: Air = Air.DRY

var _frames := 0
var _dry := 0
var _wet := 0


static func wired() -> bool:
	return true


## The rain over `level`, or null where it never rains.
static func over(level: Level) -> Rain:
	if level == null or not level.is_inside_tree():
		return null
	for node: Node in level.get_tree().get_nodes_in_group(GROUP):
		var rain := node as Rain
		if rain != null and rain.level == level and not rain.is_queued_for_deletion():
			return rain
	return null


func _setup() -> void:
	add_to_group(GROUP)
	_dry = roundi(float(params.get("dry", 4.4)) * 60.0)
	_wet = roundi(float(params.get("wet", 2.6)) * 60.0)


func told_frames() -> int:
	return ceili(warn(TOLD_TIME) * 60.0)


## Frames until the ink runs; 0 while it does.
func dry_left() -> int:
	match air:
		Air.DRY:
			return _dry - _frames + told_frames()
		Air.TOLD:
			return told_frames() - _frames
	return 0


## How much of it there is, 0 to 1, for whoever draws it.
func strength() -> float:
	match air:
		Air.TOLD:
			return 0.22 * float(_frames) / told_frames()
		Air.WET:
			return clampf(_frames / 14.0, 0.22, 1.0) * clampf((_wet - _frames) / 20.0, 0.0, 1.0)
	return 0.0


## How far the dry time has run, 0 to 1.
func gathered() -> float:
	return clampf(float(_frames) / _dry, 0.0, 1.0) if air == Air.DRY else 1.0


func meet(_contact: Contact) -> void:
	_frames += 1
	match air:
		Air.DRY:
			if _frames >= _dry:
				_go(Air.TOLD)
				cue.emit(&"cloth", {"pitch": 1.7, "volume_db": -14.0})
		Air.TOLD:
			if _frames >= told_frames():
				_go(Air.WET)
				bus.press(channel, self)
				cue.emit(&"cloth", {"pitch": 0.4, "volume_db": -5.0})
		Air.WET:
			if _frames >= _wet:
				_go(Air.DRY)
				bus.release(channel, self)


func _go(next: Air) -> void:
	air = next
	_frames = 0
