class_name SeaGround
extends MoonGround
## The second part: a sea of dust with the Earth low over it, and the hollows it runs down
## into.
##
## The dust is the one thing here that is neither rock nor sky, so it is drawn as neither: a
## surface that swells, more black in it than in any stone, flowing slowly to one side, and
## fading out a tile down. Where there is a floor under it, it runs out below in threads, and
## where there is none it does not: that is all the warning a hole gives, and it is there
## before he is.

const FRONT_Z := 6
const STEP := 4.0
## How fast the grains go by, units a second.
const FLOWS := 5.0
const THREADS := 3
const WAKE := 1.6

var _seas: Array[DustSea] = []
var _dust: Node2D
var _threads: Node2D
var _swell: Node2D
## Rings on the dust: {at, age, hard}
var _rings: Array[Dictionary] = []
## Grains shaken loose from the roof when somebody dies: {at, v}
var _loose: Array[Dictionary] = []
var _falls: Node2D
var _wake := 0.0


func paint() -> void:
	greeting = ["THIS SEA IS DUST.", "DO NOT STAND STILL."]
	farewell = ["THE MOON IS HOLLOW.", "IT BREATHES."]
	space("earth", Vector2(-0.24, -0.13))
	var wide := design.level.world_size().x
	_swell = behind("Swell", 0.66, _draw_swell)
	_swell.material = dust()
	behind("Shore", 0.8, func(on: Node2D) -> void:
		hills(on, -300.0, wide * 0.3 + 300.0, 4.0, _shore, 0.2)).material = dust()
	var foot := design.level.data.spawn_point.y + 2.0
	close_the_caves(foot, 0.06)
	pillars("Far columns", 0.45, Rect2(-300.0, 62.0, wide + 600.0, 130.0), 74.0, 0.13)
	pillars("Deep columns", 0.45, Rect2(-300.0, 172.0, wide + 600.0, 150.0), 96.0, 0.12)
	_threads = design.painter("Threads", WorldDesign.TERRAIN_Z - 1, _draw_threads)
	_falls = design.painter("Falls", WorldDesign.TERRAIN_Z + 2, _draw_loose)
	_dust = design.painter("Sea", FRONT_Z, _draw_dust)
	_dust.material = dust()
	_leave_things()


## What stands about: poles somebody measured the depth with, a frame that has gone under up to
## its shoulders, ribs of rock on the walls of the hollows, stones.
func _leave_things() -> void:
	var left := dried("Left", WorldDesign.TERRAIN_Z - 1)
	var stones := dried("Stones", WorldDesign.TERRAIN_Z + 1)
	for run: Dictionary in floors():
		for x: int in range(int(run["x0"]) + 1, int(run["x1"])):
			var at := Vector2((x + die(x + 3.0)) * TILE, float(run["y"]) * TILE)
			if die(x * 5.3 + float(run["y"])) > 0.74:
				pebble(stones, at + Vector2(0.0, 3.0 + 8.0 * die(x + 0.5)),
					1.5 + 2.0 * die(x + 0.2))
	var top := (design.level.data.spawn_point.y + 1) * TILE
	for i: int in 4:
		var foot := Vector2((24.8 + i * 3.4) * TILE, top + 8.0)
		var lean := (die(i + 0.7) - 0.5) * 12.0
		var tip := foot + Vector2(lean, -30.0 + i * 4.0)
		line(left, foot, tip, 1.0, Palette.paper)
		for mark: int in 3:
			var on := foot.lerp(tip, 0.45 + mark * 0.2)
			line(left, on + Vector2(-1.8, 0.0), on + Vector2(1.8, 0.0), 0.8, Palette.paper)
	_sunken(left, Vector2(47.5 * TILE, top))
	for box: Vector2i in _roofs():
		var at := Vector2(box) * TILE
		var long := 5.0 + 13.0 * die(box.x * 1.9 + box.y)
		var wide := 1.6 + 2.6 * die(box.x + 0.4)
		left.piece(at + Vector2(-wide, 0.0), at + Vector2(wide, 0.0), at + Vector2(0.5, long),
			at + Vector2(-0.3, long), Palette.paper)
		left.piece(at + Vector2(-wide + 1.0, 0.0), at + Vector2(wide - 0.4, 0.0),
			at + Vector2(0.5, long - 3.0), at + Vector2(0.1, long - 3.0), Palette.ink)


