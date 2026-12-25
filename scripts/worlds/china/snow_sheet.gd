class_name SnowSheet
extends ChinaSheet
## The temple in the snow. Every other sheet leaves the paper bare for what is not there; here
## it is bare for what is: the sky is painted, and the snow is where the brush was not.
##
## Trees without a leaf, a stair of white, a gate, and behind it a court with a hall and one
## red lantern, under which somebody sits (Master). The court is the length of a run in
## front of a hall, `;! sheet snow`; its hall is hung over wherever he is.

const SNOW := preload("res://themes/china/snow.gdshader")
## How deep the snow lies on whatever is walked on.
const DEPTH := 7.0
const TREES := 118.0

var _drift := 0.0
var _lantern := Vector2.INF
## Over the snow, for what is pressed into it.
var _pressed: WetInk
var _out_there := SnowLife.new()


func paint() -> void:
	rise = 20.0
	farewell = ["HE SAT THERE FOR A LONG TIME.", "SO DID I, ONCE.", "THE WAY GOES ON."]
	cover(SNOW)
	_build_hall()
	_grow_trees()
	_lay_snow()
	_hold_loads()
	_out_there.dress(self, _hall())
	_far_stair()
	lively(WorldDesign.BACKDROP_Z + 2)
	_pressed = WetInk.new()
	_pressed.z_index = WorldDesign.TERRAIN_Z + 1
	add_child(_pressed)


## The boughs over there cannot hold what lies on them.
func startle(at: Vector2) -> void:
	super(at)
	_out_there.shed(at)
	_out_there.scare_all(at)


## A puff, and no sound to it.
func land(at: Vector2, hard: float) -> void:
	super(at, hard)
	motes.throw(at, 6 + roundi(10.0 * hard), Palette.paper, {"spread": Vector2(8.0, 0.5),
		"speed": Vector2(52.0, 26.0 + 34.0 * hard), "fall": 90.0, "drag": 2.0, "life": 0.9,
		"long": 3.2, "wide": 2.8})


func _process(delta: float) -> void:
	super(delta)
	_drift += delta * (9.0 + lean * 260.0)
	_sheet.set_shader_parameter("drift", _drift)
	_out_there.step(delta, design.shown(0.0))
	_pressed.wipe()
	_out_there.draw_prints(_pressed)


func live(on: WetInk, seen: Rect2) -> void:
	_out_there.draw(on, seen)
	_draw_lantern(on)


## Snow lies on something. Where no bough of the level is under a load, a tree has grown out
## there with one limb for it: behind him, and nothing to stand on.
func _hold_loads() -> void:
	var near := dried("Limbs", WorldDesign.BACKDROP_Z + 1)
	var data := design.level.data
	for mark: Dictionary in data.entities:
		if String(mark["kind"]) != "snow":
			continue
		var cells := Mechanism.mark_cells(mark)
		if data.kind_at(cells[0].x, cells[0].y + 1) != Tiles.Kind.EMPTY:
			continue
		var under := SnowLoad.heap_under(data, cells)
		var foot := (Vector2(under[0]) + Vector2(0.5, 1.2)) * TILE
		var lies := Vector2(cells[0].x, cells[0].y + 1) * TILE
		var on: Daub = near.call(foot.x)
		stroke(on, curve(PackedVector2Array([foot, foot + Vector2(-5.0, (lies.y - foot.y) * 0.4),
			lies + Vector2(-9.0, 13.0), lies + Vector2(-2.0, 3.0), lies + Vector2(22.0, 2.2),
			lies + Vector2(cells.size() * TILE + 5.0, -1.0)])), 6.0, 2.0, Palette.shadow_deep)
		_branch(on, lies + Vector2(-8.0, 12.0), Vector2(-0.5, -0.8), 17.0, 2.6, 2, foot.x)


