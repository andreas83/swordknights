class_name DuelRead
extends RefCounted
## What the computer opponent makes of what it sees: where the other fighter
## is by now, how long they are helpless, which heights are open, which one
## their thrust will come at, and what the ground between them allows.
##
## Its own file because DuelBrain was at the length a file is allowed
## (.gdlintrc) and holds two different things: judging a picture, which is
## here, and choosing what to do about it, which stays there. It reads a
## DuelView and nothing else, by the brain's own rule, and it keeps the only
## things the brain remembers about its opponent: two counts of heights.
##
## No dice. A judgement that needs chance is handed the roll, so every draw is
## made by the brain, in one order, and a match still replays from its seed.

const DT := DuelRules.DT
const HIGH := DuelTuning.Stance.HIGH
const MID := DuelTuning.Stance.MID
const LOW := DuelTuning.Stance.LOW

## Seconds before a respawn just ahead that the runner stops to let it happen.
const RESPAWN_CAUTION := 0.6
## How much less a HIGH thrust is worth at a LOW guard: from there it is one button
## to a duck, and the thrust goes over it.
const OVER_THE_HEAD := 0.02
## How near a jump has to begin to be one at somebody.
const LEAP_FROM := 80.0
const LEAPS_KEPT := 4
## How far up, in px, a fighter in the air is out of a standing thrust's way.
const OVERHEAD := 9.0

## How often each of their heights has been seen: the least used is the open
## line most likely to stay open.
var _seen := PackedInt32Array([1, 1, 1])
## How often they have been seen to thrust at each height. A fighter who holds
## MID while walking and thrusts LOW every time is a LOW thrust coming, whatever
## the blade shows: this is what the guard is cut to at the edge of reach.
var _thrusts := PackedInt32Array([0, 0, 0])
## How often they have lately come at it through the air, less the times they have
## thrust with their feet on the ground.
var _leaps := 0
var _aloft := false
## How far ahead of an old picture this level leads them, 0 to 1.
var _anticipate := 0.0


func _init(anticipate: float = 0.0) -> void:
	_anticipate = anticipate


func learn(view: DuelView) -> void:
	var them := view.them
	if them.alive and them.armed and them.is_free():
		_seen[clampi(them.stance, 0, 2)] += 1
		if _seen[them.stance] > 4000:
			for i: int in 3:
				_seen[i] = maxi(1, _seen[i] / 2)
	if them.alive and them.state == Fighter.State.THRUSTING and them.state_frame == 1:
		_thrusts[clampi(them.stance, 0, 2)] += 1
		if them.grounded:
			_leaps = maxi(0, _leaps - 1)
		if _thrusts[them.stance] > 60:
			for i: int in 3:
				_thrusts[i] /= 2


	if not them.grounded and them.alive and not _aloft \
			and absf(them.position.x - view.me.position.x) < LEAP_FROM:
		_leaps = mini(LEAPS_KEPT, _leaps + 1)
	_aloft = not them.grounded


## Whether they make a habit of it. A jump is seen too late to be answered; the
## third one need not be seen.
func leaper() -> bool:
	return _leaps >= 2


## Where they probably are now: seen `age` frames ago, led by their speed as
## far as this level anticipates.
func their_x(view: DuelView) -> float:
	var lead := float(view.age - 1) * DT * _anticipate
	return view.them.position.x + view.them.velocity.x * lead


## Whether they are in the air above a thrust from here. A blade put up at somebody
## who is still coming down is in its recovery when they have landed.
func overhead(view: DuelView) -> bool:
	if view.them.grounded:
		return false
	var lead := float(view.age - 1) * DT * _anticipate
	var fall := view.them.velocity.y * lead + 0.5 * view.tuning.gravity * lead * lead
	return view.me.position.y - (view.them.position.y + fall) > OVERHEAD


## Whether both stand, but not on the same ground.
func on_another_level(view: DuelView) -> bool:
	return view.me.grounded and view.them.grounded \
		and absf(view.me.position.y - view.them.position.y) > OVERHEAD


## How many frames they will be unable to do anything, now, or 0.
func helpless(view: DuelView) -> int:
	var them := view.them
	var tuning := view.tuning
	var now := them.state_frame + view.age - 1
	var left := 0
	match them.state:
		Fighter.State.THRUSTING:
			if now > tuning.thrust_active:
				left = tuning.thrust_frames - now
		Fighter.State.SNATCH:
			if now > tuning.catch_window:
				left = tuning.snatch_frames - now
		Fighter.State.DISARMED:
			left = tuning.disarmed_frames - now
		Fighter.State.SWEEP:
			left = tuning.sweep_frames - now
		Fighter.State.DOWNED:
			left = tuning.downed_frames - now
		Fighter.State.CATCH:
			left = tuning.catch_settle - now
		Fighter.State.RISING:
			left = tuning.roll_recover - now
		Fighter.State.POMMEL:
			left = tuning.pommel_frames - now
		Fighter.State.STAGGER:
			left = tuning.stagger_frames - now
		Fighter.State.SQUASHED:
			left = tuning.squash_frames - now
		_:
			left = 0
	return maxi(0, left)


