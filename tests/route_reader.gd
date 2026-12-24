extends RefCounted
## The way through a level that goes up, down and back as well as along, for
## tests/world_runner.gd: whoever only ever runs right does not climb.
##
## It reads the floors the reachability proof reads, and at every stand picks the next one on
## the shortest way to the door; how to get there -- which way to push, from a stand or a
## run, held for how long -- is what the proof's own arc says, so it plays the character the
## proof is about. What is not there yet is waited for. Guards, blades and things that
## carry one along are the runner's own business: this is only where to go next.

const TILE := 16.0
const RIGHT := PlayerInput.BIT_RIGHT
const LEFT := PlayerInput.BIT_LEFT

var game: Game
## The stand he is on his way to, for whoever wants to print it.
var next := Vector2i.ZERO

var _solver: LevelReachability.Solver
## full state -> tiles to the door
var _left: Dictionary = {}
var _air := 0
var _made_for := -1
var _move: Dictionary = {}
## The stand he is taking a run at, and whether he is still going back for it.
var _run_at := Vector2i(-1, -1)
var _going_back := false


func _init(for_game: Game) -> void:
	game = for_game
	var data := game.level.data
	_solver = LevelReachability.Solver.new(data, ReachModel.for_level(data))
	_measure(data)


## Tiles from every state to the door: ReachRoute's walk back, kept by state and not by cell.
func _measure(data: AsciiLevel) -> void:
	var incoming := ReachRoute._flood(_solver, data.spawn_point)
	var ring: Array[Array] = [[]]
	for mark: Dictionary in data.entities:
		if String(mark["kind"]) != "exit":
			continue
		var at: Vector2i = mark["cell"]
		var low := _solver.cell_key(LevelReachability.MODE_STAND, at.x, at.y)
		for key: int in incoming:
			if key & ReachSearch.LOW_MASK == low:
				_left[key] = 0
				ring[0].append(key)
	var far := 0
	while far < ring.size():
		for key: int in ring[far]:
			if int(_left[key]) != far:
				continue
			for before: int in incoming[key]:
				# A jump costs a little more than its tiles: whoever can walk walks.
				var tiles := ReachRoute._apart(_solver, before, key)
				var cost := far + tiles + (3 if tiles > 1 else 0)
				if int(_left.get(before, 1 << 30)) <= cost:
					continue
				_left[before] = cost
				while ring.size() <= cost:
					ring.append([])
				ring[cost].append(before)
		far += 1


## What to press from where he stands now; -1 when the way is not known from here.
func on_the_ground(at: Vector2) -> int:
	_air = 0
	_solver.use_mask(_mask())
	var here := Vector2i(floori(at.x / TILE), roundi(at.y / TILE) - 1)
	if _run_at.x >= 0 and _run_at.y == here.y and absi(_run_at.x - here.x) <= 1:
		return _take_a_run(at)
	_run_at = Vector2i(-1, -1)
	if not _solver.is_stand(here.x, here.y):
		# Off the edge of what holds him: the nearest cell that does.
		for side: int in [-1, 1]:
			if _solver.is_stand(here.x + side, here.y):
				return _walk(at, (here.x + side + 0.5) * TILE)
		return -1
	var full := (_mask() << ReachSearch.MASK_SHIFT) \
		| _solver.cell_key(LevelReachability.MODE_STAND, here.x, here.y)
	var out: Array[int] = []
	ReachSearch.moves_from(_solver, full, out)
	var best := 1 << 30
	for key: int in out:
		var cost := int(_left.get(key, 1 << 29)) + ReachRoute._apart(_solver, full, key)
		if cost < best and key & ReachSearch.LOW_MASK != full & ReachSearch.LOW_MASK:
			best = cost
			next = _cell(key)
	if best >= 1 << 29:
		return -1
	_solver.use_mask(_mask())
	if not _is_there(next):
		return _walk(at, (here.x + 0.5) * TILE)
	if next.y == here.y and absi(next.x - here.x) == 1:
		return RIGHT if next.x > here.x else LEFT
	_move = _how(here, next)
	if _move.is_empty():
		return RIGHT if next.x > here.x else LEFT
	return _go(at, here)


