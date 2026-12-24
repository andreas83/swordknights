class_name SwordArt
extends RefCounted
## What each sword looks like, in his hand, on the floor and large in the armoury.
##
## One drawing for all three, because a sword bought for its looks has to be the one that
## is then in the hand. A sword is a blade, whose two edges are a function of how far along
## it one is (_edges()), and a hilt, which is a few parts in the hilt's own units. A world
## brings the tones and the line (SwordBrush) and never the shape.
##
## Nothing here is measured by the simulation: how far a sword reaches is Swords'.

## The steps an outline is drawn in, in the hand and large: enough for a wave six pixels
## long, and for one of sixty.
const STEPS := 34
const STEPS_LARGE := 96
## From this girth on there is room for the light on a guard and the lip of a fuller.
const LARGE := 3.0
const WAVES := 3.5
## Swordbreaker: where the slots begin and end along the blade, and how many.
const SLOTS_FROM := 0.16
const SLOTS_TO := 0.8
const SLOTS := 5
const PLATES := 4

var _on: CanvasItem
var _id: StringName
var _hilt: Vector2
var _dir: Vector2
## Towards the cutting edge; its opposite is the back.
var _side: Vector2
var _length: float
var _brush: SwordBrush
var _steps := STEPS
var _large := false


## `id` with its guard at `hilt` and its point `length` along `dir`, the cutting edge
## towards `edge`. `sweep`, from 0 to 1, is where a glint is on its way to the point.
static func draw(on: CanvasItem, id: StringName, hilt: Vector2, dir: Vector2, edge: Vector2,
		length: float, brush: SwordBrush, sweep := -1.0) -> void:
	var art := SwordArt.new()
	art._on = on
	art._id = id
	art._hilt = hilt
	art._dir = dir
	art._side = edge
	art._length = length
	art._brush = brush
	art._large = brush.girth >= LARGE
	art._steps = STEPS_LARGE if art._large else STEPS
	art._draw_grip()
	if id == Swords.CHAIN:
		art._draw_plates()
	else:
		art._draw_blade()
	art._draw_guard()
	if sweep >= 0.0 and sweep <= 1.0:
		art._draw_glint(sweep)


## From the guard back to the end of the pommel, in units.
static func hilt_length(id: StringName) -> float:
	return {Swords.RAPIER: 4.5, Swords.FALCHION: 4.1, Swords.CHAIN: 7.2, Swords.BREAKER: 4.0,
		Swords.KATANA: 5.1, Swords.FLAMBERGE: 6.5}.get(id, 4.7)


## Where the back and the edge are at `t` along the blade, across it, in units.
static func edges(id: StringName, t: float) -> Vector2:
	match id:
		Swords.RAPIER:
			return Vector2(-1.0, 1.0) * lerpf(0.72, 0.42, t) * _point(t, 0.88)
		Swords.FALCHION:
			# Narrow at the hand, broad before the point, the back cut away in a hollow.
			var belly := lerpf(0.85, 2.7, smoothstep(0.1, 0.78, t))
			var back := -0.95
			if t > 0.7:
				var off := (t - 0.7) / 0.3
				belly = lerpf(belly, -0.1, pow(maxf(0.0, (t - 0.8) / 0.2), 2.2))
				back = -0.95 + 0.85 * sin(off * PI * 0.5)
			return Vector2(back, maxf(belly, back))
		Swords.BREAKER:
			return Vector2(-1.35, 1.2) * _point(t, 0.86)
		Swords.KATANA:
			var bend := -2.1 * pow(t, 1.8)
			var half := lerpf(0.86, 0.66, t)
			var edge := half * (1.0 - 2.0 * pow(maxf(0.0, (t - 0.9) / 0.1), 1.7))
			return Vector2(bend - half, bend + edge)
		Swords.FLAMBERGE:
			if t < 0.17:
				return Vector2(-0.85, 0.85)
			var swing := sin((t - 0.17) * TAU * WAVES / 0.83) * 0.62 * _point(t, 0.86)
			var width := lerpf(1.2, 0.85, t) * _point(t, 0.9)
			return Vector2(swing - width, swing + width)
		Swords.CHAIN:
			var along := fposmod(t * PLATES, 1.0)
			return Vector2(-1.0, 1.0) * lerpf(1.45, 0.65, along) * _point(t, 0.86)
	return Vector2(-1.0, 1.0) * lerpf(1.2, 0.78, t) * _point(t, 0.84)


