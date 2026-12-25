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

var _leaves: Array[InkReeds] = []
var _falling: Node2D
## Leaves on their way down: {at, phase, tone}.
var _loose: Array[Dictionary] = []


func paint() -> void:
	rise = 14.0
	farewell = ["LISTEN.", "THEY ALL BEND, AND NONE BREAKS."]
	cover(BAMBOO)
	_stand_stems()
	_lay_ground()
	_lash_scaffolds()
	_falling = design.painter("Leaves", WorldDesign.TERRAIN_Z + 1, _draw_falling)
	for i: int in 16:
		_loose.append({"at": Vector2(die(i) * 420.0, die(i + 40.0) * 240.0), "phase": i * 1.9})


## The whole crown over there lets go of its leaves.
func startle(at: Vector2) -> void:
	for i: int in 10:
		var leaf := _loose[i]
		leaf["at"] = at + Vector2(die(i * 3.0) * 90.0 - 45.0, -70.0 - 50.0 * die(i + 7.0))


func _process(delta: float) -> void:
	super(delta)
	var seen := design.shown(20.0)
	for leaves: InkReeds in _leaves:
		leaves.blow(lean, seconds)
	for leaf: Dictionary in _loose:
		var at: Vector2 = leaf["at"]
		at += Vector2(sin(seconds * 1.4 + float(leaf["phase"])) * 16.0 + lean * 90.0, 17.0) * delta
		if at.y > seen.end.y:
			at.y = seen.position.y
		at.x = seen.position.x + fposmod(at.x - seen.position.x, seen.size.x)
		leaf["at"] = at
	_falling.queue_redraw()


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
	var leaves := _bunch(foot.x)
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


## The leaves of one length of the level.
func _bunch(x: float) -> InkReeds:
	var which := "Bunch%d" % floori(x / PIECE)
	var found := get_node_or_null(which) as InkReeds
	if found == null:
		found = InkReeds.new()
		found.name = which
		found.z_index = WorldDesign.BACKDROP_Z + 1
		add_child(found)
		_leaves.append(found)
	return found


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
	var grass := _bunch(from.x)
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


func _draw_falling(on: Node2D) -> void:
	for leaf: Dictionary in _loose:
		var at: Vector2 = leaf["at"]
		var turn := sin(seconds * 2.1 + float(leaf["phase"]))
		var along := Vector2(4.4, 1.6 * turn).rotated(turn * 0.8)
		var across := Vector2(-along.y, along.x) * 0.24
		on.draw_colored_polygon(PackedVector2Array([at - along, at + across, at + along,
			at - across]), Palette.shadow)
