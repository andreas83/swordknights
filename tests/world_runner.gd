extends PlayerInput
## Somebody who plays a world of the Adventure from its door to its mirror: runs
## for the exit, jumps what is in the way, grabs what is too high, and answers a guard's
## raise with a parry and a cut.
##
## Set as a prince's input, so it is asked once per physics frame, before he moves. It
## knows what a player sees -- the floor ahead, and the state of whoever is in front of
## him -- and nothing of the level's design, so a level it finishes is finished by
## reading it, not by a recording that goes stale with the first tile moved. Static
## drive() hands one to tools/screenshot.gd (--drive), for a picture from the middle of
## a fight.

const TILE := 16.0
const NEAR := 46.0
const ROUTE := preload("res://tests/route_reader.gd")

var game: Game
## Leaves everybody alive who does not stand in the way.
var peaceful := false

var _before := 0
var _hold := 0
var _stuck := 0
var _last := Vector2.ZERO
## Where to go in a level that is climbed (route_reader.gd), or null for one that is run
## through from left to right.
var _route: RefCounted


## A page of the Comic that is not the first gets the player who can read those.
static func drive(for_game: Game) -> PlayerInput:
	var comic := for_game.world as ComicDesign
	var turns := comic != null and not for_game.level.data.directive("page").is_empty()
	var plays := "res://tests/comic_runner.gd" if turns else "res://tests/world_runner.gd"
	if for_game.world is MoonDesign and _is_climbed(for_game.level):
		plays = "res://tests/moon_runner.gd"
	var made: PlayerInput = (load(plays) as GDScript).new()
	made.set(&"game", for_game)
	made.set(&"_route", ROUTE.new(for_game) if _is_climbed(for_game.level) else null)
	return made


static func _is_climbed(level: Level) -> bool:
	for mark: Dictionary in level.data.entities:
		if String(mark["kind"]) in ["stem", "washed", "painted"]:
			return true
	return level.data.directive("checkpoints").size() > 0


func poll() -> void:
	var bits := 0
	if game != null and game.player.is_alive() and game.phase == Game.Phase.PLAYING:
		bits = _think()
	if _before & BIT_ATTACK:
		bits &= ~BIT_ATTACK
	_before = bits
	apply_bits(bits)


func _think() -> int:
	var him := game.player
	_stuck = _stuck + 1 if him.position.distance_to(_last) < 0.2 else 0
	_last = him.position
	if him.is_hanging():
		return BIT_UP if _stuck % 8 < 4 else 0
	if not him.is_grounded():
		_hold -= 1
		if _over_a_monk():
			return BIT_DOWN | BIT_ATTACK
		if _route != null:
			return _route.in_the_air(him.position, him.velocity)
		if _hold <= 0 and _is_over_the_last_of_it(him.position):
			return BIT_LEFT if him.velocity.x > 4.0 else 0
		return BIT_RIGHT | (BIT_JUMP if _hold > 0 else 0)
	var court := _before_the_master()
	if court >= 0:
		_stuck = 0
		return court
	var snow := _under_snow(him.position)
	if snow >= 0:
		_stuck = 0
		return snow
	var foe := _in_the_way()
	if foe != null and not peaceful:
		_stuck = 0
		return _fight(foe)
	var ride := _ride()
	if ride >= 0:
		_stuck = 0
		return ride
	if _under_a_lurker(him.position):
		return 0
	if _route != null and _rain_comes_first(him.position):
		return 0
	if _route != null:
		var way: int = _route.on_the_ground(him.position)
		if way >= 0:
			# A key that was held through a blow is no new press: he would stand there with it.
			return way & ~BIT_JUMP if _before & BIT_JUMP else way
	if _route == null and _wind_comes_first(him.position):
		_stuck = 0
		return BIT_DOWN
	var ahead := him.position + Vector2(7.0, 0.0)
	# At the very lip: the widest gap takes all of the floor there is.
	var over := _drop(him.position + Vector2(1.0, 0.0))
	if _wall(ahead) or over or _stuck > 40:
		if over and _soft_landing(ahead):
			return BIT_RIGHT
		if _before & BIT_JUMP == 0 and _stuck != 41:
			_hold = _long()
			_stuck = 0
			return BIT_RIGHT | BIT_JUMP
	return BIT_RIGHT


## In the air over something to land on, which ends before he would.
func _is_over_the_last_of_it(at: Vector2) -> bool:
	for down: int in range(0, 14):
		var row := at + Vector2(0.0, 4.0 + down * TILE)
		if _holds(row):
			return not _holds(row + Vector2(22.0, 0.0)) and not _holds(row + Vector2(22.0, -TILE))
	return false


func _in_the_way() -> Foe:
	var best: Foe = null
	for node: Node in game.get_tree().get_nodes_in_group(Foe.GROUP):
		var foe := node as Foe
		if foe == null or foe.level != game.level or not foe.is_alive():
			continue
		if foe is Blot and (foe as Blot).is_puddle():
			continue
		var off := foe.global_position - game.player.position
		# Somebody wounded is thrown up, and where little pulls he stays up a while.
		var level_with := 12.0 if foe.is_on_floor() else 50.0
		if absf(off.x) < NEAR and absf(off.y) < level_with and (best == null
				or absf(off.x) < absf(best.global_position.x - game.player.position.x)):
			best = foe
	return best


