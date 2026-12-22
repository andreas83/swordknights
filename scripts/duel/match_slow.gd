class_name MatchSlow
extends RefCounted
## Slow motion on the kills that decide something: which ones, for how long, and
## on which frames the match stands still.
##
## NOT Engine.time_scale. The tick is what every frame count in the duel is
## written in, two peers would have to agree on a float, and the sound would
## pitch down with it. The match is held instead: of the frames a slow lasts,
## DuelMatch.step() plays some and holds the rest, and since the only state is
## the frame it began on (`slow_from`, in the snapshot and the checksum), both
## peers hold the same ones and a replay holds them again. The camera, the blood
## and the sound are not simulation and run on, which is what makes it read as
## time slowing and not as a machine struggling.
##
## IT CHANGES WHAT IS SEEN AND NEVER WHAT HAPPENS. Everything in the match stands
## still together: fighters, timers, the window, and the blades and floods, which
## go by DuelMatch.clock -- the frames played -- and not by the frame. A button
## pressed on a held frame is kept for the next one played. The computer decides
## only on played frames. So a fight slowed is the fight it would have been, and
## tests/unit/test_duel_slow.gd holds it to that byte for byte.
##
## WHICH KILLS. A duel has a kill every few seconds, and one that stops for each
## is a duel that drags:
## - in the last zone at either end, where whoever falls, the round turns on it;
## - with a thrown sword, which leaves the thrower with nothing if it misses;
## - an execution, or one turned round: somebody asked for an audience.
## Never a hazard's, which is nobody's feat, nor a double kill, which hands the
## rope to nobody; and never two within COOLDOWN.

## Frames at one in FULL_EVERY, then frames at one in EASE_EVERY to come out of
## it by. Thirty-six frames, twelve of them played.
const FULL := 24
const FULL_EVERY := 4
const EASE := 12
const EASE_EVERY := 2
## Frames from the start of one slow to the earliest start of the next. Longer
## than a fighter is down for with a slow inside it, so that at most one slow
## lies between a death and now: frame_of() counts on it.
const COOLDOWN := 240


## Whether a slow that began on `from` holds frame `at`. The last of each group
## is the one played, so the blow is seen before anything moves on.
static func holds(from: int, at: int) -> bool:
	var into := at - from
	if from < 0 or into < 0 or into >= FULL + EASE:
		return false
	if into < FULL:
		return into % FULL_EVERY != FULL_EVERY - 1
	return (into - FULL) % EASE_EVERY != EASE_EVERY - 1


## How many frames the picture at `at` stays up for: 1 at full speed.
static func spread(from: int, at: int) -> int:
	var frames := 1
	while holds(from, at + frames):
		frames += 1
	return frames


## The frame that lies `played` played frames before `now`.
static func frame_of(from: int, now: int, played: int) -> int:
	if from < 0 or now - from >= COOLDOWN:
		return now - played
	var at := now
	while played > 0:
		at -= 1
		if not holds(from, at):
			played -= 1
	return at


## Whether what `happened` this frame, by DuelCombat's account, slows the match.
static func earned(fight: DuelMatch, happened: Array[Dictionary]) -> bool:
	if fight.slow_from >= 0 and fight.frame - fight.slow_from < COOLDOWN:
		return false
	var kills := happened.filter(func(event: Dictionary) -> bool:
		return event["kind"] == "kill")
	if kills.size() != 1 or not fight.is_fighter_alive(int(kills[0]["killer"])):
		return false
	return bool(kills[0].get("thrown", false)) or bool(kills[0].get("executed", false)) \
		or fight.zone_index == 0 \
		or fight.zone_index == fight.zone_count() - 1


## Which buttons of `bits` are newly down since the seat last played a frame.
static func pressed(seat: DuelSeat, bits: int) -> int:
	var intent := seat.input()
	return bits & ~intent.previous_bits() if intent != null else 0