## Where the roof of a hollow is, one in five.
func _roofs() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var data := design.level.data
	for y: int in range(1, data.rows):
		for x: int in data.cols:
			if _rock.has(Vector2i(x, y - 1)) and not data.is_solid(x, y) and die(x * 2.3 + y) > 0.8 \
					and data.kind_at(x, y) != Tiles.Kind.PLATFORM:
				out.append(Vector2i(x, y))
	return out


## A machine for driving about in, and the sea has it up to the axle.
func _sunken(on: Daub, at: Vector2) -> void:
	for side: float in [-1.0, 1.0]:
		var hub := at + Vector2(side * 15.0, 3.0 + side * 3.0)
		for i: int in 12:
			line(on, hub + Vector2.from_angle(TAU * i / 12.0) * 9.0,
				hub + Vector2.from_angle(TAU * (i + 1) / 12.0) * 9.0, 0.8, Palette.paper)
			if i % 3 == 0:
				line(on, hub, hub + Vector2.from_angle(TAU * i / 12.0) * 9.0, 0.6, Palette.paper)
	line(on, at + Vector2(-17.0, -3.0), at + Vector2(17.0, 3.0), 1.2, Palette.paper)
	line(on, at + Vector2(-4.0, -1.0), at + Vector2(-8.0, -13.0), 0.9, Palette.paper)
	line(on, at + Vector2(14.0, 2.0), at + Vector2(17.0, -25.0), 0.8, Palette.paper)
	for i: int in 6:
		var a := PI * 1.05 + i * 0.36
		line(on, at + Vector2(17.0, -27.0) + Vector2.from_angle(a) * 7.0,
			at + Vector2(17.0, -27.0) + Vector2.from_angle(a + 0.36) * 7.0, 0.8, Palette.paper)


func live(delta: float) -> void:
	_seas.clear()
	for node: Node in design.game.entities().get_children():
		if node is DustSea and not node.is_queued_for_deletion():
			_seas.append(node as DustSea)
	for i: int in range(_rings.size() - 1, -1, -1):
		_rings[i]["age"] = float(_rings[i]["age"]) + delta
		if float(_rings[i]["age"]) > WAKE:
			_rings.remove_at(i)
	var him := design.game.player
	_wake -= delta
	if _wake <= 0.0 and absf(him.velocity.x) > 30.0 and him.is_grounded() \
			and _sea_at(him.position) != null:
		_wake = 0.16
		_ring(him.position.x, him.position.y, 0.5)
	for i: int in range(_loose.size() - 1, -1, -1):
		var grain := _loose[i]
		grain["v"] = float(grain["v"]) + 120.0 * delta
		grain["at"] = (grain["at"] as Vector2) + Vector2(0.0, float(grain["v"]) * delta)
		if design.level.is_solid_at(grain["at"]):
			_loose.remove_at(i)
	_dust.queue_redraw()
	_threads.queue_redraw()
	_swell.queue_redraw()
	_falls.queue_redraw()


func splash(feet: Vector2, fell: float) -> void:
	if _sea_at(feet) != null:
		_ring(feet.x, feet.y, 1.0)
		trace.puff(feet, 10 + int(fell * 0.08), clampf(fell / 190.0, 0.3, 1.0))


## The roof of a hollow lets go of some of itself; under the sky a ring goes out.
func startle(at: Vector2) -> void:
	super.startle(at)
	for i: int in 14:
		var x := at.x + (die(i * 3.1 + seconds) - 0.5) * 120.0
		for up: int in range(1, 12):
			var over := Vector2(x, at.y - 8.0 - up * TILE)
			if design.level.is_solid_at(over):
				_loose.append({"at": Vector2(x, (floorf(over.y / TILE) + 1.0) * TILE + 1.0),
					"v": -40.0 * die(i + 0.5)})
				break


func _ring(x: float, y: float, hard: float) -> void:
	if _rings.size() < 24:
		_rings.append({"at": Vector2(x, y), "age": 0.0, "hard": hard})


func _sea_at(feet: Vector2) -> DustSea:
	for sea: DustSea in _seas:
		if sea.surface().grow_individual(4.0, 4.0, 4.0, 4.0).has_point(feet):
			return sea
	return null


