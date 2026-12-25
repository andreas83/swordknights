class_name DuelMatch
extends DuelSim
## The tug-of-war: initiative, a strip of zones, respawns, and the two gates.
##
## This replaced the round state machine the duel started as, which has since
## been retired. A duel is no longer first-to-three on one screen; it is a
## rope. Kill the other fighter and
## the screen starts moving your way. Die and it stops, and then it starts
## moving theirs. Reach your own gate and the city takes you -- and the round
## is yours; the first to SERIES_WINS rounds takes the duel.
##
## `step(bits_a, bits_b)` keeps every promise the round duel made: one call is
## one frame, and that frame is a function of nothing but this object's state
## and those two bytes. See scripts/duel/match_sim.gd for the contract and
## docs/netplay.md for what it buys.
##
## WHAT IS SIMULATION AND WHAT IS NOT
## Initiative, the zone index, the scroll and both respawn timers are simulation
## state. They are in write_state(), they are in the checksum, and they are
## therefore the same on the host and on the client — which is the whole point:
## initiative derived independently on each peer is initiative that will
## eventually disagree, and the disagreement would be a match where one screen
## scrolls and the other does not.
##
## Gore and the camera are NOT. The decals are a presentation layer fed by
## signals (scripts/duel/gore.gd) and the camera reads the authoritative scroll
## rather than deciding anything (scripts/duel/match_camera.gd). One field
## hiding outside the snapshot is what produced the only desync this project has
## had; one presentation field hiding INSIDE it would be just as bad, because it
## would make the splatter pattern a thing two peers could diverge over.
##
## HOW THE SCENE IS TOLD, AND WHY NOT FROM INSIDE THE STEP
## Nothing in the step emits a signal. What happened goes into `events`, the
## step hands that to a MatchLedger, and the ledger says what the scene has not
## been told yet -- after every fresh step, and once at the end of a replay
## (DuelSim.end_replay). A frame NetSession steps again therefore rings nothing
## a second time, and a correction that changes what happened -- a predicted
## kill the host never had, or one it had that the client never predicted --
## is settled as the rule in scripts/duel/match_ledger.gd says: a new kill is
## told late, a kill that never happened has its blood taken back
## (`death_retracted`), and a kill the correction merely moved is moved without
## a second beat. The beats (`fighter_died` and the rest) ring once per real
## event; the record (`death_recorded`, `death_retracted`) follows the history.
##
## THE WINDOW, AND WHY IT IS NOT A ZONE INDEX THAT JUMPS
## The playable window is one zone wide and slides continuously. The leader drags
## it: it is positioned to hold them at its centre, and it may only ever move in
## the leader's goal direction — that one-way ratchet IS "the screen edge opens
## only in the leader's goal direction", and running the wrong way walks you into
## the trailing edge instead of scrolling the world. Because the window slides
## rather than snapping from zone to zone, crossing a boundary is not an event
## anywhere in this file, and there is nothing there to stutter. The zone index
## is still carried and still authoritative — it is what buckets the gore, what
## drives the streaming, and what the HUD counts — but it is a consequence of
## where the window is, not a thing the fight steps between.

signal initiative_changed(leader: int) ## -1 for neutral, otherwise a seat
signal zone_changed(index: int)
## The beat of a death: shake, word, sound. Once per death, when first known.
signal fighter_died(victim: int, killer: int, at: Vector2)
## The record of a death: where its blood goes. `frame` is the frame it happened
## on in the history as now known, which both peers agree on and seed the
## splatter from. `blow` is the way the killing blow travelled, +1 east and -1
## west, from where the killer stood; 0 for a hazard. A correction that moves a
## death retracts it and records it again; one that undoes it only retracts it.
signal death_recorded(victim: int, at: Vector2, frame: int, blow: int, height: int)
signal death_retracted(victim: int, frame: int)
signal fighter_respawned(slot: int, at: Vector2, facing: int)
signal leader_consumed(winner: int, at: Vector2)
signal match_over(winner: int)
## A round of the series is over and the next begins from the marks: the beat
## between rounds. `number` counts from 1; the score is in `series`.
signal round_started(number: int)
## A thrown sword was caught out of the air. Presentation only: the catch itself
## happened in DuelCombat and is in both fighters' state already.
signal blade_caught(catcher: int, thrower: int, at: Vector2)
## An execution was turned round on whoever began it.
signal execution_turned(by: int, at: Vector2)
## A pommel in a face, one turned by a blade, or feet on a head (DuelTricks).
signal trick_played(kind: StringName, at: Vector2)
## A slab of crumbling stone fell: the sound and the dust. Presentation; the
## fall itself is in `stones`, and what the floor looks like is read from
## there, so a predicted fall the host never had is put back by the state and
## only this beat -- rung once, by the ledger, like every other -- was early.
signal stone_fell(index: int, at: Vector2)

