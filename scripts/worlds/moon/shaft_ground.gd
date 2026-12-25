class_name ShaftGround
extends MoonGround
## The third part: inside, going up. There is no sky and no horizon, so what gives the height
## is ribs: the shaft has them as a chest has, a little wider while it breathes in. What the
## breath does is drawn as what it carries, grains and nothing else, for that is all one can
## see of air that is not there.

const RIB_EVERY := 78.0
const MOTES := 46

var _breaths: Array[Breath] = []
var _air: Node2D
var _ribs: Node2D
var _loose: Array[Dictionary] = []
## 0 to 1: how full it is.
var _lung := 0.5
var _drift := 0.0


func paint() -> void:
	greeting = ["WAIT FOR ITS BREATH."]
	farewell = ["UP HERE IT IS EVENING.", "THE NIGHT GOES AS FAST AS YOU."]
	tall = true
	space("earth_size", 0.0)
	var size := design.level.world_size()
	close_the_caves(4.0, 0.05, 0.0)
	pillars("Far wall", 0.55, Rect2(-300.0, -size.y * 0.5, size.x + 600.0, size.y * 0.55), 120.0,
		0.09)
	_ribs = behind("Ribs", 0.3, _draw_ribs)
	_ribs.z_index = WorldDesign.BACKDROP_Z + 3
	_ribs.material = dust()
	_air = design.painter("Air", WorldDesign.TERRAIN_Z + 2, _draw_air)
	_leave_things()


func _leave_things() -> void:
	var stones := dried("Stones", WorldDesign.TERRAIN_Z + 1)
	var walls := dried("Walls", WorldDesign.TERRAIN_Z - 1)
	var data := design.level.data
	for run: Dictionary in floors():
		for x: int in range(int(run["x0"]) + 1, int(run["x1"])):
			if die(x * 5.3 + float(run["y"])) > 0.72:
				pebble(stones, Vector2((x + die(x + 3.0)) * TILE, float(run["y"]) * TILE + 3.0
					+ 8.0 * die(x + 0.5)), 1.4 + 2.0 * die(x + 0.2))
	for y: int in range(1, data.rows - 1):
		for x: int in range(1, data.cols - 1):
			if data.is_solid(x, y):
				continue
			var chance := die(x * 2.3 + y * 1.7)
			if _rock.has(Vector2i(x, y - 1)) and chance > 0.72:
				_spike(walls, Vector2(x + 0.5, y) * TILE, Vector2(0.0, 5.0 + 15.0 * chance))
			elif chance > 0.8:
				# Splinters out of the side walls, all of them pointing the way it breathes.
				for side: int in [-1, 1]:
					if _rock.has(Vector2i(x + side, y)):
						_spike(walls, Vector2(x + 0.5 + side * 0.5, y + 0.5) * TILE,
							Vector2(-side * (4.0 + 5.0 * chance), -9.0 * chance))


func _spike(on: Daub, at: Vector2, along: Vector2) -> void:
	var side := along.normalized().orthogonal() * (1.4 + along.length() * 0.1)
	on.piece(at - side, at + side, at + along, at + along, Palette.paper)
	on.piece(at - side * 0.55, at + side * 0.55, at + along * 0.82, at + along * 0.82, Palette.ink)


func is_lifted() -> bool:
	for breath: Breath in _breaths:
		if is_instance_valid(breath) and breath.air == Breath.Air.OUT and breath.way == Vector2.UP \
				and breath.holds(design.game.player.position):
			return true
	return false


func live(delta: float) -> void:
	_breaths.clear()
	for node: Node in design.game.entities().get_children():
		if node is Breath and not node.is_queued_for_deletion():
			_breaths.append(node as Breath)
	if not _breaths.is_empty():
		var out := _breaths[0].air == Breath.Air.OUT
		_lung = move_toward(_lung, 0.0 if out else 1.0, delta / 2.0)
		_drift += delta * (30.0 if out else -9.0)
	for i: int in range(_loose.size() - 1, -1, -1):
		var grain := _loose[i]
		grain["v"] = float(grain["v"]) + 120.0 * delta
		grain["at"] = (grain["at"] as Vector2) + Vector2(0.0, float(grain["v"]) * delta)
		if design.level.is_solid_at(grain["at"]):
			_loose.remove_at(i)
	_air.queue_redraw()
	_ribs.queue_redraw()


func startle(at: Vector2) -> void:
	super.startle(at)
	for i: int in 16:
		_loose.append({"at": at + Vector2((die(i * 3.1 + seconds) - 0.5) * 130.0,
			-60.0 - 30.0 * die(i + 0.4)), "v": -30.0 * die(i + 0.5)})


