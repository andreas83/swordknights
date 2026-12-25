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
const PETALS := 7

var _pictures := HangingPictures.new()
## The cranes: seconds since somebody frightened them, 0 while nobody has.
var _up := 0.0
## How far the tassels swing, and how fast: every landing gives them a push.
var _swing := 0.0
var _swinging := 0.0


func paint() -> void:
	rise = 16.0
	farewell = ["NOBODY FINISHED IT.", "SO YOU DID."]
	cover(HANGING)
	_sheet.set_shader_parameter("strip", Vector3(LEFT * TILE, RIGHT * TILE, 0.0))
	_sheet.set_shader_parameter("silk", Palette.water_night)
	_sheet.set_shader_parameter("wall", Palette.light_warm)
	_pictures.lay(self)
	_paint_ledges()
	lively(WorldDesign.BACKDROP_Z + 2)


## Ink off the brush, and the cranes have gone.
func startle(at: Vector2) -> void:
	super(at)
	motes.throw(at + Vector2(0.0, -14.0), 14, Palette.shadow_deep, {"spread": Vector2(12.0, 8.0),
		"speed": Vector2(70.0, 90.0), "fall": 260.0, "life": 1.0, "long": 2.6, "wide": 2.0})
	if _up <= 0.0:
		_up = 0.01


## The paper takes it: a few drops come off the stroke he lands on, and the tassels swing.
func land(at: Vector2, hard: float) -> void:
	super(at, hard)
	motes.throw(at + Vector2(0.0, 7.0), 2 + roundi(3.0 * hard), Palette.shadow_deep,
		{"spread": Vector2(10.0, 1.0), "speed": Vector2(5.0, 0.0), "fall": 210.0, "life": 0.7,
		"long": 2.2, "wide": 1.5})
	_swinging += (1.0 if at.x < (LEFT + RIGHT) * 0.5 * TILE else -1.0) * (1.0 + hard)


func _process(delta: float) -> void:
	_swinging += (-_swing * 26.0 - _swinging * 0.9) * delta
	_swing += _swinging * delta
	if _up > 0.0:
		_up += delta
	super(delta)


## --- what moves on it ------------------------------------------------------------------

func live(on: WetInk, seen: Rect2) -> void:
	_tassels(on, seen)
	_branch_on_the_wall(on, seen)
	if _pictures.nest != Vector2.INF:
		for i: int in 2:
			_crane(on, _pictures.nest + Vector2(-9.0 + 17.0 * i, 0.0), i)
	if _pictures.stair != Vector2.INF:
		_traveller(on)
	if _pictures.floors.size() > 1:
		_petals(on)


## Hung on the silk, two to every floor that goes across.
func _tassels(on: WetInk, seen: Rect2) -> void:
	for row: int in _pictures.floors:
		var y := row * TILE - 60.0
		if y < seen.position.y - 40.0 or y > seen.end.y + 40.0:
			continue
		for x: float in [LEFT * TILE - 17.0, RIGHT * TILE + 17.0]:
			var a := Vector2(x, y)
			var way := Vector2(sin(_swing * 0.5 + 0.03 * sin(seconds + x)), 1.0).normalized()
			on.line(a, a + way * 17.0, 0.8, 0.8, Palette.paper)
			on.dab(a + way * 18.0, Vector2(2.2, 2.2), Palette.light_warm)
			for k: int in 4:
				on.line(a + way * 19.0 + Vector2(-1.8 + 1.2 * k, 0.0), a + way * 31.0
					+ Vector2((-2.6 + 1.75 * k) * (1.0 + absf(_swing) * 0.4) + _swing * 1.4, 0.0), 0.9, 0.6,
					Palette.light_warm)


## Outside there is a tree, and the sun is low: its shadow is on the wall beside the picture.
func _branch_on_the_wall(on: WetInk, seen: Rect2) -> void:
	var tone := Palette.with_alpha(Palette.shadow, 0.11)
	for i: int in range(floori(seen.position.y / 190.0), ceili(seen.end.y / 190.0) + 1):
		var side := 1.0 if i % 2 == 0 else -1.0
		var root := Vector2((LEFT + RIGHT) * 0.5 * TILE + side * 262.0, i * 190.0 + 60.0 * die(i))
		var sway := 2.4 * sin(seconds * 0.7 + i) + lean * 6.0
		var limb := PackedVector2Array([root, root + Vector2(-side * 32.0, -14.0 + sway * 0.3),
			root + Vector2(-side * 62.0, -10.0 + sway),
			root + Vector2(-side * 90.0, -20.0 + sway * 1.6)])
		for k: int in 3:
			on.line(limb[k], limb[k + 1], 5.0 - 1.4 * k, 3.6 - 1.4 * k, tone)
			for leaf: int in 5:
				var at := limb[k].lerp(limb[k + 1], leaf / 5.0)
				if absf(at.x - (LEFT + RIGHT) * 0.5 * TILE) < 178.0:
					continue
				var hang := Vector2(-side * 5.0 + 3.0 * sin(seconds * 1.3 + leaf + k), 11.0)
				on.leaf(at, at + hang * (0.8 + 0.5 * die(leaf + k * 7.0)), 5.0, tone)


