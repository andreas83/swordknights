class_name RiverShore
extends RefCounted
## The far side of the river and what men have left on this one: huts on stilts, a net as big as
## a house that is let down and pulled up again, poplars, somebody out fishing; and on
## the banks a net hung up to dry, jars, a pair of oars.
##
## Everything over there stands on the water's line, so the mirror has it for nothing.

const PACE := 0.42
const EVERY := 190.0


## Lays the far shore of `sheet` along the water's `line`.
func lay(sheet: RiverSheet, line: float) -> void:
	var over := sheet.afar("Shore", PACE, 0.0)
	var wide := sheet.design.level.data.cols * Tuning.TILE * PACE + 520.0
	var x := 210.0
	var i := 0
	while x < wide:
		var on: WetInk = over.call(x)
		var foot := Vector2(x, line)
		match i % 5:
			0:
				_poplars(on, foot, 5)
			1:
				_hut(on, foot)
				_hut(on, foot + Vector2(31.0, 0.0), 0.7)
			2, 4:
				_net_house(sheet, foot)
			3:
				_poplars(on, foot, 3)
				_hut(on, foot + Vector2(40.0, 0.0), 0.8)
		x += EVERY * (0.7 + 0.75 * ChinaSheet.die(i * 3.1))
		i += 1
	var boat := Fisher.new()
	boat.name = "Fisher"
	boat.sheet = sheet
	boat.surface = line
	boat.z_index = WorldDesign.BACKDROP_Z + 2
	sheet.add_child(boat)


## Thin trees with nothing on them but their own height.
static func _poplars(on: WetInk, foot: Vector2, many: int) -> void:
	for i: int in many:
		var at := foot + Vector2(11.0 * i + 5.0 * ChinaSheet.die(foot.x + i), 0.0)
		var tall := 26.0 + 20.0 * ChinaSheet.die(at.x)
		var tone := Palette.with_alpha(Palette.mid, 0.75)
		on.line(at, at + Vector2(0.4, -tall * 0.4), 0.9, 0.7, tone)
		on.leaf(at + Vector2(0.2, -tall * 0.22), at + Vector2(0.8, -tall), 4.6, tone)


static func _hut(on: WetInk, foot: Vector2, size: float = 1.0) -> void:
	var tone := Palette.shadow_warm
	for x: float in [-8.0, -3.0, 3.0, 8.0]:
		on.line(foot + Vector2(x, 2.0) * size, foot + Vector2(x * 0.95, -8.0) * size, 0.9, 0.9, tone)
	on.piece(foot + Vector2(-9.0, -16.0) * size, foot + Vector2(9.0, -16.0) * size,
		foot + Vector2(9.0, -8.0) * size, foot + Vector2(-9.0, -8.0) * size, Palette.mid)
	on.piece(foot + Vector2(-6.0, -23.0) * size, foot + Vector2(6.0, -23.5) * size,
		foot + Vector2(13.0, -14.5) * size, foot + Vector2(-13.0, -14.0) * size, tone)
	on.piece(foot + Vector2(-2.0, -14.0) * size, foot + Vector2(2.0, -14.0) * size,
		foot + Vector2(2.0, -8.0) * size, foot + Vector2(-2.0, -8.0) * size, tone)


static func _net_house(sheet: RiverSheet, foot: Vector2) -> void:
	var net := LiftNet.new()
	net.sheet = sheet
	net.foot = foot
	net.z_index = WorldDesign.BACKDROP_Z + 1
	sheet.add_child(net)


## --- on this side ------------------------------------------------------------------------

## Hung over a pole between two forked sticks.
static func net(on: Daub, foot: Vector2) -> void:
	var from := foot + Vector2(-17.0, -25.0)
	var to := foot + Vector2(17.0, -24.0)
	for at: Vector2 in [from, to]:
		ChinaSheet.stroke(on, PackedVector2Array([Vector2(at.x - 2.0, foot.y + 1.0), at,
			at + Vector2(1.6, -4.0)]), 1.5, 1.0, Palette.shadow_deep)
	ChinaSheet.stroke(on, PackedVector2Array([from + Vector2(-4.0, 0.0), from.lerp(to, 0.5)
		+ Vector2(0.0, 1.4), to + Vector2(4.0, 0.0)]), 1.2, 1.0, Palette.shadow_deep)
	for i: int in 11:
		var t := i / 10.0
		var top := from.lerp(to, t) + Vector2(0.0, 5.6 * t * (1.0 - t))
		var down := 9.0 + 8.0 * sin(t * PI) + 2.0 * ChinaSheet.die(top.x)
		for way: float in [-1.0, 1.0]:
			ChinaSheet.stroke(on, PackedVector2Array([top, top + Vector2(way * down * 0.34, down)]), 0.45,
				0.4, Palette.mid)