enum Phase {
	COUNTDOWN, ## Both on their marks in the middle zone. Inputs ignored.
	FIGHTING, ## The only phase in which a fighter can die or the world scroll.
	CONSUMED, ## The leader reached their gate and is being taken through it.
	MATCH_OVER,
}

## The spec's LeaderState, kept to its names. NEUTRAL is not a transitional
## state: a match opens in it, and nothing scrolls until someone has killed.
enum Initiative {
	NEUTRAL = 0,
	PLAYER_1 = 1,
	PLAYER_2 = 2,
}

## `thrusts` before a seat has made one.
const NO_THRUST := Vector3i(-1, 0, 1)

const DT := DuelRules.DT

## The respawn algorithm, from the specification.
const RESPAWN_DELAY := 2.0

## Both fighters stand on their marks while this runs down.
const COUNTDOWN_TIME := DuelRules.COUNTDOWN_TIME
## Long enough to watch the crowd take the winner off the board.
const CONSUMED_TIME := 2.4
## A duel is a series: the first to this many rounds -- gates reached -- wins
## it, which is a best of three. See _advance_phase() and THE SERIES in
## docs/duel-match.md.
const SERIES_WINS := 2
## How close to the gate's mouth the leader has to get.
const ENDPOINT_REACH := 20.0

## How far inside the window's edges a fighter is held. Half a body plus a
## little, so nobody is ever drawn half off the screen.
const WINDOW_WALL := 7.0
## Where in the window the leader is held. Centre: the leader always has half a
## screen of warning ahead of them and half a screen of rope behind.
const WINDOW_ANCHOR := 0.5
## How far ahead of the leader a fighter comes back: the leading wall of a
## window dragged to its anchor, 233 px, in view where the specification's
## screen and a half was not. Never nearer than RESPAWN_NEAREST; and where the
## window ahead holds no open ground, the nearest beyond it, never further than
## RESPAWN_REACH, its own walls' distance apart. MatchPlacement argues them.
const RESPAWN_LEAD := ZoneStrip.SCREEN_WIDTH * WINDOW_ANCHOR - WINDOW_WALL
const RESPAWN_NEAREST := 6.0 * ZoneStrip.TILE
const RESPAWN_REACH := ZoneStrip.SCREEN_WIDTH - 2.0 * WINDOW_WALL
## Frames a living fighter may be held against the trailing edge before it is
## put back ahead of the runner, as a respawn would put it: a second. Dragged
## along behind with nothing to do, the one passed lost the match to the first
## kill eleven times in twelve at EASY. See MatchRope.hold_inside().
const PASSED_HOLD := 60

var strip: ZoneStrip

## --- simulation state: everything step() reads, and the whole snapshot -----

var phase: Phase = Phase.COUNTDOWN
var phase_time: float = 0.0
var initiative: Initiative = Initiative.NEUTRAL
## Which zone the window is in. Authoritative, carried, and checksummed; see the
## class docstring for why it is derived from the scroll rather than stepped.
var zone_index: int = 0
## The left edge of the playable window, in strip coordinates.
var scroll: float = 0.0
## Seconds until each fighter comes back. Zero when they are up.
var respawn := PackedFloat64Array([0.0, 0.0])
## Frames each fighter has been held against the trailing edge, unbroken.
## Simulation state, in the snapshot and the checksum: it decides a re-placing.
var held := PackedInt32Array([0, 0])
var kills := PackedInt32Array([0, 0])
## Rounds each seat has won in this duel, and how many win it. In the snapshot
## and the checksum like the rest of the rope, so a client never needs to be
## told a round is over: it steps into the next one with the host. A test that
## measures one round says so by setting `series_wins` to 1.
var series := PackedInt32Array([0, 0])
var series_wins := SERIES_WINS
## The seat that reached a gate this round, and at the end of the series the
## seat that won it.
var winner: int = DuelRules.DRAW
## One byte per slab of the strip's crumbling stone: whole, burning, or fallen
## for good (StripHazards). Simulation state like a respawn timer: it is the
## floor, and it is in the snapshot and the checksum. Empty on a strip with
## none. The blades and floods need no state here; they are the frame's.
var stones := PackedByteArray()
## The frame the latest slow motion began on, -1 for none this round; how many
## frames have been held in this duel; and the buttons pressed on held frames,
## which the next one played is owed. All of it in the snapshot and the
## checksum: MatchSlow says what they decide.
var slow_from := -1
var stopped := 0
var carried := PackedInt32Array([0, 0])
## Frames played, which is what the blades and the floods go by: they slow with
## the fighters who have to pass them. `frame` stays the network's clock.
var clock: int:
	get:
		return frame - stopped
