class_name HangingSheet
extends ChinaSheet
## The hanging scroll: a picture taller than anybody can see at once, and he climbs it.
##
## The only sheet with edges. Sixteen cells of paper between two bands of silk, a wall
## behind, and over the rod nothing yet (ScrollRoller). The frame does not follow him to the
## side, because a picture on a wall does not move: it only goes up. There is hardly anybody
## in it. This is the part to rest in, so the only red is the seals he is looking for.

const HANGING := preload("res://themes/china/hanging.gdshader")
## The strip's cells: the first, and the one after the last. The rest is silk, and stone.
const LEFT := 8
const RIGHT := 24
const WASHES := 9

var _grass: Array[InkReeds] = []


func paint() -> void:
	rise = 16.0
	farewell = ["NOBODY FINISHED IT.", "SO YOU DID."]
	cover(HANGING)
	_sheet.set_shader_parameter("strip", Vector3(LEFT * TILE, RIGHT * TILE, 0.0))
	_sheet.set_shader_parameter("silk", Palette.water_night)
	_sheet.set_shader_parameter("wall", Palette.light_warm)
	_paint_ledges()


## The frame holds the whole width of the picture for as long as it fits.
func frame(camera: GameCamera) -> void:
	var half := camera.get_viewport_rect().size.x / camera.zoom.x * 0.5
	var middle := (LEFT + RIGHT) * 0.5 * TILE
	var paper := (RIGHT - LEFT) * 0.5 * TILE
	camera.limit_left = floori(minf(middle - half, middle - paper))
	camera.limit_right = ceili(maxf(middle + half, middle + paper))


func _process(delta: float) -> void:
	super(delta)
	for grass: InkReeds in _grass:
		grass.blow(lean, seconds)


## --- ledges ------------------------------------------------------------------------------

func _paint_ledges() -> void:
	var rock := dried("Rock", WorldDesign.TERRAIN_Z)
	for run: Dictionary in runs:
		var x0 := maxi(LEFT, int(run["x0"]))
		var x1 := mini(RIGHT - 1, int(run["x1"]))
		if x1 >= x0:
			_rock(rock.call(0.0), Vector2(x0, run["y"]) * TILE, Vector2(x1 + 1, run["y"]) * TILE,
				x0 == LEFT, x1 == RIGHT - 1)
	for run: Dictionary in planks():
		_dash(rock.call(0.0), Vector2(run["x0"], run["y"]) * TILE,
			Vector2(run["x1"] + 1, run["y"]) * TILE)


## Rock: a dark edge, and under it the side of a wet brush drawn down, gone in three tiles.
func _rock(on: Daub, from: Vector2, to: Vector2, at_left: bool, at_right: bool) -> void:
	var many := maxi(3, roundi((to.x - from.x) / 3.2))
	for i: int in many:
		var a := lerpf(from.x, to.x, float(i) / many)
		var b := lerpf(from.x, to.x, float(i + 1) / many)
		var deep := _drips(a, from, to, at_left, at_right)
		var beside := _drips(b, from, to, at_left, at_right)
		var press := 0.55 + 0.16 * sin(a * 0.31) + 0.16 * sin(a * 0.13 + 1.0)
		for layer: int in WASHES:
			var t := float(layer) / WASHES
			var under := float(layer + 1) / WASHES
			var tone := Palette.with_alpha(Palette.shadow_deep.lerp(Palette.shadow_warm, t),
				press * pow(1.0 - t, 1.5))
			on.piece(Vector2(a, from.y + 3.0 + deep * t), Vector2(b, from.y + 3.0 + beside * t),
				Vector2(b, from.y + 3.0 + beside * under), Vector2(a, from.y + 3.0 + deep * under), tone)
		on.piece(Vector2(a, from.y), Vector2(b, from.y), Vector2(b, from.y + 3.4 + 1.6 * die(b)),
			Vector2(a, from.y + 3.4 + 1.6 * die(a)), Palette.ink)
	_plant(from, to)


