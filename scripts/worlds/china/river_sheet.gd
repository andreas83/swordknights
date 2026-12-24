class_name RiverSheet
extends ChinaSheet
## The river: a line across the paper, and nothing under it but what is over it.
##
## Where the first sheet is all cliff, this one has no height at all. Land is one long
## stroke lying on the water, a boat is another, and the lower third is their reflection:
## the screen as it stands, turned over (themes/china/water.gdshader), so that the figures,
## the sun and the blood are in it without being drawn again. The red is the sun, which
## never quite gets out of the mist.

const RIVER := preload("res://themes/china/river.gdshader")
const WATER := preload("res://themes/china/water.gdshader")
## How far under the top of a bank the water stands, in world units.
const DRAFT := 9.0
const WATER_Z := 6
const REED_STEP := 3.4

var _water: Node2D
var _still: ShaderMaterial
var _line := 0.0
var _reeds: Array[InkReeds] = []
## {at, phase, up}: up counts from 0 once something has frightened it.
var _herons: Array[Dictionary] = []
var _birds: Node2D


func paint() -> void:
	rise = 5.0
	farewell = ["THE WATER GOES ON.", "SO DO I."]
	_line = (float(design.level.data.spawn_point.y) + 1.0) * TILE + DRAFT
	cover(RIVER)
	_sheet.set_shader_parameter("line", _line)
	_sheet.set_shader_parameter("seal", accent)
	_still = material_of(WATER)
	_still.set_shader_parameter("line", _line)
	_water = design.painter("Water", WATER_Z, func(on: Node2D) -> void:
		on.draw_rect(Rect2(-600.0, 0.0, 1200.0, 420.0), Color.WHITE))
	_water.material = _still
	_lay_land()
	_moor_boats()
	_birds = design.painter("Herons", WorldDesign.TERRAIN_Z + 1, _draw_herons)


func startle(at: Vector2) -> void:
	for heron: Dictionary in _herons:
		if float(heron["up"]) <= 0.0 and absf((heron["at"] as Vector2).x - at.x) < 200.0:
			heron["up"] = 0.01


func _process(delta: float) -> void:
	super(delta)
	var seen := design.shown(0.0)
	_water.position = Vector2(seen.get_center().x, _line - 1.0)
	_still.set_shader_parameter("seconds", seconds)
	_still.set_shader_parameter("line_v", (_line - seen.position.y) / seen.size.y)
	_still.set_shader_parameter("unit", Vector2.ONE / seen.size)
	for reeds: InkReeds in _reeds:
		reeds.blow(lean, seconds)
	for heron: Dictionary in _herons:
		if float(heron["up"]) > 0.0:
			heron["up"] += delta
	_birds.queue_redraw()


## --- land ---------------------------------------------------------------------------

func _lay_land() -> void:
	var ink_at := dried("Land", WorldDesign.TERRAIN_Z)
	for run: Dictionary in runs:
		var from := Vector2(run["x0"], run["y"]) * TILE
		var to := Vector2(run["x1"] + 1, run["y"]) * TILE
		if _stands(run):
			_bank(ink_at.call(from.x), from, to)
			_grow(from, to)
		else:
			_bridge(ink_at.call(from.x), from, to)


## Whether there is stone under it all the way down: land, and not a bridge.
func _stands(run: Dictionary) -> bool:
	return design.level.data.is_solid(int(run["x0"]), design.level.data.rows - 1)


