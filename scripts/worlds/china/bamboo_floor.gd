class_name BambooFloor
extends RefCounted
## What grows and stands between the stems of the bamboo: young canes that nod, ferns, shoots,
## stumps, a web with dew in it, a pipe that fills with water and tips. And the face of a wall,
## where there is one to walk up to.
##
## Laid once along the runs of floor. What of it moves, the sheet asks for in live().

## How long the pipe takes to fill, and how long it is down.
const FILLS := 5.2
const TIPS := 0.9

## The feet of the pipes.
var pipes: Array[Vector2] = []


func lay(sheet: BambooSheet) -> void:
	var ink_at := sheet.dried("Undergrowth", WorldDesign.TERRAIN_Z - 1)
	var which := 0
	for run: Dictionary in sheet.runs:
		var from := Vector2(run["x0"], run["y"]) * Tuning.TILE
		var to := Vector2(run["x1"] + 1, run["y"]) * Tuning.TILE
		if to.x - from.x < 70.0:
			continue
		var x := from.x + 24.0 + 40.0 * ChinaSheet.die(from.x)
		while x < to.x - 14.0:
			var foot := Vector2(x, from.y + 1.0)
			match which % 5:
				0:
					_canes(sheet.bunch(x, WorldDesign.BACKDROP_Z + 1), foot)
				1:
					_fern(sheet.bunch(x, WorldDesign.TERRAIN_Z - 1), foot)
				2:
					_shoots(ink_at.call(x), foot)
				3:
					_fern(sheet.bunch(x, WorldDesign.TERRAIN_Z - 1), foot)
					_stump(ink_at.call(x), foot + Vector2(19.0, 0.0))
				4:
					if which % 10 == 4:
						pipes.append(foot)
						_pool(ink_at.call(x), foot)
					else:
						_web(ink_at.call(x), foot)
			which += 1
			x += 62.0 + 75.0 * ChinaSheet.die(x)


## Too young to stand straight.
func _canes(on: InkReeds, foot: Vector2) -> void:
	for i: int in 5:
		var luck := ChinaSheet.die(foot.x + i * 2.3)
		var at := foot + Vector2(7.0 * i + 4.0 * luck, 0.0)
		var tall := 46.0 + 60.0 * luck
		var tone := Palette.mid if i % 2 == 0 else Palette.shadow
		on.blade(at, Vector2(luck * 8.0 - 3.0, -tall), 1.7, 9.0 * luck - 2.0, 0.28, tone)
		for k: int in 4:
			var up := at + Vector2((luck * 8.0 - 3.0) * 0.5, -tall * (0.48 + 0.13 * k))
			var way := 1.0 if (i + k) % 2 == 0 else -1.0
			on.blade(up, Vector2(way * (4.0 + 3.0 * luck), 5.0 + 4.0 * luck), 1.5, 1.8, 0.5, tone)


func _fern(on: InkReeds, foot: Vector2) -> void:
	var many := 5 + int(5.0 * ChinaSheet.die(foot.x + 0.7))
	var size := 0.6 + 0.6 * ChinaSheet.die(foot.x + 0.3)
	for i: int in many:
		var way := i * 2.0 / (many - 1.0) - 1.0 + 0.3 * ChinaSheet.die(foot.x + i * 1.9) - 0.15
		var luck := ChinaSheet.die(foot.x + i)
		var tall := 15.0 - 6.0 * absf(way) + 3.0 * luck
		var tone := Palette.shadow_deep if i % 2 == 0 else Palette.shadow
		var grows := Vector2(way * 13.0, -tall) * size
		on.blade(foot, grows, 0.9, way * 5.0 * size, 0.35, tone)
		for k: int in 5:
			var t := 0.35 + 0.13 * k
			var side := Vector2(-grows.y, grows.x).normalized()
			var at := foot + grows * t + side * way * 5.0 * size * t * t
			for hand: float in [-1.0, 1.0]:
				on.blade(at, side * hand * (4.2 - 0.6 * k) * size + grows * 0.1, 1.1, 0.4, 0.4, tone)


func _shoots(on: Daub, foot: Vector2) -> void:
	for i: int in 3:
		var tall: float = [9.0, 14.0, 5.5][i]
		var at := foot + Vector2(7.5 * i, 0.0)
		on.piece(at + Vector2(-2.4, 0.5), at + Vector2(2.4, 0.5), at + Vector2(0.8, -tall),
			at + Vector2(0.2, -tall), Palette.shadow_deep)
		for k: int in 3:
			var y := -tall * (0.2 + 0.22 * k)
			ChinaSheet.stroke(on, PackedVector2Array([at + Vector2(-1.9 + 0.4 * k, y),
				at + Vector2(1.7 - 0.4 * k, y - 2.0)]), 0.6, 0.4, Palette.light_warm)


## Cut, long ago, and slantwise.
func _stump(on: Daub, foot: Vector2) -> void:
	on.piece(foot + Vector2(-2.6, 0.5), foot + Vector2(2.6, 0.5), foot + Vector2(2.4, -8.0),
		foot + Vector2(-2.4, -13.0), Palette.shadow)
	on.piece(foot + Vector2(-3.3, -5.0), foot + Vector2(3.3, -5.0), foot + Vector2(3.3, -3.8),
		foot + Vector2(-3.3, -3.8), Palette.shadow_deep)
	on.piece(foot + Vector2(-2.4, -13.0), foot + Vector2(2.4, -8.0), foot + Vector2(2.4, -6.9),
		foot + Vector2(-2.4, -11.4), Palette.light_warm)


