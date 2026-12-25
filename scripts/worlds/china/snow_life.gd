class_name SnowLife
extends RefCounted
## What is out in the snow besides him: a hare, crows, the prints he leaves, a bough that lets
## go of a handful now and then; and what the snow has not quite covered, which is a pair of
## stone lions, a lamp of stone, a fence and some reeds.
##
## The court has none of it: whoever sits there has swept it, and a fight wants a floor one can
## read.

const PRINTS := 46
const STRIDE := 9.0
const FILLS_IN := 26.0

var sheet: SnowSheet
## {at, age}: the way he came.
var _prints: Array[Dictionary] = []
var _left_foot := false
## {at, gone, way}
var _hares: Array[Dictionary] = []
var _crows: Array[Dictionary] = []
var _next := 2.0


func dress(for_sheet: SnowSheet, court: Rect2) -> void:
	sheet = for_sheet
	var ink_at := sheet.dried("InTheSnow", WorldDesign.TERRAIN_Z - 1)
	var ice_at := sheet.dried("Icicles", WorldDesign.TERRAIN_Z + 1)
	var which := 0
	for run: Dictionary in sheet.runs:
		var from := Vector2(run["x0"], run["y"]) * Tuning.TILE
		var to := Vector2(run["x1"] + 1, run["y"]) * Tuning.TILE
		_icicles(ice_at.call(from.x), from, to)
		if to.x - from.x < 60.0:
			continue
		var x := from.x + 20.0 + 50.0 * ChinaSheet.die(from.x + 1.0)
		while x < to.x - 26.0:
			var foot := Vector2(x, from.y)
			if court.size.x <= 0.0 or absf(x - court.get_center().x) > court.size.x * 0.5 + 60.0:
				var on: Daub = ink_at.call(x)
				match which % 6:
					0:
						_lion(on, foot)
					1, 4:
						_reeds(foot)
					2:
						_fence(on, foot, to.x)
					3:
						_hares.append({"at": foot, "gone": 0.0, "way": 1.0})
					5:
						_lamp(on, foot)
				which += 1
			x += 86.0 + 90.0 * ChinaSheet.die(x + 3.0)
	for run: Dictionary in sheet.planks():
		if ChinaSheet.die(float(run["x0"]) + 0.5) > 0.45:
			_crows.append({"at": Vector2(float(run["x1"] + 1) * Tuning.TILE + 3.0,
				float(run["y"]) * Tuning.TILE + 1.0), "gone": 0.0, "way": 1.0})


## --- what stands there -----------------------------------------------------------------

## It has sat at the foot of the stair for so long that there is snow up to its chest.
func _lion(on: Daub, foot: Vector2) -> void:
	var tone := Palette.shadow
	var way := 1.0 if ChinaSheet.die(foot.x) > 0.5 else -1.0
	on.dab(foot + Vector2(way * 0.0, -6.0), Vector2(8.4, 7.4), tone)
	on.dab(foot + Vector2(way * 5.0, -14.0), Vector2(5.6, 5.4), tone)
	for i: int in 6:
		on.dab(foot + Vector2(way * (0.6 + 1.7 * i), -18.6 + 0.4 * absf(i - 3.0)), Vector2(1.6, 1.5),
			Palette.shadow_deep)
	on.dab(foot + Vector2(way * 10.2, -12.6), Vector2(2.4, 1.9), tone)
	on.dab(foot + Vector2(way * 7.2, -15.0), Vector2(0.9, 0.9), Palette.ink)
	# What lies on its head and its back.
	var back := PackedVector2Array()
	for along: Vector2 in [Vector2(-9.0, -9.0), Vector2(-4.0, -13.6), Vector2(1.0, -18.6),
			Vector2(6.0, -20.4), Vector2(10.0, -17.6)]:
		back.append(foot + Vector2(way * along.x, along.y))
	ChinaSheet.stroke(on, ChinaSheet.curve(back), 2.6, 2.4, Palette.paper)
	on.dab(foot + Vector2(way * 1.0, 0.0), Vector2(14.0, 4.0), Palette.paper)


