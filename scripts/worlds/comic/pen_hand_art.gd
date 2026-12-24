class_name PenHandArt
extends FoeArt
## A hand the size of a house, and what it is holding: everything in it is laid out from the
## point of the nib, which is where PenHand is.
##
## The tell is the whole hand: it shakes, the point glints, and where it will come down
## there is a red ring on the floor closing in. Open, it strains, and the ring is gold and
## round the fingers. Ink on the run is drawn here too.

const PEN := Vector2(0.34, -0.94)
const ARM := Vector2(0.52, -0.85)

var _hand: PenHand
var _seconds := 0.0
var _flash := 0.0
var _was := 0


func _ready() -> void:
	_hand = get_parent() as PenHand
	z_index = 2


func _process(delta: float) -> void:
	_seconds += delta
	_flash = maxf(0.0, _flash - delta * 3.0)
	if _hand != null:
		var wounds: int = _hand.wounds + 10 * int(_hand.phase) + 100 * int(not _hand.is_alive())
		if wounds != _was:
			_flash = 1.0
			_was = wounds
	queue_redraw()


func _is_dark() -> bool:
	return _hand.phase == PenHand.Phase.INK


func _draw() -> void:
	if _hand == null:
		return
	_draw_runs()
	_draw_mark()
	if _hand.state == PenHand.State.AWAIT:
		return
	draw_set_transform(_shake(), _tilt())
	_draw_arm()
	_draw_tool()
	_draw_fingers()
	if _hand.open:
		var out := 1.0 + 0.12 * sin(_seconds * 12.0)
		for i: int in 10:
			var way := Vector2.from_angle(TAU * i / 10.0 + 0.2)
			var at := Vector2(10.0, -30.0) + way * Vector2(31.0, 27.0) * out
			draw_line(at, at + way * 8.0, Palette.ink, 4.0)
			draw_line(at, at + way * 8.0, Palette.light, 2.0)
	draw_set_transform(Vector2.ZERO)


func _shake() -> Vector2:
	match _hand.state:
		PenHand.State.AIM, PenHand.State.SET:
			return Vector2(sin(_seconds * 70.0) * 1.8, cos(_seconds * 53.0) * 1.0)
		PenHand.State.STUCK:
			return Vector2(sin(_seconds * 38.0) * 0.8, 0.0)
		PenHand.State.HOVER, PenHand.State.BEGIN, PenHand.State.WATCH:
			return Vector2(0.0, sin(_seconds * 2.6) * 2.4)
	return Vector2.ZERO


func _tilt() -> float:
	match _hand.state:
		PenHand.State.RULE:
			return 0.16 * signf(_hand.position.x - _hand.mark.x)
		PenHand.State.RECOIL, PenHand.State.WON, PenHand.State.FALL:
			return 0.22 * sin(minf(_hand.state_time * 5.0, PI * 0.5))
		PenHand.State.STUCK:
			return 0.05 * sin(_seconds * 11.0)
	return 0.0


## It does not come apart: what breaks is the pen, and the rest is needed for the next book.
func parts() -> Array[Severed.Part]:
	return []


## --- on the page --------------------------------------------------------------

func _draw_mark() -> void:
	if _hand.state != PenHand.State.AIM and _hand.state != PenHand.State.SET:
		return
	var whole := _hand.aim_time() if _hand.state == PenHand.State.AIM else _hand.rule_time()
	var t := clampf(_hand.state_time / whole, 0.0, 1.0)
	var at := _hand.mark - _hand.position
	var wide := lerpf(30.0, 7.0, t)
	for layer: int in 2:
		var ring := PackedVector2Array()
		for i: int in 25:
			ring.append(at + Vector2(cos(TAU * i / 24.0) * wide, sin(TAU * i / 24.0) * wide * 0.26))
		draw_polyline(ring, Palette.paper if layer == 0 else Palette.cloth, 4.4 if layer == 0 else 2.2)
	if _hand.state == PenHand.State.AIM:
		draw_dashed_line(at, Vector2(0.0, 6.0), Palette.cloth, 1.4, 5.0)


