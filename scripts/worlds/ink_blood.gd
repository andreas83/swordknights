class_name InkBlood
extends RefCounted
## What a kill looks like where blood is painted with a brush (WorldBlood.Style.INK).
##
## One recipe with other numbers in it is one picture: the owner saw the same red fan at every
## kill in China, because it always left the wound at the same angle, bent the same way. So
## there are seven figures, each built another way, and how somebody died says which of them
## it may be (KillWays.Way). None comes twice running, and each has its tilt, its bend and its
## side drawn anew.
##
## Gives pieces for a Daub, in the order the brush lays them, and draws nothing itself.
## Everything is laid out for a blow to the right, y down, and turned over for one to the left.

## SWEEP a fan; LASH one loaded stroke and what it sheds; FOUNTAIN up, and down on both sides;
## SPLASH low, along the floor; FLICK long, thin and nearly straight; CRESCENT the way the
## blade went, with the ink flung off it; BURST a blot, torn outward, that runs.
enum Figure { SWEEP, LASH, FOUNTAIN, SPLASH, FLICK, CRESCENT, BURST }

const BY_WAY := {
	KillWays.Way.CUT: [Figure.SWEEP, Figure.LASH, Figure.CRESCENT, Figure.FLICK],
	KillWays.Way.AIR: [Figure.CRESCENT, Figure.LASH, Figure.SPLASH],
	KillWays.Way.PLUNGE: [Figure.SPLASH, Figure.FOUNTAIN, Figure.BURST],
	KillWays.Way.STOMP: [Figure.SPLASH, Figure.BURST],
	KillWays.Way.SHOT: [Figure.FLICK, Figure.BURST],
	KillWays.Way.THROW: [Figure.FLICK, Figure.BURST, Figure.SWEEP],
	KillWays.Way.RIPOSTE: [Figure.FLICK, Figure.LASH, Figure.CRESCENT],
	KillWays.Way.KICK: [Figure.BURST, Figure.SWEEP, Figure.SPLASH],
	KillWays.Way.HEAD: [Figure.FOUNTAIN, Figure.LASH],
	KillWays.Way.FALL: [Figure.SPLASH, Figure.BURST],
	KillWays.Way.EXECUTION: [Figure.FOUNTAIN, Figure.LASH, Figure.CRESCENT],
	KillWays.Way.HEEL: [Figure.BURST, Figure.SPLASH],
}
## The prince's own, which is not a kill.
const WOUND := [Figure.FLICK, Figure.SWEEP, Figure.BURST]

## How the drops fly that go with it: {across, up}, least and most.
const DROPS := {
	Figure.SWEEP: [Vector2(60.0, 230.0), Vector2(10.0, 130.0)],
	Figure.LASH: [Vector2(120.0, 260.0), Vector2(20.0, 110.0)],
	Figure.FOUNTAIN: [Vector2(-60.0, 70.0), Vector2(90.0, 230.0)],
	Figure.SPLASH: [Vector2(-170.0, 190.0), Vector2(20.0, 90.0)],
	Figure.FLICK: [Vector2(160.0, 330.0), Vector2(0.0, 70.0)],
	Figure.CRESCENT: [Vector2(30.0, 190.0), Vector2(50.0, 190.0)],
	Figure.BURST: [Vector2(-120.0, 170.0), Vector2(0.0, 150.0)],
}

const STEPS := 16
## How long a stroke takes, and how long after the one before it the next begins.
const STROKE_TIME := 0.22
const STROKE_STEP := 0.018
## Ink that runs down the paper does it afterwards, and slowly.
const RUN_LATE := 0.24
const RUN_TIME := 0.9
## The most pieces one kill may leave: it stays on the paper, and a phone draws it.
const MOST := 340

var _random := RandomNumberGenerator.new()
var _last := -1
var _pieces: Array[Dictionary] = []
var _strokes := 0


func _init(from: int = 7919) -> void:
	_random.seed = from


## The figure for somebody who died as `way`; for the prince's wound when it is none.
func choose(way: int) -> Figure:
	var from: Array = BY_WAY.get(way, WOUND)
	var left := from.filter(func(figure: Figure) -> bool: return figure != _last)
	_last = left[_random.randi_range(0, left.size() - 1)]
	return _last as Figure