static func jars(on: Daub, foot: Vector2) -> void:
	for i: int in 3:
		var at := foot + Vector2(9.0 * i, 0.4)
		var tall := 9.0 - 2.0 * (i % 2)
		on.dab(at + Vector2(0.0, -tall * 0.46), Vector2(tall * 0.42, tall * 0.46),
			Palette.shadow_deep if i != 1 else Palette.shadow)
		on.piece(at + Vector2(-2.0, -tall - 0.8), at + Vector2(2.0, -tall - 0.8),
			at + Vector2(1.6, -tall + 1.6), at + Vector2(-1.6, -tall + 1.6), Palette.ink)


## Leant together, blades up, with a hat on them.
static func oars(on: Daub, foot: Vector2) -> void:
	for way: float in [-1.0, 1.0]:
		ChinaSheet.stroke(on, PackedVector2Array([foot + Vector2(way * 6.0, 1.0),
			foot + Vector2(way * -1.0, -20.0)]), 1.1, 1.1, Palette.shadow_deep)
		ChinaSheet.stroke(on, PackedVector2Array([foot + Vector2(way * -1.0, -20.0),
			foot + Vector2(way * -4.0, -29.0)]), 2.8, 1.6, Palette.shadow_deep)
	on.piece(foot + Vector2(-0.8, -25.6), foot + Vector2(0.8, -25.6), foot + Vector2(6.0, -19.6),
		foot + Vector2(-6.0, -19.6), Palette.shadow)


## Four bent poles, and a square of net between them that goes down into the water and comes up.
class LiftNet:
	extends WetInk

	const SLOW := 0.16

	var sheet: RiverSheet
	var foot := Vector2.ZERO

	func _process(_delta: float) -> void:
		var seen := sheet.design.shown(0.0)
		position = Vector2(sheet._behind(seen, PACE, 0.0).x, 0.0)
		visible = seen.grow(70.0).has_point(position + foot)
		if not visible:
			return
		wipe()
		var tone := Palette.shadow_warm
		var up := smoothstep(-0.3, 0.5, sin(sheet.seconds * SLOW * TAU + foot.x))
		var hinge := foot + Vector2(0.0, -1.0)
		var head := hinge + Vector2(20.0 + 5.0 * up, -14.0 - 22.0 * up)
		line(hinge + Vector2(-8.0, 2.0), hinge + Vector2(-8.0, -13.0), 1.0, 0.8, tone)
		line(hinge, head, 1.3, 0.8, tone)
		line(hinge + Vector2(-8.0, -13.0), head, 0.4, 0.4, tone)
		for i: int in 4:
			var out := Vector2([-17.0, -7.0, 8.0, 17.0][i], 12.0 + 2.0 * (i % 2))
			var before := head
			for k: int in 3:
				var t := (k + 1) / 3.0
				var here := head + Vector2(out.x * t, out.y * t * t)
				line(before, here, 0.8, 0.6, tone)
				before = here
			for k: int in 3:
				line(before, head + Vector2(out.x * (0.5 - 0.3 * k), 19.0 + 1.5 * k), 0.3, 0.3,
					Palette.with_alpha(tone, 0.7))


## Somebody in a small boat, a line out. He has not looked round yet.
class Fisher:
	extends WetInk

	const DRIFT := 2.2

	var sheet: RiverSheet
	var surface := 0.0

	func _process(_delta: float) -> void:
		wipe()
		var seen := sheet.design.shown(0.0)
		var span := seen.size.x + 340.0
		var x := seen.position.x - 170.0 + fposmod(610.0 + sheet.seconds * DRIFT
			- seen.position.x * 0.55, span)
		var at := Vector2(x, surface + 0.4 + 0.5 * sin(sheet.seconds * 0.9))
		var tone := Palette.shadow
		piece(at + Vector2(-15.0, -4.0), at + Vector2(15.0, -4.4), at + Vector2(10.0, 0.8),
			at + Vector2(-10.0, 0.8), tone)
		leaf(at + Vector2(13.0, -3.0), at + Vector2(20.0, -7.4), 2.0, tone)
		leaf(at + Vector2(-13.0, -3.0), at + Vector2(-19.0, -6.0), 2.0, tone)
		piece(at + Vector2(-5.0, -12.0), at + Vector2(-1.6, -12.4), at + Vector2(0.6, -3.6),
			at + Vector2(-6.4, -3.6), Palette.shadow_deep)
		dab(at + Vector2(-2.8, -13.4), Vector2(1.7, 1.7), Palette.shadow_deep)
		leaf(at + Vector2(-7.0, -14.2), at + Vector2(1.6, -14.2), 2.6, tone)
		var tip := at + Vector2(18.0, -17.0 + 0.6 * sin(sheet.seconds * 1.7))
		line(at + Vector2(-1.0, -8.0), tip, 0.9, 0.5, tone)
		line(tip, Vector2(tip.x + 1.0, surface), 0.3, 0.3, tone)
