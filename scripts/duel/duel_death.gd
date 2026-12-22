class_name DuelDeath
extends RefCounted
## One duellist's way of going down: what killed them, the pose for it at any
## moment, and where the body is drawn.
##
## Every death used to be the same backwards topple, whatever had been done to
## earn it. The player who did it should see that it was theirs: a head taken
## leaves a body that has not heard yet and walks two steps; a thrust through
## the middle holds them up until they slide off it; a leg taken is two hops
## and a fall; a thrown sword carries them off with it, and into a wall if there
## is one.
##
## Pure in the fighter's own frame count, so a corrected match draws the same
## death at the right age, and drawn over the corpse the simulation has, never
## moving it. The one thing that is a rule and not a picture is where the thrown
## sword ends (DuelBlade.carry): it is a sword, and somebody will want it back.

enum Cause { PLAIN, HEAD, BODY, LEG, POUND, THROWN, PINNED, SPIKES, BLADE, WATER,
	CHOPPED, NAILED, DRIVEN }

## How long the headless walk, the slide off the blade and the hops go on.
const WALK := 0.62
const SLIDE := 0.5
const HOPS := 0.56
## How far each takes them, in px.
const WALK_FAR := 13.0
const HOP_FAR := 9.0
## How long a body the sword takes along is in the air, where no wall stops it.
const THROWN_FOR := 0.22
## How fast a thrown sword carries a body: its own speed, less the body.
const CARRIED := 230.0
## Feet to where the sword stands in a body on its back.
const CHEST := 14.0
## Half a body against a wall, and how far off the floor the sword holds it.
const HALF_WIDE := 4.0
const HELD_UP := 3.0
## How far up the points hold a body.
const SPIKED := 7.0
## A pinned body let go of, down the wall.
const SLUMP := 0.35

var cause: Cause = Cause.PLAIN
## Where they fell, and which way the blow went: along their facing, or against.
var at := Vector2.ZERO
var blow := 0
var way := -1
var facing := 1
## The seat whose sword it was, and where that sword is: INF without one.
var killer := -1
var sword := Vector2.INF
## Which way there is room to float: 1 is forwards.
var open := 1
## Stone under them, so the body is placed; without, it goes with the corpse.
var standing := false
## How far the way they stagger is clear, up to what they would.
var clear := 0.0
## How far the spikes have them up, 0 to 1.
var lift := 1.0
## Whether the sword is still in them, and the age they were let go at.
var stuck := false
var freed := INF


## The death of `fighter` at `where`. `height` is the record's
## (MatchLedger.mark_heights), `hazard` what the strip has at that place.
static func of(fighter: Fighter, where: Vector2, going: int, height: int,
		hazard: Cause) -> DuelDeath:
	var death := DuelDeath.new()
	death.at = where
	death.blow = signi(going)
	death.facing = fighter.facing
	death.way = death.blow * fighter.facing if going != 0 else -1
	death.killer = 1 - fighter.id
	death.cause = _cause(height, death.blow, hazard)
	death.standing = _floor_under(fighter.world, where)
	if fighter.world != null and fighter.world.rect_hits_solid(
			Rect2(where.x + (4.0 if fighter.facing > 0 else -22.0), where.y - 8.0, 18.0, 6.0)):
		death.open = -1
	death.clear = death._clear_for(fighter.world, death._stagger())
	return death


static func _cause(height: int, going: int, hazard: Cause) -> Cause:
	match height:
		DuelTuning.Stance.HIGH:
			return Cause.HEAD
		DuelTuning.Stance.MID:
			return Cause.BODY
		DuelTuning.Stance.LOW:
			return Cause.LEG
		MatchLedger.POUNDED:
			return Cause.POUND
		MatchLedger.THROWN:
			return Cause.THROWN
		MatchLedger.EXECUTED + DuelTuning.Stance.HIGH:
			return Cause.CHOPPED
		MatchLedger.EXECUTED + DuelTuning.Stance.MID:
			return Cause.NAILED
		MatchLedger.EXECUTED + DuelTuning.Stance.LOW:
			return Cause.DRIVEN
	return hazard if going == 0 else Cause.PLAIN


static func _floor_under(world: DuelWorld, where: Vector2) -> bool:
	return world != null and world.rect_hits_solid(Rect2(where.x - 3.0, where.y + 0.5, 6.0, 2.0))


