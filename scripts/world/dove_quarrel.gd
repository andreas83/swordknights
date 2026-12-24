class_name DoveQuarrel
extends Node2D
## What the doves do about it (DoveGrudge), in any level where it is day:
##
## 1. **Droppings.** Every so often one flies over and lets go, with allowance
##    for where he will be. It costs nothing but dignity, and stays on him.
## 2. **A stolen relic.** Once a level, as he comes up to a relic, one of them
##    is there first. It is gone until the level is started over. He can still
##    win that race, by being quick.
## 3. **A funeral**, near the start. Whose, is not said. He was not invited, and
##    nobody there flies up when he comes: they turn round and look.
##
## Each stage does what the ones before it did as well.
##
## **To be forgiven**, kneel with a relic where they are: beside a settled flock
## (DoveFlock) or at the funeral. The relic is left there and comes off the
## count. That is a price somebody after every relic can feel, and the only one
## there is.
##
## Nothing here touches the prince's body or the ground, and relics are never
## needed, so no level is harder to finish for it.

enum Bird { AWAY, PASSING, STEALING, LEAVING }

const GRAVITY := 300.0
const FLY_SPEED := 95.0
const HEIGHT := 74.0
## Between one visit and the next, in seconds.
const EVERY := Vector2(8.0, 15.0)
const FIRST := 5.0
const STAIN_TIME := 14.0
const MAX_SPLATS := 24
## How near a relic he has to come, and how long the thief needs.
const THEFT_REACH := 60.0
const THEFT_TIME := 0.6
## Kneeling: how long, and how near.
const KNEEL_TIME := 0.75
const NEAR := 40.0
## The funeral: this far from the spawn at least and at most, on this much floor.
const FUNERAL_FROM := 8
const FUNERAL_TO := 60
const FUNERAL_WIDTH := 5
const MOURNERS: Array[float] = [-34.0, -27.0, -20.0, 18.0, 25.0, 32.0]
const NOTICED := 76.0

var stage := DoveGrudge.NOTHING
## Where the coffin stands, or INF.
var funeral := Vector2.INF
## Relics left behind.
var offerings: Array[Vector2] = []
var hits := 0
var bird := Bird.AWAY
var bird_at := Vector2.ZERO

var _game: Game
var _rng := RandomNumberGenerator.new()
var _wait := 0.0
var _way := 1.0
var _full := false
## [position, speed]
var _drop: Array = []
var _splats: Array[Vector2] = []
var _stain := 0.0
var _prey: Relic
var _loot: Relic
var _bird_from := Vector2.ZERO
var _bird_time := 0.0
var _stolen := false
var _knelt := 0.0
var _stared := false
var _told := false
var _gone := 0.0
var _time := 0.0


static func install(game: Game) -> DoveQuarrel:
	var quarrel := DoveQuarrel.new()
	quarrel.name = "DoveQuarrel"
	quarrel._game = game
	quarrel.z_index = 1
	quarrel.add_to_group(MatchDusk.LIT)
	game.add_child(quarrel)
	game.restarted.connect(quarrel._begin)
	quarrel._begin()
	return quarrel


## The level is starting, or starting over: what they think of him now.
func _begin() -> void:
	var data := _game.level.data
	var hour := TimeOfDay.stop_of(data)
	stage = DoveGrudge.NOTHING if hour in ["dusk", "night"] else DoveGrudge.stage()
	_rng.seed = hash([data.name, "doves"])
	_wait = FIRST
	bird = Bird.AWAY
	_drop.clear()
	_splats.clear()
	offerings.clear()
	_stain = 0.0
	_stolen = false
	_stared = false
	_told = false
	_gone = 0.0
	_knelt = 0.0
	_prey = null
	_loot = null
	funeral = _plot() if stage >= DoveGrudge.FUNERAL else Vector2.INF
	queue_redraw()


func step(delta: float) -> void:
	if stage == DoveGrudge.NOTHING and offerings.is_empty():
		return
	_time += delta
	_stain = maxf(0.0, _stain - delta)
	_fall(delta)
	_fly(delta)
	if stage > DoveGrudge.NOTHING:
		_covet()
		_mourn()
		_kneel(delta)
	elif funeral.is_finite():
		_gone += delta
	queue_redraw()


