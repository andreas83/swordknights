class_name GooseArt
extends FoeArt
## Draws the goose, posed from its state machine (scripts/entities/goose.gd).
##
## White, in a game where every other foe is dark: a room with a goose in it has
## one bright thing in it, and it is looking at you. The body hardly changes.
## The neck says everything, because it is the one line at 22 px that can point
## somewhere, and the three tells point three ways: flat along the floor, folded
## back between open wings, and straight up.
##
## The feathers are the only state kept here, and they are cosmetic.

static var white: Color:
	get:
		return Palette.paper
static var shade: Color:
	get:
		return Palette.light_soft
static var bill: Color:
	get:
		return Palette.mid
const FEATHER_LIFE := 1.4

var _goose: Goose
var _time := 0.0
var _f := 1.0
## [position, velocity, age], in world units.
var _feathers: Array[Array] = []


func _ready() -> void:
	_goose = get_parent() as Goose
	if _goose != null:
		_goose.plucked.connect(_pluck)


## A goose is lost whole or not at all.
func parts() -> Array[Severed.Part]:
	return []


func _pluck(count: int) -> void:
	for i: int in count:
		var side := float(i) - float(count - 1) * 0.5
		_feathers.append([_goose.global_position + Vector2(side, -11.0),
			Vector2(side * 13.0, -55.0 - float(i * 37 % 40)), 0.0])


func _process(delta: float) -> void:
	_time += delta
	for feather: Array in _feathers:
		var v: Vector2 = feather[1]
		v.x *= 0.97
		v.y = minf(v.y + 160.0 * delta, 16.0)
		feather[1] = v
		feather[0] += (v + Vector2(sin(_time * 6.0 + v.x) * 8.0, 0.0)) * delta
		feather[2] += delta
	_feathers = _feathers.filter(func(f: Array) -> bool: return float(f[2]) < FEATHER_LIFE)
	queue_redraw()


func _p(x: float, y: float) -> Vector2:
	return Vector2(x * _f, y)


func _draw() -> void:
	if _goose == null:
		return
	_f = float(_goose.facing)
	_draw_goose()
	for feather: Array in _feathers:
		var at := ((feather[0] as Vector2) - _goose.global_position).round()
		draw_rect(Rect2(at, Vector2(2.0, 1.0)), white)


func _draw_goose() -> void:
	var s := _goose.state
	var t := _goose.state_time
	var g := Goose.State
	var tell := clampf(t / maxf(_goose.tell_time(), 0.001), 0.0, 1.0)
	var quick := minf(1.0, tell * 4.0)
	# Where the head is, how the neck bends to it, how far the wings are open.
	var head := Vector2(6.0, -17.0)
	var bend := Vector2(7.0, -10.0)
	var open := 0.0
	var sink := 0.0
	var tilt := 0.0
	match s:
		g.WAIT:
			head += Vector2(0.0, sin(_time * 1.3) * 0.5)
		g.NOTICE:
			head = Vector2(5.0, -20.0)
		g.STALK:
			head += Vector2(sin(_time * 14.0) * 1.2, 0.0)
		g.HISS:
			head = head.lerp(Vector2(13.0, -6.0), quick)
			bend = bend.lerp(Vector2(8.0, -5.0), quick)
			head.x += sin(t * 40.0) * 0.5 * tell
		g.BITE:
			head = Vector2(17.0, -9.0)
			bend = Vector2(10.0, -8.0)
		g.FAN:
			head = head.lerp(Vector2(1.0, -19.0), quick)
			bend = Vector2(3.0, -13.0)
			open = 0.35 + 0.65 * floorf(tell * 3.0) / 3.0
		g.BEAT:
			head = Vector2(2.0, -18.0)
			open = 1.0 if int(t * 30.0) % 2 == 0 else -0.35
		g.EYE:
			head = head.lerp(Vector2(4.0, -24.0), quick)
			bend = Vector2(4.0, -15.0)
			tilt = quick
		g.SNATCH:
			head = Vector2(16.0, -12.0)
			bend = Vector2(9.0, -10.0)
			open = 0.25
		g.CARRY:
			head = Vector2(8.0, -16.0)
			open = 0.2 if int(_time * 10.0) % 2 == 0 else 0.0
		g.RECOVER:
			head = Vector2(11.0, -3.5)
			bend = Vector2(9.0, -8.0)
			sink = 1.0
		g.REEL:
			head = Vector2(6.0 + sin(t * 11.0) * 4.0, -15.0 + cos(t * 11.0) * 1.5)
			sink = 1.0
		g.FLAP:
			open = 0.9 if int(t * 20.0) % 2 == 0 else -0.2
		g.YIELD:
			if t > Goose.YIELD_TIME * 0.45:
				open = 0.9 if int(t * 12.0) % 2 == 0 else -0.3
			else:
				sink = 3.0
				head = Vector2(5.0, -15.0)
				tilt = 1.0
	if open < 0.3 and s != g.YIELD:
		draw_rect(Rect2(-6.0, -0.4, 12.0, 1.4), Palette.with_alpha(Palette.ink, 0.3))
	_draw_legs(s)
	_draw_wing(open, true)
	_draw_body(sink)
	_draw_neck(head + Vector2(0.0, sink), bend + Vector2(0.0, sink))
	_draw_head(head + Vector2(0.0, sink), tilt, tell if s in [g.HISS, g.FAN, g.EYE] else 0.0)
	_draw_wing(open, false)