## Up, over, down: what to hold until he lands. -1 for nobody's move: he fell.
func in_the_air(at: Vector2, velocity: Vector2) -> int:
	_air += 1
	if _move.is_empty():
		return 0
	var way := int(_move["way"])
	var bits := PlayerInput.BIT_JUMP if bool(_move["jump"]) and velocity.y < 0.0 else 0
	if way == 0:
		return bits
	# Over where he is going he lets go, so that a narrow one holds him.
	var goal := (next.x + 0.5) * TILE
	if (goal - at.x) * way < 3.0 and velocity.y > 0.0:
		return bits | ((LEFT if way > 0 else RIGHT) if velocity.x * way > 25.0 else 0)
	return bits | (RIGHT if way > 0 else LEFT)


func _go(at: Vector2, here: Vector2i) -> int:
	var way := int(_move["way"])
	var from := (here.x + 0.5) * TILE + float(_move["lip"])
	var toward := 0 if way == 0 else (RIGHT if way > 0 else LEFT)
	if bool(_move["through"]):
		return PlayerInput.BIT_DOWN | PlayerInput.BIT_JUMP
	if bool(_move["run"]):
		if _run_at != here:
			_run_at = here
			_going_back = game.player.velocity.x * way < 80.0
		return _take_a_run(at)
	if absf(at.x - from) > 2.5 or absf(game.player.velocity.x) > 12.0:
		return _walk(at, from)
	return toward | (PlayerInput.BIT_JUMP if bool(_move["jump"]) else 0)


## A tile back, and then at it; -1 once he is off, or will not be.
func _take_a_run(at: Vector2) -> int:
	var way := int(_move["way"])
	var toward := RIGHT if way > 0 else LEFT
	var past := (at.x - (_run_at.x + 0.5) * TILE - float(_move["lip"])) * way
	if _going_back:
		if past > -13.0:
			return LEFT if way > 0 else RIGHT
		_going_back = false
	if past < -1.5:
		return toward
	_run_at = Vector2i(-1, -1)
	return toward | (PlayerInput.BIT_JUMP if bool(_move["jump"]) else 0)


func _walk(at: Vector2, to: float) -> int:
	var off := to - at.x
	if absf(off) < 2.0:
		return 0
	return (RIGHT if off > 0.0 else LEFT) | (PlayerInput.BIT_WALK if absf(off) < 14.0 else 0)


## The arc that gets from `here` to `there`: the one from a stand before the one from a run,
## unless it is as far as a jump goes. There the one from a stand is the proof's to the pixel,
## and nobody's thumb is.
func _how(here: Vector2i, there: Vector2i) -> Dictionary:
	var side := signi(there.x - here.x)
	var sides: Array[int] = [side, -side]
	if side == 0:
		sides = [0, 1, -1]
	var far := absi(there.x - here.x) > Tuning.gap_tiles()
	for run: bool in ([true, false] if far else [false, true]):
		for way: int in sides:
			for jump: bool in [false, true]:
				for part: int in (2 if run and jump and way != 0 else 1):
					var lip := part * 8.0 * way
					if run and way == 0 or (not jump and way == 0):
						continue
					var speed := Tuning.RUN_SPEED if run else (0.0 if jump else Tuning.WALK_SPEED)
					var out: Array[int] = []
					_solver._trace(here.x, here.y, jump, way, way if way != 0 else 1, speed, lip, 0, out)
					for low: int in out:
						if _cell(low) == there:
							return {"way": way, "jump": jump, "run": run, "lip": lip, "through": false}
	if there.x == here.x and there.y > here.y:
		return {"way": 0, "jump": false, "run": false, "lip": 0.0, "through": true}
	return {}


## The proof has a raft everywhere it goes; he has it where it is.
func _is_there(cell: Vector2i) -> bool:
	return game.level.kind_at_world((Vector2(cell) + Vector2(0.5, 1.5)) * TILE) \
		in [Tiles.Kind.SOLID, Tiles.Kind.PLATFORM]


func _cell(key: int) -> Vector2i:
	var index := (key & ReachSearch.LOW_MASK) >> 1
	return Vector2i(index % _solver.cols, index / _solver.cols)


func _mask() -> int:
	var out := 0
	for channel: StringName in _solver.model()._bits:
		if game._bus.is_on(channel):
			out |= 1 << int(_solver.model()._bits[channel])
	return out
