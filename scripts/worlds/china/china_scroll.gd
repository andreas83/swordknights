class_name ChinaScroll
extends ChinaSheet
## The scroll: paper, mountains, cliffs, pines, grass and birds.
##
## Two thirds of it is nothing, and that is the picture (docs/art-direction.md, "China,
## 2014"). Near is dark, far is pale, no line is ruled. What there is to find in it is small
## and has room round it: a temple on a needle of its own, a bridge over there with somebody on
## it, stones somebody has piled up before a crossing, crows that leave. The wind is seen
## in all of it a second before it is felt (Gust).

const SCROLL := preload("res://themes/china/scroll.gdshader")
const CLIFF := preload("res://themes/china/cliff.gdshader")
const REACH := 4096.0
const FLARE := 14.0
const BLADE_STEP := 4.6
## The far needles go past at this pace, and stand this far apart.
const FAR_PACE := 0.34
const FAR_EVERY := 300.0
## How near he comes before a crow has had enough.
const SHY := 62.0

## {at, phase, scared}
var _flock: Array[Dictionary] = []
## Crows on dead trees: {at, side, up}; up counts from 0 once it has left.
var _crows: Array[Dictionary] = []
## Cords on the posts of bridges and on cairns: {at, long}.
var _cords: Array[Dictionary] = []
## Bridges in the distance, in the far layer's own measure: {from, to}.
var _spans: Array[Dictionary] = []
var _falls: Array[Vector2] = []


func paint() -> void:
	cover(SCROLL)
	var cliffs := design.painter("Cliffs", WorldDesign.TERRAIN_Z, _draw_cliffs)
	cliffs.material = material_of(CLIFF)
	_paint_far()
	_grow()
	_tie_cords()
	_sign_it()
	lively(WorldDesign.TERRAIN_Z - 1)
	var from := Vector2(design.level.data.spawn_point) * TILE
	for i: int in 9:
		_flock.append({"at": from + Vector2(70.0 + 17.0 * i + 9.0 * (i % 3),
			-58.0 - 9.0 * float((i * 5) % 4)), "phase": float(i) * 1.7, "scared": 0.0})


## Something fell, over there.
func startle(at: Vector2) -> void:
	super(at)
	for bird: Dictionary in _flock:
		if (bird["at"] as Vector2).distance_to(at) < 420.0:
			bird["scared"] = 1.0
	for crow: Dictionary in _crows:
		if (crow["at"] as Vector2).distance_to(at) < 260.0:
			_leave(crow)
	motes.throw(at + Vector2(0.0, -46.0), 16, Palette.shadow, {"spread": Vector2(44.0, 14.0),
		"speed": Vector2(26.0, 10.0), "fall": 34.0, "drag": 1.4, "life": 2.6, "long": 5.0,
		"wide": 0.7})


## Grit off the ground he comes down on, and what of it goes over the edge.
func land(at: Vector2, hard: float) -> void:
	super(at, hard)
	if hard > 0.55:
		motes.throw(at, roundi(9.0 * hard), Palette.shadow_warm, {"spread": Vector2(7.0, 0.5),
			"speed": Vector2(48.0, 46.0), "fall": 260.0, "life": 0.7, "long": 1.9, "wide": 1.3})


func _process(delta: float) -> void:
	super(delta)
	var seen := design.shown(0.0)
	for bird: Dictionary in _flock:
		var scared: float = bird["scared"]
		bird["at"] += Vector2(5.0 + 95.0 * scared + 30.0 * lean, sin(seconds * 0.7 + bird["phase"])
			* 1.5 - 34.0 * scared) * delta
		bird["scared"] = maxf(0.0, scared - delta * 0.3)
		# There are always birds, a little ahead of him.
		if (bird["at"] as Vector2).x > seen.end.x + 60.0 and scared <= 0.0:
			bird["at"] = Vector2(seen.position.x - 20.0 - 13.0 * bird["phase"],
				seen.position.y + 20.0 + 4.0 * bird["phase"])
	var him := design.game.player.position
	for crow: Dictionary in _crows:
		if float(crow["up"]) > 0.0:
			crow["up"] += delta
		elif (crow["at"] as Vector2).distance_to(him) < SHY:
			_leave(crow)


static func _leave(crow: Dictionary) -> void:
	if float(crow["up"]) <= 0.0:
		crow["up"] = 0.01