func _lamp(on: Daub, foot: Vector2) -> void:
	var tone := Palette.shadow
	on.piece(foot + Vector2(-2.6, -15.0), foot + Vector2(2.6, -15.0), foot + Vector2(3.2, 1.0),
		foot + Vector2(-3.2, 1.0), tone)
	on.piece(foot + Vector2(-6.0, -23.0), foot + Vector2(6.0, -23.0), foot + Vector2(5.0, -15.0),
		foot + Vector2(-5.0, -15.0), tone)
	on.piece(foot + Vector2(-2.6, -21.6), foot + Vector2(2.6, -21.6), foot + Vector2(2.2, -16.4),
		foot + Vector2(-2.2, -16.4), Palette.shadow_deep)
	on.piece(foot + Vector2(-3.0, -28.0), foot + Vector2(3.0, -28.0), foot + Vector2(9.0, -22.4),
		foot + Vector2(-9.0, -22.4), Palette.shadow_deep)
	on.piece(foot + Vector2(-4.0, -31.0), foot + Vector2(3.6, -31.4), foot + Vector2(9.4, -24.0),
		foot + Vector2(-9.4, -24.0), Palette.paper)
	on.dab(foot + Vector2(0.0, 0.4), Vector2(7.0, 2.6), Palette.paper)


func _fence(on: Daub, foot: Vector2, edge: float) -> void:
	for i: int in 5:
		var at := foot + Vector2(11.0 * i, 0.0)
		if at.x > edge - 8.0:
			break
		var tall := 11.0 + 5.0 * ChinaSheet.die(at.x)
		var lean := 3.0 * (ChinaSheet.die(at.x + 1.0) - 0.5)
		ChinaSheet.stroke(on, PackedVector2Array([at + Vector2(0.0, 1.0), at + Vector2(lean, -tall)]),
			2.2, 1.9, Palette.shadow)
		on.dab(at + Vector2(lean, -tall - 0.4), Vector2(2.1, 1.3), Palette.paper)
		if i > 0 and i != 3:
			ChinaSheet.stroke(on, PackedVector2Array([at + Vector2(-11.0, -6.6), at + Vector2(-5.0, -5.6),
				at + Vector2(0.4, -6.4)]), 1.0, 0.9, Palette.shadow_warm)


func _reeds(foot: Vector2) -> void:
	var on := sheet.bunch(foot.x, WorldDesign.TERRAIN_Z - 1)
	for i: int in 7:
		var luck := ChinaSheet.die(foot.x + i)
		on.blade(foot + Vector2(4.0 * i + 3.0 * luck, 1.0), Vector2((luck - 0.4) * 9.0, -9.0
			- 13.0 * luck), 0.9, 3.0 * luck, 0.4, Palette.shadow if i % 3 != 0 else Palette.mid)


## Along a lip and nowhere else, short, and paler than anything that hurts.
func _icicles(on: Daub, from: Vector2, to: Vector2) -> void:
	for side: float in [1.0, -1.0]:
		var edge := from if side > 0.0 else to
		if sheet.design.level.data.is_solid(floori((edge.x - side * 4.0) / Tuning.TILE),
				floori(edge.y / Tuning.TILE)):
			continue
		for i: int in 4:
			var x := edge.x + side * (1.6 + 3.7 * i)
			var long := 4.0 + 6.0 * ChinaSheet.die(x)
			on.piece(Vector2(x - 0.9, edge.y + 9.0), Vector2(x + 0.9, edge.y + 9.0),
				Vector2(x + 0.15, edge.y + 10.0 + long), Vector2(x - 0.15, edge.y + 10.0 + long),
				Palette.light)


## --- what goes on ----------------------------------------------------------------------

func scare_all(from: Vector2) -> void:
	for beast: Dictionary in _hares + _crows:
		if (beast["at"] as Vector2).distance_to(from) < 250.0:
			_scare(beast, from)


func _scare(beast: Dictionary, from: Vector2) -> void:
	if float(beast["gone"]) <= 0.0:
		beast["gone"] = 0.01
		beast["way"] = 1.0 if from.x < (beast["at"] as Vector2).x else -1.0


func prints() -> int:
	return _prints.size()


func step(delta: float, seen: Rect2) -> void:
	var him := sheet.design.game.player
	for beast: Dictionary in _hares + _crows:
		if float(beast["gone"]) > 0.0:
			beast["gone"] += delta
		elif (beast["at"] as Vector2).distance_to(him.position) < 62.0:
			_scare(beast, him.position)
	for one: Dictionary in _prints:
		one["age"] += delta
	if him.is_grounded() and (_prints.is_empty()
			or (_prints[-1]["at"] as Vector2).distance_to(him.position) > STRIDE):
		var cell := Vector2i((him.position / Tuning.TILE).floor())
		if sheet.design.level.data.is_solid(cell.x, roundi(him.position.y / Tuning.TILE)):
			_left_foot = not _left_foot
			_prints.append({"at": him.position, "age": 0.0, "left": _left_foot})
	while _prints.size() > PRINTS or (not _prints.is_empty() and _prints[0]["age"] > FILLS_IN):
		_prints.pop_front()
	_next -= delta
	if _next <= 0.0:
		_next = 2.4 + 4.0 * ChinaSheet.die(sheet.seconds)
		_let_go(seen.position + Vector2(seen.size.x * ChinaSheet.die(sheet.seconds + 2.0),
			seen.size.y * 0.12), 7)


