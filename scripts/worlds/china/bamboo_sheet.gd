class_name BambooSheet
extends ChinaSheet
## The bamboo: verticals from edge to edge, and nobody can see far.
##
## The first sheet is empty because the world is large, this one is full and still quiet,
## because there is only one stroke in it. The ground is not a slab but the place where the
## mist gets dark; the scaffolds are cane lashed to the stems that stand; and the stems that
## do not stand but give (BendingStem) are the darkest and carry a red ribbon.

const BAMBOO := preload("res://themes/china/bamboo.gdshader")
const EVERY := 58.0
const LEAVES := 7
## The ground's wash: so many strips, each so deep.
const WASHES := 11
const WASH := 5.0

## Deer, a long way back: where, and how fast they go once they go.
const DEER_PACE := 0.55
const DEER_EVERY := 560.0

var _floor := BambooFloor.new()
## On the ends of the scaffolds' posts: {at, gone}; gone counts from 0 once it has flown.
var _sparrows: Array[Dictionary] = []
## Counts from 0 once something has frightened the deer.
var _fled := 0.0
var _herd: WetInk
## Leaves on their way down: {at, phase, tone}.
var _loose: Array[Dictionary] = []


func paint() -> void:
	rise = 14.0
	farewell = ["LISTEN.", "THEY ALL BEND, AND NONE BREAKS."]
	cover(BAMBOO)
	_stand_stems()
	_lay_ground()
	_lash_scaffolds()
	_floor.lay(self)
	_floor.face(self)
	lively(WorldDesign.TERRAIN_Z + 1)
	_herd = WetInk.new()
	_herd.z_index = WorldDesign.BACKDROP_Z + 1
	add_child(_herd)
	for i: int in 16:
		_loose.append({"at": Vector2(die(i) * 420.0, die(i + 40.0) * 240.0), "phase": i * 1.9})


## The whole crown over there lets go of its leaves.
func startle(at: Vector2) -> void:
	super(at)
	motes.throw(at + Vector2(0.0, -14.0), 16, Palette.shadow_deep, {"spread": Vector2(26.0, 6.0),
		"speed": Vector2(80.0, 90.0), "fall": 60.0, "drag": 1.4, "life": 2.2, "long": 6.5,
		"wide": 1.9})
	for bird: Dictionary in _sparrows:
		if (bird["at"] as Vector2).distance_to(at) < 260.0 and float(bird["gone"]) <= 0.0:
			bird["gone"] = 0.01
	if _fled <= 0.0:
		_fled = 0.01
	for i: int in 10:
		var leaf := _loose[i]
		leaf["at"] = at + Vector2(die(i * 3.0) * 90.0 - 45.0, -70.0 - 50.0 * die(i + 7.0))


## What lies on the ground jumps when he does come down.
func land(at: Vector2, hard: float) -> void:
	super(at, hard)
	motes.throw(at, 2 + roundi(6.0 * hard), Palette.shadow, {"spread": Vector2(9.0, 0.5),
		"speed": Vector2(34.0, 60.0 * hard + 14.0), "fall": 130.0, "drag": 1.2, "life": 0.9,
		"long": 5.0, "wide": 1.6})


func _process(delta: float) -> void:
	super(delta)
	var seen := design.shown(20.0)
	for leaf: Dictionary in _loose:
		var at: Vector2 = leaf["at"]
		at += Vector2(sin(seconds * 1.4 + float(leaf["phase"])) * 16.0 + lean * 90.0, 17.0) * delta
		if at.y > seen.end.y:
			at.y = seen.position.y
		at.x = seen.position.x + fposmod(at.x - seen.position.x, seen.size.x)
		leaf["at"] = at
	for bird: Dictionary in _sparrows:
		if float(bird["gone"]) > 0.0:
			bird["gone"] += delta
		elif (bird["at"] as Vector2).distance_to(design.game.player.position) < 44.0:
			bird["gone"] = 0.01
	if _fled > 0.0:
		_fled += delta
		if _fled > 14.0:
			_fled = 0.0
	_herd.wipe()
	_deer(_herd, design.shown(0.0))


