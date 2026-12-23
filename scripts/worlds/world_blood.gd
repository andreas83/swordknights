class_name WorldBlood
extends Node2D
## Blood as a world draws it. The city's (Bloodshed) goes on counting, sounding and
## taking heads off; its drops and pools are hidden, and these take their place.
##
## - COMIC: a star with a line round it, for the length of a gasp, and round drops
##   that fall and stay where they land.
## - INK: strokes of a loaded brush, thrown the way the blow went. They were
##   painted, so they stay on the paper for as long as the level does.
## - BALLS: there is nothing to pull them down. They slow, and hang there.
##
## As much as the player asked for (Gore), and none at all at OFF. The tones are
## the blood ramp's, which each world's ramp sets: on the Moon it is not red
## (docs/journey.md). This file is one of the few that may draw in it
## (tests/unit/test_blood_ramp.gd).
##
## Presentation only: it reads the level's stone and writes nothing.

enum Style { COMIC, INK, BALLS }

const MAX_DROPS := 160
const MAX_MARKS := 220
const MAX_STROKES := 150
const GRAVITY := 300.0
const STAR_TIME := 0.42
const STROKE_TIME := 0.22
## How long a stroke is in the brush before it is on the paper, one after another.
const STROKE_STEP := 0.018

var style := Style.COMIC
var design: WorldDesign

## {at, v, r}
var _drops: Array[Dictionary] = []
## {at, r, wall}: where a drop landed.
var _marks: Array[Dictionary] = []
## {at, points, width, age}
var _strokes: Array[Dictionary] = []
## {at, dir, age, size}
var _stars: Array[Dictionary] = []
var _random := RandomNumberGenerator.new()


static func install(for_design: WorldDesign, with: Style) -> WorldBlood:
	var made := WorldBlood.new()
	made.name = "Blood"
	made.style = with
	made.design = for_design
	made.z_index = 3
	made._random.seed = 7919
	for_design.add_child(made)
	for_design.game.ways.told.connect(made._on_told)
	return made


func _ready() -> void:
	var prince := design.game.player
	prince.hurt.connect(func(_left: int) -> void: _bleed_prince(0.35))
	prince.died.connect(func() -> void: _bleed_prince(0.8))


func clear() -> void:
	_drops.clear()
	_marks.clear()
	_strokes.clear()
	_stars.clear()
	queue_redraw()


## How many marks there are of anything, for a test.
func count() -> int:
	return _drops.size() + _marks.size() + _strokes.size() + _stars.size()


func _on_told(foe: Foe, _way: KillWays.Way, _teeth: int) -> void:
	if not foe.bleeds():
		return
	var away := signf(foe.global_position.x - design.game.player.global_position.x)
	burst(foe.bounds().get_center() - Vector2(0.0, 4.0), away if away != 0.0 else 1.0, 1.0)


func _bleed_prince(share: float) -> void:
	var body := design.game.player.body_rect()
	burst(body.get_center(), -float(design.game.player.facing), share)


## Blood from `at`, thrown toward `way` (-1 or 1). `share` 1.0 is a kill's.
func burst(at: Vector2, way: float, share: float) -> void:
	if Gore.is_off():
		return
	var many := (1.0 if Gore.is_brutal() else 0.55) * share
	match style:
		Style.COMIC:
			_stars.append({"at": at, "way": way, "age": 0.0, "size": 10.0 + 14.0 * many})
			_throw(at, way, roundi(34.0 * many), Vector2(40.0, 190.0), Vector2(20.0, 170.0))
		Style.INK:
			_paint(at, way, roundi(17.0 * many), many)
			_throw(at, way, roundi(26.0 * many), Vector2(60.0, 230.0), Vector2(10.0, 130.0))
		Style.BALLS:
			_throw(at, way, roundi(40.0 * many), Vector2(8.0, 120.0), Vector2(-30.0, 90.0))
	queue_redraw()


func _throw(at: Vector2, way: float, how_many: int, across: Vector2, up: Vector2) -> void:
	for i: int in how_many:
		var back := -0.4 if i % 6 == 5 else 1.0
		_drops.append({
			"at": at + Vector2(_random.randf_range(-3.0, 3.0), _random.randf_range(-4.0, 4.0)),
			"v": Vector2(way * back * _random.randf_range(across.x, across.y),
				-_random.randf_range(up.x, up.y)),
			"r": [0.8, 1.2, 1.7, 2.5][_random.randi_range(0, 3)],
		})
	while _drops.size() > MAX_DROPS:
		_drops.pop_front()


## Strokes that start in the wound, fly up together and fall apart.
func _paint(at: Vector2, way: float, how_many: int, many: float) -> void:
	for i: int in how_many:
		var reach := _random.randf_range(34.0, 118.0) * (0.55 + 0.45 * many)
		var rise := _random.randf_range(4.0, 40.0)
		var fall := _random.randf_range(-8.0, 26.0)
		var points := PackedVector2Array()
		var wobble := _random.randf_range(0.0, TAU)
		for step: int in 17:
			var t := float(step) / 16.0
			points.append(Vector2(way * reach * t,
				-rise * sin(t * PI * 0.72) + fall * t * t + sin(wobble + t * 9.0) * 0.7))
		_strokes.append({"at": at, "points": points, "age": -STROKE_STEP * i,
			"width": _random.randf_range(0.7, 3.6), "dry": _random.randf_range(0.55, 1.0)})
	while _strokes.size() > MAX_STROKES:
		_strokes.pop_front()