## How far under its rest the surface is at `x`: it swells, rings run over it, and it gives
## under whoever stands in it.
func _dip(sea: DustSea, x: float) -> float:
	var over := sea.surface()
	var shore := clampf(minf(x - over.position.x, over.end.x - x) / 14.0, 0.0, 1.0)
	var out := (sin(x * 0.11 - seconds * 1.3) + sin(x * 0.047 + seconds * 0.8)) * 0.7 + 0.8
	for ring: Dictionary in _rings:
		var at := ring["at"] as Vector2
		if absf(at.y - over.position.y) > 20.0:
			continue
		var age := float(ring["age"])
		var off := (absf(x - at.x) - age * 38.0) / 5.0
		out += 2.4 * float(ring["hard"]) * (1.0 - age / WAKE) * exp(-off * off) * cos(off * 2.2)
	if sea.depth > 0.0:
		var near := (x - design.game.player.position.x) / 9.0
		out += minf(5.0, sea.depth * 0.5) * exp(-near * near)
	return out * shore


func _draw_dust(on: Node2D) -> void:
	var seen := design.shown(24.0)
	var points := PackedVector2Array()
	var tones := PackedColorArray()
	var where := PackedVector2Array()
	var order := PackedInt32Array()
	for sea: DustSea in _seas:
		var over := sea.surface()
		if not over.intersects(seen):
			continue
		var x := maxf(over.position.x, floorf(seen.position.x / STEP) * STEP)
		var first := true
		while x <= minf(over.end.x, seen.end.x) + 0.1:
			var top := over.position.y + _dip(sea, x)
			var from := points.size()
			for part: Vector3 in [Vector3(0.0, 0.0, 1.0), Vector3(2.0, 0.0, 0.62),
					Vector3(TILE + 2.0, 0.0, 0.1)]:
				points.append(Vector2(x, top + part.x))
				where.append(Vector2(x - seconds * FLOWS, top + part.x))
				tones.append(Color(0.05, 1.0, part.z))
			if not first:
				for k: int in 2:
					order.append_array(PackedInt32Array([from - 3 + k, from + k, from + k + 1,
						from - 3 + k, from + k + 1, from - 2 + k]))
			first = false
			x += STEP
	if not order.is_empty():
		RenderingServer.canvas_item_add_triangle_array(on.get_canvas_item(), order, points,
			tones, where)


## What runs out below, where it has somewhere to run to.
func _draw_threads(on: Node2D) -> void:
	var seen := design.shown(24.0)
	for sea: DustSea in _seas:
		var over := sea.surface()
		if not over.grow(200.0).intersects(seen):
			continue
		for i: int in sea.cells.size():
			var x := (sea.cells[i].x + 0.2 + 0.6 * die(sea.cells[i].x + 0.3)) * TILE
			var foot := floor_under(x, sea.cells[i].y + 1)
			if foot == INF or i % THREADS != 1:
				continue
			var y := over.end.y + fposmod(seconds * 90.0, 7.0)
			while y < foot:
				on.draw_rect(Rect2(x + sin(y * 0.09 + seconds) * 0.8, y, 0.9, 4.4), Palette.paper)
				y += 7.0
			for k: int in 5:
				on.draw_rect(Rect2(x + (k - 2) * 2.6, foot - 1.6 + absf(k - 2.0) * 0.6, 2.0, 1.6),
					Palette.paper)


func _draw_loose(on: Node2D) -> void:
	for grain: Dictionary in _loose:
		on.draw_rect(Rect2(grain["at"] as Vector2, Vector2(1.3, 1.3)), Palette.paper)


## Far out it is the same dust, and it goes up and down so slowly that one has to look twice.
func _draw_swell(on: Node2D) -> void:
	var wide := design.level.world_size().x
	for row: int in 3:
		hills(on, -300.0, wide * 0.34 + 300.0, 2.0 - row * 1.0, func(x: float) -> float:
			return 10.0 - row * 3.4 + 2.6 * sin(x * (0.021 + row * 0.008) + seconds * (0.22 + row
				* 0.1)), 0.10 + row * 0.13)


static func _shore(x: float) -> float:
	return 3.0 + 13.0 * pow(maxf(0.0, sin(x * 0.0125 + 0.6)), 3.0) + 1.2 * sin(x * 0.19)