func _draw_runs() -> void:
	for run: Dictionary in _hand.runs:
		var at := Vector2(run["x"], _hand.floor_y) - _hand.position
		var way := float(run["way"])
		var up := clampf(float(run["age"]) / PenHand.SWELL, 0.2, 1.0)
		var wave := PackedVector2Array([at + Vector2(-15.0 * way, 0.5),
			at + Vector2(-9.0 * way, -4.0 * up), at + Vector2(-2.0 * way, -13.0 * up),
			at + Vector2(6.0 * way, -14.0 * up), at + Vector2(3.0 * way, -8.0 * up),
			at + Vector2(8.0 * way, 0.5)])
		draw_colored_polygon(wave, Palette.ink)
		wave.append(wave[0])
		draw_polyline(wave, Palette.paper, 1.8)
		draw_circle(at + Vector2((10.0 + 3.0 * sin(_seconds * 20.0)) * way, -13.0 * up), 1.8,
			Palette.paper)
		draw_circle(at + Vector2((10.0 + 3.0 * sin(_seconds * 20.0)) * way, -13.0 * up), 1.0,
			Palette.ink)


## --- the hand -----------------------------------------------------------------

func _skin() -> Color:
	return Palette.paper.lerp(Palette.cloth, 0.75 * _flash)


## A stroke of ink with something in it. On the black page it has a white line round it.
func _limb(from: Vector2, to: Vector2, wide: float, tone: Color) -> void:
	var rounds: Array[Array] = [[wide + 4.6, Palette.ink], [wide, tone]]
	if _is_dark():
		rounds.push_front([wide + 7.4, Palette.paper])
	for ring: Array in rounds:
		draw_line(from, to, ring[1], ring[0])
		draw_circle(from, float(ring[0]) * 0.5, ring[1])
		draw_circle(to, float(ring[0]) * 0.5, ring[1])


func _draw_arm() -> void:
	var wrist := PEN * 62.0 + Vector2(20.0, -2.0)
	var side := ARM.orthogonal()
	var far := wrist + ARM * 330.0
	var sleeve := PackedVector2Array([wrist + ARM * 14.0 + side * 21.0, far + side * 42.0,
		far - side * 42.0, wrist + ARM * 14.0 - side * 21.0])
	draw_colored_polygon(sleeve, Palette.ink)
	for i: int in 9:
		var at := wrist + ARM * (34.0 + 24.0 * i)
		draw_line(at + side * (4.0 + i), at + side * (17.0 + 1.6 * i) + ARM * 7.0,
			Palette.steel_dark, 1.6)
	if _is_dark():
		draw_line(sleeve[0], sleeve[1], Palette.paper, 1.8)
		draw_line(sleeve[3], sleeve[2], Palette.paper, 1.8)
	_limb(wrist - ARM * 6.0, wrist + ARM * 8.0, 27.0, _skin())
	var cuff := PackedVector2Array([wrist + ARM * 8.0 + side * 24.0, wrist + ARM * 22.0 + side * 25.0,
		wrist + ARM * 22.0 - side * 25.0, wrist + ARM * 8.0 - side * 24.0])
	draw_colored_polygon(cuff, Palette.paper)
	cuff.append(cuff[0])
	draw_polyline(cuff, Palette.ink, 2.6)
	draw_circle(wrist + ARM * 15.0 + side * 15.0, 2.6, Palette.light)
	draw_arc(wrist + ARM * 15.0 + side * 15.0, 2.6, 0.0, TAU, 14, Palette.ink, 1.4)