## One stroke, flat on top because it is walked on, ragged below where the water has it.
func _bank(on: Daub, from: Vector2, to: Vector2) -> void:
	var top := PackedVector2Array()
	var many := maxi(4, roundi((to.x - from.x) / 10.0))
	for i: int in many + 1:
		top.append(Vector2(lerpf(from.x - 1.0, to.x + 1.0, float(i) / many), from.y))
	for i: int in many:
		var deep := func(k: int) -> float:
			var edge := minf(float(k), float(many - k)) / 2.0
			return 3.0 + 11.0 * minf(1.0, edge) + 3.0 * die(top[k].x)
		on.piece(top[i], top[i + 1], top[i + 1] + Vector2(3.0, deep.call(i + 1)),
			top[i] + Vector2(-3.0, deep.call(i)), Palette.shadow_deep)
		on.piece(top[i], top[i + 1], top[i + 1] + Vector2(0.0, 2.6 + die(top[i + 1].x)),
			top[i] + Vector2(0.0, 2.6 + die(top[i].x)), Palette.ink)
	# Where the brush was lifted: dry hairs past the end of the land.
	for i: int in 5:
		var y := from.y + 3.0 + 2.0 * i
		var long := 7.0 + 17.0 * die(from.x + i)
		stroke(on, PackedVector2Array([Vector2(to.x, y), Vector2(to.x + long * 0.5, y + 0.4),
			Vector2(to.x + long, y)]), 1.6, 0.2, Palette.shadow_warm)
		stroke(on, PackedVector2Array([Vector2(from.x, y), Vector2(from.x - long * 0.5, y + 0.3),
			Vector2(from.x - long, y)]), 1.6, 0.2, Palette.shadow_warm)


## Reeds stand at both ends of a bank, thick and tall; between them it is short grass.
func _grow(from: Vector2, to: Vector2) -> void:
	var tall := InkReeds.new()
	tall.z_index = WorldDesign.TERRAIN_Z - 1
	design.add_child(tall)
	_reeds.append(tall)
	var many := floori((to.x - from.x) / REED_STEP)
	for i: int in many:
		var x := from.x + (i + die(i + from.x)) * REED_STEP
		var edge := minf(x - from.x, to.x - x)
		var luck := die(x * 1.7)
		var clump := 1.0 - smoothstep(14.0, 52.0, edge)
		if luck < 0.25 + 0.3 * (1.0 - clump):
			continue
		var up := lerpf(3.0 + 4.0 * luck, 17.0 + 23.0 * luck, clump)
		var tone := Palette.shadow.lerp(Palette.ink, die(x) * 0.8)
		tall.blade(Vector2(x, from.y + 1.0), Vector2(2.0 * (luck - 0.5), -up),
			0.7 + 0.8 * clump, (die(x + 3.0) - 0.4) * up * 0.35, 0.55, tone)
		if clump > 0.5 and luck > 0.72:
			# An ear on it.
			tall.blade(Vector2(x, from.y - up * 0.72), Vector2(0.6, -up * 0.3), 2.4,
				(die(x + 3.0) - 0.4) * 3.0, 0.4, tone)
	if to.x - from.x > 8.0 * TILE:
		_herons.append({"at": Vector2(lerpf(from.x, to.x, 0.72), from.y), "phase": from.x,
			"up": 0.0})


## --- what men have made ------------------------------------------------------------------

## A slab on two piers. What is drawn is what stops a head: a cell high, and no arch in it.
func _bridge(on: Daub, from: Vector2, to: Vector2) -> void:
	for x: float in [from.x + 5.0, to.x - 5.0]:
		stroke(on, PackedVector2Array([Vector2(x, from.y + 12.0), Vector2(x + 0.6, from.y + 30.0),
			Vector2(x - 0.4, _line + 6.0)]), 6.0, 7.0, Palette.shadow_deep)
	on.piece(from, Vector2(to.x, from.y), to + Vector2(-1.5, TILE - 0.6),
		from + Vector2(1.5, TILE - 0.6), Palette.shadow_deep)
	stroke(on, PackedVector2Array([from + Vector2(-5.0, 1.6), Vector2((from.x + to.x) * 0.5,
		from.y + 1.3), Vector2(to.x + 5.0, from.y + 1.6)]), 3.4, 3.0, Palette.ink)
	for i: int in floori((to.x - from.x) / 11.0):
		var x := from.x + 7.0 + 11.0 * i + 3.0 * die(i + from.x)
		stroke(on, PackedVector2Array([Vector2(x, from.y + 4.5), Vector2(x + 0.5, from.y + 13.0)]),
			0.7, 0.3, Palette.mid)