func _physics_process(delta: float) -> void:
	if Flow.is_hitstopped() or design.game.phase == Game.Phase.PAUSED:
		return
	var moving := not _drops.is_empty() or not _stars.is_empty()
	for star: Dictionary in _stars:
		star["age"] += delta
	_stars = _stars.filter(func(star: Dictionary) -> bool: return star["age"] < STAR_TIME)
	for stroke: Dictionary in _strokes:
		if stroke["age"] < STROKE_TIME:
			stroke["age"] += delta
			moving = true
	var left: Array[Dictionary] = []
	for drop: Dictionary in _drops:
		if _fly(drop, delta):
			left.append(drop)
	_drops = left
	if moving:
		queue_redraw()


## One drop's step. False when it has landed, or left.
func _fly(drop: Dictionary, delta: float) -> bool:
	var was: Vector2 = drop["at"]
	var speed: Vector2 = drop["v"]
	if style == Style.BALLS:
		speed *= 0.975
	else:
		speed.y += GRAVITY * delta
	var now := was + speed * delta
	drop["v"] = speed
	if design.level.is_solid_at(now):
		if style == Style.BALLS:
			drop["v"] = -speed * 0.5
			return true
		var wall := design.level.is_solid_at(Vector2(now.x, was.y))
		if not wall:
			now.y = floorf(now.y / Level.TILE) * Level.TILE
		_marks.append({"at": now, "r": drop["r"], "wall": wall})
		if _marks.size() > MAX_MARKS:
			_marks.pop_front()
		return false
	drop["at"] = now
	return now.y < design.level.world_size().y + 60.0


func _draw() -> void:
	for mark: Dictionary in _marks:
		_draw_mark(mark)
	for stroke: Dictionary in _strokes:
		_draw_stroke(stroke)
	for drop: Dictionary in _drops:
		var r: float = drop["r"]
		match style:
			Style.INK:
				var v: Vector2 = drop["v"]
				draw_set_transform(drop["at"], v.angle(), Vector2(1.5, 0.8))
				draw_circle(Vector2.ZERO, r * 0.7, Palette.blood)
				draw_set_transform(Vector2.ZERO)
			_:
				draw_circle(drop["at"], r + 0.8, Palette.ink)
				draw_circle(drop["at"], r, Palette.blood)
				if r > 1.5:
					draw_circle(drop["at"] - Vector2(r, r) * 0.35, r * 0.28, Palette.blood_wet)
	for star: Dictionary in _stars:
		_draw_star(star)


func _draw_mark(mark: Dictionary) -> void:
	var r: float = mark["r"]
	var flat := Vector2(0.5, 1.5) if mark["wall"] else Vector2(1.7, 0.5)
	draw_set_transform(mark["at"], 0.0, flat)
	if style == Style.COMIC:
		draw_circle(Vector2.ZERO, r + 0.8, Palette.ink)
	draw_circle(Vector2.ZERO, r, Palette.blood)
	draw_set_transform(Vector2.ZERO)


## A stroke swells after it starts and runs dry before it ends.
func _draw_stroke(stroke: Dictionary) -> void:
	if float(stroke["age"]) <= 0.0:
		return
	var shown := clampf(float(stroke["age"]) / STROKE_TIME, 0.0, 1.0)
	var points: PackedVector2Array = stroke["points"]
	var last := maxi(1, roundi(shown * (points.size() - 1)))
	draw_set_transform(stroke["at"])
	for i: int in last:
		var t := float(i) / float(points.size() - 1)
		var thick := float(stroke["width"]) * sin(PI * pow(t * 0.94 + 0.06, 0.6))
		var tone := Palette.blood if i % 5 != 3 else Palette.blood.lerp(Palette.blood_wet, 0.3)
		if t > float(stroke["dry"]) and i % 2 == 0:
			continue
		draw_line(points[i], points[i + 1], tone, maxf(0.35, thick))
		draw_circle(points[i + 1], maxf(0.18, thick * 0.5), tone)
	draw_set_transform(Vector2.ZERO)


## Spikes of three lengths, the longest the way the blow went.
func _draw_star(star: Dictionary) -> void:
	var t := float(star["age"]) / STAR_TIME
	var size := float(star["size"]) * (1.0 - pow(1.0 - minf(t * 3.0, 1.0), 3.0)) \
		* (1.0 if t < 0.6 else 1.0 - (t - 0.6) * 2.2)
	if size <= 1.0:
		return
	var way: float = star["way"]
	var points := PackedVector2Array()
	for i: int in 32:
		var a := TAU * float(i) / 32.0
		var dir := Vector2(cos(a), sin(a))
		var reach := 0.42 if i % 2 == 1 else 0.7 + 0.5 * fposmod(sin(float(i) * 12.9) * 43.7, 1.0)
		if i % 2 == 0:
			reach *= 1.0 + 0.45 * maxf(0.0, dir.x * way)
		points.append((star["at"] as Vector2) + dir * reach * size)
	draw_colored_polygon(points, Palette.blood)
	var closed := points.duplicate()
	closed.append(points[0])
	draw_polyline(closed, Palette.ink, 1.3)
	draw_circle((star["at"] as Vector2) - Vector2(size, size) * 0.12, size * 0.13, Palette.blood_wet)
