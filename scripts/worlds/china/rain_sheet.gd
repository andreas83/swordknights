class_name RainSheet
extends ChinaSheet
## The town in the rain: he goes over its roofs, under a sky that is the darkest thing there
## is, with one pale band behind him to be seen against.
##
## What is dry is tile, drawn hard, and has a red lantern at its eaves. What is still wet is
## painted with nothing but a line, and runs when the rain comes (WashedFloor, WashedWall):
## the lanterns are the only thing one has to know to know where to stand.

const TOWN := preload("res://themes/china/town.gdshader")
const DROPS := preload("res://themes/china/drops.gdshader")
const DROPS_Z := 7

var _drops: Node2D
var _falling: ShaderMaterial
var _life_up_here := RainLife.new()
var _hung: Array[Vector2] = []
var _rain: Rain
var _soaked := 0.0


func paint() -> void:
	rise = 20.0
	farewell = ["WHAT IS DRY REMAINS."]
	cover(TOWN)
	_falling = material_of(DROPS)
	_drops = design.painter("Drops", DROPS_Z, func(on: Node2D) -> void:
		on.draw_rect(Rect2(-600.0, -500.0, 1200.0, 1000.0), Color.WHITE))
	_drops.material = _falling
	_build_houses()
	_life_up_here.dress(self)
	lively(WorldDesign.TERRAIN_Z)


## A light goes out, the cats go, and the chimes know about it.
func startle(at: Vector2) -> void:
	super(at)
	motes.throw(at + Vector2(0.0, -12.0), 12, Palette.shadow, {"spread": Vector2(9.0, 7.0),
		"speed": Vector2(75.0, 80.0), "fall": 300.0, "life": 0.9, "long": 3.2, "wide": 1.0})
	_life_up_here.put_out(at)
	_life_up_here.scare_all(at)
	_life_up_here.ring(1.0)


## Water off the tiles.
func land(at: Vector2, hard: float) -> void:
	super(at, hard)
	motes.throw(at, 3 + roundi(7.0 * maxf(hard, _soaked)), Palette.mid, {"spread": Vector2(5.0,
		0.5), "speed": Vector2(48.0, 50.0 + 40.0 * hard), "fall": 330.0, "life": 0.6, "long": 3.0,
		"wide": 0.9})
	_life_up_here.ring(0.25 + 0.4 * hard)


func _process(delta: float) -> void:
	super(delta)
	if not is_instance_valid(_rain):
		_rain = Rain.over(design.level)
	var hard := _rain.strength() if _rain != null else 0.0
	_soaked = lerpf(_soaked, hard, 1.0 - exp(-5.0 * delta))
	_sheet.set_shader_parameter("rain", _soaked)
	if _rain != null:
		_sheet.set_shader_parameter("gathered", _rain.gathered() if _rain.air != Rain.Air.WET
			else 1.0 - _soaked)
	_drops.visible = hard > 0.0 or _soaked > 0.02
	_drops.position = _paper.position
	_falling.set_shader_parameter("rain", hard)
	_falling.set_shader_parameter("seconds", seconds)
	_life_up_here.step(delta)


func live(on: WetInk, seen: Rect2) -> void:
	_life_up_here.draw(on, seen, _soaked)
	_lanterns(on, seen)
	_wet(on, seen)


## Where the rain hits the tiles, and what runs off them for a while after.
func _wet(on: WetInk, seen: Rect2) -> void:
	if _soaked < 0.03:
		return
	var beat := floorf(seconds * 9.0)
	for run: Dictionary in runs:
		var y := float(run["y"]) * TILE
		var a := maxf(float(run["x0"]) * TILE, seen.position.x)
		var b := minf(float(run["x1"] + 1) * TILE, seen.end.x)
		if b <= a or y < seen.position.y or y > seen.end.y + 20.0:
			continue
		for i: int in ceili((b - a) / 15.0 * _soaked):
			var x := lerpf(a, b, die(i * 3.3 + beat + y))
			var up := 2.0 + 3.0 * die(x)
			for way: float in [-1.0, 1.0]:
				on.line(Vector2(x, y), Vector2(x + way * up * 0.8, y - up), 0.6, 0.2, Palette.light_warm)
		for x: float in [float(run["x0"]) * TILE - 10.0, float(run["x1"] + 1) * TILE + 10.0]:
			for k: int in 3:
				var t := fposmod(seconds * 1.7 + k * 0.33 + die(x), 1.0)
				on.line(Vector2(x, y + 7.0 + 70.0 * t * t), Vector2(x, y + 11.0 + 74.0 * t * t), 0.9, 0.5,
					Palette.with_alpha(Palette.light_warm, _soaked * (1.0 - t)))


## --- houses ------------------------------------------------------------------------------