## Where they stagger to, signed, along the floor.
func _stagger() -> float:
	match cause:
		Cause.HEAD:
			return WALK_FAR * facing
		Cause.LEG:
			return HOP_FAR * way * facing
	return 0.0


## `far`, cut short at a lip or a wall: nobody staggers off a ledge the corpse
## is still lying beside.
func _clear_for(world: DuelWorld, far: float) -> float:
	if world == null:
		return 0.0
	var step := signf(far)
	var gone := 0.0
	while absf(gone) < absf(far):
		var next := at + Vector2(gone + step, 0.0)
		if not _floor_under(world, next) \
				or world.rect_hits_solid(Rect2(next.x - 4.0, next.y - 20.0, 8.0, 18.0)):
			break
		gone += step
	return gone


## --- where the body is ----------------------------------------------------------

## The feet at age `t`, in the world, or INF: with the corpse.
## `ground` is what the hazard is doing: the water's surface, or how far the
## spikes are out.
func place(t: float, ground: float = INF) -> Vector2:
	match cause:
		Cause.WATER:
			return Vector2(at.x, minf(at.y, ground)) if is_finite(ground) else Vector2.INF
		Cause.SPIKES:
			lift = ground if is_finite(ground) else 1.0
			return at - Vector2(0.0, SPIKED * lift)
		Cause.THROWN, Cause.PINNED:
			return _carried(t)
	if not standing:
		return Vector2.INF
	match cause:
		Cause.HEAD:
			return at + Vector2(clear * clampf(t / WALK, 0.0, 1.0), 0.0)
		Cause.LEG:
			var hop := absf(sin(clampf(t / HOPS, 0.0, 1.0) * TAU)) * 3.5
			return at + Vector2(clear * clampf(t / HOPS, 0.0, 1.0), -hop)
		Cause.POUND:
			return at - Vector2(0.0, 5.0 * sin(clampf(t / 0.2, 0.0, 1.0) * PI))
	return at


func _carried(t: float) -> Vector2:
	if not sword.is_finite():
		return at if standing else Vector2.INF
	if cause == Cause.THROWN:
		var landed := Vector2(sword.x - blow * CHEST, at.y)
		var u := clampf(t / THROWN_FOR, 0.0, 1.0)
		return at.lerp(landed, u) - Vector2(0.0, 5.0 * sin(u * PI))
	var held := Vector2(sword.x + blow * (7.0 - HALF_WIDE), at.y - HELD_UP)
	var u := clampf(t / _flight(), 0.0, 1.0)
	return at.lerp(held, u) + Vector2(0.0, HELD_UP * _slump(t))


## How long the sword takes them to the wall.
func _flight() -> float:
	return maxf(0.05, absf(sword.x - at.x) / CARRIED)


func _slump(t: float) -> float:
	return smoothstep(0.0, SLUMP, t - freed) if is_finite(freed) else 0.0


## Whether a wall has them at age `t`.
func has_hit(t: float) -> bool:
	return cause == Cause.PINNED and t >= _flight()


## Whether they are off the floor, and cast nothing on it.
func aloft() -> bool:
	return cause == Cause.WATER or (cause == Cause.SPIKES and lift > 0.0) \
		or (cause == Cause.PINNED and not is_finite(freed))


## --- how they go -----------------------------------------------------------------

## The pose at age `t`, over PlayerArt's vocabulary. `lost` is what came off: a
## neck that still has its head on it is held, not walked away from.
func pose(t: float, lost: Severed.Part) -> Dictionary:
	match cause:
		Cause.HEAD:
			return _headless(t) if lost == Severed.Part.HEAD else _throat(t)
		Cause.BODY:
			return _run_through(t, lost == Severed.Part.HALF)
		Cause.LEG:
			return _hopping(t)
		Cause.POUND:
			return _flat(t)
		Cause.THROWN:
			return _on_the_back(t)
		Cause.PINNED:
			return _pinned(t)
		Cause.SPIKES:
			return _spiked(t)
		Cause.BLADE:
			return _spun(t)
		Cause.WATER:
			return _afloat(t)
		Cause.CHOPPED:
			return ExecutionPoses.chopped(t, lost == Severed.Part.HEAD)
		Cause.NAILED:
			return ExecutionPoses.nailed(t)
		Cause.DRIVEN:
			return ExecutionPoses.driven(t, lost == Severed.Part.HEAD)
	return {}