## 1 until `from`, then narrowing to nothing at the point.
static func _point(t: float, from: float) -> float:
	return clampf((1.0 - t) / (1.0 - from), 0.0, 1.0)


## Everything the blade is inside of, once round, in this drawing's units.
static func outline(id: StringName, steps := STEPS) -> PackedVector2Array:
	var edge := PackedVector2Array()
	var back := PackedVector2Array()
	for i: int in steps:
		var t := float(i) / steps
		var here := edges(id, t)
		edge.append(Vector2(t, here.y))
		if id != Swords.BREAKER:
			back.append(Vector2(t, here.x))
	if id == Swords.BREAKER:
		back = _slotted()
	edge.append(Vector2(1.0, edges(id, 1.0).x))
	back.reverse()
	edge.append_array(back)
	return edge


## The swordbreaker's back: slots a blade is caught in.
static func _slotted() -> PackedVector2Array:
	var out := PackedVector2Array([Vector2(0.0, -1.35)])
	var pitch := (SLOTS_TO - SLOTS_FROM) / SLOTS
	for i: int in SLOTS:
		var from := SLOTS_FROM + pitch * i
		for corner: Vector2 in [Vector2(0.0, -1.35), Vector2(0.0, -0.1),
				Vector2(pitch * 0.46, -0.1), Vector2(pitch * 0.62, -1.35)] as Array[Vector2]:
			out.append(Vector2(from + corner.x, corner.y))
	out.append(Vector2(0.86, -1.35))
	return out


## --- places --------------------------------------------------------------------

## `along` the blade from 0 to 1, `across` it in units, to the edge's side.
func _at(along: float, across: float) -> Vector2:
	return _hilt + _dir * along * _length + _side * across * _brush.girth


## The same with `along` in units: for a hilt, which does not grow with the blade.
func _by(along: float, across: float) -> Vector2:
	return _hilt + (_dir * along + _side * across) * _brush.girth


func _shape(points: PackedVector2Array, tone: Color) -> void:
	if _brush.casing > 0.0:
		var round_it := points.duplicate()
		round_it.append_array([points[0], points[1]])
		_on.draw_polyline(round_it, _brush.ink, _brush.casing * 2.0)
	_on.draw_colored_polygon(points, tone)


## A bar bent through `points`, given in the hilt's units.
func _bar(points: Array[Vector2], width: float, tone: Color) -> void:
	var line := PackedVector2Array()
	for i: int in points.size():
		line.append(_by(points[i].x, points[i].y))
		if not _large or i == points.size() - 1:
			continue
		# Round through the same points, which in the hand are as good as a curve.
		var before := points[maxi(0, i - 1)]
		var after := points[mini(points.size() - 1, i + 2)]
		for part: int in range(1, 6):
			var bent := points[i].cubic_interpolate(points[i + 1], before, after, part / 6.0)
			line.append(_by(bent.x, bent.y))
	var wide := width * _brush.girth
	if _brush.casing > 0.0:
		_on.draw_polyline(line, _brush.ink, wide + _brush.casing * 2.0)
	_on.draw_polyline(line, tone, wide)
	if _large:
		_on.draw_polyline(_moved(line, wide * 0.27), _brush.metal_shade, wide * 0.42)
		_on.draw_polyline(_moved(line, wide * -0.22), _brush.glow(), wide * 0.2)


func _knob(at: Vector2, radius: float, tone: Color) -> void:
	var middle := _by(at.x, at.y)
	if _brush.casing > 0.0:
		_on.draw_circle(middle, radius * _brush.girth + _brush.casing, _brush.ink)
	_on.draw_circle(middle, radius * _brush.girth, tone)
	if _large:
		_on.draw_arc(middle, radius * _brush.girth * 0.74, 0.1, PI * 0.8, 14, _brush.metal_shade,
			radius * _brush.girth * 0.4)
		_on.draw_circle(middle - Vector2.ONE * radius * _brush.girth * 0.34,
			radius * _brush.girth * 0.24, _brush.glow())


