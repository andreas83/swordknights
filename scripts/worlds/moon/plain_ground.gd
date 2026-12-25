class_name PlainGround
extends MoonGround
## The first part: open ground under the Earth, one light from the left, and gates that go
## nowhere. What happens here is that he weighs a third.

## Where what somebody left stands, by the column it is looked for from.
const LANDER_AT := 34
const MAST_AT := 145
const SATELLITE_TIME := 41.0

var _arches: Node2D
var _late: Node2D


func paint() -> void:
	greeting = ["THIS IS THE MOON.", "YOU WEIGH LESS HERE."]
	farewell = ["THAT IS THE EARTH.", "MY BODY IS THERE.", "THE WAY IS THROUGH THE SEA."]
	var wide := design.level.world_size().x
	var foot := (design.level.data.spawn_point.y + 1.0) * TILE
	behind("Hills", 0.72, func(on: Node2D) -> void:
		hills(on, -300.0, wide * 0.3 + 300.0, 10.0, _crest, 0.13)).material = dust()
	behind("Rim", 0.5, func(on: Node2D) -> void:
		hills(on, -300.0, wide * 0.5 + 300.0, 18.0, _rim, 0.24)).material = dust()
	design.painter("Lip", WorldDesign.TERRAIN_Z + 1, _draw_lip)
	_arches = design.painter("Arches", WorldDesign.TERRAIN_Z - 1, _draw_arches)
	_late = behind("Satellite", 1.0, _draw_satellite)
	var left := dried("Left", WorldDesign.TERRAIN_Z - 1)
	_lander(left, Vector2(LANDER_AT * TILE, foot))
	_mast(left, Vector2(MAST_AT * TILE, foot))
	var stones := dried("Stones", WorldDesign.TERRAIN_Z + 1)
	for run: Dictionary in floors():
		for x: int in range(int(run["x0"]) + 1, int(run["x1"]) - 1):
			if die(x * 3.7) > 0.8:
				pebble(stones, Vector2((x + die(x)) * TILE, float(run["y"]) * TILE
					+ 3.0 + 9.0 * die(x + 0.5)), 1.6 + 2.2 * die(x + 0.2))
	_old_prints(stones, foot)


func live(_delta: float) -> void:
	_arches.queue_redraw()
	_late.queue_redraw()


static func _crest(x: float) -> float:
	return 22.0 + 9.0 * sin(x * 0.011) + 5.0 * sin(x * 0.037 + 1.0) + 1.6 * sin(x * 0.13)


## The wall of a crater too wide to see across.
static func _rim(x: float) -> float:
	var t := fposmod(x, 460.0) / 460.0
	return 9.0 + 19.0 * pow(absf(sin(t * PI)), 5.0) + 3.0 * sin(x * 0.07) + 1.5 * sin(x * 0.21)


## One goes over, every so often. Nobody has looked after it for a long time.
func _draw_satellite(on: Node2D) -> void:
	var t := fposmod(seconds, SATELLITE_TIME) / 14.0
	if t > 1.0:
		return
	on.draw_set_transform(Vector2(lerpf(260.0, -260.0, t), -52.0 - 18.0 * sin(t * PI)), t * 5.0)
	on.draw_rect(Rect2(-1.0, -1.0, 2.0, 2.0), Palette.paper)
	on.draw_rect(Rect2(-5.0, -0.4, 3.2, 0.8), Palette.paper)
	on.draw_rect(Rect2(1.8, -0.4, 3.2, 0.8), Palette.paper)
	on.draw_set_transform(Vector2.ZERO)


## Four legs and the frame they carried. Edges only: it holds nobody.
func _lander(on: Daub, at: Vector2) -> void:
	for side: float in [-1.0, 1.0]:
		line(on, at + Vector2(side * 23.0, 0.0), at + Vector2(side * 9.0, -24.0), 1.1, Palette.paper)
		line(on, at + Vector2(side * 23.0, 0.0), at + Vector2(side * 11.0, -10.0), 0.8, Palette.paper)
		line(on, at + Vector2(side * 9.0, -24.0), at + Vector2(side * 11.0, -10.0), 0.8, Palette.paper)
		line(on, at + Vector2(side * 27.0, 0.0), at + Vector2(side * 19.0, 0.0), 1.6, Palette.paper)
		line(on, at + Vector2(side * 12.0, -25.0), at + Vector2(side * 7.0, -36.0), 1.0, Palette.paper)
	line(on, at + Vector2(-12.0, -25.0), at + Vector2(12.0, -25.0), 1.1, Palette.paper)
	line(on, at + Vector2(-11.0, -10.0), at + Vector2(11.0, -10.0), 0.8, Palette.paper)
	line(on, at + Vector2(-7.0, -36.0), at + Vector2(5.0, -35.0), 1.0, Palette.paper)
	for i: int in 4:
		line(on, at + Vector2(-2.0, -8.0 + i * 2.6), at + Vector2(2.4, -8.0 + i * 2.6), 0.7,
			Palette.paper)


## A pole with a cloth on it. There is no wind, so it hangs as it was let go of.
func _mast(on: Daub, at: Vector2) -> void:
	line(on, at, at + Vector2(3.0, -41.0), 1.0, Palette.paper)
	line(on, at + Vector2(3.0, -40.0), at + Vector2(17.0, -38.6), 0.8, Palette.paper)
	for i: int in 5:
		var x := 3.6 + i * 3.1
		line(on, at + Vector2(x, -39.6 + i * 0.3), at + Vector2(x - 0.8, -27.0 - 2.0 * sin(i * 2.0)),
			0.6, Palette.paper)
	line(on, at + Vector2(2.4, -26.6), at + Vector2(16.0, -28.4), 0.6, Palette.paper)


## Somebody went this way before him, to the edge and not back.
func _old_prints(on: Daub, foot: float) -> void:
	for i: int in 13:
		on.dab(Vector2((9.0 + i * 0.86) * TILE, foot + 5.2 + (i % 2) * 1.4), Vector2(2.4, 0.9),
			Palette.ink)


## Where one height meets another, a black seam, or a step would be white on white.
func _draw_lip(on: Node2D) -> void:
	var data := design.level.data
	for run: Dictionary in floors():
		for side: int in [-1, 1]:
			var x := int(run["x0"]) if side < 0 else int(run["x1"]) + 1
			var y := int(run["y"])
			if x <= 0 or x >= data.cols:
				continue
			var down := y
			while down < data.rows and not data.is_solid(x + (side - 1) / 2, down):
				down += 1
			if down < data.rows:
				on.draw_line(Vector2(x, y) * TILE, Vector2(x * TILE, down * TILE + 40.0), Palette.ink, 1.6)


## Gates that go nowhere, behind everything, one every so often along the ground.
func _draw_arches(on: Node2D) -> void:
	var seen := design.shown(60.0)
	for run: Dictionary in floors():
		var wide := (int(run["x1"]) + 1 - int(run["x0"])) * TILE
		if wide < 14.0 * TILE:
			continue
		var foot := Vector2(int(run["x0"]) * TILE + wide * 0.6, int(run["y"]) * TILE)
		if absf(foot.x - seen.get_center().x) > seen.size.x * 0.5 + 90.0:
			continue
		for i: int in 19:
			var a := PI + PI * float(i) / 18.0
			var at := foot + Vector2(cos(a) * 58.0, sin(a) * 74.0 - 4.0)
			# The far leg never quite gets there.
			var here := arrived(at) * (1.0 if i < 12 else 0.62 - 0.04 * float(i - 12))
			cube(at, 9.5, here, i * 5 + int(run["x0"]), false)
	flush(on)
