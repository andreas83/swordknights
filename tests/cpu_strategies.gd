extends RefCounted
## Players with one idea each, for the computer opponent to be measured against.
##
## A support library, named to match neither test convention: it asserts
## nothing. tests/unit/test_duel_cpu_strategies.gd holds the computer to it.
##
## Each is a Callable as tests/cpu_support.gd's bout() takes: it reads the live
## match, which the computer may not. All of them run for their gate when they
## lead, on the computer's own legs (cpu_support.gd, home()), pick a sword up
## when they have none and one is near, and otherwise do their one thing for as
## long as the round lasts. The question they answer is whether one thing is
## enough.

const Cpu := preload("res://tests/cpu_support.gd")

const UP := PlayerInput.BIT_UP
const DOWN := PlayerInput.BIT_DOWN
const JUMP := PlayerInput.BIT_JUMP
const ATTACK := PlayerInput.BIT_ATTACK
const THROW := PlayerInput.BIT_THROW
const WALK := PlayerInput.BIT_WALK

## `sweeper` throws its sword away to sweep, and executes whoever falls. It
## also gets out of every execution, as nobody will.
const NAMES: Array[String] = [
	"mid", "low", "duck_low", "high", "random", "air", "kick", "throw", "sweeper", "waiter",
]


static func make(named: String, seat: int, seed_value: int) -> Callable:
	var idea := Idea.new()
	idea.named = named
	idea.seat = seat
	idea.rng.seed = seed_value
	# Through a lambda: a method's Callable does not keep its object alive.
	return func(fight: DuelMatch) -> int: return idea.bits(fight)


class Idea:
	extends RefCounted

	var named := ""
	var seat := 0
	var rng := RandomNumberGenerator.new()
	## Frames of jump still to hold, as walk() keeps them.
	var _held := PackedInt32Array([0])
	var _last := 0
	## The height `random` came in with, or -1 to choose again.
	var _height := -1

	func bits(fight: DuelMatch) -> int:
		var out := _choose(fight)
		# A press is an edge: never the same button two frames running.
		out &= ~(_last & (ATTACK | THROW))
		_last = out
		return out

	func _choose(fight: DuelMatch) -> int:
		var me := fight.seats[seat].node as Fighter
		var them := fight.seats[1 - seat].node as Fighter
		if not me.is_alive():
			_held[0] = 0
			return 0
		if me.state == Fighter.State.SEIZED:
			var opens := me.tuning.escape_opens(me.stance)
			return JUMP if named == "sweeper" and them.state_frame == opens else 0
		if me.prey:
			return THROW
		var dx := them.position.x - me.position.x
		var d := absf(dx)
		var toward := 1 if dx > 0.0 else -1
		var leads := fight.leader_slot() == seat
		var way := ZoneStrip.goal_direction(seat)
		if leads and not (them.is_alive() and toward == way and d < 70.0):
			return Cpu.home(fight, seat, _held)
		if not me.is_armed():
			return _empty_handed(fight, me, them, toward, d)
		if not them.is_alive():
			return 0
		var go := Cpu.walk(fight, seat, _held, toward)
		var reach := me.tuning.body_width + me.tuning.blade_reach
		if d < reach + 20.0 and go & JUMP == 0 and absf(me.position.y - them.position.y) < 9.0:
			go = _side(toward)
		return _armed(fight, me, go, d, reach)

	func _armed(fight: DuelMatch, me: Fighter, go: int, d: float, reach: float) -> int:
		if go & JUMP != 0:
			return go
		var close := d < reach - 2.0
		match named:
			"mid":
				return ATTACK if close else go
			"high":
				return UP | (ATTACK if close else go)
			"low":
				return DOWN | (ATTACK if close else go)
			"duck_low":
				if d > reach + 30.0:
					return go
				return DOWN | (ATTACK if close else WALK if d < reach + 4.0 else go)
			"random":
				if d > reach + 20.0 or _height < 0:
					_height = [UP, DOWN, 0][rng.randi_range(0, 2)]
				return _height | (ATTACK if close else go)
			"air", "kick":
				if not me.grounded and named == "kick":
					return go | (DOWN | JUMP if d < 34.0 and me.velocity.y > 0.0 else 0)
				if not me.grounded:
					return go | (DOWN | ATTACK if d < 40.0 and me.velocity.y > 0.0 else 0)
				if d < 60.0 and d > 30.0:
					return go | JUMP
				return (DOWN | ATTACK) if close else go
			"throw":
				if d > 80.0 and d < 160.0:
					return DOWN | (THROW if fight.frame % 5 == 0 else 0)
				return ATTACK if close else go
			"sweeper":
				return THROW | DOWN if d < 150.0 else go
			"waiter":
				# Stands where it is and thrusts at whoever comes, and goes to
				# whoever does not.
				var stance: int = [UP, DOWN, 0][(fight.frame / 40) % 3]
				return stance | (ATTACK if close else go if d > 90.0 else 0)
		return go

	func _empty_handed(fight: DuelMatch, me: Fighter, them: Fighter, toward: int,
			d: float) -> int:
		var reach := me.tuning.body_width + me.tuning.sweep_reach - 2.0
		if them.is_alive() and d < reach and me.facing == toward:
			return ATTACK
		if named != "sweeper" or not them.is_alive():
			for other: DuelSeat in fight.seats:
				var sword := (other.node as Fighter).blade
				if not sword.is_loose():
					continue
				var off := sword.position.x - me.position.x
				if absf(off) < 8.0:
					return DOWN
				if absf(off) < d or not them.is_alive():
					return Cpu.walk(fight, seat, _held, 1 if off > 0.0 else -1)
		return Cpu.walk(fight, seat, _held, toward) if them.is_alive() else 0

	static func _side(way: int) -> int:
		return PlayerInput.BIT_RIGHT if way > 0 else PlayerInput.BIT_LEFT