## Pairs of them, from the walls to where a breastbone would be, thinner toward the middle.
func _draw_ribs(on: Node2D) -> void:
	var size := design.level.world_size()
	var middle := size.x * 0.35
	var points := PackedVector2Array()
	var tones := PackedColorArray()
	var order := PackedInt32Array()
	var open := 5.0 * _lung
	for i: int in ceili(size.y * 0.72 / RIB_EVERY) + 3:
		var y := 90.0 - i * RIB_EVERY
		for side: float in [-1.0, 1.0]:
			for k: int in 11:
				var t := k / 10.0
				var x := middle + side * (22.0 + open + t * 190.0)
				var at := Vector2(x, y - 52.0 * sin(t * 1.9) + 20.0 * t - open * (1.0 - t))
				var thick := 3.0 + 9.0 * t
				points.append_array(PackedVector2Array([at, at + Vector2(0.0, thick)]))
				tones.append_array(PackedColorArray([Color(0.0, 1.0, 0.34),
					Color(0.8, 1.0, 0.2)]))
				if k > 0:
					var last := points.size() - 1
					order.append_array(PackedInt32Array([last - 3, last - 2, last, last - 3, last,
						last - 1]))
	RenderingServer.canvas_item_add_triangle_array(on.get_canvas_item(), order, points, tones,
		points)


func _draw_air(on: Node2D) -> void:
	var seen := design.shown(20.0)
	for breath: Breath in _breaths:
		if is_instance_valid(breath) and breath.area().grow(20.0).intersects(seen):
			_draw_breath(breath)
	# What hangs in the shaft goes up when it breathes out, and sinks again.
	for i: int in MOTES:
		var at := seen.position + Vector2(fposmod(die(i) * 900.0 - seen.position.x * 0.9, seen.size.x),
			fposmod(die(i + 0.5) * 900.0 - seen.position.y - _drift * (0.6 + die(i + 0.2)),
			seen.size.y))
		if not design.level.is_solid_at(at):
			square(at, 0.35 + 0.3 * die(i + 0.7), 0.0, Palette.paper)
	for grain: Dictionary in _loose:
		square(grain["at"], 0.7, 0.0, Palette.paper)
	flush(on)


func _draw_breath(breath: Breath) -> void:
	var over := breath.area()
	var along := breath.way
	var upright := along.x == 0.0
	var long := over.size.y if upright else over.size.x
	var wide := over.size.x if upright else over.size.y
	var from := over.get_center() - along * long * 0.5
	var side := Vector2(1.0, 0.0) if upright else Vector2(0.0, 1.0)
	_draw_crack(from, along, side, wide)
	var out := breath.air == Breath.Air.OUT
	var told := breath.air == Breath.Air.TOLD
	var many := int(breath.cells.size() * (1.5 if out else 0.7))
	for i: int in many:
		var luck := die(i * 1.37 + over.position.x)
		var second := die(i * 2.71 + 0.3)
		var t := fposmod(second + seconds * (0.9 + 0.5 * luck) * (190.0 if out else 34.0) / long, 1.0)
		if told and t > breath.through() * 1.1 or not out and not told and (t > 0.1 or i % 3 > 0):
			continue
		if out and breath.through() * 5.0 < t:
			continue
		# Out of the crack it spreads to all of its width.
		var spread := minf(1.0, 0.25 + t * long / 34.0)
		var at := from + along * t * long + side * (luck - 0.5) * wide * spread
		if upright == false:
			at.y = lerpf(over.end.y - 8.0, at.y, spread)
		var reach := (7.0 + 9.0 * second) if out else 1.2
		_streak(at, along * reach, 0.42 if out else 0.55)


func _streak(at: Vector2, along: Vector2, half: float) -> void:
	var off := along.normalized().orthogonal() * half
	var first := _corners.size()
	_corners.append_array(PackedVector2Array([at - off, at + off, at + off + along,
		at - off + along]))
	for _i: int in 4:
		_tones.append(Palette.paper)
	_order.append_array(PackedInt32Array([first, first + 1, first + 2, first, first + 2,
		first + 3]))


## Where it comes from: a black line that gapes in the white, across the breath's way.
func _draw_crack(from: Vector2, along: Vector2, side: Vector2, wide: float) -> void:
	var gape := 1.6 + 1.6 * (1.0 - _lung)
	var at := from - side * wide * 0.5
	if along.x != 0.0:
		at = from + side * (wide * 0.5 - TILE)
		wide = TILE
	for i: int in 6:
		var a := at + side * wide * (i / 6.0) - along * (2.0 + 3.0 * die(i + from.x))
		var b := at + side * wide * ((i + 1.0) / 6.0) - along * (2.0 + 3.0 * die(i + 1.0 + from.x))
		var first := _corners.size()
		_corners.append_array(PackedVector2Array([a, b, b - along * gape, a - along * gape]))
		for _i: int in 4:
			_tones.append(Palette.ink)
		_order.append_array(PackedInt32Array([first, first + 1, first + 2, first, first + 2,
			first + 3]))