## --- droppings --------------------------------------------------------------

func _fly(delta: float) -> void:
	match bird:
		Bird.AWAY:
			if stage == DoveGrudge.NOTHING:
				return
			_wait -= delta
			if _wait <= 0.0:
				_way = 1.0 if _rng.randf() < 0.5 else -1.0
				bird_at = _game.player.position + Vector2(-_way * 190.0, -HEIGHT)
				bird = Bird.PASSING
				_full = true
		Bird.PASSING:
			bird_at.x += _way * FLY_SPEED * delta
			var prince := _game.player
			var fall := sqrt(2.0 * maxf(1.0, prince.position.y - 18.0 - bird_at.y) / GRAVITY)
			if _full and absf(bird_at.x - prince.position.x - prince.velocity.x * fall) < 2.5:
				_full = false
				_drop = [bird_at + Vector2(0.0, 2.0), 0.0]
			if absf(bird_at.x - prince.position.x) > 230.0:
				_rest()
		Bird.STEALING:
			_steal(delta)
		Bird.LEAVING:
			bird_at += Vector2(_way * 80.0, -90.0) * delta
			if _loot != null and is_instance_valid(_loot):
				_loot.global_position = bird_at + Vector2(0.0, 14.0)
			if bird_at.y < _game.player.position.y - 220.0:
				if _loot != null and is_instance_valid(_loot):
					_loot.queue_free()
				_loot = null
				_rest()


func _rest() -> void:
	bird = Bird.AWAY
	_wait = _rng.randf_range(EVERY.x, EVERY.y)


func _fall(delta: float) -> void:
	if _drop.is_empty():
		return
	_drop[1] = float(_drop[1]) + GRAVITY * delta
	var at: Vector2 = _drop[0] + Vector2(0.0, float(_drop[1]) * delta)
	_drop[0] = at
	if _game.player.is_alive() and _game.player.body_rect().grow(1.0).has_point(at):
		hits += 1
		_stain = STAIN_TIME
		_drop.clear()
		GameAudio.cue(&"land_soft", {"pitch": 1.9, "volume_db": -6.0})
		_tell("THE DOVES REMEMBER YOU", "KNEEL WITH A RELIC WHERE THEY PECK")
	elif _game.level.is_solid_at(at) or _game.level.kind_at_world(at) == Tiles.Kind.PLATFORM:
		_splats.append(Vector2(roundf(at.x), floorf(at.y / Level.TILE) * Level.TILE))
		if _splats.size() > MAX_SPLATS:
			_splats.remove_at(0)
		_drop.clear()
	elif at.y > _game.level.world_size().y:
		_drop.clear()


## Once a level, and under a line that is already up not at all.
func _tell(line: String, press: String) -> void:
	if _told:
		return
	_told = true
	_game.hud.show_lesson(line, press)


## --- the theft --------------------------------------------------------------

## The relic he is about to take, if there is one and nothing was stolen yet.
func _covet() -> void:
	if stage < DoveGrudge.THEFT or _stolen or bird in [Bird.STEALING, Bird.LEAVING]:
		return
	for node: Node in _game.entities().get_children():
		var relic := node as Relic
		if relic == null or relic.is_taken() or not relic.visible:
			continue
		var off := relic.position - _game.player.position
		if off.length() > THEFT_REACH:
			continue
		_stolen = true
		_prey = relic
		_way = 1.0 if off.x >= 0.0 else -1.0
		_bird_from = relic.position + Vector2(_way * 70.0, -HEIGHT)
		_bird_time = 0.0
		bird = Bird.STEALING
		return


func _steal(delta: float) -> void:
	if _prey == null or not is_instance_valid(_prey) or _prey.is_taken():
		# He was quicker.
		_prey = null
		bird = Bird.LEAVING
		return
	_bird_time += delta
	var k := minf(1.0, _bird_time / THEFT_TIME)
	bird_at = _bird_from.lerp(_prey.position + Vector2(0.0, -14.0), k * k)
	if k < 1.0:
		return
	_loot = _prey
	_prey = null
	_loot.steal()
	bird = Bird.LEAVING
	GameAudio.cue(&"cloth", {"pitch": 1.8, "volume_db": -6.0})
	_told = false
	_tell("STOLEN. THEY REMEMBER YOU.", "KNEEL WITH A RELIC WHERE THEY PECK")