## `line` a little lower, or higher: where the light of the room leaves a round bar.
static func _moved(line: PackedVector2Array, by: float) -> PackedVector2Array:
	return Transform2D(0.0, Vector2(by * 0.5, by)) * line


func _hilt_shape(corners: Array[Vector2], tone: Color) -> void:
	var points := PackedVector2Array()
	for corner: Vector2 in corners:
		points.append(_by(corner.x, corner.y))
	_shape(points, tone)
	if not _large:
		return
	# Lit from above: the lower part of it is in its own shade, its upper rim is not.
	var box := Rect2(points[0], Vector2.ZERO)
	for point: Vector2 in points:
		box = box.expand(point)
	var dark := tone.lerp(_brush.ink, 0.4)
	for side: Array in [[0.58, 0.42, dark], [0.0, 0.16, tone.lerp(_brush.glow(), 0.6)]]:
		var band := Rect2(box.position + Vector2(-1.0, box.size.y * float(side[0])),
			Vector2(box.size.x + 2.0, box.size.y * float(side[1]) + 0.01))
		for part: PackedVector2Array in Geometry2D.intersect_polygons(points, PackedVector2Array([
				band.position, Vector2(band.end.x, band.position.y), band.end,
				Vector2(band.position.x, band.end.y)])):
			_on.draw_colored_polygon(part, side[2])


## A cut or a light along the blade, `across` it as a share of the way from the middle to
## the edge (or, below nought, to the back).
func _groove(from: float, to: float, across: float, width: float, tone: Color) -> void:
	var line := PackedVector2Array()
	for i: int in _steps / 2 + 1:
		var t := lerpf(from, to, float(i) / (_steps / 2))
		line.append(_at(t, _across(t, across)))
	_on.draw_polyline(line, tone, width * _brush.girth)
	if _large and tone == _brush.cut:
		_on.draw_polyline(_moved(line, width * _brush.girth * 0.5), _brush.shine, 0.5)


func _across(t: float, share: float) -> float:
	var here := edges(_id, t)
	var middle := (here.x + here.y) * 0.5
	return middle + (here.y - here.x) * 0.5 * share


## A ring of a chain, `radius` in units.
func _link(at: Vector2, radius: float) -> void:
	var reach := radius * _brush.girth
	var wide := 0.5 * _brush.girth
	if _brush.casing > 0.0:
		_on.draw_arc(at, reach, 0.0, TAU, 20, _brush.ink, wide + _brush.casing * 2.0)
	_on.draw_arc(at, reach, 0.0, TAU, 20, _brush.metal, wide)
	if _large:
		_on.draw_arc(at, reach, 0.2, PI * 0.8, 12, _brush.metal_shade, wide * 0.55)
		_on.draw_arc(at, reach, PI * 1.1, PI * 1.7, 12, _brush.glow(), wide * 0.35)


## --- the blade -----------------------------------------------------------------

func _draw_blade() -> void:
	var points := PackedVector2Array()
	for corner: Vector2 in outline(_id, _steps):
		points.append(_at(corner.x, corner.y))
	_shape(points, _brush.steel)
	match _id:
		Swords.RAPIER:
			_bevel(0.0)
			_groove(0.02, 0.3, 0.0, 0.3, _brush.cut)
		Swords.FALCHION:
			_bevel(0.42)
			_groove(0.05, 0.66, -0.55, 0.42, _brush.cut)
			_groove(0.12, 0.86, 0.94, 0.26, _brush.shine)
		Swords.BREAKER:
			_bevel(0.36)
			_groove(0.03, 0.82, 0.9, 0.24, _brush.shine)
		Swords.KATANA:
			_temper()
			_groove(0.06, 0.9, -0.62, 0.24, _brush.cut)
		Swords.FLAMBERGE:
			_bevel(0.0)
			_groove(0.02, 0.98, 0.94 if _side.y < 0.0 else -0.94, 0.2, _brush.shine)
			_groove(0.17, 0.52, 0.0, 0.36, _brush.cut)
		_:
			_bevel(0.0)
			_groove(0.02, 0.98, 0.94 if _side.y < 0.0 else -0.94, 0.2, _brush.shine)
			_groove(0.03, 0.64, 0.0, 0.5, _brush.cut)