## Up the mountain behind, to where he is going: a stair, a gate, and roofs under snow, all of it
## so far off that there is one tone for it.
func _far_stair() -> void:
	var over := afar("Stair", 0.16)
	var foot := (Vector2(design.level.data.spawn_point) + Vector2(18.0, 0.4)) * TILE
	var on := over.call(foot.x) as WetInk
	var tone := Palette.with_alpha(Palette.shadow_warm, 0.5)
	for i: int in 46:
		var t := i / 46.0
		var at := foot + Vector2(150.0 * t + 24.0 * sin(t * 9.0), -96.0 * t)
		var wide := lerpf(15.0, 5.0, t)
		on.line(at, at + Vector2(wide, 0.0), 0.9, 0.9, tone)
		if i % 9 == 4:
			on.line(at + Vector2(-2.0, 0.6), at + Vector2(-2.0, -7.0 + 3.0 * t), 0.9, 0.9, tone)
			on.dab(at + Vector2(-2.0, -7.6 + 3.0 * t), Vector2(1.7, 1.9), Palette.paper)
	var top := foot + Vector2(162.0, -98.0)
	for i: int in 3:
		var at := top + Vector2(-12.0 + 17.0 * i, -7.0 * (i % 2))
		on.piece(at + Vector2(-6.0, -8.0), at + Vector2(6.0, -8.0), at + Vector2(6.0, 0.0),
			at + Vector2(-6.0, 0.0), tone)
		on.piece(at + Vector2(-5.0, -14.0), at + Vector2(5.0, -14.0), at + Vector2(11.0, -7.0),
			at + Vector2(-11.0, -7.0), tone)
		on.piece(at + Vector2(-5.0, -15.4), at + Vector2(5.0, -15.4), at + Vector2(9.0, -10.0),
			at + Vector2(-9.0, -10.0), Palette.paper)


## --- ground -------------------------------------------------------------------------------

func _lay_snow() -> void:
	var stone := dried("Stone", WorldDesign.TERRAIN_Z)
	for run: Dictionary in runs:
		var from := Vector2(run["x0"], run["y"]) * TILE
		var to := Vector2(run["x1"] + 1, run["y"]) * TILE
		_ground(stone, from, to)
	for run: Dictionary in planks():
		_bough(stone.call(run["x0"] * TILE), Vector2(run["x0"], run["y"]) * TILE,
			Vector2(run["x1"] + 1, run["y"]) * TILE)


## White, with a dark edge under it where the stone comes out, and that lost further down.
func _ground(ink_at: Callable, from: Vector2, to: Vector2) -> void:
	var many := maxi(3, roundi((to.x - from.x) / 8.0))
	for i: int in many:
		var a := lerpf(from.x, to.x, float(i) / many)
		var b := lerpf(from.x, to.x, float(i + 1) / many)
		var on: Daub = ink_at.call(a)
		var deep := _hangs(a, from.x, to.x)
		var beside := _hangs(b, from.x, to.x)
		for layer: int in 7:
			var y := 26.0 * layer
			var tone := Palette.shadow_deep.lerp(Palette.shadow_warm, layer / 6.0)
			on.piece(Vector2(a, from.y + y + deep * 0.6), Vector2(b, from.y + y + beside * 0.6),
				Vector2(b, from.y + y + 34.0), Vector2(a, from.y + y + 34.0), tone)
		if die(a * 1.7) > 0.45:
			var x := lerpf(a, b, die(a))
			stroke(on, PackedVector2Array([Vector2(x, from.y + deep + 5.0), Vector2(x + 1.0,
				from.y + deep + 14.0), Vector2(x - 0.6, from.y + deep + 24.0 + 20.0 * die(x))]), 2.2,
				0.4, Palette.ink)
		on.piece(Vector2(a, from.y - 0.4), Vector2(b, from.y - 0.4), Vector2(b, from.y + beside),
			Vector2(a, from.y + deep), Palette.paper)
		on.piece(Vector2(a, from.y + deep - 2.0), Vector2(b, from.y + beside - 2.0),
			Vector2(b, from.y + beside), Vector2(a, from.y + deep), Palette.water)
		stroke(on, PackedVector2Array([Vector2(a, from.y - 0.4), Vector2(b, from.y - 0.4)]), 0.9, 0.9,
			Palette.shadow)