func live(on: WetInk, seen: Rect2) -> void:
	for leaf: Dictionary in _loose:
		var turn := sin(seconds * 2.1 + float(leaf["phase"]))
		var along := Vector2(4.4, 1.6 * turn).rotated(turn * 0.8)
		on.leaf(leaf["at"] - along, leaf["at"] + along, 2.4, Palette.shadow)
	for bird: Dictionary in _sparrows:
		if seen.grow(160.0).has_point(bird["at"]) and float(bird["gone"]) < 3.0:
			_sparrow(on, bird)
	_floor.tip(on, seen, seconds)


func _sparrow(on: WetInk, bird: Dictionary) -> void:
	var at: Vector2 = bird["at"]
	var gone: float = bird["gone"]
	if gone > 0.0:
		var way := 1.0 if die(at.x) > 0.4 else -1.0
		on.bird(at + Vector2(way * 74.0 * gone, -46.0 * gone - 9.0 * sin(gone * 7.0)), 4.6,
			3.4 * sin(gone * 34.0), 1.7, Palette.shadow_deep)
		return
	var side := 1.0 if sin(seconds * 0.7 + at.x) > 0.0 else -1.0
	var hop := maxf(0.0, sin(seconds * 9.0)) * 1.6 if sin(seconds * 0.9 + at.x) > 0.93 else 0.0
	at.y -= hop
	on.leaf(at + Vector2(-side * 4.6, -0.6), at + Vector2(side * 2.6, -4.0), 3.6, Palette.shadow_deep)
	on.leaf(at + Vector2(side * 0.6, -4.6), at + Vector2(side * 4.4, -4.8), 2.4, Palette.shadow_deep)


## They stand with their feet in the mist and look over; and are gone, and come back later.
func _deer(on: WetInk, seen: Rect2) -> void:
	var off := _behind(seen, DEER_PACE)
	var line := (design.level.data.spawn_point.y + 1.0) * TILE - 6.0 + off.y
	var far := seen.position.x - off.x
	for i: int in range(floori(far / DEER_EVERY), ceili((far + seen.size.x) / DEER_EVERY) + 1):
		var x := (i + 0.25 + 0.5 * die(i + 0.5)) * DEER_EVERY + off.x
		if i < 1:
			continue
		for k: int in 1 + i % 2:
			var run := maxf(0.0, _fled - 0.25 - 0.2 * k)
			var at := Vector2(x + 21.0 * k + run * run * 60.0,
				line - 9.0 * absf(sin(run * 6.5)) * minf(1.0, run * 3.0))
			var ghost := 1.0 - smoothstep(1.3, 2.4, run)
			if _fled > 10.0:
				at = Vector2(x + 21.0 * k, line)
				ghost = smoothstep(10.0, 14.0, _fled)
			if ghost > 0.02 and seen.grow(40.0).has_point(at):
				_one_deer(on, at, 0.62 * ghost, _fled > 0.0 or sin(seconds * 0.35 + x) > -0.2)


func _one_deer(on: WetInk, at: Vector2, strong: float, looks: bool) -> void:
	var tone := Palette.with_alpha(Palette.shadow_warm, strong)
	var none := Palette.with_alpha(Palette.shadow_warm, 0.0)
	for x: float in [-8.0, -5.6, 5.0, 7.0]:
		on.wash(at + Vector2(x, -13.0), at + Vector2(x + 1.7, -13.0), at + Vector2(x + 1.0, 0.0),
			at + Vector2(x + 0.2, 0.0), tone, none)
	on.dab(at + Vector2(-0.5, -15.2), Vector2(10.8, 4.3), tone)
	on.leaf(at + Vector2(-8.6, -18.0), at + Vector2(-12.4, -13.6), 2.4, tone)
	var head := at + (Vector2(15.0, -27.0) if looks else Vector2(18.0, -9.0))
	on.line(at + Vector2(7.6, -15.6), head, 5.0, 2.2, tone)
	on.leaf(head + Vector2(-1.6, -0.4), head + Vector2(5.8, 1.6), 3.2, tone)
	for way: float in [-1.0, 1.0]:
		on.leaf(head, head + Vector2(-2.6 + way * 1.6, -4.4), 1.6, tone)