## --- what stands still -----------------------------------------------------------

func _draw_cliffs(on: Node2D) -> void:
	for run: Dictionary in runs:
		var x0 := float(run["x0"]) * TILE - FLARE
		var x1 := float(run["x1"] + 1) * TILE + FLARE
		var y := float(run["y"]) * TILE
		var wide := (x1 - x0) / REACH
		var deep := 140.0
		on.draw_polygon(PackedVector2Array([Vector2(x0, y - 2.0), Vector2(x1, y - 2.0),
			Vector2(x1, y + deep), Vector2(x0, y + deep)]),
			PackedColorArray([Color(0.0, wide, 0.0), Color(wide, 0.0, 0.0),
				Color(wide, 0.0, 0.0), Color(0.0, wide, 0.0)]),
			PackedVector2Array([Vector2(x0, -2.0), Vector2(x1, -2.0), Vector2(x1, deep),
				Vector2(x0, deep)]))


## Dark near, pale behind: a tree or two on every long enough piece of ground, a cairn before a
## drop, a bush in a cliff's face, and a branch wherever the level has a one-way floor.
func _grow() -> void:
	var pale := dried("Pale", WorldDesign.BACKDROP_Z + 2)
	var dark := dried("Dark", WorldDesign.TERRAIN_Z - 1)
	for run: Dictionary in runs:
		var from := float(run["x0"]) * TILE
		var to := float(run["x1"] + 1) * TILE
		var foot := float(run["y"]) * TILE + 1.0
		var luck := die(from + 3.0)
		_grass(from, to, foot)
		if to - from >= 9.0 * TILE:
			var side := 1.0 if luck > 0.5 else -1.0
			var x := lerpf(from, to, 0.18 + 0.3 * die(from + 8.0))
			InkTrees.pine(pale.call(x), Vector2(x, foot), 62.0 + 26.0 * luck, side, 0.38,
				int(die(from + 1.0) * 2.99) as InkTrees.Habit)
			_front(dark, from, to, foot, luck)
		elif luck > 0.45:
			InkTrees.bush(dark.call(from), Vector2(from - 1.0, foot + 15.0 + 10.0 * luck), -1.0,
				11.0 + 5.0 * luck, 0.75)
		if to - from >= 4.0 * TILE:
			InkTrees.bush(dark.call(to), Vector2(to + 1.5, foot + 21.0 + 22.0 * die(to)), 1.0,
				13.0 + 8.0 * die(to + 2.0), 0.72)
	for run: Dictionary in planks():
		_branch(dark.call(run["x0"] * TILE), run["x0"], run["x1"], run["y"])


## The one dark thing on a piece of ground, near its end: a pine, a dead tree with a crow on it,
## or stones piled up by whoever came this way.
func _front(dark: Callable, from: float, to: float, foot: float, luck: float) -> void:
	var x := to - 24.0
	var which := int(die(to * 0.7) * 3.99)
	if which == 0:
		var side := -1.0
		var perch := InkTrees.snag(dark.call(x), Vector2(x, foot), 44.0 + 12.0 * luck, side, 0.82)
		_crows.append({"at": perch, "side": side, "up": 0.0})
		if luck > 0.5:
			_crows.append({"at": Vector2(x + 1.0, foot - 46.0 - 12.0 * luck), "side": 1.0, "up": 0.0})
	elif which == 1:
		_cairn(dark.call(x), Vector2(x, foot))
	else:
		InkTrees.pine(dark.call(x), Vector2(x, foot), 38.0 + 12.0 * luck, -1.0, 0.82,
			InkTrees.Habit.STAGE if which == 2 else InkTrees.Habit.FLUNG)
	if to - from > 15.0 * TILE and which != 1:
		_cairn(dark.call(from), Vector2(from + 18.0, foot))


## Five stones, one on the other, each smaller.
func _cairn(on: Daub, foot: Vector2) -> void:
	var y := foot.y
	for i: int in 5:
		var half := 6.4 - 1.15 * i
		var tall := 2.5 - 0.22 * i
		on.dab(Vector2(foot.x + 1.4 * (die(foot.x + i) - 0.5), y - tall), Vector2(half, tall),
			Palette.shadow_deep if i % 2 == 0 else Palette.shadow)
		y -= tall * 1.75
	_cords.append({"at": Vector2(foot.x, y), "long": 11.0})