## Between two dead twigs, and wet.
func _web(on: Daub, foot: Vector2) -> void:
	var hub := foot + Vector2(10.0, -21.0)
	for x: float in [-3.0, 23.0]:
		ChinaSheet.stroke(on, PackedVector2Array([foot + Vector2(x, 1.0), foot + Vector2(x * 0.9 + 1.0,
			-18.0), foot + Vector2(x + 2.0, -37.0)]), 1.5, 0.6, Palette.shadow)
	var tips := PackedVector2Array()
	for i: int in 9:
		tips.append(hub + Vector2.from_angle(TAU * i / 9.0 + 0.2) * Vector2(12.0, 14.0))
		ChinaSheet.stroke(on, PackedVector2Array([hub, tips[i]]), 0.3, 0.3, Palette.mid)
	for turn: int in 4:
		var far := 0.28 + 0.22 * turn
		for i: int in 9:
			var a := hub.lerp(tips[i], far)
			ChinaSheet.stroke(on, PackedVector2Array([a, hub.lerp(tips[(i + 1) % 9], far)]), 0.3, 0.3,
				Palette.mid)
			if ChinaSheet.die(a.x + turn) > 0.6:
				on.dab(a + Vector2(0.0, 0.5), Vector2(0.7, 0.8), Palette.shadow)


func _pool(on: Daub, foot: Vector2) -> void:
	for i: int in 5:
		var at := foot + Vector2(11.0 + 5.0 * i, 0.4)
		on.dab(at, Vector2(3.8, 2.0 + 1.2 * ChinaSheet.die(at.x)),
			Palette.shadow_deep if i % 2 == 0 else Palette.shadow)
	ChinaSheet.stroke(on, PackedVector2Array([foot + Vector2(-1.0, 1.0), foot + Vector2(0.0, -15.0)]),
		2.0, 1.6, Palette.shadow_deep)
	ChinaSheet.stroke(on, PackedVector2Array([foot + Vector2(-15.0, 1.0),
		foot + Vector2(-15.0, -20.0)]), 2.4, 2.0, Palette.shadow)
	ChinaSheet.stroke(on, PackedVector2Array([foot + Vector2(-17.0, -18.5),
		foot + Vector2(-6.0, -15.5)]), 1.7, 1.5, Palette.shadow)


## The pipes that are in sight: the stream runs into the short end until it is heavy.
func tip(on: WetInk, seen: Rect2, seconds: float) -> void:
	for foot: Vector2 in pipes:
		if not seen.grow(40.0).has_point(foot):
			continue
		var t := fposmod(seconds + foot.x, FILLS + TIPS)
		var down := 0.0
		if t > FILLS:
			var u := (t - FILLS) / TIPS
			down = minf(1.0, u * 5.0) * (1.0 - smoothstep(0.62, 1.0, u))
		var way := Vector2.from_angle(lerpf(-0.42, 0.5, down))
		var hinge := foot + Vector2(0.0, -11.0)
		on.line(hinge - way * 8.0, hinge + way * 14.0, 3.0, 2.6, Palette.ink)
		on.line(hinge + way * 3.0, hinge + way * 4.2, 3.7, 3.7, Palette.shadow)
		on.line(foot + Vector2(-6.0, -15.0), hinge - way * 7.0, 0.7, 0.5, Palette.mid)
		if down > 0.5:
			on.line(hinge + way * 14.0, foot + Vector2(17.0, -1.0), 1.0, 1.8, Palette.mid)


## Where the ground stands up in front of him: one edge, and what the ink does behind it.
func face(sheet: BambooSheet) -> void:
	var data := sheet.design.level.data
	var ink_at := sheet.dried("Faces", WorldDesign.TERRAIN_Z)
	for run: Dictionary in sheet.runs:
		var x := int(run["x0"]) - 1
		var top := int(run["y"])
		var foot := top
		while foot < data.rows and not data.is_solid(x, foot):
			foot += 1
		if x < 0 or foot >= data.rows or foot - top < 2:
			continue
		var on: Daub = ink_at.call(x * Tuning.TILE)
		var many := (foot - top) * 2
		for i: int in many:
			var y := top * Tuning.TILE + i * Tuning.TILE * 0.5
			var a := Vector2((x + 1) * Tuning.TILE, y)
			var b := a + Vector2(0.0, Tuning.TILE * 0.5)
			for k: int in 9:
				var deep := k / 9.0
				var far := (5.0 + 2.0 * sin(y * 0.05)) * k
				var next := (5.0 + 2.0 * sin((y + 8.0) * 0.05)) * k
				on.piece(a + Vector2(far, 0.0), a + Vector2(far + 8.0, 0.0), b + Vector2(next + 8.0, 0.0),
					b + Vector2(next, 0.0), Palette.with_alpha(Palette.shadow_deep.lerp(Palette.mid, deep),
					0.75 * pow(1.0 - deep, 1.6)))
			on.piece(a, a + Vector2(2.2 + 1.6 * ChinaSheet.die(y), 0.0),
				b + Vector2(2.2 + 1.6 * ChinaSheet.die(y + 8.0), 0.0), b, Palette.ink)
