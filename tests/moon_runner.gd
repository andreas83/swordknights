extends "res://tests/world_runner.gd"
## The machine player for the parts of the Moon that have more in them than floors
## (tests/world_runner.gd hands them to it). It knows the things that are nowhere else, as
## somebody does who has been shown them once: a crack that breathes is waited on, and left
## where the way goes on.

## The stand a breath is left at: breath -> cell.
var _landings := {}
## The side he jumped to over a gap something blows in.
var _crossing := 0.0


func _think() -> int:
	var him := game.player
	if not him.is_hanging():
		var last := _before_the_keeper()
		if last >= 0:
			_stuck = 0
			return last
		if him.is_grounded() and _route._run_at.x < 0:
			# Asked for `next` only: what to press is decided below.
			_route.on_the_ground(him.position)
		var orbit := _orbit()
		if orbit >= 0:
			_stuck = 0
			return orbit
		var stone := _stone()
		if stone >= 0:
			_stuck = 0
			return stone
		var up := _breath()
		if up >= 0:
			_stuck = 0
			return up
	return super()


## --- stones as large as houses ---------------------------------------------------------

## The nearest one that is still where it was, on the way: to it, a cut, and wait until it is
## down. The one that is ridden is climbed first, and struck from above.
func _stone() -> int:
	var him := game.player
	var at := him.position
	for node: Node in game.entities().get_children():
		var stone := node as HouseStone
		if stone == null:
			continue
		var over := stone.body()
		var on_top := absf(at.y - over.position.y) < 3.0 and at.x > over.position.x - 4.0 \
			and at.x < over.end.x + 4.0
		if stone.lies in [HouseStone.Lies.FLIES, HouseStone.Lies.BACK]:
			if on_top or absf(at.y - stone.goal().end.y) < 90.0 and him.is_grounded() \
					and _in_the_way() == null and absf(at.x - over.get_center().x) < 240.0:
				return 0
			continue
		if stone.lies == HouseStone.Lies.THERE and stone.rides() and on_top:
			return _push(stone.place_at(1.0).x - stone.place_at(0.0).x)
		if stone.lies == HouseStone.Lies.THERE or _in_the_way() != null:
			continue
		if stone.rides():
			if at.x > over.position.x + 5.0 and at.x < over.end.x - 5.0 \
					and at.y < over.position.y + 3.0:
				if him.is_grounded():
					var off := over.get_center().x - at.x
					if absf(off) > 10.0:
						return _push(off) | BIT_WALK
					return BIT_JUMP if _before & BIT_JUMP == 0 else 0
				return BIT_DOWN | BIT_ATTACK if him.velocity.y > -60.0 else BIT_JUMP
			continue
		var gap := maxf(over.position.x - at.x, at.x - over.end.x)
		if not him.is_grounded() or absf(at.y - over.end.y) > 3.0 or gap > 60.0 or gap < 0.0:
			continue
		var toward := signf(over.get_center().x - at.x)
		if toward != signf(stone.goal().position.x - over.position.x):
			continue
		if gap > 14.0 or int(toward) != him.facing:
			return _push(toward) | (BIT_WALK if gap < 24.0 else 0)
		return BIT_ATTACK
	return -1


## --- what goes round --------------------------------------------------------------------

## The stone on his floor whose wall still stands: from the side that sends it round to the
## wall's bad one, a cut, and wait. One that runs is met with the blade, from in front.
func _orbit() -> int:
	var him := game.player
	var at := him.position
	for node: Node in game.entities().get_children():
		var stone := node as GoesRound
		if stone == null or absf(at.y - stone.stand().y - GoesRound.HIGH) > 4.0:
			continue
		var wall := _wall_of(stone)
		if wall == null or not wall.is_whole():
			continue
		var way := float(-wall.bad_side())
		var off := stone.at.x - at.x
		var runs := stone.params.has("runs")
		if stone.is_flying() and stone.way != int(way) and absf(off) < 70.0 \
				and signf(off) == way:
			if him.facing != int(way):
				return _push(way) | BIT_WALK
			return BIT_ATTACK if absf(off) < 44.0 else 0
		if _in_the_way() != null:
			return -1
		if stone.is_flying() and signf(off) == -float(stone.way) and absf(off) < 60.0:
			return BIT_DOWN
		if runs or stone.goes != GoesRound.Goes.STANDS:
			return 0 if him.facing == int(way) or not runs else _push(way) | BIT_WALK
		var from := stone.stand().x - way * 17.0
		if (at.x - from) * way > 3.0:
			return _push(-way)
		if (from - at.x) * way > 12.0:
			return _push(way)
		if him.facing != int(way):
			return _push(way) | BIT_WALK
		return BIT_ATTACK
	return -1


func _wall_of(stone: GoesRound) -> Brittle:
	for node: Node in game.entities().get_children():
		if node is Brittle and (node as Brittle).channel == stone.channel:
			return node as Brittle
	return null


