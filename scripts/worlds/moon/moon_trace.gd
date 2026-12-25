class_name MoonTrace
extends Node2D
## What walking and fighting do to the dust: prints that stay, because there is no wind to
## take them, and grains that go up under a landing or a blow and come down again in one slow
## arc each, because there is no air to hold them.
##
## And the shadows: one light, low on the left, and nothing between it and the ground, so
## whoever stands in it throws a long black shape to the right with a hard edge.
##
## It reads where people are and writes nothing.

const MAX_PRINTS := 700
const STRIDE := 8.0
const MAX_GRAINS := 220
const PULL := 150.0
const SHADOW := 30.0

var ground: MoonGround
## Off where no light comes from the side.
var shadows := true

var _prints := Daub.new()
## {at, v, floor}
var _grains: Array[Dictionary] = []
## Whose feet were where: id -> x of the last print, and whether he was in the air.
var _last := {}
var _trodden := {}
var _random := RandomNumberGenerator.new()


func _ready() -> void:
	_random.seed = 3000
	_prints.show_behind_parent = true
	add_child(_prints)


## Grains thrown up at `at`, `many` of them, `hard` 0 to 1; `way` is the side they lean to.
func puff(at: Vector2, many: int, hard: float, way: float = 0.0) -> void:
	for i: int in many:
		if _grains.size() >= MAX_GRAINS:
			return
		var side := _random.randf_range(-1.0, 1.0)
		_grains.append({"at": at + Vector2(side * 5.0, -0.5), "floor": at.y,
			"v": Vector2((side + way) * _random.randf_range(14.0, 52.0) * (0.4 + hard),
				-_random.randf_range(20.0, 78.0) * (0.35 + hard))})


## Somebody fell: a ring of dust goes out from him along the ground.
func ring(at: Vector2) -> void:
	var y := ground.floor_under(at.x, floori(at.y / MoonGround.TILE) - 1)
	if y == INF or absf(y - at.y) > 60.0:
		return
	for i: int in 26:
		if _grains.size() >= MAX_GRAINS:
			return
		var side := lerpf(-1.0, 1.0, i / 25.0)
		_grains.append({"at": Vector2(at.x + side * 6.0, y - 0.5), "floor": y,
			"v": Vector2(side * 74.0, -34.0 - 16.0 * absf(sin(i * 2.1)))})


func prints() -> int:
	return _prints.shapes()


func grains() -> int:
	return _grains.size()


func _process(delta: float) -> void:
	if ground.design.game.phase == Game.Phase.PAUSED or Flow.is_hitstopped():
		return
	var him := ground.design.game.player
	_follow(him.get_instance_id(), him.position, him.is_grounded(), him.velocity.y)
	for foe: Foe in Weight.foes(self):
		if foe.level == ground.design.level:
			_follow(foe.get_instance_id(), foe.global_position, foe.is_on_floor(), foe.velocity.y)
	for i: int in range(_grains.size() - 1, -1, -1):
		var grain := _grains[i]
		grain["v"] = (grain["v"] as Vector2) + Vector2(0.0, PULL * delta)
		grain["at"] = (grain["at"] as Vector2) + (grain["v"] as Vector2) * delta
		if (grain["at"] as Vector2).y >= float(grain["floor"]):
			_grains.remove_at(i)
	queue_redraw()


func _follow(who: int, feet: Vector2, grounded: bool, falling: float) -> void:
	var last: Dictionary = _last.get(who, {"x": feet.x, "air": false, "fell": 0.0})
	_last[who] = last
	if not grounded:
		last["air"] = true
		last["fell"] = maxf(0.0, falling)
		return
	if not ground.is_dust(Vector2i((feet + Vector2(0.0, 4.0)) / MoonGround.TILE)):
		if bool(last["air"]):
			ground.splash(feet, float(last["fell"]))
		last["air"] = false
		return
	if bool(last["air"]):
		puff(feet, 6 + int(float(last["fell"]) * 0.07), clampf(float(last["fell"]) / 190.0, 0.1, 1.0))
		last["air"] = false
		last["x"] = feet.x - STRIDE * 2.0
	if absf(feet.x - float(last["x"])) < STRIDE:
		return
	last["x"] = feet.x
	last["left"] = not bool(last.get("left", false))
	# Where there is one already the ground is trodden, and one line more would be a stripe.
	var spot := Vector2i(floori(feet.x / STRIDE), roundi(feet.y))
	if _trodden.has(spot):
		return
	_trodden[spot] = true
	_prints.dab(feet + Vector2(0.0, 2.0 if last["left"] else 4.2), Vector2(1.9, 0.7), Palette.ink)
	if _prints.shapes() > MAX_PRINTS:
		_prints.forget(MAX_PRINTS / 4)
		_trodden.clear()


func _draw() -> void:
	if shadows:
		var seen := ground.design.shown(40.0)
		_shade(ground.design.game.player.position, seen)
		for foe: Foe in Weight.foes(self):
			if foe.level == ground.design.level:
				_shade(foe.global_position, seen)
	for grain: Dictionary in _grains:
		draw_rect(Rect2((grain["at"] as Vector2) - Vector2(1.1, 1.1), Vector2(2.2, 2.2)), Palette.ink)
	for grain: Dictionary in _grains:
		draw_rect(Rect2((grain["at"] as Vector2) - Vector2(0.7, 0.7), Vector2(1.4, 1.4)),
			Palette.paper)


## The higher he is, the further off it lies. It ends where the ground does.
func _shade(feet: Vector2, seen: Rect2) -> void:
	if not seen.has_point(feet):
		return
	var y := ground.floor_under(feet.x, floori((feet.y - 6.0) / MoonGround.TILE))
	if y == INF:
		return
	var off := (y - feet.y) * 1.3
	if off > 90.0:
		return
	var from := feet.x + off - 2.0
	var end := from
	while end < from + SHADOW and ground.is_dust(Vector2i(floori((end + 2.0) / MoonGround.TILE),
			floori((y + 4.0) / MoonGround.TILE))) and not ground.design.level.is_solid_at(
			Vector2(end + 2.0, y - 4.0)):
		end += 3.0
	if end - from < 4.0:
		return
	draw_colored_polygon(PackedVector2Array([Vector2(from, y + 0.6), Vector2(end - 5.0, y + 1.2),
		Vector2(end, y + 2.6), Vector2(end - 6.0, y + 4.0), Vector2(from + 1.0, y + 2.6)]), Palette.ink)