## Every one-way floor is a boat's: on the water its deck, over that its roof, and high up
## what is not a boat's at all but a willow's.
func _moor_boats() -> void:
	var ink_at := dried("Boats", WorldDesign.TERRAIN_Z - 1)
	var spawn := design.level.data.spawn_point.y + 1
	for run: Dictionary in planks():
		var from := Vector2(run["x0"], run["y"]) * TILE
		var to := Vector2(run["x1"] + 1, run["y"]) * TILE
		var on: Daub = ink_at.call(from.x)
		if int(run["y"]) == spawn:
			_hull(on, from, to)
		elif int(run["y"]) == spawn - 1:
			_bales(on, from, to)
		elif int(run["y"]) >= spawn - 3:
			_roof(on, from, to)
		else:
			_willow(on, from, to)


func _hull(on: Daub, from: Vector2, to: Vector2) -> void:
	var middle := (from.x + to.x) * 0.5
	var half := (to.x - from.x) * 0.5
	var before := Vector2.ZERO
	var under := Vector2.ZERO
	for i: int in 17:
		var t := float(i) / 8.0 - 1.0
		# The deck is level as far as it is a floor, and only then goes up to the bow.
		var past := maxf(0.0, absf(t) * 1.28 - 1.0)
		var x := middle + t * half * 1.28
		var here := Vector2(x, from.y - past * past * 95.0)
		var deep := Vector2(x - signf(t) * past * 14.0, from.y + 11.0 - past * 26.0)
		if i > 0:
			on.piece(before, here, deep, under, Palette.shadow_deep)
			on.piece(before, here, here + Vector2(0.0, 2.6), before + Vector2(0.0, 2.6), Palette.ink)
		before = here
		under = deep


## What the boat has loaded, and the step up to its roof.
func _bales(on: Daub, from: Vector2, to: Vector2) -> void:
	var foot := from.y + TILE
	on.piece(from + Vector2(1.0, 1.0), Vector2(to.x - 1.0, from.y + 0.4), Vector2(to.x, foot),
		Vector2(from.x, foot), Palette.shadow_deep)
	stroke(on, PackedVector2Array([from + Vector2(0.0, 1.2), Vector2(to.x, from.y + 1.0)]), 2.4,
		2.2, Palette.ink)
	for x: float in [lerpf(from.x, to.x, 0.3), lerpf(from.x, to.x, 0.72)]:
		stroke(on, PackedVector2Array([Vector2(x, from.y + 3.0), Vector2(x + 0.8, foot - 1.0)]),
			1.0, 0.7, Palette.light_warm)


## Mats over hoops. The floor it makes is where its highest line is.
func _roof(on: Daub, from: Vector2, to: Vector2) -> void:
	var foot := (float(design.level.data.spawn_point.y) + 1.0) * TILE
	for x: float in [from.x + 2.0, to.x - 2.0]:
		stroke(on, PackedVector2Array([Vector2(x, from.y + 4.0), Vector2(x, foot)]), 1.8, 1.6,
			Palette.shadow_deep)
	on.piece(from + Vector2(1.0, 0.0), Vector2(to.x - 1.0, from.y), Vector2(to.x + 5.0, from.y + 9.0),
		Vector2(from.x - 5.0, from.y + 9.0), Palette.shadow_deep)
	stroke(on, PackedVector2Array([from + Vector2(-1.0, 1.2), Vector2(to.x + 1.0, from.y + 1.2)]),
		2.6, 2.4, Palette.ink)
	for i: int in floori((to.x - from.x) / 6.0):
		var x := from.x + 3.0 + 6.0 * i
		stroke(on, PackedVector2Array([Vector2(x, from.y + 3.0), Vector2(x + (x - (from.x + to.x)
			* 0.5) * 0.1, from.y + 8.6)]), 0.6, 0.4, Palette.light_warm)