## The heights a thrust can kill through right now: anything they are not
## holding, and never over a ducking head.
func open_lines(view: DuelView) -> Array[int]:
	var them := view.them
	var lines: Array[int] = []
	var helpless := helpless(view) > 0 or not them.armed
	for line: int in [HIGH, MID, LOW]:
		if them.posture == DuelTuning.DUCKED and line == HIGH:
			continue
		if line == them.posture and not helpless:
			continue
		lines.append(line)
	if lines.is_empty():
		lines.append(MID)
	return lines


## Of the open lines, the one they go to least: the likeliest to stay open
## through a tell. `die` is the brain's roll, 0 to 1: the dice stay in one hand.
func pick_line(view: DuelView, die: float) -> int:
	var lines := open_lines(view)
	var weights := PackedFloat32Array()
	var total := 0.0
	var sum := float(_seen[0] + _seen[1] + _seen[2])
	for line: int in lines:
		var weight := 1.0 - float(_seen[line]) / sum + 0.15
		if line == HIGH and view.them.stance == LOW:
			weight *= OVER_THE_HEAD
		weights.append(weight)
		total += weight
	var roll := die * total
	for i: int in lines.size():
		roll -= weights[i]
		if roll <= 0.0:
			return lines[i]
	return lines[lines.size() - 1]


## The height a thrust from them is likeliest to come at: the one they hold --
## a ducking fighter holds LOW, and a thrust out of a duck comes up at LOW --
## unless one height has been most of their thrusts, three times or more.
func expected_thrust(view: DuelView) -> int:
	var total := _thrusts[0] + _thrusts[1] + _thrusts[2]
	if total >= 3:
		for line: int in [HIGH, MID, LOW]:
			if _thrusts[line] * 2 > total:
				return line
	return view.them.stance


## The height a blade comes down at out of a jump: LOW, unless they have shown
## another habit.
func expected_drop(view: DuelView) -> int:
	return expected_thrust(view) if _thrusts[0] + _thrusts[1] + _thrusts[2] >= 3 else LOW


## Whether the other fighter is about to reappear `within` px ahead. The rule is
## public -- at the window's leading edge, never nearer than RESPAWN_NEAREST
## except in front of the gate (DuelMatch.respawn_plan) -- and the column of
## light counting their respawn down is on the screen, so a player near the
## gate knows where and when as well. Asked of the match's own placement:
## this used to work the spot out again, a second copy of the rule.
func respawning_ahead(view: DuelView, dir: int, within: float) -> bool:
	var left := view.their_respawn - float(view.age - 1) * DT
	if left <= 0.0 or left > RESPAWN_CAUTION:
		return false
	var me := view.me
	var spot := MatchPlacement.ahead_of(
		view.strip, me.position.x, dir, DuelMatch.RESPAWN_LEAD, DuelMatch.RESPAWN_NEAREST)
	if not bool(spot["ok"]):
		return false
	var ahead := ((spot["position"] as Vector2).x - me.position.x) * float(dir)
	return ahead > 0.0 and ahead < within


## The nearest sword lying where feet can get to it. One that fell into the
## water or the spikes is not worth dying for.
func nearest_sword(view: DuelView) -> DuelView.Sword:
	var best: DuelView.Sword = null
	var best_d := INF
	for sword: DuelView.Sword in view.swords:
		if sword.flying:
			continue
		var column := floori(sword.position.x / ZoneStrip.TILE)
		var ground := view.strip.ground_row(column)
		if ground < 0 or sword.position.y > float(ground * ZoneStrip.TILE) + 4.0:
			continue
		var d := absf(sword.position.x - view.me.position.x)
		if d < best_d:
			best = sword
			best_d = d
	return best


## A roll goes a long way along the floor in the way the fighter faces, and
## a roll into the spike pit is a roll into the spike pit.
func roll_room(view: DuelView) -> bool:
	var me := view.me
	var travel := view.tuning.roll_travel()
	var end := me.position.x + float(me.facing) * (travel + view.tuning.body_width)
	return me.grounded and not DuelFeet.gap_between(view.strip, me, end)