func _grass(from: float, to: float, foot: float) -> void:
	for i: int in range(ceili(from / BLADE_STEP), floori(to / BLADE_STEP)):
		var luck := die(i)
		if luck < 0.25:
			continue
		var x := i * BLADE_STEP + luck * 3.0
		# In tufts, and nearly none between them.
		var tuft := smoothstep(0.35, 0.8, 0.5 + 0.5 * sin(x * 0.043) * sin(x * 0.017 + 1.0) + 0.2)
		var tall := (3.0 + 5.0 * luck) * (0.75 + 0.65 * tuft)
		bunch(x, WorldDesign.TERRAIN_Z + 1).blade(Vector2(x, foot), Vector2(tall * 0.3, -tall),
			0.95, tall * 0.12, 0.85, Palette.with_alpha(Palette.shadow_deep, 0.45 + 0.4 * luck))


func _branch(on: Daub, x0: int, x1: int, y: int) -> void:
	var from := Vector2(x0 * TILE, y * TILE + 1.6)
	var to := Vector2((x1 + 1) * TILE, y * TILE + 1.6)
	var points := PackedVector2Array()
	for i: int in 13:
		var t := float(i) / 12.0
		points.append(from.lerp(to, t) + Vector2(0.0, sin(t * 9.0 + x0) * 0.6))
	stroke(on, points, 3.4, 2.0, Palette.ink)
	for i: int in 3:
		# Under it and not over: what he stands on is one clean line.
		var at := from.lerp(to, 0.18 + 0.32 * i) + Vector2(0.0, 3.0)
		for k: int in 9:
			var way := Vector2.from_angle(PI * (0.12 + 0.76 * k / 8.0)) * (5.0 + 4.0 * die(at.x + k))
			on.piece(at + Vector2(-0.4, 0.0), at + Vector2(0.4, 0.0), at + way + Vector2(0.2, 0.0),
				at + way - Vector2(0.2, 0.0), Palette.ink)


## A cord on both posts of every bridge: which way it flies is which way it blows.
func _tie_cords() -> void:
	var data := design.level.data
	for mark: Dictionary in data.entities:
		if String(mark["kind"]) != "crumbling":
			continue
		var cells := Mechanism.mark_cells(mark)
		for end: Vector2i in [cells[0], cells[-1] + Vector2i.RIGHT]:
			var beside := end + (Vector2i.LEFT if end == cells[0] else Vector2i.ZERO)
			if data.is_solid(beside.x, beside.y):
				_cords.append({"at": Vector2(end) * TILE + Vector2(0.0, -16.0), "long": 17.0})


## The painter's seal, once at the beginning and once at the end: the only red on this sheet
## that is not blood.
func _sign_it() -> void:
	var on: Daub = dried("Seal", WorldDesign.BACKDROP_Z + 2).call(0.0)
	var at := Vector2(design.level.data.spawn_point) * TILE + Vector2(150.0, -66.0)
	seal(on, at, 9.0, accent)


## --- what is far away --------------------------------------------------------------

func _paint_far() -> void:
	var over := afar("Far", FAR_PACE)
	var data := design.level.data
	var home := (float(data.spawn_point.y) + 1.0) * TILE
	var wide := data.cols * TILE * FAR_PACE + 500.0
	var i := 0
	var x := 250.0
	while x < wide:
		var luck := die(i * 7.3 + 2.0)
		var top := Vector2(x, home - 74.0 - 40.0 * luck)
		var on: WetInk = over.call(x)
		_needle(on, top, 12.0 + 6.0 * die(i + 0.5), 105.0)
		match i % 4:
			0:
				_temple(on, top)
			1:
				# A bridge to the next one, and its needle.
				var next := top + Vector2(92.0, 9.0)
				_needle(on, next, 12.0, 96.0)
				_spans.append({"from": top + Vector2(9.0, 0.6), "to": next + Vector2(-8.0, 0.6)})
				InkTrees.pine(on, next, 14.0, 1.0, 0.32, InkTrees.Habit.FLUNG)
			2:
				_falls.append(top + Vector2(7.0, 5.0))
				InkTrees.pine(on, top + Vector2(-3.0, 0.0), 17.0, -1.0, 0.34, InkTrees.Habit.TWIN)
			3:
				InkTrees.pine(on, top, 22.0, 1.0, 0.3, InkTrees.Habit.FLUNG)
				InkTrees.bush(on, top + Vector2(-12.0, 26.0), -1.0, 10.0, 0.26)
		x += FAR_EVERY * (0.75 + 0.6 * die(i + 31.0))
		i += 1