## The face turned from the light: from the ridge at `ridge` to whichever side is below.
func _bevel(ridge: float) -> void:
	if _brush.steel == _brush.steel_shade:
		return
	var down := 1.0 if _side.y > 0.0 or ridge > 0.0 else -1.0
	var near := PackedVector2Array()
	var far := PackedVector2Array()
	for i: int in _steps:
		var t := float(i) / _steps
		near.append(_at(t, _across(t, ridge)))
		far.append(_at(t, _across(t, down)))
	near.append(_at(1.0, _across(1.0, 0.0)))
	_strip(near, far, _brush.steel_shade)


func _strip(near: PackedVector2Array, far: PackedVector2Array, tone: Color) -> void:
	for i: int in far.size() - 1:
		# Two triangles, each its own: a quad this thin is not always one to a triangulator.
		_on.draw_primitive(PackedVector2Array([near[i], far[i], far[i + 1]]),
			PackedColorArray([tone]), PackedVector2Array())
		_on.draw_primitive(PackedVector2Array([near[i], far[i + 1], near[i + 1]]),
			PackedColorArray([tone]), PackedVector2Array())


## A katana's temper line: the hard edge is brighter, and meets the soft steel in waves.
func _temper() -> void:
	var near := PackedVector2Array()
	var far := PackedVector2Array()
	for i: int in _steps:
		var t := lerpf(0.04, 0.985, float(i) / (_steps - 1))
		near.append(_at(t, _across(t, 0.22 + 0.16 * sin(t * 58.0) * _point(t, 0.9))))
		far.append(_at(t, _across(t, 1.0)))
	if _brush.steel != _brush.steel_shade:
		_strip(near, far, _brush.shine)
	_on.draw_polyline(near, _brush.cut, 0.16 * _brush.girth)


## Plates on a chain. Each hooks back over the one behind it, and between them it
## shows what holds them.
func _draw_plates() -> void:
	var line := PackedVector2Array([_at(0.0, 0.0), _at(0.9, 0.0)])
	if _brush.casing > 0.0:
		_on.draw_polyline(line, _brush.ink, 0.7 * _brush.girth + _brush.casing * 2.0)
	_on.draw_polyline(line, _brush.metal_shade if _large else _brush.metal, 0.7 * _brush.girth)
	var pitch := 1.0 / PLATES
	for i: int in PLATES:
		if _large and i > 0:
			for link: float in [-0.27, -0.13, 0.0]:
				_link(_at(pitch * (i + link) + 0.015, 0.0), 0.72)
		var from := pitch * i + 0.015
		var last := i == PLATES - 1
		var to := 1.0 if last else from + pitch * 0.68
		var wide := lerpf(1.45, 1.05, float(i) / PLATES)
		var tip := 0.0 if last else 0.22
		var hook := pitch * 0.2
		_shape(PackedVector2Array([_at(from, 0.0), _at(from - hook * 0.4, wide),
			_at(from + hook * 1.4, wide * 0.82), _at(to, tip + 0.01), _at(to, -tip - 0.01),
			_at(from + hook * 1.4, -wide * 0.82), _at(from - hook * 0.4, -wide)]), _brush.steel)
		if _brush.steel != _brush.steel_shade:
			var down := 1.0 if _side.y > 0.0 else -1.0
			_on.draw_colored_polygon(PackedVector2Array([_at(from, 0.0),
				_at(from - hook * 0.4, wide * down), _at(from + hook * 1.4, wide * 0.82 * down),
				_at(to, (tip + 0.01) * down), _at(to, 0.0)]), _brush.steel_shade)
		_on.draw_circle(_at(from + hook * 1.3, 0.0), 0.3 * _brush.girth, _brush.cut)