## Whether the next step() is one the match stands still for.
var holding: bool:
	get:
		return MatchSlow.holds(slow_from, frame)

var seats: Array[DuelSeat] = []

## Asked by set_arena() to put this match on another strip, when the host of an
## online duel names one this peer has not loaded. Set by the scene, which owns
## everything drawn around the strip; `func(id: String) -> bool`.
var arena_switch := Callable()

## Set by the scene to the real fighter. Left null in a test, which builds the
## placeholder in scripts/duel/match_stub_fighter.gd instead.
var fighter_scene: PackedScene = null
var fighter_profiles: Array[Resource] = [null, null]

var _view: ZoneView
## The collision a physics-bodied fighter moves against: the ground, and a body
## per slab of crumbling stone.
var _floor := MatchFloor.new()
var _fighter_bytes := 0
var _scratch := PackedByteArray()
var _built := false
## What the scene has been told, against what the history now holds. Not
## simulation: never in the snapshot, the checksum, or a step's decisions.
var _ledger := MatchLedger.new()
## Each seat's last thrust: the clock it began on, its stance and its facing; x is -1
## before the first. For LateThrust, and written on a replayed frame too, because a thrust
## may never be seen on any other. Not simulation either.
var thrusts: Array[Vector3i] = [NO_THRUST, NO_THRUST]
## Inside step(). Something that happens outside one -- a scripted kill, a
## test's -- waits in `_between` and is the next step's: that step is where its
## consequences (the respawn timer running down) begin, so that is the frame
## the state will say it happened on.
var _stepping := false
var _between: Array[Dictionary] = []
## Who each death in this step credits with the initiative (_settle_initiative).
## Empty between steps, so no part of what a snapshot carries.
var _claims: Array[int] = []
## What the fighters were last told about `replaying`.
var _fighters_replaying := false
## What a fighter is handed as its world on a strip with crumbling stone.
var _world: MatchGround


## --- construction ----------------------------------------------------------

## Builds the two fighters on the strip. `view` is optional: without one the
## match is pure simulation, which is how every test runs it.
func build(zones: ZoneStrip, view: ZoneView = null) -> bool:
	strip = zones
	_view = view
	_free_seats()
	_world = MatchGround.new(strip, self) if strip.hazards.stone_count() > 0 else null
	_floor.claim_layer(_world != null)

	for slot: int in 2:
		var fighter := _make_fighter()
		if fighter == null:
			push_error("the match has no fighter for seat %d" % slot)
			return false
		fighter.name = "Fighter%d" % slot
		add_child(fighter)

		var seat := DuelSeat.new()
		seat.bind(slot, fighter)
		if not seat.is_complete():
			push_error("seat %d's fighter does not answer the interface: %s"
				% [slot, seat.missing()])
			return false
		if not seat.give_world(strip, _world):
			push_error("seat %d's fighter refused the strip as its world" % slot)
			return false
		if not seat.collide_with(_floor.stone_layer):
			push_error("seat %d's fighter would not stand on the crumbling stone" % slot)
			return false
		seat.setup(fighter_profiles[slot])
		seat.on_died(_on_fighter_died)
		seats.append(seat)

	_fighter_bytes = seats[0].state_bytes()
	# A fighter that hashes itself may lay its state out however it likes. One
	# that does not is read back as float64s by checksum(), so it must be a
	# whole number of them.
	var aligned := _fighter_bytes > 0 and _fighter_bytes % 8 == 0
	if _fighter_bytes <= 0 or (not seats[0].hashes_itself() and not aligned):
		push_error("a fighter's state is %d bytes; it must be a whole number of"
			% _fighter_bytes + " float64s, or the fighter must hash itself")
		return false
	_scratch.resize(2 * _fighter_bytes)
	if seats[0].node is PhysicsBody2D:
		_floor.build(self, strip)
	_built = true

	reset_match()
	return true