## A handful, off a bough up there.
func _let_go(at: Vector2, many: int) -> void:
	sheet.motes.throw(at, many, Palette.paper, {"spread": Vector2(7.0, 2.0),
		"speed": Vector2(7.0, 0.0), "fall": 70.0, "drag": 0.8, "life": 1.9, "long": 3.0, "wide": 2.6})


func shed(at: Vector2) -> void:
	for i: int in 3:
		_let_go(at + Vector2(-52.0 + 52.0 * i, -66.0 - 14.0 * ChinaSheet.die(at.x + i)), 8)


func draw(on: WetInk, seen: Rect2) -> void:
	for hare: Dictionary in _hares:
		if seen.grow(60.0).has_point(hare["at"]) and float(hare["gone"]) < 2.2:
			_hare(on, hare)
	for crow: Dictionary in _crows:
		if seen.grow(120.0).has_point(crow["at"]) and float(crow["gone"]) < 4.0:
			_crow(on, crow)


## Two short dents, one a foot, on the white of the ground.
func draw_prints(on: WetInk) -> void:
	for one: Dictionary in _prints:
		var at: Vector2 = one["at"]
		at += Vector2(0.0, 1.9 if one["left"] else 3.7)
		on.dab(at, Vector2(2.3, 0.8), Palette.with_alpha(Palette.mid,
			0.95 * (1.0 - float(one["age"]) / FILLS_IN)))


func _hare(on: WetInk, hare: Dictionary) -> void:
	var at: Vector2 = hare["at"]
	var gone: float = hare["gone"]
	var way: float = hare["way"]
	var tone := Palette.light
	var edge := Palette.shadow_warm
	if gone > 0.0:
		var hop := absf(sin(gone * 9.0))
		at += Vector2(way * 150.0 * gone, -8.0 * hop)
		tone = Palette.with_alpha(tone, 1.0 - smoothstep(1.2, 2.2, gone))
		edge = Palette.with_alpha(edge, 1.0 - smoothstep(1.2, 2.2, gone))
		on.leaf(at + Vector2(-way * 9.0, -2.0), at + Vector2(way * 7.0, -5.0), 7.0, edge)
		on.leaf(at + Vector2(-way * 8.0, -2.4), at + Vector2(way * 6.0, -5.0), 5.4, tone)
		on.leaf(at + Vector2(way * 5.0, -6.0), at + Vector2(-way * 3.0, -10.0), 1.8, edge)
		on.leaf(at + Vector2(-way * 6.0, -1.0), at + Vector2(-way * (10.0 + 4.0 * hop), 2.0), 2.0, edge)
		return
	var ear := 0.8 * sin(sheet.seconds * 0.9 + at.x)
	on.dab(at + Vector2(0.0, -4.0), Vector2(5.8, 4.8), edge)
	on.dab(at + Vector2(0.0, -4.0), Vector2(5.0, 4.0), tone)
	on.dab(at + Vector2(4.4, -8.4), Vector2(3.2, 2.7), edge)
	on.dab(at + Vector2(4.4, -8.4), Vector2(2.5, 2.0), tone)
	on.leaf(at + Vector2(3.6, -10.0), at + Vector2(1.6 + ear, -17.0), 2.0, edge)
	on.leaf(at + Vector2(5.0, -10.0), at + Vector2(4.8 + ear, -17.4), 2.0, edge)
	on.dab(at + Vector2(5.6, -8.8), Vector2(0.6, 0.6), Palette.ink)


func _crow(on: WetInk, crow: Dictionary) -> void:
	var at: Vector2 = crow["at"]
	var gone: float = crow["gone"]
	var way: float = crow["way"]
	if gone > 0.0:
		on.bird(at + Vector2(way * (30.0 * gone + 24.0 * gone * gone), -44.0 * gone), 8.6,
			5.0 * sin(gone * 13.0), 2.4, Palette.ink)
		return
	var side := 1.0 if sin(sheet.seconds * 0.5 + at.x) > -0.3 else -1.0
	on.leaf(at + Vector2(-side * 7.6, -0.6), at + Vector2(side * 3.0, -6.4), 4.8, Palette.ink)
	on.dab(at + Vector2(side * 3.0, -7.2), Vector2(2.0, 1.9), Palette.ink)
	on.leaf(at + Vector2(side * 4.0, -7.4), at + Vector2(side * 7.6, -6.6), 1.4, Palette.ink)