## --- stems ----------------------------------------------------------------------------

## The nearest depth, which stands still: behind him, dark, rooted wherever there is ground.
func _stand_stems() -> void:
	var ink_at := dried("Stems", WorldDesign.BACKDROP_Z + 1)
	var top := -140.0
	for run: Dictionary in runs:
		if int(run["x1"]) - int(run["x0"]) < 3:
			continue
		var from := float(run["x0"]) * TILE + 10.0
		var to := float(run["x1"] + 1) * TILE - 10.0
		var x := from + 30.0 * die(from)
		while x < to:
			var luck := die(x)
			_stem(ink_at.call(x), Vector2(x, float(run["y"]) * TILE + 2.0), top, 2.2 + 2.6 * luck,
				(luck - 0.45) * 26.0)
			x += EVERY * (0.35 + 1.15 * die(x + 5.0))


func _stem(on: Daub, foot: Vector2, top: float, wide: float, slant: float) -> void:
	var tall := foot.y - top
	var joint := 21.0 + 9.0 * die(foot.x + 1.0)
	var many := floori(tall / joint)
	var tone := Palette.shadow.lerp(Palette.shadow_deep, die(foot.x + 2.0))
	var leaves := bunch(foot.x, WorldDesign.BACKDROP_Z + 1)
	for i: int in many:
		var a := foot + Vector2(slant * pow(float(i) / many, 2.0), -joint * i)
		var b := foot + Vector2(slant * pow(float(i + 1) / many, 2.0), -joint * (i + 1))
		# Out of the mist: pale at the foot.
		var paint := Palette.light_warm.lerp(tone, clampf(float(i) / 3.4 + 0.25, 0.0, 1.0))
		var half := wide * 0.5
		on.piece(a + Vector2(-half, -0.8), a + Vector2(half, -0.8), b + Vector2(half, 0.8),
			b + Vector2(-half, 0.8), paint)
		on.piece(b + Vector2(-half - 0.8, -0.5), b + Vector2(half + 0.8, -0.5),
			b + Vector2(half + 0.8, 0.9), b + Vector2(-half - 0.8, 0.9), paint)
		if i > 3 and die(b.y + foot.x) > 0.52:
			var way := 1.0 if die(b.y) > 0.5 else -1.0
			var twig := b + Vector2(way * 13.0, -9.0)
			stroke(on, PackedVector2Array([b, twig]), 1.0, 0.5, paint)
			for k: int in LEAVES:
				var luck := die(twig.x + k * 3.1)
				leaves.blade(b.lerp(twig, 0.3 + 0.7 * float(k) / LEAVES), Vector2(way * (4.0
					+ 10.0 * luck), 6.0 + 9.0 * die(twig.y + k)), 2.7, 1.5, 0.35, paint)


## --- floors --------------------------------------------------------------------------------