## `figure`, thrown toward `side` (-1 or 1): {time, tone, corners} or {time, tone, at, radii},
## sorted by time. `many` is how much blood, 1.0 a whole kill's.
func paint(figure: Figure, side: float, many: float) -> Array[Dictionary]:
	_pieces = []
	_strokes = 0
	var size := 0.55 + 0.45 * many
	match figure:
		Figure.SWEEP:
			_sweep(size, many)
		Figure.LASH:
			_lash(size, many)
		Figure.FOUNTAIN:
			_fountain(size, many)
		Figure.SPLASH:
			_splash(size, many)
		Figure.FLICK:
			_flick(size, many)
		Figure.CRESCENT:
			_crescent(size, many)
		Figure.BURST:
			_burst(size, many)
	_pieces.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["time"] < b["time"])
	if _pieces.size() > MOST:
		_pieces.resize(MOST)
	if side < 0.0:
		_turn_over()
	return _pieces


## --- the figures ------------------------------------------------------------

func _sweep(size: float, many: float) -> void:
	var tilt := _random.randf_range(12.0, 58.0)
	var open := _random.randf_range(10.0, 26.0)
	var bend := _bend(tilt, 8.0, 30.0)
	for _i: int in roundi(15.0 * many):
		var path := _path(Vector2.ZERO, tilt + _random.randf_range(-open, open),
			_random.randf_range(34.0, 116.0) * size, bend * _random.randf_range(0.5, 1.2),
			_random.randf_range(-4.0, 24.0))
		_stroke(path, _random.randf_range(0.7, 3.6), _random.randf_range(0.55, 1.0))


func _lash(size: float, many: float) -> void:
	var tilt := _random.randf_range(-4.0, 48.0)
	var bend := _bend(tilt, 16.0, 34.0)
	var reach := _random.randf_range(92.0, 132.0) * size
	var heavy := _path(Vector2(-10.0, 4.0), tilt, reach, bend, 12.0)
	# One loaded brush is a row of bristles: together where it lands, and each out of ink at
	# another place. As one wide stroke it had a sawn-off end and hid whoever stood there.
	var spread := _random.randf_range(1.0, 1.5) * size
	for bristle: int in range(-2, 3):
		var path := PackedVector2Array()
		for step: int in STEPS + 1:
			var along := heavy[mini(step + 1, STEPS)] - heavy[maxi(step - 1, 0)]
			path.append(heavy[step] + along.orthogonal().normalized() * bristle * spread
				* minf(1.0, step / 5.0))
		_stroke(path, _random.randf_range(1.7, 2.7) * size, _random.randf_range(0.4, 0.9))
	for _i: int in roundi(5.0 * many):
		# Hairs of the same brush: beside it, and out of ink sooner.
		var beside := Vector2(_random.randf_range(-6.0, 4.0), _random.randf_range(-7.0, 7.0))
		_stroke(_path(beside, tilt + _random.randf_range(-4.0, 4.0),
			reach * _random.randf_range(0.6, 1.15), bend * _random.randf_range(0.8, 1.2), 12.0),
			_random.randf_range(0.6, 1.8), _random.randf_range(0.3, 0.7))
	for _i: int in roundi(9.0 * many):
		var from := heavy[_random.randi_range(5, STEPS)]
		_dot(from + Vector2(_random.randf_range(-6.0, 16.0), _random.randf_range(-12.0, 12.0)),
			_random.randf_range(0.6, 2.4))
	_run(heavy[_random.randi_range(3, 7)], many)


func _fountain(size: float, many: float) -> void:
	var lean := _random.randf_range(-6.0, 22.0)
	for _i: int in roundi(15.0 * many):
		var off := _random.randf_range(-24.0, 24.0)
		var up := _random.randf_range(30.0, 68.0) * size
		# Over at the top, each to the side it leans to, and down again.
		var path := PackedVector2Array()
		var out := (off + lean) * _random.randf_range(0.8, 1.7)
		var down := _random.randf_range(0.2, 0.95)
		var root := Vector2(off * 0.22, _random.randf_range(-9.0, 5.0))
		for step: int in STEPS + 1:
			var t := float(step) / STEPS
			path.append(root + Vector2(out * t * t, -up * sin(t * PI * (0.5 + 0.42 * down))))
		_stroke(path, _random.randf_range(0.8, 3.4), _random.randf_range(0.6, 1.0))
	_run(Vector2(_random.randf_range(-4.0, 4.0), 2.0), many)