## A branch out over the water, its trunk on the nearest land, and strands down from it that
## show the wind.
func _willow(on: Daub, from: Vector2, to: Vector2) -> void:
	var data := design.level.data
	var row := data.spawn_point.y + 1
	var foot := from.x
	for off: int in 14:
		for x: int in [roundi(from.x / TILE) - off, roundi(to.x / TILE) + off]:
			if foot == from.x and x >= 0 and x < data.cols and data.is_solid(x, row):
				foot = (float(x) + 0.5) * TILE
	var bank := float(row) * TILE
	var near := from if absf(foot - from.x) < absf(foot - to.x) else to
	var far := to if near == from else from
	var lean_to := signf(near.x - foot)
	stroke(on, curve(PackedVector2Array([Vector2(foot, bank + 2.0), Vector2(foot - 3.0 * lean_to,
		lerpf(bank, near.y, 0.3)), Vector2(foot + 2.0 * lean_to, lerpf(bank, near.y, 0.62)),
		Vector2(lerpf(foot, near.x, 0.45), lerpf(bank, near.y, 0.92)),
		Vector2(near.x, near.y + 2.4)])), 10.0, 4.4, Palette.shadow_deep)
	stroke(on, curve(PackedVector2Array([Vector2(foot + 1.0, lerpf(bank, near.y, 0.6)),
		Vector2(foot - 7.0 * lean_to, lerpf(bank, near.y, 0.95)),
		Vector2(foot - 18.0 * lean_to, near.y - 7.0)])), 4.0, 1.0, Palette.shadow)
	stroke(on, PackedVector2Array([near + Vector2(0.0, 2.2), near.lerp(far, 0.5) + Vector2(0.0, 1.6),
		far + Vector2(0.0, 1.8)]), 4.6, 2.2, Palette.ink)
	var strands := InkReeds.new()
	strands.z_index = WorldDesign.TERRAIN_Z - 1
	design.add_child(strands)
	_reeds.append(strands)
	for i: int in floori(absf(far.x - near.x) / 2.6) + 14:
		var x := minf(near.x, far.x) - 16.0 + 2.6 * i
		var luck := die(x)
		strands.blade(Vector2(x, near.y + 3.0 - 6.0 * luck), Vector2(1.0, 14.0 + 30.0 * luck), 0.8,
			4.0 * (luck - 0.5), 0.6, Palette.shadow.lerp(Palette.ink, die(x + 9.0) * 0.6))


## --- birds ---------------------------------------------------------------------------------

## One on each long bank. It stands on one leg until somebody dies near it.
func _draw_herons(on: Node2D) -> void:
	for heron: Dictionary in _herons:
		var up: float = heron["up"]
		var at: Vector2 = heron["at"]
		if up > 9.0:
			continue
		var tone := Palette.shadow_deep
		if up <= 0.0:
			var nod := sin(seconds * 0.8 + float(heron["phase"])) * 0.8
			on.draw_line(at, at + Vector2(0.4, -11.0), tone, 0.6)
			on.draw_colored_polygon(PackedVector2Array([at + Vector2(-8.0, -11.0),
				at + Vector2(-1.0, -16.0), at + Vector2(4.0, -15.0), at + Vector2(1.0, -10.5)]), tone)
			on.draw_polyline(PackedVector2Array([at + Vector2(3.0, -14.5), at + Vector2(6.0, -19.0),
				at + Vector2(3.6, -23.0), at + Vector2(5.4 + nod * 0.4, -26.0 + nod),
				at + Vector2(12.0 + nod * 0.4, -24.6 + nod)]), tone, 1.0)
			continue
		var there := at + Vector2(14.0 * up + 11.0 * up * up, -16.0 - 40.0 * up)
		var beat := sin(up * 8.0) * 8.0
		on.draw_polyline(PackedVector2Array([there + Vector2(-13.0, -beat), there + Vector2(-5.0,
			-beat * 0.4), there, there + Vector2(5.0, -beat * 0.4), there + Vector2(13.0, -beat)]),
			tone, 1.4)
		on.draw_line(there + Vector2(-9.0, 2.0), there + Vector2(9.0, -1.0), tone, 1.2)
