class_name HangingPictures
extends RefCounted
## What somebody painted on the hanging scroll before he stopped: one small thing to a length,
## pale, with nothing round it. From the bottom: a hut and a boat, a branch of plum, a temple on
## its crag, cranes, a stair, a bridge under the fall, a moon, a grove, a hermit's window.
##
## A length is what lies between two floors that go across. Whoever climbs it sees one of these
## at a time, and a floor to stand on is black: none of this is.

const FAINT := 0.62

## The floors that go across, from the bottom: rows.
var floors: Array[int] = []
## Where the cranes stand, and the foot of the stair.
var nest := Vector2.INF
var stair := Vector2.INF


func lay(sheet: HangingSheet) -> void:
	var on := sheet.dried("Pictures", WorldDesign.BACKDROP_Z + 1).call(0.0) as WetInk
	# The way up through a floor is no stone, so a floor is what its pieces are together.
	var wide := {}
	for run: Dictionary in sheet.runs:
		var from := maxi(HangingSheet.LEFT, int(run["x0"]))
		var to := mini(HangingSheet.RIGHT - 1, int(run["x1"]))
		wide[run["y"]] = int(wide.get(run["y"], 0)) + maxi(0, to - from + 1)
	for row: int in wide:
		if int(wide[row]) >= 7:
			floors.append(row)
	floors.sort()
	floors.reverse()
	var left := HangingSheet.LEFT * Tuning.TILE
	var right := HangingSheet.RIGHT * Tuning.TILE
	for i: int in floors.size():
		var foot := floors[i] * Tuning.TILE
		match i:
			0:
				_hut(on, Vector2(right - 62.0, foot - 74.0))
			1:
				_plum(on, Vector2(left, foot - 150.0))
			2:
				_temple(on, Vector2(left + 58.0, foot - 96.0))
			3:
				nest = Vector2(right - 58.0, foot - 118.0)
				_crag(on, nest, 24.0, 60.0)
			4:
				stair = Vector2(left + 26.0, foot - 30.0)
				_stair(on, stair)
			5:
				_bridge(on, Vector2(left + 136.0, foot - 122.0))
			6:
				_moon(on, Vector2(left + 66.0, foot - 132.0))
			7:
				_grove(on, Vector2(left + 150.0, foot - 44.0))
			8:
				_window(on, Vector2(left + 44.0, foot - 98.0))


static func tone(strong: float = 1.0) -> Color:
	return Palette.with_alpha(Palette.shadow_warm, FAINT * strong)


## A rock out of the mist, `half` wide at its top.
static func _crag(on: WetInk, top: Vector2, half: float, deep: float) -> void:
	var none := Palette.with_alpha(Palette.shadow_warm, 0.0)
	for i: int in 10:
		var a := lerpf(-half, half, i / 10.0)
		var b := lerpf(-half, half, (i + 1) / 10.0)
		var luck := ChinaSheet.die(top.x + i)
		var end := deep * (0.5 + 0.5 * ChinaSheet.die(top.y + i)) * (1.2 - absf(a) / half)
		on.wash(top + Vector2(a, 1.6 * luck + absf(a) * 0.16), top + Vector2(b, 1.6
			* ChinaSheet.die(top.x + i + 1) + absf(b) * 0.16), top + Vector2(b * 1.1, end),
			top + Vector2(a * 1.1, end), tone(0.55 + 0.6 * luck), none)


## Reeds, a roof, and a boat drawn up at it.
static func _hut(on: WetInk, at: Vector2) -> void:
	on.piece(at + Vector2(-15.0, -15.0), at + Vector2(9.0, -16.0), at + Vector2(16.0, -7.0),
		at + Vector2(-21.0, -6.4), tone())
	on.piece(at + Vector2(-14.0, -7.0), at + Vector2(10.0, -7.0), at + Vector2(10.0, 2.0),
		at + Vector2(-14.0, 2.0), tone(0.5))
	on.piece(at + Vector2(-4.0, -5.0), at + Vector2(1.0, -5.0), at + Vector2(1.0, 2.0),
		at + Vector2(-4.0, 2.0), tone())
	for i: int in 12:
		var x := -34.0 + 6.0 * i + 4.0 * ChinaSheet.die(i)
		on.line(at + Vector2(x, 4.0), at + Vector2(x + 3.0, -6.0 - 9.0 * ChinaSheet.die(x)), 0.7, 0.2,
			tone(0.8))
	on.piece(at + Vector2(-66.0, 5.0), at + Vector2(-38.0, 5.4), at + Vector2(-43.0, 9.0),
		at + Vector2(-61.0, 9.0), tone())
	for i: int in 4:
		on.line(at + Vector2(-70.0 + 13.0 * i, 14.0 + 3.0 * (i % 3)), at + Vector2(-46.0 + 15.0 * i,
			14.0 + 3.0 * (i % 3)), 0.6, 0.2, tone(0.6))


## In from the silk, and in flower.
static func _plum(on: WetInk, root: Vector2) -> void:
	var limb := ChinaSheet.curve(PackedVector2Array([root, root + Vector2(24.0, 8.0),
		root + Vector2(41.0, 1.0), root + Vector2(66.0, 13.0), root + Vector2(84.0, 10.0)]))
	ChinaSheet.stroke(on, limb, 5.0, 0.8, tone())
	for i: int in 6:
		var from := limb[4 + i * 2]
		var way := -1.0 if i % 2 == 0 else 1.0
		var to := from + Vector2(9.0 + 5.0 * ChinaSheet.die(i),
			way * (11.0 + 6.0 * ChinaSheet.die(i + 9.0)))
		on.line(from, to, 1.3, 0.4, tone())
		for k: int in 3:
			var at := from.lerp(to, 0.45 + 0.27 * k) + Vector2(0.0, 1.8 * way)
			for petal: int in 5:
				on.dab(at + Vector2.from_angle(TAU * petal / 5.0 + k) * 1.7, Vector2(1.2, 1.2),
					tone(0.55))