## A dark edge, and under it a wash that runs out: the ground goes down into the mist.
func _lay_ground() -> void:
	var ink_at := dried("Ground", WorldDesign.TERRAIN_Z)
	for run: Dictionary in runs:
		var from := Vector2(run["x0"], run["y"]) * TILE
		var to := Vector2(run["x1"] + 1, run["y"]) * TILE
		var on: Daub = ink_at.call(from.x)
		var many := maxi(4, roundi((to.x - from.x) / 9.0))
		for i: int in many:
			var a := lerpf(from.x, to.x, float(i) / many)
			var b := lerpf(from.x, to.x, float(i + 1) / many)
			for layer: int in WASHES:
				var deep := float(layer) / WASHES
				var tone := Palette.with_alpha(Palette.shadow_deep.lerp(Palette.mid, deep),
					pow(1.0 - deep, 1.7))
				var y := from.y + 2.6 + WASH * layer
				on.piece(Vector2(a, y + _runs_out(a, from.x, to.x, layer)),
					Vector2(b, y + _runs_out(b, from.x, to.x, layer)),
					Vector2(b, y + WASH + _runs_out(b, from.x, to.x, layer + 1)),
					Vector2(a, y + WASH + _runs_out(a, from.x, to.x, layer + 1)), tone)
			on.piece(Vector2(a, from.y), Vector2(b, from.y), Vector2(b, from.y + 3.2 + die(b)),
				Vector2(a, from.y + 3.2 + die(a)), Palette.ink)
		_sprout(from, to)


## How far the wash has sunk at `x`, further the lower it is, and drawn up at both ends.
func _runs_out(x: float, from: float, to: float, layer: int) -> float:
	var lip := 1.0 - smoothstep(0.0, 30.0, minf(x - from, to - x))
	return layer * (sin(x * 0.031) * 1.3 + sin(x * 0.012 + 2.0) * 1.6 + die(x) * 0.5 - lip * 3.6)


func _sprout(from: Vector2, to: Vector2) -> void:
	var grass := bunch(from.x, WorldDesign.BACKDROP_Z + 1)
	for i: int in floori((to.x - from.x) / 4.6):
		var x := from.x + (i + die(i + from.x)) * 4.6
		var luck := die(x * 1.3)
		if luck > 0.42:
			grass.blade(Vector2(x, from.y + 1.0), Vector2((luck - 0.7) * 7.0, -2.0 - 8.0 * luck * luck),
				0.9, 0.8, 0.4, Palette.shadow_deep)


## Two canes side by side, lashed to posts that go down to whatever is under them.
func _lash_scaffolds() -> void:
	var ink_at := dried("Scaffolds", WorldDesign.TERRAIN_Z - 1)
	var data := design.level.data
	for run: Dictionary in planks():
		var from := Vector2(run["x0"], run["y"]) * TILE
		var to := Vector2(run["x1"] + 1, run["y"]) * TILE
		var on: Daub = ink_at.call(from.x)
		for post: float in [from.x + 4.0, to.x - 4.0]:
			var row := int(run["y"])
			while row < data.rows and not data.is_solid(floori(post / TILE), row):
				row += 1
			var low := float(row) * TILE + 2.0
			stroke(on, PackedVector2Array([Vector2(post + 0.6, from.y - 7.0), Vector2(post, from.y),
				Vector2(post - 0.8, (from.y + low) * 0.5), Vector2(post, low)]), 2.0, 2.6,
				Palette.shadow_deep)
			for k: int in 3:
				stroke(on, PackedVector2Array([Vector2(post - 2.4, from.y + 0.4 + 1.7 * k),
					Vector2(post + 2.4, from.y + 1.2 + 1.7 * k)]), 0.8, 0.8, Palette.light_warm)
		for k: int in 2:
			stroke(on, PackedVector2Array([Vector2(from.x - 5.0 + 3.0 * k, from.y + 1.4 + 2.6 * k),
				Vector2((from.x + to.x) * 0.5, from.y + 1.6 + 2.6 * k),
				Vector2(to.x + 6.0 - 4.0 * k, from.y + 1.3 + 2.6 * k)]), 2.5, 2.2,
				Palette.ink if k == 0 else Palette.shadow_deep)
		if die(from.x) > 0.35:
			_sparrows.append({"at": Vector2(to.x - 3.4, from.y - 7.0), "gone": 0.0})