func _fight(foe: Foe) -> int:
	var him := game.player
	var off := foe.global_position.x - him.position.x
	var toward := BIT_RIGHT if off > 0.0 else BIT_LEFT
	if int(signf(off)) != him.facing:
		return toward | BIT_WALK
	var gap := absf(off) - 9.5
	if foe is Monk:
		# Nothing from the front works on him, and he waits: over him, and down.
		if gap > 26.0:
			return toward
		if _before & BIT_JUMP == 0:
			_hold = _long()
		return toward | BIT_JUMP
	var blot := foe as Blot
	if blot != null and blot.form == Blot.Form.RISES:
		return toward ^ (BIT_LEFT | BIT_RIGHT) if gap < 22.0 and not _drop(
			him.position - Vector2(signf(off) * 14.0, 0.0)) else 0
	var guard := foe as Patrol
	if guard != null and guard.state == Patrol.State.WINDUP:
		return BIT_UP | BIT_ATTACK if guard.windup_time() - guard.state_time < 0.06 else 0
	if guard != null and guard.state == Patrol.State.STRIKE:
		return 0
	if foe.global_position.y < him.position.y - 14.0:
		return 0
	if gap > 12.0 and _drop(him.position + Vector2(signf(off) * 9.0, 0.0)):
		return 0
	if gap < him.sword.reach - 2.0:
		return BIT_ATTACK
	return toward | (BIT_WALK if gap < 24.0 else 0)


## --- the Master -------------------------------------------------------------------------

## What his body says is the answer to it: down in the wind, away from where the blade comes
## up, a parry for the last stroke, and to him whenever he has no breath. -1 without him, and
## while he fences, which is a fight like any.
func _before_the_master() -> int:
	var master: Master = null
	for node: Node in game.get_tree().get_nodes_in_group(ExitDoor.HELD_SHUT):
		if node is Master and (node as Master).level == game.level:
			master = node as Master
	if master == null or not master.is_engaged():
		return -1
	var at := game.player.position
	var off := master.global_position.x - at.x
	var toward := BIT_RIGHT if off > 0.0 else BIT_LEFT
	for node: Node in game.entities().get_children():
		var stroke := node as InkStroke
		if stroke != null and absf(stroke.position.x - at.x) < 90.0 \
				and signf(at.x - stroke.position.x) == signf(stroke.velocity.x):
			return BIT_DOWN
	match master.act:
		Master.Act.FENCES:
			return -1 if absf(off) < NEAR else toward
		Master.Act.BLOWS:
			return BIT_DOWN
		Master.Act.LEAPS, Master.Act.GATHERS:
			return toward if absf(off) > 50.0 and master.phase == Master.Phase.WIND else 0
		Master.Act.MARKS, Master.Act.RISES:
			var middle := (master.court.x + master.court.y) * 0.5
			if absf(off) < 26.0:
				return BIT_RIGHT if at.x < middle else BIT_LEFT
			return 0
		Master.Act.DASHES:
			return BIT_UP | BIT_ATTACK if absf(off) < 62.0 else 0
		Master.Act.WINDED, Master.Act.KNEELS:
			if int(signf(off)) != game.player.facing:
				return toward | BIT_WALK
			return BIT_ATTACK if absf(off) - 9.5 < game.player.sword.reach - 2.0 else toward
		Master.Act.STANDS, Master.Act.DRAWS:
			return toward | BIT_WALK if int(signf(off)) != game.player.facing else 0
	return 0


## --- things that come down --------------------------------------------------------------

## Out from under what shivers: back, where a wall or somebody is in the way on, and no further
## until it lies; -1 where nothing does, and where the way on is open.
func _under_snow(at: Vector2) -> int:
	for node: Node in game.entities().get_children():
		var snow := node as SnowLoad
		if snow == null or not snow.lies in [SnowLoad.Lies.TOLD, SnowLoad.Lies.FALLS]:
			continue
		var over := snow.body()
		if at.y < over.end.y or at.x < over.position.x - 12.0 or at.x > over.end.x + 12.0:
			continue
		if _in_the_way() == null and not _wall(at + Vector2(24.0, 0.0)) \
				and not _wall(at + Vector2(56.0, 0.0)):
			continue
		return BIT_LEFT if at.x > over.position.x - 9.0 else 0
	return -1


## --- things that take one along (Carrier) ------------------------------------------

## What to press on something that is on its way, or in front of the way of something that
## is not here yet; -1 for neither. Down is under whatever hangs low, and against the wind.
func _ride() -> int:
	var at := game.player.position
	for node: Node in game.entities().get_children():
		var carrier := node as Carrier
		if carrier == null:
			continue
		if carrier.is_under_way() and carrier.plank().grow(2.0).has_point(at):
			var off := carrier.plank().get_center().x - at.x
			if _low_ahead(at) or _wind_at(at):
				return BIT_DOWN
			if absf(off) > 6.0:
				return (BIT_RIGHT if off > 0.0 else BIT_LEFT) | BIT_WALK
			return 0
		var way := carrier.path()
		var gap := way.position.x - at.x
		if gap > 0.0 and gap < 60.0 and absf(way.position.y - at.y) < 4.0 \
				and carrier.plank().position.x > way.position.x + 4.0:
			return 0 if _drop(at + Vector2(9.0, 0.0)) else BIT_RIGHT
	return -1