## Two more steps, hands out for what is missing, then the knees hear of it.
func _headless(t: float) -> Dictionary:
	var stride := sin(clampf(t / WALK, 0.0, 1.0) * TAU)
	var knees := smoothstep(WALK, WALK + 0.16, t)
	var down := smoothstep(WALK + 0.3, WALK + 0.62, t)
	return {
		"lean": lerpf(1.4, 0.2, knees),
		"stride": lerpf(4.0 * stride, 0.4, knees),
		"knee": lerpf(1.6 * absf(stride), -2.0, knees),
		"sink": lerpf(0.0, 6.0, knees) - 3.6 * down,
		"tilt": lerpf(0.0, 1.42, down),
		"stance": 1.2, "glint": 0.0,
		# Groping up where the head was, then nothing holding them.
		"arm_a": lerpf(-0.9 + 0.35 * sin(t * 17.0), 1.5, knees) - 1.2 * down,
		"arm_b": lerpf(-1.3 + 0.35 * cos(t * 15.0), 1.7, knees) - 1.1 * down,
	}


## A cut throat: both hands to it, back on the heels, and over.
func _throat(t: float) -> Dictionary:
	var back := smoothstep(0.35, 0.8, t)
	return {
		"lean": lerpf(-0.8, -2.0, back), "tilt": -1.32 * back, "sink": 2.4 * back,
		"stride": lerpf(-1.4, -2.6, back), "knee": lerpf(1.0, -1.0, back),
		"stance": 1.6, "glint": 0.0,
		"arm_a": lerpf(-0.75, 2.6, back), "arm_a_len": lerpf(3.4, 6.2, back),
		"arm_b": lerpf(-0.55, 3.0, back), "arm_b_len": lerpf(3.2, 5.8, back),
	}


## Folded over the blade that is holding them up, off it onto the knees, and
## down on the face.
func _run_through(t: float, legs_only: bool) -> Dictionary:
	if legs_only:
		return _legs(t)
	var off := smoothstep(SLIDE * 0.5, SLIDE, t)
	var down := smoothstep(SLIDE + 0.22, SLIDE + 0.56, t)
	var hang := 1.0 - off
	return {
		"lean": 3.4 * hang + 1.6 * off,
		"head_push": 1.6, "squash": lerpf(0.88, 0.94, down),
		"stride": lerpf(-1.8, 0.2, off), "stance": 1.7,
		"knee": lerpf(0.4, -2.0, off),
		"sink": lerpf(0.6, 6.6, off) - 4.2 * down,
		"tilt": 1.4 * down,
		"glint": 0.0,
		"arm_a": lerpf(1.0, 0.2, down), "arm_a_len": lerpf(3.6, 6.4, down),
		"arm_b": lerpf(1.2, 0.5, down), "arm_b_len": lerpf(3.6, 6.0, down),
	}


## The top is gone and the legs have not been told: they stand there, the knees
## start to knock, and they go over.
func _legs(t: float) -> Dictionary:
	var knock := smoothstep(0.25, SLIDE, t) * (1.0 - smoothstep(0.9, 1.0, t))
	var down := smoothstep(0.75, 1.0, t)
	return {
		"stance": 2.0 - 1.4 * knock, "stride": 0.8 * sin(t * 30.0) * knock,
		"knee": 1.2 * knock, "sink": 1.4 * knock + 1.6 * down,
		"tilt": 1.45 * float(way) * down, "glint": 0.0,
	}


## Two hops on the one that is left, arms going round, and over sideways.
func _hopping(t: float) -> Dictionary:
	var down := smoothstep(HOPS, HOPS + 0.3, t)
	var round_and_round := t * 19.0 * (1.0 - down)
	return {
		"lean": -1.0 * (1.0 - down), "stance": 0.3, "stride": -0.6 * (1.0 - down),
		"tilt": lerpf(0.16 * sin(t * 22.0), 1.42 * signf(float(way)), down),
		"sink": 2.4 * down, "glint": 1.0 - down,
		"arm_a": lerpf(round_and_round, -0.5, down),
		"arm_b": lerpf(PI + round_and_round, 2.6, down),
	}


## Already on the floor when it came: everything jumps once and lies still.
func _flat(t: float) -> Dictionary:
	var jerk := exp(-t * 11.0)
	return {
		"tilt": -1.42, "sink": 2.4, "stance": 1.4, "glint": 0.0,
		"stride": -2.0 - 4.0 * jerk, "knee": 6.0 * jerk,
		"arm_a": 2.9 - 2.4 * jerk, "arm_b": -2.6 + 2.2 * jerk,
	}