static func _temple(on: WetInk, top: Vector2) -> void:
	_crag(on, top, 27.0, 74.0)
	for i: int in 3:
		var y := top.y + 2.0 - 10.0 * i
		var half := 11.0 - 2.4 * i
		on.piece(Vector2(top.x - half * 0.66, y - 6.0), Vector2(top.x + half * 0.66, y - 6.0),
			Vector2(top.x + half * 0.66, y), Vector2(top.x - half * 0.66, y), tone(0.55))
		on.piece(Vector2(top.x - half * 0.5, y - 9.6), Vector2(top.x + half * 0.5, y - 9.6),
			Vector2(top.x + half + 2.0, y - 5.4), Vector2(top.x - half - 2.0, y - 5.4), tone())
	on.line(top + Vector2(0.0, -27.0), top + Vector2(0.0, -36.0), 1.2, 0.4, tone())


## Steps cut into nothing, going up to where he is going.
static func _stair(on: WetInk, foot: Vector2) -> void:
	for i: int in 44:
		var at := step(foot, i * 0.5) + Vector2(3.0, 0.8)
		on.line(at, step(foot, i * 0.5 + 0.5) + Vector2(3.0, 0.8), 2.2 - 0.03 * i, 2.2 - 0.03 * i,
			tone(0.4))
		on.line(at + Vector2(-2.0 + 0.03 * i, 0.0), at + Vector2(2.0 - 0.03 * i, 0.0), 0.7, 0.7,
			tone(0.9))


static func step(foot: Vector2, i: float) -> Vector2:
	return foot + Vector2(3.6 * i + 15.0 * sin(i * 0.36), -4.4 * i)


static func _bridge(on: WetInk, at: Vector2) -> void:
	var before := at + Vector2(-34.0, 0.0)
	for i: int in 12:
		var t := (i + 1) / 12.0
		var here := at + Vector2(-34.0 + 68.0 * t, -13.0 * sin(t * PI))
		on.line(before, here, 2.0, 2.0, tone())
		on.line(before + Vector2(0.0, -6.0), here + Vector2(0.0, -6.0), 0.7, 0.7, tone(0.8))
		on.line(here, here + Vector2(0.0, -7.0), 0.7, 0.7, tone(0.8))
		before = here
	_crag(on, at + Vector2(-46.0, 0.0), 14.0, 44.0)
	_crag(on, at + Vector2(46.0, 0.0), 14.0, 52.0)


## What is not painted, with a little dark round it; and a cloud across.
static func _moon(on: WetInk, at: Vector2) -> void:
	var none := Palette.with_alpha(Palette.shadow_warm, 0.0)
	for i: int in 28:
		var a := Vector2.from_angle(TAU * i / 28.0)
		var b := Vector2.from_angle(TAU * (i + 1) / 28.0)
		on.wash(at + a * 17.0, at + b * 17.0, at + b * 38.0, at + a * 38.0, tone(0.6), none)
	for i: int in 3:
		on.leaf(at + Vector2(-34.0 + 9.0 * i, 6.0 + 4.0 * i), at + Vector2(26.0 + 11.0 * i,
			5.0 + 4.0 * i), 2.4, tone(0.45))


static func _grove(on: WetInk, foot: Vector2) -> void:
	for i: int in 6:
		var at := foot + Vector2(11.0 * i + 5.0 * ChinaSheet.die(i), 5.0 * ChinaSheet.die(i + 3.0))
		var tall := 26.0 + 20.0 * ChinaSheet.die(i + 5.0)
		on.line(at, at + Vector2(1.0, -tall), 1.5, 0.7, tone(0.9))
		for k: int in 7:
			var y := tall * (0.36 + 0.1 * k)
			var half := (1.0 - 0.11 * k) * 9.0
			on.piece(at + Vector2(0.4, -y - 3.0), at + Vector2(1.0, -y - 3.0),
				at + Vector2(half, -y + 1.6), at + Vector2(-half, -y + 1.6), tone(0.5))


## A cave with a wall before it. Its window has a light in it when he gets there.
static func _window(on: WetInk, at: Vector2) -> void:
	_crag(on, at + Vector2(0.0, -22.0), 30.0, 66.0)
	on.piece(at + Vector2(-12.0, -14.0), at + Vector2(12.0, -14.5), at + Vector2(12.0, 6.0),
		at + Vector2(-12.0, 6.0), tone())
	on.piece(at + Vector2(-16.0, -19.0), at + Vector2(16.0, -19.6), at + Vector2(19.0, -13.0),
		at + Vector2(-19.0, -12.6), tone())
	on.piece(at + Vector2(-5.0, -10.0), at + Vector2(5.0, -10.0), at + Vector2(5.0, -1.0),
		at + Vector2(-5.0, -1.0), Palette.paper)
	for x: float in [-1.7, 1.7]:
		on.line(at + Vector2(x, -10.0), at + Vector2(x, -1.0), 0.6, 0.6, tone())
	on.line(at + Vector2(-5.0, -5.5), at + Vector2(5.0, -5.5), 0.6, 0.6, tone())
