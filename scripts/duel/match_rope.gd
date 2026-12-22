class_name MatchRope
extends RefCounted
## The rope's own rules: the window dragged after the leader, the trailing edge
## that pulls the other along, and when and by which rule a fallen fighter
## comes back.
##
## The state is DuelMatch's and stays there -- the scroll, the zone, the timers,
## `held` -- because the snapshot and the checksum have to know every field, and
## a field living elsewhere is a field one of them forgets. These are the rules
## that move it, static like MatchPlacement's, called by DuelMatch.step() in the
## order it argues. Each returns what happened, in order, for the match to put
## in the frame's record; nothing here signals anyone.
##
## Which of the two files a rule belongs in: MatchPlacement decides WHERE a
## fighter is put, from the strip and numbers alone; this decides WHEN, from
## the match.


## Every plan is made before anyone is put back: two fighters due together, from
## a double kill, are placed from the same picture whichever seat comes first.
static func advance_respawns(fight: DuelMatch) -> Array[Dictionary]:
	var happened: Array[Dictionary] = []
	var due: Array[int] = []
	for slot: int in fight.seats.size():
		if fight.respawn[slot] <= 0.0:
			continue
		fight.respawn[slot] -= DuelMatch.DT
		if fight.respawn[slot] <= 0.0:
			due.append(slot)
	var plans: Array[Dictionary] = []
	for slot: int in due:
		plans.append(fight.respawn_plan(slot))
	for i: int in due.size():
		var slot := due[i]
		fight.respawn[slot] = 0.0
		fight.held[slot] = 0
		var at: Vector2 = plans[i]["position"]
		var facing: int = int(plans[i]["facing"])
		fight.seats[slot].respawn_at(at, facing)
		happened.append({"kind": "respawned", "slot": slot, "at": at, "facing": facing})
	return happened


## Where a fighter will come back: ahead of the leader at the window's leading
## edge, facing them, on open ground (MatchPlacement.ahead_of argues the
## algorithm, where it leaves the specification's distance, and the pacifist
## line it keeps). Asked through DuelMatch.respawn_plan().
##
## NOBODY TO BE AHEAD OF. With no leader -- before the first kill -- a fighter
## comes back on its mark. With a leader who is down too -- a double kill keeps
## the initiative where it was (DuelMatch._settle_initiative) and puts both on
## the floor -- there is nobody standing to be ahead of, and both come back in
## the window as it is (MatchPlacement.in_window): the leader on the side away
## from its gate, the other between it and the gate, as far apart as the marks.
## The same rule for either seat, so neither comes back a zone from the fight.
static func plan(fight: DuelMatch, slot: int) -> Dictionary:
	var leader := fight.leader_slot()
	if leader < 0:
		# Nobody is leading, so there is no direction to be ahead in, and the
		# window has never moved: back to the mark.
		return MatchPlacement.on_mark(fight.strip, slot)
	var direction := ZoneStrip.goal_direction(leader)
	if leader == slot or not fight.seats[leader].is_alive():
		return MatchPlacement.in_window(fight.strip, fight.scroll, direction, slot == leader)
	return MatchPlacement.ahead_of(fight.strip, fight.seats[leader].position().x, direction,
		DuelMatch.RESPAWN_LEAD, DuelMatch.RESPAWN_NEAREST)


## Drags the window after the leader, one way only. A leader's corpse -- after
## a double kill -- drags nothing: thrown toward its gate, it hauled the window.
static func drag_window(fight: DuelMatch) -> Array[Dictionary]:
	var happened: Array[Dictionary] = []
	var leader := fight.leader_slot()
	if leader < 0 or not fight.seats[leader].is_alive():
		return happened # neutral: the court is closed at both ends

	var direction := ZoneStrip.goal_direction(leader)
	if not fight.can_scroll(direction):
		return happened

	var strip := fight.strip
	var wanted := clampf(
		fight.seats[leader].position().x - strip.zone_width() * DuelMatch.WINDOW_ANCHOR,
		0.0, fight.max_scroll()
	)
	# The ratchet. Everything about "running the wrong way does not scroll the
	# world" is this line: the window may close on the leader's goal and may
	# never back away from it.
	fight.scroll = minf(fight.scroll, wanted) if direction < 0 else maxf(fight.scroll, wanted)

	var was := fight.zone_index
	fight.zone_index = strip.zone_of_x(fight.scroll + strip.zone_width() * 0.5)
	if fight.zone_index != was:
		happened.append({"kind": "zone", "index": fight.zone_index})
	return happened


## Keeps the fight on the screen.
##
## The TRAILING edge is a wall: a fighter who falls behind is pushed along by it,
## which is the rope pulling. The LEADING edge is not: the one who is not
## leading may give ground toward the gate they defend, and a respawn the
## window had no open ground for stands just beyond it until the leader
## arrives. In neutral both edges hold, and the zone is a closed court.
##
## PASSED. A fighter the trailing edge has held for PASSED_HOLD frames running
## has been got past, and is put back ahead of the runner as a respawn would
## be: Nidhogg's comeback for the one left behind. Not a death -- nobody scores
## -- and counted in `held`, snapshot state, so both peers re-place together.
static func hold_inside(fight: DuelMatch) -> Array[Dictionary]:
	var happened: Array[Dictionary] = []
	var direction := fight.leader_direction()
	var left := fight.scroll + DuelMatch.WINDOW_WALL
	var right := fight.scroll + fight.strip.zone_width() - DuelMatch.WINDOW_WALL

	for slot: int in fight.seats.size():
		var seat := fight.seats[slot]
		if not seat.is_alive():
			fight.held[slot] = 0
			continue # a corpse may fall out of frame
		var at := seat.position()
		var x := at.x
		if direction <= 0:
			x = minf(x, right)
		if direction >= 0:
			x = maxf(x, left)
		var shoved := x != at.x
		if shoved:
			seat.set_position(MatchPlacement.shoved_onto_ground(fight.strip, Vector2(x, at.y)))
		var passed := shoved and direction != 0 and fight.phase == DuelMatch.Phase.FIGHTING
		fight.held[slot] = fight.held[slot] + 1 if passed else 0
		if fight.held[slot] >= DuelMatch.PASSED_HOLD:
			happened.append_array(_put_back_ahead(fight, slot))
	return happened


## The passed fighter, re-placed exactly as a respawn, and only ever ahead: by
## the gate the spot is pinned, and one behind the runner is the edge again.
static func _put_back_ahead(fight: DuelMatch, slot: int) -> Array[Dictionary]:
	fight.held[slot] = 0
	var leader := fight.leader_slot()
	var spot := fight.respawn_plan(slot)
	var at: Vector2 = spot["position"]
	if leader < 0 or leader == slot or not fight.seats[leader].is_alive() \
			or not bool(spot["ok"]) \
			or (at.x - fight.seats[leader].position().x) * fight.leader_direction() <= 0.0:
		return []
	var facing: int = int(spot["facing"])
	fight.seats[slot].respawn_at(at, facing)
	return [{"kind": "respawned", "slot": slot, "at": at, "facing": facing, "passed": true}]