## Taken off the feet, down on the back with the sword standing in them.
func _on_the_back(t: float) -> Dictionary:
	var down := smoothstep(0.0, THROWN_FOR, t)
	var kick := exp(-maxf(0.0, t - THROWN_FOR) * 8.0) * down
	return {
		"tilt": lerpf(0.5, 1.45, down) * float(way), "sink": 2.4 * down,
		"stance": 1.4, "stride": lerpf(2.4, -1.0, down) + 2.0 * kick,
		"knee": 5.0 * kick, "glint": 0.0,
		"arm_a": lerpf(0.1, 2.9, down) - kick, "arm_b": lerpf(-0.2, -2.7, down) + kick,
	}


## Bent round the sword on the way, then hung on the wall by it: feet off the
## floor, arms down, one last shiver. Pulled out of them, they sit down.
func _pinned(t: float) -> Dictionary:
	var hit := t - _flight()
	if hit < 0.0:
		return {
			"lean": 3.6 * -float(way), "stride": 3.0 * -float(way), "stance": 1.0,
			"glint": 0.0, "arm_a": 0.0, "arm_b": 0.25, "dangle": -1.0,
		}
	var jolt := exp(-hit * 9.0) * cos(hit * 34.0)
	var shiver := _twitch(hit, 0.7) * 0.4
	var slump := _slump(t)
	return {
		"lean": 0.5 * jolt + 0.4, "head_push": 1.5, "bob": 0.0,
		"stance": lerpf(0.5, 1.6, slump), "stride": lerpf(1.6 * jolt + shiver, 4.6, slump),
		"knee": lerpf(1.4 * absf(jolt), 2.4, slump), "sink": 7.0 * slump,
		"glint": 0.0,
		"arm_a": 1.5 - 1.2 * jolt + shiver, "arm_b": 1.65 + 1.0 * jolt - shiver,
	}


## Bent backwards over the points, everything hanging, and not quite done. A
## duel's spikes go down again, and come up again, and take them along.
func _spiked(t: float) -> Dictionary:
	var over := smoothstep(0.0, 0.12, t)
	var shiver := _twitch(t, 0.42)
	return {
		"tilt": lerpf(-1.42, -1.2, lift) * over, "lean": -2.6 * lift * over,
		"sink": lerpf(2.4, 1.6, lift), "squash": 0.92,
		"stride": lerpf(-1.0, 3.4, lift) + 1.6 * shiver, "stance": 0.8,
		"knee": -3.0 * lift + 3.0 * shiver,
		"head_push": -1.6, "glint": 0.0,
		"arm_a": lerpf(2.9, 2.0, lift) + 0.7 * shiver,
		"arm_b": lerpf(-2.8, 1.7, lift) - 0.8 * shiver,
	}


## Turned right round by an edge that did not stop for them, and dropped.
func _spun(t: float) -> Dictionary:
	var turn := smoothstep(0.0, 0.42, t)
	var down := smoothstep(0.36, 0.6, t)
	return {
		"spin": -TAU * turn, "tilt": -1.4 * down, "sink": 2.4 * down,
		"bob": -7.0 * sin(turn * PI), "stance": 1.8, "glint": 0.0,
		"arm_a": lerpf(-0.2, 2.8, down), "arm_b": lerpf(3.0, -2.7, down),
	}


## Face down on the water, going up and down with it.
func _afloat(t: float) -> Dictionary:
	var over := smoothstep(0.0, 0.5, t)
	return {
		"tilt": (1.5 * over + 0.05 * sin(t * 2.6)) * float(open), "bob": 0.8 * sin(t * 2.1), "sink": 1.0,
		"stance": 2.0, "stride": 0.8 * sin(t * 1.7), "glint": 0.0,
		"arm_a": lerpf(-1.4, -0.4, over) + 0.12 * sin(t * 2.3),
		"arm_b": lerpf(-1.8, 0.5, over) - 0.12 * sin(t * 1.9),
	}


## A jerk every `every` seconds, each weaker than the one before.
static func _twitch(t: float, every: float) -> float:
	var since := fposmod(t, every)
	return sin(since * 48.0) * exp(-since * 13.0) * exp(-t * 0.9)