## Down when a blade is on its way to him, to the Keeper when his hands are empty, and
## not where he comes down. -1 without him, and while he fences.
func _before_the_keeper() -> int:
	var keeper: Keeper = null
	for node: Node in game.get_tree().get_nodes_in_group(ExitDoor.HELD_SHUT):
		if node is Keeper and (node as Keeper).level == game.level:
			keeper = node as Keeper
	if keeper == null or not keeper.is_engaged():
		return -1
	var him := game.player
	var at := him.position
	for node: Node in game.entities().get_children():
		var blade := node as KeeperBlade
		if blade != null and not blade.is_away() and not blade.reflected \
				and absf(blade.position.x - at.x) < 80.0 \
				and (at.x - blade.position.x) * blade.way() > -14.0:
			return BIT_DOWN
	var off := keeper.global_position.x - at.x
	match keeper.act:
		Keeper.Act.FENCES:
			return -1 if absf(off) < NEAR else _push(off)
		Keeper.Act.AIMS:
			return BIT_DOWN
		Keeper.Act.CROUCHES, Keeper.Act.EMPTY, Keeper.Act.KNEELS:
			if keeper.is_open():
				if int(signf(off)) != him.facing:
					return _push(off) | BIT_WALK
				return BIT_ATTACK if absf(off) - 9.5 < him.sword.reach - 2.0 else _push(off)
		Keeper.Act.JUMPS:
			# Out from where he comes down, toward the middle.
			var down := keeper.global_position.x + keeper.velocity.x \
				* (Keeper.JUMP_TIME - keeper.act_time)
			if absf(down - at.x) < 30.0:
				return _push((keeper.court.x + keeper.court.y) * 0.5 - down)
	return 0


## --- cracks that breathe ------------------------------------------------------------

func _breath() -> int:
	var at := game.player.position
	for node: Node in game.entities().get_children():
		var breath := node as Breath
		if breath == null:
			continue
		var over := breath.area()
		if breath.way == Vector2.UP:
			var press := _on_the_way_up(breath, over, at)
			if press >= 0:
				return press
			continue
		if not game.player.is_grounded():
			if breath.way != Vector2.DOWN and over.grow(20.0).has_point(at) and _crossing != 0.0:
				_hold -= 1
				return _push(_crossing) | (BIT_JUMP if _hold > 0 else 0)
			continue
		_crossing = 0.0
		# In front of the gap it blows in.
		var level_with := absf(at.y - (over.end.y - TILE)) < 6.0 or breath.way == Vector2.DOWN \
			and absf(at.y - over.end.y) < 10.0
		var to_it := maxf(over.position.x - at.x, at.x - over.end.x)
		if not level_with or to_it > 30.0 or to_it < -6.0 or _in_the_way() != null:
			continue
		var toward := signf(over.get_center().x - at.x)
		if toward != _side_of_the_way():
			continue
		var with_him := breath.way.x * toward > 0.0
		var go := breath.air == Breath.Air.OUT and breath.through() < 0.2 if with_him \
			else breath.air == Breath.Air.REST and breath.through() < 0.4
		if to_it > 7.0:
			return _push(toward)
		if not go:
			return 0
		if _before & BIT_JUMP:
			return _push(toward)
		_crossing = toward
		_hold = _long()
		return _push(toward) | BIT_JUMP
	return -1


func _side_of_the_way() -> float:
	return signf(_route.next.x + 0.5 - game.player.position.x / TILE)


func _on_the_way_up(breath: Breath, over: Rect2, at: Vector2) -> int:
	var out := _landing(breath)
	if out == Vector2i(-1, -1):
		return -1
	var inside := over.grow_individual(1.0, 0.0, 1.0, 2.0).has_point(at)
	if game.player.is_grounded():
		if at.y <= (out.y + 1.5) * TILE:
			return -1
		if not inside:
			# The route says to climb: to the middle of it, and wait.
			if not breath.cells.has(_route.next) or absf(at.y - over.end.y) > 6.0:
				return -1
		if _in_the_way() != null:
			return -1
		var off := over.get_center().x - at.x
		if absf(off) < 4.0:
			return 0
		return _push(off) | (BIT_WALK if absf(off) < 20.0 else 0)
	if not inside:
		return -1
	if at.y > (out.y + 1) * TILE - 5.0:
		var off := over.get_center().x - at.x
		return _push(off) if absf(off) > 6.0 else 0
	return _push(out.x + 0.5 - at.x / TILE)


func _push(way: float) -> int:
	return BIT_RIGHT if way > 0.0 else BIT_LEFT


## The stand beside it that is nearest to the door, above where it starts.
func _landing(breath: Breath) -> Vector2i:
	if _landings.has(breath.cells[0]):
		return _landings[breath.cells[0]]
	var best := 1 << 29
	var out := Vector2i(-1, -1)
	var over := breath.area()
	for y: int in range(int(over.position.y / TILE), int(over.end.y / TILE) - 1):
		for off: int in [1, 2]:
			for x: int in [int(over.position.x / TILE) - off, int(over.end.x / TILE) - 1 + off]:
				var cost := int(_route._left.get(_route._solver.cell_key(
					LevelReachability.MODE_STAND, x, y), 1 << 29))
				if _route._solver.is_stand(x, y) and cost < best:
					best = cost
					out = Vector2i(x, y)
	_landings[breath.cells[0]] = out
	return out