## One frame of the crumbling stone, after the fighters have moved: lights the
## slabs under living feet, burns the lit ones, drops the spent ones.
func _advance_stones() -> void:
	if stones.is_empty():
		return
	var feet: Array[Vector3] = []
	for seat: DuelSeat in seats:
		var span := seat.feet()
		if span != Vector3.ZERO:
			feet.append(span)
	var dropped := strip.hazards.step_stones(stones, feet)
	if dropped.is_empty():
		return
	_floor.apply(stones)
	var tile := float(ZoneStrip.TILE)
	for i: int in dropped:
		var cell: Vector2i = strip.hazards.stones[i]
		_happened({"kind": "stone", "index": i,
			"at": Vector2(cell) * tile + Vector2(tile * 0.5, 0.0)})


## Takes the fighters of a previous build out of the tree and the physics
## space at once: a match put on another strip builds two new ones.
func _free_seats() -> void:
	for seat: DuelSeat in seats:
		if seat.node != null and seat.node.get_parent() == self:
			remove_child(seat.node)
			seat.node.queue_free()
	seats.clear()


func _make_fighter() -> Node2D:
	if fighter_scene != null:
		return fighter_scene.instantiate() as Node2D
	return StubFighter.new()


## A new duel: no rounds won, frame 0, and the first round.
func reset_match() -> void:
	frame = 0
	series = PackedInt32Array([0, 0])
	kills = PackedInt32Array([0, 0])
	stopped = 0
	events.clear()
	_between.clear()
	_claims.clear()
	_ledger.clear()
	thrusts.assign([NO_THRUST, NO_THRUST])
	_start_round()
	if not replaying:
		initiative_changed.emit(-1)
		zone_changed.emit(zone_index)


## Back to the middle zone, nobody leading, both fighters on their marks, the
## stone whole again. The frame runs on -- it is the clock the hazards and the
## network count by -- and so do the series and the kills.
func _start_round() -> void:
	phase = Phase.COUNTDOWN
	phase_time = 0.0
	initiative = Initiative.NEUTRAL
	respawn = PackedFloat64Array([0.0, 0.0])
	held = PackedInt32Array([0, 0])
	winner = DuelRules.DRAW
	slow_from = -1
	carried = PackedInt32Array([0, 0])
	stones = strip.hazards.fresh_stones()
	_floor.apply(stones)

	@warning_ignore("integer_division")
	var middle := strip.zone_count() / 2
	scroll = strip.zone_left(middle)
	zone_index = middle

	for slot: int in seats.size():
		# They start facing each other: seat 0 is on the left of the mark.
		seats[slot].respawn_at(strip.start_position(slot), 1 if slot == 0 else -1)
	_refresh_streaming()


## --- the step --------------------------------------------------------------

## One frame. Pure in this object's state and the two input bytes, and must be
## called from inside a physics frame: a fighter is a body in the physics space.
func step(bits_a: int, bits_b: int) -> void:
	events.assign(_between)
	_between.clear()
	if not _built:
		return
	_stepping = true
	_pass_replaying_on()

	# Outside the fight the fighters stand still. Zeroing the input rather than
	# skipping the simulation keeps the step uniform — gravity still runs, a
	# corpse still falls — and stops a button held through the countdown from
	# firing the instant it ends.
	var live := phase == Phase.FIGHTING
	if holding:
		carried[0] |= MatchSlow.pressed(seats[0], bits_a)
		carried[1] |= MatchSlow.pressed(seats[1], bits_b)
		stopped += 1
	else:
		_play(bits_a | carried[0] if live else 0, bits_b | carried[1] if live else 0, live)
	_ledger.record(frame, events)
	frame += 1
	_stepping = false
	_note_thrusts()
	if not replaying:
		_settle()


func _note_thrusts() -> void:
	for slot: int in seats.size():
		var fighter := seats[slot].node as Fighter
		if fighter != null and fighter.state == Fighter.State.THRUSTING:
			thrusts[slot] = Vector3i(
				clock - fighter.state_frame, fighter.stance, fighter.facing)