func _draw_glint(sweep: float) -> void:
	for band: Array in [[0.0, 0.035, 0.85], [0.055, 0.012, 0.6]]:
		var from := sweep - float(band[0])
		var to := from + float(band[1])
		if from < 0.02 or to > 0.985 or (_id == Swords.CHAIN and _is_a_gap(from, to)):
			continue
		var tone := Color(_brush.shine, float(band[2]) * sin(PI * sweep))
		var lean := 0.02
		var top := 0.0 if _id == Swords.BREAKER else -0.96 # not across the slots
		_on.draw_colored_polygon(PackedVector2Array([_at(from, _across(from, top)),
			_at(to, _across(to, top)), _at(to + lean, _across(to + lean, 0.96)),
			_at(from + lean, _across(from + lean, 0.96))]), tone)


static func _is_a_gap(from: float, to: float) -> bool:
	return fposmod(from * PLATES, 1.0) < 0.12 or fposmod((to + 0.02) * PLATES, 1.0) > 0.6


## --- the hilt ------------------------------------------------------------------

func _draw_grip() -> void:
	match _id:
		Swords.RAPIER:
			_wrapped(-2.9, 0.46, 6)
			_knob(Vector2(-3.4, 0.0), 0.8, _brush.metal)
			_knob(Vector2(-4.2, 0.0), 0.28, _brush.metal)
		Swords.FALCHION:
			_wrapped(-2.8, 0.6, 3)
			# A beak, turned towards the edge so that the hand cannot slip off.
			_hilt_shape([Vector2(-2.6, -0.8), Vector2(-2.6, 0.8), Vector2(-3.2, 1.7),
				Vector2(-4.0, 1.5), Vector2(-4.1, 0.0), Vector2(-3.6, -0.9)], _brush.metal)
		Swords.CHAIN:
			_wrapped(-2.8, 0.6, 4)
			for i: int in 3:
				var hang := Vector2(0.0, 0.55 * i * i) * _brush.girth
				var at := _by(-3.7 - 1.35 * i, 0.0) + hang
				_link(at, 0.85)
		Swords.BREAKER:
			_wrapped(-2.8, 0.62, 5)
			_hilt_shape([Vector2(-2.7, -0.6), Vector2(-2.7, 0.6), Vector2(-3.3, 1.15),
				Vector2(-4.0, 0.7), Vector2(-4.0, -0.7), Vector2(-3.3, -1.15)], _brush.metal)
		Swords.KATANA:
			_wrapped(-4.7, 0.68, 7, true)
			_hilt_shape([Vector2(-4.5, -0.76), Vector2(-4.5, 0.76), Vector2(-5.1, 0.6),
				Vector2(-5.1, -0.6)], _brush.metal)
		Swords.FLAMBERGE:
			_wrapped(-5.0, 0.6, 7)
			_hilt_shape([Vector2(-2.6, -0.85), Vector2(-2.6, 0.85), Vector2(-3.0, 0.85),
				Vector2(-3.0, -0.85)], _brush.metal)
			_hilt_shape([Vector2(-4.9, -0.5), Vector2(-4.9, 0.5), Vector2(-5.8, 1.1),
				Vector2(-6.5, 0.6), Vector2(-6.5, -0.6), Vector2(-5.8, -1.1)], _brush.metal)
		_:
			_wrapped(-2.9, 0.58, 4)
			_knob(Vector2(-3.6, 0.0), 1.1, _brush.metal)
			_knob(Vector2(-3.6, 0.0), 0.42, _brush.metal_shade)


## A grip from the guard back to `to`, bound `turns` times round; `crossed` with lozenges,
## as a katana's is.
func _wrapped(to: float, half: float, turns: int, crossed := false) -> void:
	_hilt_shape([Vector2(0.0, -half), Vector2(0.0, half), Vector2(to, half * 0.86),
		Vector2(to, -half * 0.86)], _brush.grip)
	for i: int in turns:
		var at := to * (i + 0.6) / turns
		if crossed:
			var long := absf(to) / turns * 0.34
			_on.draw_colored_polygon(PackedVector2Array([_by(at - long, 0.0),
				_by(at, half * 0.6), _by(at + long, 0.0), _by(at, -half * 0.6)]), _brush.binding)
		else:
			_on.draw_line(_by(at - 0.14, -half * 0.86), _by(at + 0.14, half * 0.86),
				_brush.binding, 0.2 * _brush.girth)