func _draw_tool() -> void:
	var broken := not _hand.is_alive()
	var side := PEN.orthogonal()
	var rubs := _hand.state == PenHand.State.REACH or _hand.state == PenHand.State.RUB
	var pencil := _hand.phase == PenHand.Phase.PENCIL
	var body: Color = Palette.light_warm if pencil else Palette.cloth
	var top := 104.0
	if not broken:
		_stave(17.0, top, 4.2, body)
	else:
		_stave(34.0, top, 4.2, body)
		draw_line(PEN * 34.0 - side * 4.0, PEN * 28.0 + side * 2.0, Palette.ink, 2.0)
		return
	draw_line(PEN * 30.0 + side * 1.4, PEN * top + side * 1.4, Color(Palette.paper, 0.55), 1.3)
	if rubs:
		_stave(2.0, 13.0, 5.6, Palette.cloth.lerp(Palette.paper, 0.55))
		_stave(13.0, 19.0, 4.8, Palette.steel)
	elif pencil:
		_wedge(Palette.light_soft, 17.0, 4.2)
		_wedge(Palette.ink, 6.0, 1.6)
	else:
		_wedge(Palette.steel, 19.0, 4.6)
		draw_line(PEN * 3.0, PEN * 13.0, Palette.ink, 1.0)
		draw_circle(PEN * 13.0, 1.4, Palette.ink)
	if _hand.state == PenHand.State.AIM:
		var t := clampf(_hand.state_time / _hand.aim_time(), 0.0, 1.0)
		var r := 4.0 + 7.0 * sin(t * PI)
		for i: int in 4:
			var way := Vector2.from_angle(PI * 0.5 * i + t)
			draw_line(-way * 0.5, way * r, Palette.ink, 3.4)
			draw_line(-way * 0.5, way * r, Palette.light, 1.6)


func _stave(from: float, to: float, half: float, tone: Color) -> void:
	var side := PEN.orthogonal() * half
	var points := PackedVector2Array([PEN * from + side, PEN * to + side, PEN * to - side,
		PEN * from - side])
	draw_colored_polygon(points, tone)
	points.append(points[0])
	if _is_dark():
		draw_polyline(points, Palette.paper, 4.2)
	draw_polyline(points, Palette.ink, 2.2)


func _wedge(tone: Color, length: float, half: float) -> void:
	var side := PEN.orthogonal() * half
	var points := PackedVector2Array([Vector2.ZERO, PEN * length + side, PEN * length - side])
	draw_colored_polygon(points, tone)
	points.append(points[0])
	if _is_dark():
		draw_polyline(points, Palette.paper, 3.6)
	draw_polyline(points, Palette.ink, 1.6)


## The palm behind the pen, three fingers under it, and the two that hold it over it.
func _draw_fingers() -> void:
	var skin := _skin()
	var palm := PEN * 60.0 + Vector2(14.0, 2.0)
	for i: int in 3:
		var knuckle := palm + Vector2(-2.0 + 6.0 * i, 9.0 + 2.0 * i)
		_limb(knuckle, knuckle + Vector2(-13.0 + 2.0 * i, 9.0), 9.0, skin)
	_limb(palm + Vector2(-2.0, -3.0), palm + Vector2(9.0, 5.0), 26.0, skin)
	_limb(palm + Vector2(-6.0, 8.0), PEN * 32.0 + Vector2(6.0, 1.0), 8.6, skin)
	_limb(palm + Vector2(-10.0, -8.0), PEN * 50.0 + Vector2(-9.0, 2.0), 9.6, skin)
	_limb(PEN * 50.0 + Vector2(-9.0, 2.0), PEN * 31.0 + Vector2(-2.0, 0.0), 8.6, skin)
	var nail := PEN * 32.0 + Vector2(-3.4, 0.4)
	draw_line(nail, nail + PEN * 5.0, Palette.steel_dark, 1.6)
	for i: int in 3:
		draw_line(palm + Vector2(2.0 + 5.0 * i, -8.0), palm + Vector2(5.0 + 5.0 * i, -3.0),
			Palette.ink, 1.1)
	# There is ink on whoever does this for a living.
	draw_circle(palm + Vector2(10.0, 8.0), 2.6, Palette.ink)
	draw_circle(palm + Vector2(15.0, 4.0), 1.3, Palette.ink)