## A frame of the match that is not held.
func _play(bits_a: int, bits_b: int, live: bool) -> void:
	carried = PackedInt32Array([0, 0])
	seats[0].apply_bits(bits_a)
	seats[1].apply_bits(bits_b)

	seats[0].simulate(DT)
	seats[1].simulate(DT)
	var fought := DuelSeat.referee(seats[0], seats[1], strip, clock)
	MatchLedger.mark_heights(events, fought)
	events.append_array(fought)
	if live and MatchSlow.earned(self, fought):
		slow_from = frame + 1
	_settle_initiative()
	_advance_stones()

	if phase != Phase.MATCH_OVER:
		_report(MatchRope.advance_respawns(self))
		_report(MatchRope.drag_window(self))
		_report(MatchRope.hold_inside(self))

	if live:
		_check_endpoint()

	_advance_phase()
	_refresh_streaming()


## --- telling the scene -----------------------------------------------------

## Something happened. Into `events`, which is the record of this frame; the
## ledger decides when the scene hears of it.
func _happened(event: Dictionary) -> void:
	if _stepping:
		events.append(event)
	else:
		_between.append(event)


func _report(happened: Array[Dictionary]) -> void:
	for event: Dictionary in happened:
		_happened(event)


func _replay_ended() -> void:
	_pass_replaying_on()
	_settle()


## The fighters ring their own small beats -- a disarm, a clash, a knockdown --
## and must hold them during a replay as the match does.
func _pass_replaying_on() -> void:
	if _fighters_replaying == replaying:
		return
	_fighters_replaying = replaying
	for seat: DuelSeat in seats:
		if not seat.set_replaying(replaying):
			push_error("seat %d's fighter would not take replaying = %s"
				% [seat.slot, replaying])


## Tells the scene what it has not heard, takes back what did not happen, and
## moves what moved. See MatchLedger for the rule.
func _settle() -> void:
	var change := _ledger.settle(frame, _evidence())
	for event: Dictionary in change["retracted"]:
		if event["kind"] == "died":
			death_retracted.emit(int(event["victim"]), int(event["frame"]))
	for pair: Array in change["revised"]:
		var was: Dictionary = pair[0]
		var now: Dictionary = pair[1]
		if now["kind"] == "died":
			death_retracted.emit(int(was["victim"]), int(was["frame"]))
			death_recorded.emit(int(now["victim"]), now["at"] as Vector2, int(now["frame"]),
				int(now.get("blow", 0)), int(now.get("height", -1)))
	for event: Dictionary in change["told"]:
		_tell(event)


## What the state says about recent deaths, for the ledger to hold the
## timeline to. A respawn timer is set on the frame a fighter falls and runs
## down by one frame's worth every step played after, so it names that frame
## exactly (MatchSlow.frame_of() counts the held ones back in), and it is in the
## snapshot, so both peers read the same frame off it. It
## covers the two seconds it runs for, less a frame each end for rounding, and
## not at all once the match is over, when the timers stop.
func _evidence() -> Dictionary:
	if phase == Phase.MATCH_OVER:
		return {}
	var down := []
	for slot: int in seats.size():
		if respawn[slot] <= 0.0:
			down.append({})
			continue
		var ago := roundi((RESPAWN_DELAY - respawn[slot]) / DT)
		down.append({"frame": MatchSlow.frame_of(slow_from, frame, ago),
			"at": seats[slot].position()})
	var covered := roundi(RESPAWN_DELAY / DT) - 2
	return {"since": MatchSlow.frame_of(slow_from, frame, covered), "seats": down}


func _tell(event: Dictionary) -> void:
	match String(event["kind"]):
		"died":
			var victim := int(event["victim"])
			var at: Vector2 = event["at"]
			death_recorded.emit(victim, at, int(event["frame"]), int(event.get("blow", 0)),
				int(event.get("height", -1)))
			fighter_died.emit(victim, int(event["killer"]), at)
		"respawned":
			fighter_respawned.emit(
				int(event["slot"]), event["at"] as Vector2, int(event["facing"]))
		"initiative":
			initiative_changed.emit(int(event["leader"]))
		"zone":
			zone_changed.emit(int(event["index"]))
		"catch":
			blade_caught.emit(int(event["by"]), int(event["from"]), event["at"] as Vector2)
		"reversal":
			execution_turned.emit(int(event["by"]), event["at"] as Vector2)
		"bonk", "tink", "hop":
			trick_played.emit(StringName(event["kind"]), event["at"] as Vector2)
		"stone":
			stone_fell.emit(int(event["index"]), event["at"] as Vector2)
		"consumed":
			leader_consumed.emit(int(event["winner"]), event["at"] as Vector2)
		"round":
			round_started.emit(int(event["round"]))
		"over":
			match_over.emit(int(event["winner"]))
		_:
			pass


