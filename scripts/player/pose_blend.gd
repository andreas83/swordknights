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
## Kept out of PlayerArt, which is past the file-length limit, and so that the
## rule is written once for every figure that wants it.

const TIME := 0.07
const NO_BLEND_STATES: Array[int] = [Player.State.HURT, Player.State.DEAD]

## The pose last drawn, which is where the next blend starts from.
var drawn: Dictionary = {}
## How far through the current blend we are, up to TIME.
var elapsed: float = TIME
## The pose the current blend eases from.
var source: Dictionary = {}
var _state: int = -1


func tick(delta: float) -> void:
	elapsed = minf(elapsed + delta, TIME)


## The pose to draw for `state`, given the pose its state wants. The target keeps
## moving during a blend, so a run cycle that starts is already under way.
func apply(state: int, target: Dictionary) -> Dictionary:
	if state != _state:
		_state = state
		var blend := not drawn.is_empty() and not NO_BLEND_STATES.has(state)
		source = drawn if blend else {}
		elapsed = 0.0 if blend else TIME
	var out := target
	if elapsed < TIME:
		out = eased(source, target, smoothstep(0.0, 1.0, elapsed / TIME))
	drawn = out
	return out


## Every numeric field of `to`, lerped from `from` by `w`. A field that is
## infinite on either side (the blade hidden, INF) is not interpolated: it
## takes the target, as it would without a blend.
static func eased(from: Dictionary, to: Dictionary, w: float) -> Dictionary:
	var out := to.duplicate()
	for key: String in to:
		if not from.has(key):
			continue
		var a: Variant = from[key]
		var b: Variant = to[key]
		if a is float and b is float and not is_inf(float(a)) and not is_inf(float(b)):
			out[key] = lerpf(float(a), float(b), w)
	return out