func _build_houses() -> void:
	var walls := dried("Walls", WorldDesign.TERRAIN_Z - 1)
	var tiles := dried("Tiles", WorldDesign.TERRAIN_Z)
	for run: Dictionary in runs:
		var from := Vector2(run["x0"], run["y"]) * TILE
		var to := Vector2(run["x1"] + 1, run["y"]) * TILE
		_wall(walls.call(from.x), from, to)
		_roof(tiles.call(from.x), from, to)
		_hung.append(from + Vector2(3.0, 15.0))
		if to.x - from.x > 5.0 * TILE:
			_hung.append(to + Vector2(-3.0, 15.0))
	for run: Dictionary in planks():
		_beam(tiles.call(run["x0"] * TILE), Vector2(run["x0"], run["y"]) * TILE,
			Vector2(run["x1"] + 1, run["y"]) * TILE)


## A dark wall that gets lost further down, with windows somebody has lit.
func _wall(on: Daub, from: Vector2, to: Vector2) -> void:
	var a := from.x + 7.0
	var b := to.x - 7.0
	for layer: int in 8:
		var y := from.y + 9.0 + 13.0 * layer
		on.piece(Vector2(a, y), Vector2(b, y), Vector2(b, y + 13.0), Vector2(a, y + 13.0),
			Palette.shadow_deep.lerp(Palette.shadow_warm, layer / 9.0))
	var x := a + 14.0
	while x < b - 24.0:
		var luck := die(x + from.y)
		if luck > 0.38:
			_window(on, Vector2(x, from.y + 25.0 + 8.0 * floorf(luck * 3.0)), 14.0 + 8.0 * luck)
		x += 34.0 + 20.0 * luck


func _window(on: Daub, at: Vector2, wide: float) -> void:
	_life_up_here.windows.append({"at": at, "wide": wide, "dark": 0.0})
	on.piece(at, at + Vector2(wide, 0.4), at + Vector2(wide, 17.0), at + Vector2(0.0, 16.6),
		Palette.light_soft)
	for i: int in 4:
		var x := at.x + wide * (i + 0.5) / 4.0
		stroke(on, PackedVector2Array([Vector2(x, at.y), Vector2(x + 0.4, at.y + 17.0)]), 0.9, 0.7,
			Palette.shadow_deep)
	stroke(on, PackedVector2Array([at + Vector2(0.0, 8.0), at + Vector2(wide, 8.4)]), 0.8, 0.8,
		Palette.shadow_deep)


## Level where he walks, and past both ends of that the eaves go out and up.
func _roof(on: Daub, from: Vector2, to: Vector2) -> void:
	on.piece(from, Vector2(to.x, from.y), Vector2(to.x + 2.0, from.y + 12.0),
		Vector2(from.x - 2.0, from.y + 12.0), Palette.ink)
	for way: float in [-1.0, 1.0]:
		var end := from if way < 0.0 else to
		var tip := curve(PackedVector2Array([end + Vector2(-way * 4.0, 7.0), end + Vector2(way * 5.0,
			7.5), end + Vector2(way * 12.0, 3.0), end + Vector2(way * 15.0, -4.0)]))
		stroke(on, tip, 9.0, 1.2, Palette.ink)
	var many := floori((to.x - from.x) / 5.0)
	for i: int in many:
		var x := from.x + 2.5 + (to.x - from.x) * i / many
		stroke(on, PackedVector2Array([Vector2(x, from.y + 3.6), Vector2(x + 0.3, from.y + 11.6)]),
			1.1, 1.5, Palette.shadow)
	stroke(on, PackedVector2Array([Vector2(from.x - 2.0, from.y + 1.6), Vector2(to.x + 2.0,
		from.y + 1.5)]), 3.0, 3.0, Palette.ink)


## A beam that sticks out of a wall.
func _beam(on: Daub, from: Vector2, to: Vector2) -> void:
	stroke(on, PackedVector2Array([from + Vector2(-3.0, 2.2), to + Vector2(3.0, 2.0)]), 4.4, 4.0,
		Palette.ink)
	for x: float in [from.x + 5.0, to.x - 5.0]:
		stroke(on, PackedVector2Array([Vector2(x, from.y + 3.0), Vector2(x, from.y + 9.0)]), 2.4,
			1.8, Palette.shadow_deep)


## Paper lanterns: the only colour, and where it is dry.
func _lanterns(on: WetInk, seen: Rect2) -> void:
	for at: Vector2 in _hung:
		if not seen.grow(30.0).has_point(at):
			continue
		var swing := sin(seconds * 1.6 + at.x) * (0.8 + 1.6 * _soaked)
		var middle := at + Vector2(swing, 9.0)
		on.line(at, middle + Vector2(0.0, -6.0), 0.8, 0.8, Palette.ink)
		on.dab(middle, Vector2(5.2, 6.0), accent)
		for x: float in [-2.4, 0.0, 2.4]:
			on.line(middle + Vector2(x, -5.0), middle + Vector2(x * 1.15, 5.0), 0.7, 0.7,
				Palette.with_alpha(Palette.ink, 0.28))
		for y: float in [-6.4, 6.2]:
			on.line(middle + Vector2(-2.4, y), middle + Vector2(2.4, y), 1.7, 1.7, Palette.ink)
		on.line(middle + Vector2(0.0, 7.0), middle + Vector2(-swing * 0.6, 12.4), 1.1, 1.1, accent)