func _splash(size: float, many: float) -> void:
	for i: int in roundi(16.0 * many):
		var across := 1.0 if i % 5 < 3 else -1.0
		var path := _path(Vector2(_random.randf_range(-5.0, 5.0), 9.0),
			_random.randf_range(4.0, 46.0), _random.randf_range(22.0, 84.0) * size,
			_random.randf_range(2.0, 12.0), _random.randf_range(2.0, 16.0))
		if across < 0.0:
			for step: int in path.size():
				path[step].x = -path[step].x
		_stroke(path, _random.randf_range(0.8, 3.8), _random.randf_range(0.5, 0.9))
		if i % 2 == 0:
			_dot(path[STEPS] + Vector2(across * _random.randf_range(2.0, 9.0), 0.0),
				_random.randf_range(0.6, 1.8))


func _flick(size: float, many: float) -> void:
	var tilt := _random.randf_range(0.0, 36.0)
	var bend := _random.randf_range(0.0, 7.0) * _either()
	for _i: int in roundi(11.0 * many):
		var angle := tilt + _random.randf_range(-5.0, 5.0)
		var reach := _random.randf_range(58.0, 150.0) * size
		var from := Vector2.from_angle(deg_to_rad(-angle)) * _random.randf_range(0.0, 26.0)
		var path := _path(from, angle, reach, bend, _random.randf_range(0.0, 8.0))
		_stroke(path, _random.randf_range(0.5, 2.3), _random.randf_range(0.4, 0.8))
		_dot(path[STEPS] + (path[STEPS] - path[STEPS - 1]) * _random.randf_range(0.6, 2.4),
			_random.randf_range(0.5, 1.7))


func _crescent(size: float, many: float) -> void:
	var radius := _random.randf_range(26.0, 40.0) * size
	var from := _random.randf_range(-100.0, -60.0)
	var sweep := _random.randf_range(95.0, 150.0)
	if _either() < 0.0:
		# From below, upward.
		from += sweep
		sweep = -sweep
	var centre := Vector2(-8.0, 0.0)
	for i: int in maxi(1, roundi(4.0 * many)):
		var path := PackedVector2Array()
		var wide := radius + (i - 1) * _random.randf_range(2.4, 4.2)
		var late := _random.randf_range(0.0, 0.18)
		for step: int in STEPS + 1:
			var a := deg_to_rad(from + sweep * (late + (1.0 - late) * step / STEPS))
			path.append(centre + Vector2.from_angle(a) * wide)
		_stroke(path, _random.randf_range(4.5, 6.5) if i == 1 else _random.randf_range(0.8, 2.2),
			_random.randf_range(0.6, 0.95))
	for _i: int in roundi(10.0 * many):
		# Let go of on the way round, so it leaves along the arc and outward.
		var a := deg_to_rad(from + sweep * _random.randf_range(0.15, 1.0))
		var out := Vector2.from_angle(a)
		var along := out.orthogonal() * -signf(sweep)
		var way := (out + along * _random.randf_range(0.2, 1.0)).normalized()
		_stroke(_path(centre + out * radius, -rad_to_deg(way.angle()),
			_random.randf_range(14.0, 58.0) * size, 3.0, _random.randf_range(0.0, 14.0)),
			_random.randf_range(0.6, 2.2), _random.randf_range(0.5, 0.9))


func _burst(size: float, many: float) -> void:
	for _i: int in roundi(5.0 * many):
		_dot(Vector2(_random.randf_range(-5.0, 7.0), _random.randf_range(-6.0, 6.0)),
			_random.randf_range(2.4, 5.4) * size)
	var turn := _random.randf_range(0.0, 360.0)
	var spikes := roundi(16.0 * many)
	for i: int in spikes:
		var angle := turn + 360.0 * i / spikes + _random.randf_range(-9.0, 9.0)
		# Further on the side the blow went to.
		var reach := _random.randf_range(14.0, 44.0) * (1.0 + 0.7 * cos(deg_to_rad(angle)))
		if sin(deg_to_rad(angle)) < -0.3:
			# The floor is near.
			reach *= 0.6
		_stroke(_path(Vector2.from_angle(deg_to_rad(-angle)) * 3.0, angle, maxf(9.0, reach * size),
			_random.randf_range(-4.0, 4.0), _random.randf_range(0.0, 6.0)),
			_random.randf_range(1.2, 4.0), _random.randf_range(0.6, 1.0))
	for _i: int in 3:
		_run(Vector2(_random.randf_range(-7.0, 9.0), 3.0), many)