func _draw_guard() -> void:
	match _id:
		Swords.RAPIER:
			# Swept: a bow over the knuckles, rings before the hand, long curved quillons.
			_bar([Vector2(0.2, 2.6), Vector2(-0.9, 3.1), Vector2(-2.3, 2.6), Vector2(-3.2, 0.7)],
				0.42, _brush.metal)
			_bar(_ring(Vector2(0.9, 0.0), Vector2(0.95, 2.1)), 0.42, _brush.metal_shade)
			_bar(_ring(Vector2(0.1, 0.0), Vector2(0.6, 1.6)), 0.42, _brush.metal)
			_bar([Vector2(1.1, -3.9), Vector2(0.3, -3.1), Vector2(0.0, -1.6), Vector2(0.0, 1.6),
				Vector2(0.2, 2.6)], 0.55, _brush.metal)
			_knob(Vector2(1.1, -3.9), 0.5, _brush.metal)
		Swords.FALCHION:
			_bar([Vector2(1.3, -2.6), Vector2(0.4, -2.2), Vector2(0.0, -1.0), Vector2(0.0, 1.0),
				Vector2(-0.4, 2.2), Vector2(-1.3, 2.7)], 0.85, _brush.metal)
		Swords.CHAIN:
			_hilt_shape([Vector2(-0.4, -1.5), Vector2(-0.4, 1.5), Vector2(0.1, 1.9),
				Vector2(0.5, 1.5), Vector2(0.5, -1.5), Vector2(0.1, -1.9)], _brush.metal)
		Swords.BREAKER:
			# Forward, like horns: what the slots have caught is not to slide on to the hand.
			_bar([Vector2(2.0, -2.9), Vector2(0.7, -2.6), Vector2(0.0, -1.2), Vector2(0.0, 1.2),
				Vector2(0.7, 2.6), Vector2(2.0, 2.9)], 0.75, _brush.metal)
			for way: float in [-1.0, 1.0]:
				_knob(Vector2(2.0, 2.9 * way), 0.55, _brush.metal)
		Swords.KATANA:
			_hilt_shape([Vector2(0.2, -0.95), Vector2(0.2, 0.95), Vector2(1.0, 0.85),
				Vector2(1.0, -0.95)], _brush.metal)
			_hilt_shape([Vector2(-0.35, -1.7), Vector2(-0.35, 1.7), Vector2(-0.1, 2.1),
				Vector2(0.2, 2.1), Vector2(0.4, 1.7), Vector2(0.4, -1.7), Vector2(0.2, -2.1),
				Vector2(-0.1, -2.1)], _brush.metal_shade)
		Swords.FLAMBERGE:
			for way: float in [-1.0, 1.0]:
				var lug := 0.17 * _length / _brush.girth
				_hilt_shape([Vector2(lug - 0.5, 0.7 * way), Vector2(lug + 0.9, 2.3 * way),
					Vector2(lug + 0.6, 0.7 * way)], _brush.steel)
				_bar([Vector2(0.0, 0.0), Vector2(0.1, 2.0 * way), Vector2(0.5, 3.0 * way),
					Vector2(1.3, 3.3 * way), Vector2(1.6, 2.6 * way)], 0.7, _brush.metal)
			_bar(_ring(Vector2(0.1, 0.0), Vector2(0.75, 1.3)), 0.42, _brush.metal_shade)
		_:
			_hilt_shape([Vector2(-0.35, -2.6), Vector2(-0.55, -3.3), Vector2(0.65, -3.3),
				Vector2(0.45, -2.6), Vector2(0.45, 2.6), Vector2(0.65, 3.3), Vector2(-0.55, 3.3),
				Vector2(-0.35, 2.6)], _brush.metal)


static func _ring(at: Vector2, radii: Vector2) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for i: int in 17:
		out.append(at + Vector2.from_angle(TAU * i / 16.0) * radii)
	return out