## How far the snow hangs down at `x`: over an edge it hangs further.
func _hangs(x: float, from: float, to: float) -> float:
	var lip := 1.0 - smoothstep(0.0, 22.0, minf(x - from, to - x))
	return DEPTH + 2.0 * sin(x * 0.11) + 1.8 * sin(x * 0.27 + 1.0) + 5.0 * lip


## A bough or a beam, whatever is under one's feet between the ground and the sky.
func _bough(on: Daub, from: Vector2, to: Vector2) -> void:
	var middle := (from + to) * 0.5
	stroke(on, curve(PackedVector2Array([from + Vector2(-6.0, 7.5), from + Vector2(6.0, 4.6),
		middle + Vector2(0.0, 4.0), to + Vector2(-6.0, 4.6), to + Vector2(7.0, 2.6)])), 6.0, 3.4,
		Palette.ink)
	var many := roundi((to.x - from.x) / 6.0)
	for i: int in many:
		var a := lerpf(from.x, to.x, float(i) / many)
		var b := lerpf(from.x, to.x, float(i + 1) / many)
		on.piece(Vector2(a, from.y), Vector2(b, from.y), Vector2(b, from.y + 3.0 + 1.4 * die(b)),
			Vector2(a, from.y + 3.0 + 1.4 * die(a)), Palette.paper)


## --- trees --------------------------------------------------------------------------------

func _grow_trees() -> void:
	var near := dried("Trees", WorldDesign.BACKDROP_Z + 1)
	var hall := _hall()
	for run: Dictionary in runs:
		var from := float(run["x0"]) * TILE
		var to := float(run["x1"] + 1) * TILE
		var x := from + 22.0 + 40.0 * die(from)
		while x < to - 18.0:
			if not (hall.size.x > 0.0 and x > hall.position.x - 40.0 and x < hall.end.x + 40.0):
				_branch(near.call(x), Vector2(x, float(run["y"]) * TILE + 3.0),
					Vector2(0.12 * (die(x) - 0.5), -1.0), 40.0 + 26.0 * die(x + 2.0), 6.4, 5, x)
			x += TREES * (0.4 + 0.9 * die(x + 5.0))


## A bare tree: every limb a stroke, and two or three smaller ones at its end; snow on whatever
## lies flat enough to hold it.
func _branch(on: Daub, foot: Vector2, way: Vector2, long: float, wide: float, left: int,
		luck: float) -> void:
	var bend := way.rotated((die(luck) - 0.5) * 0.9)
	var middle := foot + way * long * 0.5
	var end := middle + bend * long * 0.5
	stroke(on, curve(PackedVector2Array([foot, middle, end]), 3), wide, wide * 0.62,
		Palette.shadow_deep if left > 2 else Palette.shadow)
	if absf(bend.x) > 0.55 and left < 5:
		stroke(on, PackedVector2Array([middle + Vector2(0.0, -wide * 0.4), end
			+ Vector2(0.0, -wide * 0.35)]), 1.8, 0.8, Palette.paper)
	if left <= 0:
		return
	for side: int in (3 if left == 4 else 2):
		var turn := (0.42 + 0.4 * die(luck + side * 3.0)) * (1.0 if side % 2 == 0 else -1.0)
		_branch(on, end if side < 2 else middle, bend.rotated(turn).lerp(Vector2.UP, 0.10).normalized(),
			long * (0.62 + 0.16 * die(luck + side)), wide * 0.62, left - 1, luck * 1.37 + side * 11.0)


## --- the hall ------------------------------------------------------------------------------

## Where the Master sits, or nothing: the hall stands behind him.
func _hall() -> Rect2:
	for mark: Dictionary in design.level.data.entities:
		if String(mark["kind"]) == "master":
			var foot := (Vector2(mark["cell"]) + Vector2(0.5, 1.0)) * TILE
			return Rect2(foot + Vector2(-104.0, -132.0), Vector2(208.0, 132.0))
	return Rect2()