## A needle of rock: dark along its crest, and gone in the mist before it stands on anything.
func _needle(on: WetInk, top: Vector2, half: float, deep: float) -> void:
	var many := 14
	for i: int in many:
		var a := _side(top, half, float(i) / many)
		var b := _side(top, half, float(i + 1) / many)
		var luck := die(top.x + i * 1.7)
		var tone := Palette.shadow_warm.lerp(Palette.light_warm, 0.25 + 0.6 * luck)
		var end := top.y + deep
		on.wash(a, b, Vector2(b.x + (b.x - top.x) * 0.45, end), Vector2(a.x + (a.x - top.x) * 0.45, end),
			Palette.with_alpha(tone, 0.62), Palette.with_alpha(tone, 0.0))
		on.piece(a + Vector2(0.0, -0.5), b + Vector2(0.0, -0.5), b + Vector2(0.0, 0.9 + luck),
			a + Vector2(0.0, 0.9 + luck), Palette.with_alpha(Palette.shadow, 0.55))
		if luck > 0.55 and absi(i * 2 - many) < 9:
			on.wash(a, a + Vector2(1.6, 0.0), a + Vector2(1.4, 34.0 * luck), a + Vector2(0.8, 34.0 * luck),
				Palette.with_alpha(Palette.shadow, 0.6), Palette.with_alpha(Palette.shadow, 0.0))


## A point on its crest, `t` of the way across: flat enough on top to build on, and then down.
func _side(top: Vector2, half: float, t: float) -> Vector2:
	var out := t * 2.0 - 1.0
	return top + Vector2(out * half, 46.0 * pow(absf(out), 4.5) + 1.4 * die(top.x + t * 9.0) - 0.7)


## Three roofs, and a path up to them that one has to look for.
func _temple(on: WetInk, top: Vector2) -> void:
	var tone := Palette.shadow_warm
	for i: int in 3:
		var y := top.y + 1.0 - 9.5 * i
		var half := 6.6 - 1.7 * i
		on.piece(Vector2(top.x - half * 0.62, y - 7.0), Vector2(top.x + half * 0.62, y - 7.0),
			Vector2(top.x + half * 0.62, y), Vector2(top.x - half * 0.62, y),
			Palette.mid)
		on.piece(Vector2(top.x - half * 0.3, y - 10.4), Vector2(top.x + half * 0.3, y - 10.4),
			Vector2(top.x + half * 1.25, y - 6.2), Vector2(top.x - half * 1.25, y - 6.2), tone)
		for way: float in [-1.0, 1.0]:
			on.piece(Vector2(top.x + way * half * 1.1, y - 7.2), Vector2(top.x + way * half * 1.5,
				y - 8.6), Vector2(top.x + way * half * 1.5, y - 7.9), Vector2(top.x + way * half * 1.1,
				y - 6.0), tone)
	on.piece(top + Vector2(-0.5, -33.0), top + Vector2(0.5, -33.0), top + Vector2(0.9, -28.0),
		top + Vector2(-0.9, -28.0), tone)


## --- what moves -----------------------------------------------------------------------

func live(on: WetInk, seen: Rect2) -> void:
	_live_far(on)
	for bird: Dictionary in _flock:
		on.bird(bird["at"], 4.2, 1.6 + 1.7 * sin(seconds * (3.0 + 9.0 * float(bird["scared"]))
			+ bird["phase"]), 0.9, Palette.shadow_deep)
	_hawk(on, seen)
	for crow: Dictionary in _crows:
		if seen.grow(80.0).has_point(crow["at"]):
			_crow(on, crow)
	for cord: Dictionary in _cords:
		if seen.grow(20.0).has_point(cord["at"]):
			_cord(on, cord["at"], cord["long"])