## --- initiative ------------------------------------------------------------

## Which seat is leading, or -1 for neutral.
func leader_slot() -> int:
	match initiative:
		Initiative.PLAYER_1:
			return 0
		Initiative.PLAYER_2:
			return 1
		_:
			return -1


## The specification's canScrollToZone, kept to the letter: player one pushes
## west and player two pushes east, and nothing else moves the world.
func can_scroll(direction: int) -> bool:
	if initiative == Initiative.PLAYER_1 and direction == -1:
		return true
	if initiative == Initiative.PLAYER_2 and direction == 1:
		return true
	return false


## Which way the leader is pushing, or 0 for neutral.
func leader_direction() -> int:
	var leader := leader_slot()
	return 0 if leader < 0 else ZoneStrip.goal_direction(leader)


func _take_initiative(slot: int) -> void:
	var next := Initiative.PLAYER_1 if slot == 0 else Initiative.PLAYER_2
	if next == initiative:
		return
	initiative = next
	_happened({"kind": "initiative", "leader": slot})


## The killer takes initiative.
##
## `killer` is -1 for a hazard, which the specification does not cover. The
## survivor takes it: there is no other reading that keeps the rope moving, and
## walking the other fighter into the cistern is a way of winning the exchange
## whether or not a blade was involved.
func _on_fighter_died(victim: int, killer: int) -> void:
	if victim < 0 or victim > 1:
		return
	# Already down and waiting to come back. A fighter cannot die twice, and a
	# fighter that reported it twice must not score twice.
	if respawn[victim] > 0.0:
		return

	var credited := killer if killer == 0 or killer == 1 else 1 - victim
	if credited != victim:
		kills[credited] += 1
		# Inside a step the claim waits for the referee to finish: the other
		# fighter may fall on this same frame. See _settle_initiative().
		if _stepping:
			_claims.append(credited)
		else:
			_take_initiative(credited)

	respawn[victim] = RESPAWN_DELAY
	var at := seats[victim].position()
	# Which way the blood is thrown. Read off positions the step already has,
	# and written only into the event: no step reads it back.
	var blow := 0
	if killer == 0 or killer == 1:
		blow = signi(roundi(at.x - seats[killer].position().x))
	# The gore layer hears of this one, by way of the ledger, and only of this
	# one; and it is one-way: nothing it does comes back into the step.
	_happened({"kind": "died", "victim": victim, "killer": killer, "at": at, "blow": blow})


## The initiative after a frame's deaths. One death hands it to the other
## fighter, as the spec says. Two on one frame -- a double kill, or a cut and a
## fall together -- hand it to nobody: it stays where it was. Settled death by
## death, in the order DuelCombat kills, every double kill went to seat two, who
## then came back on its start mark: a jump of the window of ~1,000 px.
func _settle_initiative() -> void:
	if _claims.size() == 1:
		_take_initiative(_claims[0])
	_claims.clear()


## --- respawn ---------------------------------------------------------------

## Where a fighter will come back, as a pure function of the current state:
## MatchRope.plan() has the rule. Callable at any time, including while the
## timer is still running, which is what gives the streaming two seconds of
## warning about a zone it is about to need. Returns { position, facing,
## column, pinned, ok }.
func respawn_plan(slot: int) -> Dictionary:
	if not _built:
		return MatchPlacement.on_mark(strip, slot)
	return MatchRope.plan(self, slot)


## --- the window ------------------------------------------------------------

func max_scroll() -> float:
	return float(strip.zone_count() - 1) * strip.zone_width()


func window_rect() -> Rect2:
	return Rect2(scroll, 0.0, strip.zone_width(), strip.world_size().y)


## --- the gate --------------------------------------------------------------