func _draw_legs(s: Goose.State) -> void:
	var stride := 0.0
	if absf(_goose.velocity.x) > 5.0:
		stride = sin(_time * (26.0 if s == Goose.State.CARRY else 16.0)) * 2.5
	for side: float in [-1.0, 1.0]:
		var foot := _p(side * stride + side * 1.2, -0.5)
		draw_line(_p(side * 1.2, -5.0), foot, bill, 1.2)
		draw_line(foot, foot + _p(2.4, 0.0), bill, 1.2)


func _draw_body(sink: float) -> void:
	var y := sink
	var outline := PackedVector2Array([
		_p(-9.0, -10.5 + y), _p(-5.0, -10.0 + y), _p(0.0, -11.0 + y), _p(5.0, -10.5 + y),
		_p(7.0, -7.5 + y), _p(5.0, -4.2 + y), _p(-1.0, -3.2 + y), _p(-6.0, -5.0 + y),
	])
	draw_colored_polygon(outline, white)
	outline.append(outline[0])
	draw_polyline(outline, Palette.ink, 0.8)
	draw_colored_polygon(PackedVector2Array([
		_p(-6.0, -5.6 + y), _p(4.6, -5.2 + y), _p(3.6, -4.2 + y), _p(-1.0, -3.6 + y),
	]), shade)


func _draw_neck(head: Vector2, bend: Vector2) -> void:
	var points := PackedVector2Array()
	for i: int in 7:
		var k := float(i) / 6.0
		var a := Vector2(4.5, -8.0).lerp(bend, k)
		points.append(_p(a.lerp(bend.lerp(head, k), k).x, a.lerp(bend.lerp(head, k), k).y))
	draw_polyline(points, Palette.ink, 4.4)
	draw_polyline(points, white, 2.8)


func _draw_head(head: Vector2, tilt: float, tell: float) -> void:
	var at := _p(head.x, head.y)
	draw_circle(at, 3.0, Palette.ink)
	draw_circle(at, 2.2, white)
	var tip := at + _p(5.6, 0.6 + tilt * 2.0)
	draw_colored_polygon(PackedVector2Array([
		at + _p(1.6, -1.2), tip, at + _p(1.6, 1.6),
	]), bill)
	# The eye. In a tell it is all there is to look at.
	draw_rect(Rect2(at + _p(0.6, -0.8) - Vector2(0.6, 0.6), Vector2(1.2, 1.2)), Palette.ink)
	if tell > 0.66:
		draw_line(at + _p(0.6, -4.5), at + _p(0.6, -2.2), Palette.light, 1.0)
		draw_line(at + _p(-1.6, -3.4), at + _p(2.8, -3.4), Palette.light, 1.0)


## One wing from the shoulder: folded at 0, up and out at 1, down below 0.
func _draw_wing(open: float, far: bool) -> void:
	var side := -1.0 if far else 1.0
	if absf(open) < 0.15:
		if not far:
			draw_line(_p(3.0, -8.6), _p(-7.0, -8.0), Palette.light_warm, 1.0)
		return
	var tip := _p(side * (6.0 + 15.0 * absf(open)), -9.0 - 13.0 * open)
	var root := _p(side * 1.5, -9.5)
	var wing := PackedVector2Array([
		root + _p(-side * 3.0, 0.0), root + _p(side * 2.0, -2.0 * signf(open)), tip,
		tip + _p(-side * 2.0, 6.0), root + _p(side * 2.0, 4.0),
	])
	if Geometry2D.triangulate_polygon(wing).is_empty():
		return
	draw_colored_polygon(wing, shade if far else white)
	wing.append(wing[0])
	draw_polyline(wing, Palette.ink, 0.8)
