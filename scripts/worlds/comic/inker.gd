class_name Inker
extends Patrol
## The Inker: a guard who draws his own weapons, and draws the next one when the
## last has not worked.
##
## He has a pen's reach at first and the sentinel's clock. Every wound sends him back
## a step, out of the fight for DRAW_TIME, with the lines of a new thing coming out
## of his pen: a hammer that reaches further and takes longer to lift, and then a
## very long sword that reaches furthest and is the slowest of all. So the answer
## changes under the player's hands -- a step back that was enough is not -- while
## the raise stays the one telegraph the game has, through the same warn().
##
## Drawing is his opening. Whoever steps in then does not meet the next one.

enum Tool { PEN, HAMMER, LONGSWORD }

const HEARTS := 3
const DRAW_TIME := 0.85
## {raise, reach}: seconds up, and pixels past his front.
const TOOLS := {
	Tool.PEN: {"raise": Patrol.WINDUP_TIME, "reach": Patrol.REACH},
	Tool.HAMMER: {"raise": 0.6, "reach": 24.0},
	Tool.LONGSWORD: {"raise": 0.75, "reach": 32.0},
}

var tool: Tool = Tool.PEN


func _init() -> void:
	health = HEARTS
	worth = 6


## Bent over the page: the reel after a wound.
func is_drawing() -> bool:
	return state == State.STAGGER and is_equal_approx(stagger_length, DRAW_TIME)


func windup_time() -> float:
	return warn(float(TOOLS[tool]["raise"]))


func reach() -> float:
	return float(TOOLS[tool]["reach"])


func hit(from_x: float) -> bool:
	var killed := super(from_x)
	if not killed and state == State.STAGGER:
		stagger_length = DRAW_TIME
		tool = mini(tool + 1, Tool.LONGSWORD) as Tool
		cue.emit(&"cloth", {"pitch": 1.6})
	return killed


func strike_rect() -> Rect2:
	if state != State.STRIKE:
		return Rect2()
	var front := global_position.x + BODY.x * 0.5 * facing
	return Rect2(front if facing > 0 else front - reach(), global_position.y - CUT_HIGH,
		reach(), CUT_HIGH - CUT_LOW)


## He raises as far off as he can cut, less the sentinel's own margin.
func gap_to(rect: Rect2) -> float:
	var gap := super(rect)
	if rect != target_rect or gap <= 0.0:
		return gap
	return maxf(0.0, gap - (reach() - REACH))