## How far the wet brush ran down at `x`: nothing where the ledge ends in the air.
func _drips(x: float, from: Vector2, to: Vector2, at_left: bool, at_right: bool) -> float:
	var deep := 30.0 + 11.0 * sin(x * 0.083 + from.y) + 8.0 * sin(x * 0.29) + 6.0 * sin(x * 0.71)
	if not at_left:
		deep *= smoothstep(-4.0, 30.0, x - from.x)
	if not at_right:
		deep *= smoothstep(-4.0, 30.0, to.x - x)
	return deep


## A one-way floor: one dash of the brush, pressed in and lifted out.
func _dash(on: Daub, from: Vector2, to: Vector2) -> void:
	var many := maxi(4, roundi((to.x - from.x) / 5.0))
	for i: int in many:
		var a := float(i) / many
		var b := float(i + 1) / many
		var x := lerpf(from.x, to.x, a)
		var next := lerpf(from.x, to.x, b)
		on.piece(Vector2(x, from.y), Vector2(next, from.y),
			Vector2(next, from.y + 1.4 + 5.0 * sqrt(sin(b * PI)) + 1.3 * die(next)),
			Vector2(x, from.y + 1.4 + 5.0 * sqrt(sin(a * PI)) + 1.3 * die(x)), Palette.shadow_deep)
	if die(from.x + from.y) > 0.45:
		_pine_on(on, Vector2(lerpf(from.x, to.x, 0.2 if die(from.y) > 0.5 else 0.8), from.y))


## A pine that has never had room: out over the edge, and three flat clouds of needles.
func _pine_on(on: Daub, foot: Vector2) -> void:
	var way := 1.0 if die(foot.x * 0.7 + foot.y) > 0.5 else -1.0
	var stem := curve(PackedVector2Array([foot + Vector2(0.0, 1.0), foot + Vector2(way * 3.0, -9.0),
		foot + Vector2(way * 1.0, -17.0), foot + Vector2(way * 9.0, -25.0)]))
	stroke(on, stem, 2.6, 0.9, Palette.shadow_deep)
	var clouds: Array[Vector3] = [
		Vector3(stem[-1].x + way * 3.0, stem[-1].y, 11.0),
		Vector3(stem[9].x - way * 8.0, stem[9].y - 1.0, 8.0),
		Vector3(stem[6].x + way * 9.0, stem[6].y + 1.0, 7.0),
	]
	for cloud: Vector3 in clouds:
		var at := Vector2(cloud.x, cloud.y)
		stroke(on, PackedVector2Array([stem[6].lerp(at, 0.2), at]), 1.0, 0.7, Palette.shadow_deep)
		for k: int in ceili(cloud.z * 2.6):
			var x := lerpf(-cloud.z, cloud.z, k / (cloud.z * 2.6))
			var dome := sqrt(maxf(0.0, 1.0 - pow(x / cloud.z, 2.0)))
			var root := at + Vector2(x * 0.85, 1.6 * die(x + at.y))
			stroke(on, PackedVector2Array([root, root + Vector2(x * 0.16, -2.2 - 3.4 * dome
				* (0.6 + 0.4 * die(k + at.x)))]), 1.3, 0.3, Palette.shadow_deep)


func _plant(from: Vector2, to: Vector2) -> void:
	var grass := InkReeds.new()
	grass.z_index = WorldDesign.TERRAIN_Z + 1
	add_child(grass)
	_grass.append(grass)
	for i: int in floori((to.x - from.x) / 3.8):
		var x := from.x + (i + die(i + from.x + from.y)) * 3.8
		var luck := die(x * 1.3 + from.y)
		if luck > 0.5:
			grass.blade(Vector2(x, from.y + 1.0), Vector2((luck - 0.7) * 8.0, -2.0 - 9.0 * luck * luck),
				0.9, 1.0, 0.45, Palette.shadow_deep)