## --- the funeral ------------------------------------------------------------

func _mourn() -> void:
	if _stared or not funeral.is_finite():
		return
	if _is_near(funeral):
		_stared = true
		_game.hud.show_lesson("THE DOVES MOURN THEIR DEAD", "KNEEL. LEAVE A RELIC.")
		Deeds.record(Deeds.DOVES_FUNERAL)


## On their floor, and not only under it.
func _is_near(at: Vector2) -> bool:
	var off := _game.player.position - at
	return absf(off.x) < NOTICED and absf(off.y) < 20.0


## Flat, open, empty floor near the start: the feet of its middle, or INF.
func _plot() -> Vector2:
	var data := _game.level.data
	var marked := {}
	for mark: Dictionary in data.entities:
		for cell: Vector2i in mark.get("cells", [mark["cell"]]):
			marked[cell] = true
	var spawn := data.spawn_point
	for x: int in range(spawn.x + FUNERAL_FROM, mini(data.cols - 4, spawn.x + FUNERAL_TO)):
		for y: int in range(maxi(3, spawn.y - 8), mini(data.rows - 1, spawn.y + 9)):
			if _is_open_floor(data, Vector2i(x, y), marked):
				return _game.level.entity_world_position(Vector2i(x, y))
	return Vector2.INF


func _is_open_floor(data: AsciiLevel, middle: Vector2i, marked: Dictionary) -> bool:
	for dx: int in range(-FUNERAL_WIDTH / 2, FUNERAL_WIDTH / 2 + 1):
		if not data.is_solid(middle.x + dx, middle.y + 1):
			return false
		for up: int in 3:
			var cell := middle + Vector2i(dx, -up)
			if data.kind_at(cell.x, cell.y) != Tiles.Kind.EMPTY or marked.has(cell):
				return false
	return true


## --- to be forgiven ---------------------------------------------------------

func _kneel(delta: float) -> void:
	var prince := _game.player
	var kneels := prince.is_alive() and prince.is_grounded() and prince.input.down \
		and absf(prince.velocity.x) < 1.0
	if not kneels or _game.relics <= 0 or not _among_them():
		_knelt = 0.0
		return
	_knelt += delta
	if _knelt < KNEEL_TIME:
		return
	_knelt = 0.0
	stage = DoveGrudge.NOTHING
	offerings.append(prince.position + Vector2(prince.facing * 9.0, 0.0))
	_game.give_relic()
	DoveGrudge.forgive()
	Deeds.record(Deeds.DOVES_FORGIVEN)
	GameAudio.cue(&"hoot", {"pitch": 1.7, "volume_db": -4.0})
	_game.hud.show_lesson("THE DOVES HAVE FORGOTTEN IT", "")


func _among_them() -> bool:
	var at := _game.player.position
	if funeral.is_finite() and funeral.distance_to(at) < NEAR + 14.0:
		return true
	for node: Node in get_tree().get_nodes_in_group(DoveFlock.GROUP):
		var flock := node as DoveFlock
		if flock != null and flock.level == _game.level and flock.is_settled() \
				and flock.spot().distance_to(at) < NEAR:
			return true
	return false


## --- drawing ----------------------------------------------------------------

func _draw() -> void:
	for splat: Vector2 in _splats:
		draw_rect(Rect2(splat - Vector2(2.0, 0.0), Vector2(4.0, 1.0)), Palette.paper)
		draw_rect(Rect2(splat + Vector2(-1.0, 1.0), Vector2(1.0, 2.0)), Palette.paper)
	for at: Vector2 in offerings:
		draw_colored_polygon(PackedVector2Array([
			at + Vector2(-4.5, -2.0), at + Vector2(0.0, -4.4), at + Vector2(4.5, -2.0), at,
		]), Palette.light_soft)
	if funeral.is_finite():
		_draw_funeral()
	if not _drop.is_empty():
		draw_rect(Rect2((_drop[0] as Vector2).round() - Vector2(0.5, 1.0), Vector2(1.0, 2.0)),
			Palette.paper)
	if _stain > 0.0 and _game.player.is_alive():
		var top := _game.player.body_rect().position
		var on := Vector2(_game.player.position.x - _game.player.facing * 2.0, top.y + 5.0).round()
		draw_rect(Rect2(on - Vector2(1.0, 0.0), Vector2(3.0, 1.0)), Palette.paper)
		draw_rect(Rect2(on + Vector2(0.0, 1.0), Vector2(1.0, 2.0)), Palette.paper)
	if bird != Bird.AWAY:
		_draw_bird(bird_at.round())