## Two roofs one over the other with snow on both, six posts, and dark between them.
func _build_hall() -> void:
	var over := _hall()
	if over.size.x <= 0.0:
		return
	var on: Daub = dried("Hall", WorldDesign.BACKDROP_Z + 1).call(over.get_center().x)
	var foot := over.end.y
	var middle := over.get_center().x
	on.piece(Vector2(middle - 82.0, foot - 66.0), Vector2(middle + 82.0, foot - 66.0),
		Vector2(middle + 82.0, foot), Vector2(middle - 82.0, foot), Palette.mid)
	on.piece(Vector2(middle - 27.0, foot - 62.0), Vector2(middle + 27.0, foot - 62.0),
		Vector2(middle + 27.0, foot), Vector2(middle - 27.0, foot), Palette.shadow_warm)
	for i: int in 6:
		var x := middle - 82.0 + 164.0 * i / 5.0
		stroke(on, PackedVector2Array([Vector2(x, foot - 68.0), Vector2(x + 0.5, foot - 30.0),
			Vector2(x, foot + 1.0)]), 5.4, 5.8, Palette.shadow)
	on.piece(Vector2(middle - 92.0, foot - 8.0), Vector2(middle + 92.0, foot - 8.0),
		Vector2(middle + 98.0, foot + 1.0), Vector2(middle - 98.0, foot + 1.0), Palette.shadow)
	_temple_roof(on, Vector2(middle, foot - 66.0), 104.0, 24.0)
	on.piece(Vector2(middle - 52.0, foot - 104.0), Vector2(middle + 52.0, foot - 104.0),
		Vector2(middle + 52.0, foot - 86.0), Vector2(middle - 52.0, foot - 86.0), Palette.shadow_warm)
	_temple_roof(on, Vector2(middle, foot - 102.0), 72.0, 28.0)
	_lantern = Vector2(middle, foot - 58.0)


## Snow on top, dark under the eaves, and both ends turned up.
func _temple_roof(on: Daub, eave: Vector2, half: float, tall: float) -> void:
	var top := PackedVector2Array()
	var low := PackedVector2Array()
	for i: int in 25:
		var t := i / 12.0 - 1.0
		var slope := pow(1.0 - absf(t), 1.5) * tall + 9.0 * pow(absf(t), 7.0)
		top.append(eave + Vector2(t * half, -slope - 3.0))
		low.append(eave + Vector2(t * half * 0.98, 5.0 - 9.0 * pow(absf(t), 7.0)))
	for i: int in 24:
		on.piece(top[i], top[i + 1], low[i + 1], low[i], Palette.shadow_deep)
	var up := Vector2(0.0, -1.0)
	for i: int in 24:
		on.piece(top[i] + up, top[i + 1] + up, top[i + 1].lerp(low[i + 1], 0.66),
			top[i].lerp(low[i], 0.66), Palette.paper)


## The one red thing there is, until somebody bleeds.
func _draw_lantern(on: WetInk) -> void:
	if not _lantern.is_finite():
		return
	var swing := sin(seconds * 1.1) * 0.8 + lean * 7.0
	var middle := _lantern + Vector2(swing, 13.0)
	on.line(_lantern, middle, 0.9, 0.9, Palette.ink)
	on.dab(middle, Vector2(8.0, 9.1), accent)
	for x: float in [-4.2, -1.4, 1.4, 4.2]:
		on.line(middle + Vector2(x, -7.3), middle + Vector2(x * 1.1, 7.3), 0.8, 0.8,
			Palette.with_alpha(Palette.ink, 0.26))
	for y: float in [-9.3, 9.1]:
		on.line(middle + Vector2(-3.6, y), middle + Vector2(3.6, y), 2.2, 2.2, Palette.ink)
	on.line(middle + Vector2(0.0, 10.4), middle + Vector2(-swing * 0.4, 18.4), 1.5, 1.5, accent)
