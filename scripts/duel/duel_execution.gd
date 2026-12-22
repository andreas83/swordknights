class_name DuelExecution
extends RefCounted
## THROW beside a fighter who is down: the execution, the one way out of it, and
## what happens to an executioner who is too slow.
##
## Static, and reads nothing but the two fighters, as DuelCombat is and for its
## reason: one call is one frame, and the frame is reproducible from the two
## snapshots. DuelCombat.resolve() calls it after the blades and the feet and
## before the swords in flight, so a cut beats an execution and an execution
## beats a throw, as everything on the ground does.
##
## ONE CLOCK. The executioner enters EXECUTE in his own step; the referee puts
## the other into SEIZED on that same frame, or tells him there is nobody there.
## So both count the same frames, and everything below asks the executioner's.
##
## WHOSE SWORD. His own, or with an empty hand theirs: a fighter who is down still
## holds it, and it is taken out of their hand on the first frame. Two empty hands
## have nothing to do it with.
##
## THE WAY OUT. A glint runs up the blade from the hilt. While it stands at the
## point -- DuelTuning.escape_window frames, five -- JUMP turns the move round.
## Pressed before that it is spent, and there is no second one. Each height has
## the glint at another moment (DuelTuning.escape_opens), so it has to be
## watched: one rhythm for all three would be learned in an evening.
##
## TURNED ROUND (REVERSAL). The victim has the executioner's sword, or their own
## if they still held one and then his is on the floor, and does to him what he
## was about to do, quicker. He is SEIZED with his way out spent: one escape in
## an execution, not a chain of them.
##
## THE OFFER. A fighter's own step cannot ask where the other is without the
## answer depending on which seat steps first. So the referee says it at the end
## of the frame (Fighter.prey), and the next frame's THROW reads that. It is a
## flag in the snapshot.

## How far apart in height the two may stand, and how much further apart than at
## the start before the hold is broken.
const LEVEL := 6.0
const GIVE := 8.0


static func is_at_it(fighter: Fighter) -> bool:
	return fighter.state == Fighter.State.EXECUTE or fighter.state == Fighter.State.REVERSAL


## Whether `att` could begin one on `def` now.
static func can_begin(att: Fighter, def: Fighter) -> bool:
	return (att.is_armed() or def.is_armed()) and att.is_free() and att.grounded \
		and def.state == Fighter.State.DOWNED and _within(att, def, att.tuning.execute_reach)


static func offer(a: Fighter, b: Fighter) -> void:
	a.prey = can_begin(a, b)
	b.prey = can_begin(b, a)


static func resolve(a: Fighter, b: Fighter, events: Array[Dictionary]) -> void:
	# At most one of the two is at it: the other is on the floor.
	if is_at_it(a):
		_step(a, b, events)
	elif is_at_it(b):
		_step(b, a, events)
	for pair: Array in [[a, b], [b, a]]:
		var held := pair[0] as Fighter
		if held.state == Fighter.State.SEIZED and not is_at_it(pair[1] as Fighter):
			held.take_part(Fighter.State.IDLE, 0.0, held.stance)


static func _step(att: Fighter, def: Fighter, events: Array[Dictionary]) -> void:
	var tuning := att.tuning
	var turned := att.state == Fighter.State.REVERSAL
	var frame := att.state_frame
	if frame == 1 and not turned:
		# The offer is a frame old: they may have got up, or been killed, since.
		if def.state != Fighter.State.DOWNED or not (att.is_armed() or def.is_armed()) \
				or not _within(att, def, tuning.execute_reach + 2.0):
			att.take_part(Fighter.State.IDLE, 0.0, att.stance)
			return
		att.facing = 1 if def.position.x >= att.position.x else -1
		if not att.is_armed():
			_swap_swords(att, def)
		def.take_part(Fighter.State.SEIZED, att.position.x, att.stance)
		events.append({"kind": "execution", "by": att.id, "victim": def.id, "at": def.position})
		return
	var blow := tuning.reversal_blow if turned else tuning.execute_blow(att.stance)
	if frame > blow:
		att.velocity.x = 0.0
		return
	if def.state != Fighter.State.SEIZED or not _within(att, def, tuning.execute_reach + GIVE):
		att.take_part(Fighter.State.IDLE, 0.0, att.stance)
		return
	if not turned and def.input.just_pressed_jump and not def.escape_spent:
		if frame >= tuning.escape_opens(att.stance) and frame < blow:
			_turn_round(att, def, events)
			return
		def.escape_spent = true
	if frame == blow:
		def.kill(att.id)
		events.append({
			"kind": "kill", "victim": def.id, "killer": att.id, "at": def.position,
			"stance": att.stance, "executed": true,
		})
	_close_in(att, def)


## The two change places. The swords are two before and two after: a victim with
## none takes his out of his hand, and one who has their own leaves him to drop it.
static func _turn_round(att: Fighter, def: Fighter, events: Array[Dictionary]) -> void:
	if not def.is_armed():
		_swap_swords(att, def)
	att.take_part(Fighter.State.SEIZED, def.position.x, att.stance)
	att.escape_spent = true
	def.take_part(Fighter.State.REVERSAL, att.position.x, att.stance)
	events.append({"kind": "reversal", "by": def.id, "from": att.id, "at": def.position})


static func _swap_swords(a: Fighter, b: Fighter) -> void:
	var held := a.blade
	a.blade = b.blade
	b.blade = held


## Up to the distance the three strokes are drawn for, over stone and not over
## anything else: nobody walks into a pit to stand better.
static func _close_in(att: Fighter, def: Fighter) -> void:
	var mark := def.position.x - att.facing * att.tuning.execute_stand
	var off := mark - att.position.x
	att.velocity.x = 0.0
	if absf(off) < 0.5 or not _footed(att, mark):
		return
	att.velocity.x = clampf(off * 15.0, -att.tuning.run_speed, att.tuning.run_speed)


static func _footed(att: Fighter, to: float) -> bool:
	if att.world == null:
		return false
	for i: int in 5:
		var x := lerpf(att.position.x, to, float(i) / 4.0)
		if not att.world.rect_hits_solid(Rect2(x - 1.0, att.position.y + 1.0, 2.0, 2.0)):
			return false
	return true


static func _within(att: Fighter, def: Fighter, reach: float) -> bool:
	return def.grounded and absf(def.position.x - att.position.x) <= reach \
		and absf(def.position.y - att.position.y) <= LEVEL