func _draw_bird(at: Vector2) -> void:
	var up := int(_time * 9.0) % 2 == 0
	draw_rect(Rect2(at + Vector2(-2.0, -1.0), Vector2(4.0, 2.0)), DoveFlock.bird_colour)
	draw_rect(Rect2(at + Vector2(2.0 * _way - 0.5, -2.0), Vector2(1.0, 1.0)),
		DoveFlock.bird_colour)
	var tip := -4.0 if up else 2.0
	for side: float in [-1.0, 1.0]:
		draw_line(at + Vector2(side, -0.5), at + Vector2(side * 4.0, tip),
			DoveFlock.bird_shade, 1.4)


func _draw_funeral() -> void:
	# Once it is over they go, straight up, the coffin between them.
	var lift := Vector2(0.0, -_gone * _gone * 60.0)
	if lift.y < -260.0:
		return
	var at := funeral + lift
	var close := _is_near(funeral)
	draw_rect(Rect2(at + Vector2(-7.0, -6.0), Vector2(14.0, 5.0)), Palette.ink)
	draw_rect(Rect2(at + Vector2(-6.0, -5.0), Vector2(12.0, 3.0)), Palette.shadow_warm)
	draw_rect(Rect2(at + Vector2(-8.0, -7.0), Vector2(16.0, 1.0)), Palette.mid)
	draw_line(at + Vector2(-3.0, -8.0), at + Vector2(2.0, -9.0), Palette.paper, 1.0)
	for foot: float in [-6.0, 4.0]:
		draw_rect(Rect2(at + Vector2(foot, -1.0), Vector2(2.0, 1.0)), Palette.ink)
	# One of them on a stone, to say a few words.
	draw_rect(Rect2(at + Vector2(-14.0, -3.0), Vector2(6.0, 3.0)), Palette.shadow)
	_draw_mourner(at + Vector2(-11.0, -3.0), 1.0, close)
	for x: float in MOURNERS:
		_draw_mourner(at + Vector2(x, 0.0), -signf(x), close)


## In black, as far as a dove can be, head bowed. When he is near, heads up, and
## every one of them the same way.
func _draw_mourner(feet: Vector2, facing: float, close: bool) -> void:
	var f := facing
	if close and _gone <= 0.0:
		f = 1.0 if _game.player.position.x > feet.x else -1.0
	# The coat, and the pale tail that sticks out from under it.
	draw_rect(Rect2(feet + Vector2(-2.0, -4.0), Vector2(4.0, 3.0)), Palette.ink)
	draw_rect(Rect2(feet + Vector2(-2.5 * f - 0.5, -3.0), Vector2(1.0, 1.0)),
		DoveFlock.bird_colour)
	draw_rect(Rect2(feet + Vector2(-0.5, -1.0), Vector2(1.0, 1.0)), Palette.mid)
	var head := feet + Vector2(2.0 * f - 1.0, -7.0 if close else -5.0)
	draw_rect(Rect2(head, Vector2(2.0, 3.0 if close else 2.0)), DoveFlock.bird_colour)
	draw_rect(Rect2(head + Vector2(0.5 + 0.5 * f, 0.0), Vector2(1.0, 1.0)), Palette.ink)
	if _gone > 0.0:
		var tip := -7.0 if int(_time * 9.0) % 2 == 0 else -1.0
		for side: float in [-1.0, 1.0]:
			draw_line(feet + Vector2(side, -3.5), feet + Vector2(side * 5.0, tip),
				DoveFlock.bird_shade, 1.4)