## They look about; and they are the first to leave.
func _crane(on: WetInk, foot: Vector2, which: int) -> void:
	var tone := HangingPictures.tone(1.15)
	var up := maxf(0.0, _up - 0.3 * which)
	if up > 0.0:
		if up < 6.0:
			var at := foot + Vector2(-34.0 * up, -22.0 - 30.0 * up - 4.0 * sin(up * 5.0))
			on.bird(at, 12.0, 6.0 * sin(up * 6.0), 2.2, tone)
			on.line(at + Vector2(-13.0, 0.0), at + Vector2(12.0, 1.4), 0.8, 1.4, tone)
		return
	var nod := maxf(0.0, sin(seconds * 0.6 + 2.4 * which))
	on.line(foot + Vector2(-0.6, -11.0), foot + Vector2(-0.6, 1.0), 0.7, 0.7, tone)
	on.leaf(foot + Vector2(4.6, -13.0), foot + Vector2(-8.6, -9.4), 5.6, tone)
	var neck := foot + Vector2(3.4, -13.0)
	var head := neck + Vector2(3.0 + 5.0 * nod, -11.0 + 9.0 * nod)
	on.line(neck, neck + Vector2(4.4, -5.0), 1.5, 1.1, tone)
	on.line(neck + Vector2(4.4, -5.0), head, 1.1, 1.0, tone)
	on.line(head, head + Vector2(5.4, 0.6 + 3.0 * nod), 1.2, 0.3, tone)


## Somebody with a staff, a long way up the painted stair. He never gets there.
func _traveller(on: WetInk) -> void:
	var i := fposmod(seconds * 0.55, 22.0)
	var at := HangingPictures.step(_pictures.stair, i) + Vector2(3.0, 0.0)
	var tone := HangingPictures.tone(1.3 * minf(1.0, minf(i, 22.0 - i) * 0.6))
	on.piece(at + Vector2(-1.0, -7.4), at + Vector2(1.0, -7.4), at + Vector2(2.0, 0.0),
		at + Vector2(-2.0, 0.0), tone)
	on.dab(at + Vector2(0.0, -8.2), Vector2(1.2, 1.2), tone)
	on.leaf(at + Vector2(-3.0, -8.8), at + Vector2(3.0, -8.8), 1.6, tone)
	on.line(at + Vector2(2.8, 0.4), at + Vector2(3.4, -10.0 + 0.5 * sin(seconds * 3.4)), 0.6, 0.6,
		tone)


## From the plum: they let go one at a time.
func _petals(on: WetInk) -> void:
	var from := Vector2(LEFT * TILE + 30.0, _pictures.floors[1] * TILE - 142.0)
	for i: int in PETALS:
		var t := fposmod(seconds * 0.11 + i / float(PETALS), 1.0)
		var at := from + Vector2(9.0 * i + 38.0 * t + 6.0 * sin(t * 21.0 + i), 140.0 * t)
		var turn := Vector2.from_angle(seconds * 1.7 + i) * 1.7
		on.leaf(at - turn, at + turn, 1.8, HangingPictures.tone(minf(1.0, (1.0 - t) * 4.0)))


## The frame holds the whole width of the picture for as long as it fits.
func frame(camera: GameCamera) -> void:
	var half := camera.get_viewport_rect().size.x / camera.zoom.x * 0.5
	var middle := (LEFT + RIGHT) * 0.5 * TILE
	var paper := (RIGHT - LEFT) * 0.5 * TILE
	camera.limit_left = floori(minf(middle - half, middle - paper))
	camera.limit_right = ceili(maxf(middle + half, middle + paper))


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
	if to.x - from.x > 2.5 * TILE and die(from.x + from.y) > 0.4:
		_pine_on(on, Vector2(lerpf(from.x, to.x, 0.2 if die(from.y) > 0.5 else 0.8), from.y))


## A pine that has never had room: out over the edge, and three flat clouds of needles.
func _pine_on(on: Daub, foot: Vector2) -> void:
	var way := 1.0 if foot.x < (LEFT + RIGHT) * 0.5 * TILE else -1.0
	var luck := die(foot.x * 0.7 + foot.y)
	var size := 0.62 + 0.6 * luck
	var leans := 9.0 + 9.0 * die(foot.y + 0.4)
	var stem := curve(PackedVector2Array([foot + Vector2(0.0, 1.0),
		foot + Vector2(way * (6.0 * luck - 1.0), -9.0) * size,
		foot + Vector2(way * 1.0, -17.0) * size, foot + Vector2(way * leans, -25.0) * size]))
	stroke(on, stem, 2.6, 0.9, Palette.shadow_deep)
	var clouds: Array[Vector3] = [
		Vector3(stem[-1].x + way * 3.0, stem[-1].y, 11.0 * size),
		Vector3(stem[9].x - way * 8.0 * size, stem[9].y - 1.0, (6.0 + 4.0 * luck) * size),
		Vector3(stem[6].x + way * 9.0 * size, stem[6].y + 1.0, 7.0 * size),
	]
	clouds.resize(3 if luck > 0.3 else 2)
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
	_reeds.append(grass)
	for i: int in floori((to.x - from.x) / 3.8):
		var x := from.x + (i + die(i + from.x + from.y)) * 3.8
		var luck := die(x * 1.3 + from.y)
		if luck > 0.5:
			grass.blade(Vector2(x, from.y + 1.0), Vector2((luck - 0.7) * 8.0, -2.0 - 9.0 * luck * luck),
				0.9, 1.0, 0.45, Palette.shadow_deep)