func _low_ahead(at: Vector2) -> bool:
	for ahead: int in range(-10, 34, 8):
		if game.level.is_solid_at(at + Vector2(ahead, -18.0)):
			return true
	return false


func _wind_at(at: Vector2) -> bool:
	for node: Node in game.entities().get_children():
		var gust := node as Gust
		if gust != null and gust.air == Gust.Air.BLOW and gust.area().has_point(at):
			return true
	return false


## On ground that stays, before a bridge or a gap in wind that is told or blowing: the grass
## lies down where anybody can see it, and to wait is what the place asks. Without this he got
## through with one sword and died of the same gust at every try with another, because all that
## stood between him and it was how long the fight before had taken.
func _wind_comes_first(at: Vector2) -> bool:
	if _drop(at) or _is_on_planks(at) or not (_drop(at + Vector2(14.0, 0.0))
			or _is_on_planks(at + Vector2(14.0, 0.0))):
		return false
	for node: Node in game.entities().get_children():
		var gust := node as Gust
		if gust != null and gust.air != Gust.Air.STILL and (gust.area().has_point(at)
				or gust.area().has_point(at + Vector2(40.0, 0.0))):
			return true
	return false


func _is_on_planks(at: Vector2) -> bool:
	var under := game.level.cell_of(at + Vector2(0.0, 4.0))
	for node: Node in game.entities().get_children():
		var plank := node as CrumblingStone
		if plank != null and plank.cells.has(under):
			return true
	return false


## At the edge of a wet floor, with less dry time than it takes to cross.
func _rain_comes_first(at: Vector2) -> bool:
	var rain := Rain.over(game.level)
	if rain == null:
		return false
	for node: Node in game.entities().get_children():
		var washed := node as WashedFloor
		if washed == null:
			continue
		var from := washed.cells[0].x * TILE
		var wide := washed.cells.size() * TILE
		if absf(washed.cells[0].y * TILE - at.y) < 40.0 and at.x < from and at.x > from - 14.0:
			return rain.dry_left() < ceili(wide / Tuning.RUN_SPEED * 60.0) + 24
		var cell: Vector2i = _route.next
		if washed.cells.has(cell + Vector2i.DOWN) and not washed.cells.has(
				Vector2i(floori(at.x / TILE), roundi(at.y / TILE))):
			return rain.dry_left() < 50
	return false


## Leaves are coming down in front of him: he stops, and lets what is up there land.
func _under_a_lurker(at: Vector2) -> bool:
	for node: Node in game.get_tree().get_nodes_in_group(Foe.GROUP):
		var lurker := node as Lurker
		if lurker == null or lurker.level != game.level:
			continue
		var off := lurker.global_position.x - at.x
		if lurker.hang in [Lurker.Hang.TELL, Lurker.Hang.FALL] and absf(off) < 70.0 \
				and absf(off) > 14.0:
			return true
	return false


func _over_a_monk() -> bool:
	for node: Node in game.get_tree().get_nodes_in_group(Foe.GROUP):
		var monk := node as Monk
		if monk != null and monk.level == game.level and monk.is_alive():
			var off := monk.global_position - game.player.position
			if absf(off.x) < 7.0 and off.y > 14.0 and off.y < 70.0:
				return true
	return false


## Held until past the top, wherever that is: a jump let go of early is a short one.
func _long() -> int:
	return ceili(Tuning.jump_airtime() * 0.55 * 60.0)


func _wall(at: Vector2) -> bool:
	return game.level.is_solid_at(at + Vector2(0.0, -8.0)) and not _is_tipping(at)


## Something that gives when it is leant on is not jumped at.
func _is_tipping(at: Vector2) -> bool:
	for node: Node in game.entities().get_children():
		var panel := node as TippingPanel
		if panel != null and panel.stand == TippingPanel.Stand.UP \
				and absf(panel.cells[0].x * TILE - at.x) < TILE:
			return true
	return false


func _drop(at: Vector2) -> bool:
	return not _holds(at + Vector2(0.0, 4.0))


func _holds(at: Vector2) -> bool:
	return game.level.kind_at_world(at) in [Tiles.Kind.SOLID, Tiles.Kind.PLATFORM]


## Floor a few tiles down and nothing sharp on it: a step off, not a jump.
func _soft_landing(at: Vector2) -> bool:
	for down: int in 6:
		var kind := game.level.kind_at_world(at + Vector2(10.0, 4.0 + down * TILE))
		if kind in [Tiles.Kind.SPIKES, Tiles.Kind.WATER]:
			return false
		if kind in [Tiles.Kind.SOLID, Tiles.Kind.PLATFORM]:
			return true
	return false
