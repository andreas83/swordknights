class_name PoseBlend
extends RefCounted
## Eases the figure's drawn pose between states instead of snapping to them.
##
## A state change would otherwise land the figure in its new pose in one frame:
## a walk that stops dead, a jump that stretches on the spot. The pose drawn
## eases from the last one that was drawn over TIME (about four frames at 60 Hz,
## quick enough not to read as lag) instead. It is visual only: the simulation
## never reads it, and PlayerArt's _posture() stays a pure function of state.
## Hurt and death are left to snap, because a hit has to read on its frame.
##
## Kept out of PlayerArt so that the rule is written once for every figure
## that wants it.

const TIME := 0.07
const NO_BLEND_STATES: Array[int] = [Player.State.HURT, Player.State.DEAD]
const ANGLES: Array[String] = ["arm_a", "arm_b", "blade", "spin", "yaw"]

## The pose last drawn, which is where the next blend starts from.
var drawn: Dictionary = {}
## How far through the current blend we are, up to TIME.
var elapsed: float = TIME
## The pose the current blend eases from.
var source: Dictionary = {}
var _state: int = -1
var _stroke: int = 0
## This blend goes into a stroke: most of it on the first frame, so the arm is seen to
## answer the button.
var _at_once := false


func tick(delta: float) -> void:
	elapsed = minf(elapsed + delta, TIME)


## The pose to draw for `state`, given the pose its state wants. The target keeps
## moving during a blend, so a run cycle that starts is already under way.
##
## `stroke` counts the swings, so that one straight after another is a change too and
## starts from where the last one stopped. `turning` is eased()'s.
func apply(state: int, target: Dictionary, stroke := 0, turning := false) -> Dictionary:
	if state != _state or stroke != _stroke:
		_at_once = stroke != _stroke
		_state = state
		_stroke = stroke
		var blend := not drawn.is_empty() and not NO_BLEND_STATES.has(state)
		source = drawn if blend else {}
		elapsed = 0.0 if blend else TIME
	var out := target
	if elapsed < TIME:
		var w := elapsed / TIME
		out = eased(source, target, w * (2.0 - w) if _at_once else smoothstep(0.0, 1.0, w), turning)
	drawn = out
	return out


## Every numeric field of `to`, lerped from `from` by `w`. A field that is
## infinite on either side (the blade hidden, INF) is not interpolated: it
## takes the target, as it would without a blend.
##
## `turning` takes the angles the short way round. Without it a blade at rest behind him
## goes to a blade behind his head through the front, at whoever stands there: a cut that
## was never made, on the frames before the one that was.
static func eased(from: Dictionary, to: Dictionary, w: float, turning := false) -> Dictionary:
	var out := to.duplicate()
	for key: String in to:
		if not from.has(key):
			continue
		var a: Variant = from[key]
		var b: Variant = to[key]
		if a is float and b is float and not is_inf(float(a)) and not is_inf(float(b)):
			if turning and key in ANGLES:
				out[key] = lerp_angle(float(a), float(b), w)
			else:
				out[key] = lerpf(float(a), float(b), w)
	return out