## --- the brush --------------------------------------------------------------

func _either() -> float:
	return 1.0 if _random.randf() < 0.5 else -1.0


## A bend for strokes that leave at `tilt`: over, or hanging, and that only as far as they
## have risen, because the floor is right under the wound.
func _bend(tilt: float, least: float, most: float) -> float:
	var bend := _random.randf_range(least, most)
	return bend if _either() > 0.0 else -bend * clampf(tilt / 60.0, 0.0, 1.0)


## From `from`, `angle` degrees above the level, bent to one side and falling at the end.
func _path(from: Vector2, angle: float, reach: float, bend: float,
		fall: float) -> PackedVector2Array:
	var along := Vector2.from_angle(deg_to_rad(-angle))
	var aside := along.orthogonal()
	var wobble := _random.randf_range(0.0, TAU)
	var out := PackedVector2Array()
	for step: int in STEPS + 1:
		var t := float(step) / STEPS
		out.append(from + along * reach * t + aside * bend * sin(t * PI * 0.8)
			+ Vector2(0.0, fall * t * t + sin(wobble + t * 9.0) * 0.7))
	return out


## A stroke swells after it starts and runs dry before it ends.
func _stroke(points: PackedVector2Array, width: float, dry: float) -> void:
	_lay(points, width, dry, STROKE_STEP * _strokes, STROKE_TIME)
	_strokes += 1


## A thread that runs down the paper from `at`, on some kills.
func _run(at: Vector2, many: float) -> void:
	if _random.randf() > 0.7:
		return
	var path := PackedVector2Array()
	var long := _random.randf_range(12.0, 34.0) * many
	for step: int in STEPS + 1:
		var t := float(step) / STEPS
		path.append(at + Vector2(sin(t * 5.0) * 0.5, long * t))
	_lay(path, _random.randf_range(0.9, 1.6), 1.0, RUN_LATE, RUN_TIME)
	_pieces.append({"time": RUN_LATE + RUN_TIME, "tone": Palette.blood,
		"at": path[STEPS], "radii": Vector2(0.9, 1.5)})


func _dot(at: Vector2, radius: float) -> void:
	_pieces.append({
		"time": STROKE_STEP * _strokes + STROKE_TIME * 0.5, "tone": Palette.blood, "at": at,
		"radii": Vector2(radius * _random.randf_range(0.9, 1.5), radius),
	})


func _lay(points: PackedVector2Array, width: float, dry: float, late: float,
		time: float) -> void:
	var across := PackedVector2Array()
	for i: int in points.size():
		var along := points[mini(i + 1, STEPS)] - points[maxi(i - 1, 0)]
		var t := float(i) / STEPS
		var thick := width * sin(PI * pow(minf(t * 0.94 + 0.06, 1.0), 0.6)) * minf(1.0, 0.3 + t * 5.0)
		across.append(along.orthogonal().normalized() * maxf(0.35, thick) * 0.5)
	for i: int in STEPS:
		if float(i) / STEPS > dry and i % 2 == 0:
			continue
		_pieces.append({
			"time": late + time * (float(i) + 0.5) / STEPS,
			"tone": Palette.blood if i % 5 != 3 else Palette.blood.lerp(Palette.blood_wet, 0.3),
			"corners": PackedVector2Array([points[i] - across[i], points[i] + across[i],
				points[i + 1] + across[i + 1], points[i + 1] - across[i + 1]]),
		})


func _turn_over() -> void:
	var over := Vector2(-1.0, 1.0)
	for piece: Dictionary in _pieces:
		if piece.has("at"):
			piece["at"] = (piece["at"] as Vector2) * over
			continue
		var corners: PackedVector2Array = piece["corners"]
		for i: int in corners.size():
			corners[i] *= over
		piece["corners"] = corners