## "The leader reaching the final zone wins by being consumed at the endpoint."
func _check_endpoint() -> void:
	var leader := leader_slot()
	if leader < 0 or not seats[leader].is_alive():
		return
	var at := seats[leader].position()
	if absf(at.x - strip.goal_x(leader)) > ENDPOINT_REACH:
		return

	winner = leader
	series[leader] += 1
	_set_phase(Phase.CONSUMED)
	_happened({"kind": "consumed", "winner": leader, "at": at})


func _advance_phase() -> void:
	phase_time += DT
	match phase:
		Phase.COUNTDOWN:
			if phase_time >= COUNTDOWN_TIME:
				_set_phase(Phase.FIGHTING)
		Phase.CONSUMED:
			if phase_time < CONSUMED_TIME:
				pass
			elif series[winner] >= series_wins:
				_set_phase(Phase.MATCH_OVER)
				_happened({"kind": "over", "winner": winner})
			else:
				# The series goes on, on the same strip, from the marks, after
				# the same beat a match ends on: no handshake, no rematch.
				_start_round()
				_happened({"kind": "round", "round": series[0] + series[1] + 1})
				_happened({"kind": "initiative", "leader": -1})
				_happened({"kind": "zone", "index": zone_index})
		_:
			pass


func _set_phase(next: Phase) -> void:
	phase = next
	phase_time = 0.0


## --- streaming -------------------------------------------------------------

## Tells the view which zones it needs. Presentation only — the simulation's own
## geometry comes from ZoneStrip and is never streamed.
##
## The interests are both fighters and, crucially, any respawn whose timer is
## still running: its zone is realised when the timer STARTS, so the one build
## that travel does not announce has the full two seconds of warning.
func _refresh_streaming() -> void:
	if _view == null:
		return
	_view.focus(scroll, streaming_interests())


func streaming_interests() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for slot: int in seats.size():
		out.append(seats[slot].position().x)
		if respawn[slot] > 0.0:
			out.append(float((respawn_plan(slot)["position"] as Vector2).x))
	return out


## --- the shared simulation surface -----------------------------------------

func arena_identity() -> int:
	return strip.identity()


## The strip's name, which the host's WELCOME carries (DuelStrips).
func arena_id() -> String:
	return strip.id


## Puts the match on strip `id` if it is not on it already, through the scene's
## `arena_switch`, which rebuilds what is drawn around it. False if this build
## has no such strip or nothing here can switch. The handshake then compares
## arena hashes as before, so a strip of the same name that differs is still
## refused.
func set_arena(id: String) -> bool:
	if strip != null and strip.id == id:
		return true
	if not DuelStrips.is_strip(id) or not arena_switch.is_valid():
		return false
	return bool(arena_switch.call(id)) and strip.id == id


func match_length() -> int:
	return strip.zone_count()


## A host playing a different number of zones is not a match this peer can
## join. The strip hash would catch it too; this says it in the lobby in a
## sentence a player can act on.
func set_match_length(length: int) -> bool:
	return length == strip.zone_count()


## --- snapshots and the checksum --------------------------------------------
##
## The header is the match: initiative, the zone index, the scroll, both respawn
## timers, both trailing-edge counters, the slow motion, the series, the kills and
## the phase. Then both
## fighters' state blocks, written by the fighters themselves at their own
## offsets.
##
## Doubles for the four time-and-distance values, for the reason docs/netplay.md
## gives at length: they are GDScript floats compared against thresholds, and
## rounding a threshold comparison to 32 bits moves a transition by a whole
## frame. A respawn landing a frame early is a fighter appearing in a different
## place; a scroll a frame late is a gate reached or not reached.

const HEADER_BYTES := 60


## The header, both fighters, then one byte per slab of crumbling stone -- after
## the fighters, so a strip without stones has exactly the snapshot it had.
func snapshot_bytes() -> int:
	return HEADER_BYTES + 2 * _fighter_bytes + stones.size()


func fighter_state_bytes() -> int:
	return _fighter_bytes