## Who is on the bridge over there, and the water that never lands.
func _live_far(on: WetInk) -> void:
	var off := _behind(design.shown(0.0), FAR_PACE)
	var tone := Palette.shadow_warm
	for span: Dictionary in _spans:
		var from: Vector2 = span["from"] + off
		var to: Vector2 = span["to"] + off
		var before := from
		for i: int in range(1, 9):
			var t := i / 8.0
			var here := from.lerp(to, t) + Vector2(0.0, 26.0 * t * (1.0 - t))
			on.line(before, here, 0.9, 0.9, tone)
			on.line(before + Vector2(0.0, -4.0), here + Vector2(0.0, -4.0), 0.4, 0.4, tone)
			before = here
		# He carries two baskets, there and back.
		var way := fposmod(seconds * 0.035 + from.x, 2.0)
		var t := 1.0 - absf(way - 1.0)
		var feet := from.lerp(to, t) + Vector2(0.0, 26.0 * t * (1.0 - t))
		var step := sin(seconds * 6.0) * 0.8
		on.line(feet + Vector2(-step, 0.0), feet + Vector2(0.0, -3.0), 0.7, 0.9, Palette.shadow)
		on.line(feet + Vector2(step, 0.0), feet + Vector2(0.0, -3.0), 0.7, 0.9, Palette.shadow)
		on.line(feet + Vector2(0.0, -2.6), feet + Vector2(0.3, -6.2), 1.9, 1.3, Palette.shadow)
		on.leaf(feet + Vector2(-2.6, -6.4), feet + Vector2(2.6, -6.4), 1.8, Palette.shadow)
		on.line(feet + Vector2(-5.0, -5.0), feet + Vector2(5.0, -5.0), 0.5, 0.5, Palette.shadow)
		for side: float in [-5.0, 5.0]:
			on.dab(feet + Vector2(side, -1.9 + 0.4 * step), Vector2(1.3, 1.1), Palette.shadow)
	for fall: Vector2 in _falls:
		var at := fall + off
		on.line(at, at + Vector2(1.0, 62.0), 2.2, 3.4, Palette.with_alpha(Palette.paper, 0.85))
		for i: int in 7:
			var down := fposmod(seconds * 24.0 + i * 9.0, 60.0)
			on.line(at + Vector2(0.4 * sin(i * 2.0), down), at + Vector2(0.3 * sin(i * 2.0), down + 5.0),
				0.6, 0.3, Palette.with_alpha(tone, 0.6 * (1.0 - down / 60.0)))


## One, very high, that goes round and round and has all day.
func _hawk(on: WetInk, seen: Rect2) -> void:
	var a := seconds * 0.22
	var at := Vector2(seen.get_center().x + seen.size.x * 0.24 * cos(a) - 30.0,
		seen.position.y + 26.0 + 9.0 * sin(a * 2.0))
	on.bird(at, 7.5, 1.4 + 0.5 * sin(seconds * 0.9), 1.3, Palette.shadow)


func _crow(on: WetInk, crow: Dictionary) -> void:
	var up: float = crow["up"]
	var at: Vector2 = crow["at"]
	var side: float = crow["side"]
	if up > 7.0:
		return
	if up > 0.0:
		on.bird(at + Vector2(side * (30.0 * up + 9.0 * up * up), -22.0 * up - 6.0 * up * up), 6.0,
			4.4 * sin(up * 17.0), 1.9, Palette.ink)
		return
	# It looks about, and now and then it looks at him.
	var turn := 1.0 if sin(seconds * 0.7 + at.x) > -0.4 else -1.0
	on.leaf(at + Vector2(-5.0 * side, -0.6), at + Vector2(3.0 * side, -4.4), 3.4, Palette.ink)
	on.dab(at + Vector2(2.6 * side, -5.0), Vector2(1.5, 1.4), Palette.ink)
	on.line(at + Vector2(2.6 * side + turn, -5.0), at + Vector2(2.6 * side + 3.4 * turn, -4.6), 0.9,
		0.3, Palette.ink)


func _cord(on: WetInk, at: Vector2, long: float) -> void:
	var before := at
	var hard := clampf(absf(lean) * 1.15, 0.0, 1.0)
	for i: int in 6:
		var t := (i + 1) / 6.0
		var wave := sin(seconds * lerpf(1.6, 15.0, hard) - t * 5.0 + at.x) * lerpf(0.5, 1.6, hard) * t
		var here := at + Vector2(signf(lean) * hard * long * t + wave * (1.0 - hard),
			lerpf(long * t, long * 0.18 * t + wave, hard))
		on.line(before, here, 1.5 - 0.7 * t, 1.4 - 0.7 * t, Palette.shadow_deep)
		before = here