func write_state() -> PackedByteArray:
	var buf := StreamPeerBuffer.new()
	buf.big_endian = false
	buf.put_u32(frame)
	buf.put_u8(int(phase))
	buf.put_u8(int(initiative))
	buf.put_u8(zone_index)
	buf.put_u8(strip.zone_count())
	buf.put_8(winner)
	buf.put_u8(mini(kills[0], 255))
	buf.put_u8(mini(kills[1], 255))
	buf.put_u8(series[0])
	buf.put_u8(series[1])
	buf.put_u8(series_wins)
	buf.put_u16(clampi(held[0], 0, 0xffff))
	buf.put_u16(clampi(held[1], 0, 0xffff))
	buf.put_u8(carried[0])
	buf.put_u8(carried[1])
	buf.put_32(slow_from)
	buf.put_u32(stopped)
	buf.put_double(phase_time)
	buf.put_double(respawn[0])
	buf.put_double(respawn[1])
	buf.put_double(scroll)

	var out := buf.data_array
	out.resize(snapshot_bytes())
	seats[0].write_state(out, HEADER_BYTES)
	seats[1].write_state(out, HEADER_BYTES + _fighter_bytes)
	var at := HEADER_BYTES + 2 * _fighter_bytes
	for i: int in stones.size():
		out[at + i] = stones[i]
	return out


func read_state(bytes: PackedByteArray) -> bool:
	var want := snapshot_bytes()
	if bytes.size() < want:
		push_error("match snapshot too short: %d of %d" % [bytes.size(), want])
		return false
	var buf := StreamPeerBuffer.new()
	buf.big_endian = false
	buf.data_array = bytes

	frame = buf.get_u32()
	phase = buf.get_u8() as Phase
	initiative = buf.get_u8() as Initiative
	zone_index = buf.get_u8()
	var zones := buf.get_u8()
	winner = buf.get_8()
	kills[0] = buf.get_u8()
	kills[1] = buf.get_u8()
	series[0] = buf.get_u8()
	series[1] = buf.get_u8()
	series_wins = buf.get_u8()
	held[0] = buf.get_u16()
	held[1] = buf.get_u16()
	carried[0] = buf.get_u8()
	carried[1] = buf.get_u8()
	slow_from = buf.get_32()
	stopped = buf.get_u32()
	phase_time = buf.get_double()
	respawn[0] = buf.get_double()
	respawn[1] = buf.get_double()
	scroll = buf.get_double()

	if zones != strip.zone_count():
		push_error("snapshot is for a %d-zone strip; ours has %d"
			% [zones, strip.zone_count()])
		return false

	seats[0].read_state(bytes, HEADER_BYTES)
	seats[1].read_state(bytes, HEADER_BYTES + _fighter_bytes)
	var at := HEADER_BYTES + 2 * _fighter_bytes
	stones = bytes.slice(at, at + stones.size())
	_floor.apply(stones)
	# Presentation bookkeeping, not state: from here on the history has not
	# happened yet, and will be recorded again as it is stepped.
	_ledger.rewind(frame)
	return true


## A fingerprint of the whole match, for comparing two simulations.
##
## The fighters' blocks are read back as float64s and quantised to 1/256 before
## hashing, which is what the round duel does field by field: a float differing
## in its last bit is noise, and a checksum that fired on noise would be ignored
## within a minute of play. That is why a fighter's state has to be a whole
## number of doubles — DuelSeat.state_bytes says so and build() enforces it.
func checksum() -> int:
	var words := PackedInt32Array()
	words.append(frame)
	words.append(int(phase))
	words.append(int(initiative))
	words.append(zone_index)
	words.append(winner)
	words.append(kills[0])
	words.append(kills[1])
	words.append(held[0])
	words.append(held[1])
	words.append(series[0])
	words.append(series[1])
	words.append(series_wins)
	words.append_array(carried)
	words.append(slow_from)
	words.append(stopped)
	words.append(quantise(phase_time))
	words.append(quantise(respawn[0]))
	words.append(quantise(respawn[1]))
	words.append(quantise(scroll))
	for i: int in stones.size():
		words.append(stones[i])

	if seats[0].hashes_itself():
		seats[0].checksum_into(words)
		seats[1].checksum_into(words)
		return fnv1a(words)

	seats[0].write_state(_scratch, 0)
	seats[1].write_state(_scratch, _fighter_bytes)
	var doubles := _scratch.size() / 8
	for i: int in doubles:
		words.append(quantise(_scratch.decode_double(i * 8)))
	return fnv1a(words)


## --- what the presentation layer asks --------------------------------------

func fighter_position(slot: int) -> Vector2:
	return seats[slot].position() if _built else Vector2.ZERO


func is_fighter_alive(slot: int) -> bool:
	return seats[slot].is_alive() if _built else false


func respawn_left(slot: int) -> float:
	return respawn[slot]


func zone_count() -> int:
	return strip.zone_count()
