class_name WorldBlood
extends Node2D
## Blood as a world draws it. The city's (Bloodshed) goes on counting, sounding and
## taking heads off; its drops and pools are hidden, and these take their place.
##
## - COMIC: a star with a line round it, for the length of a gasp, and round drops
##   that fall and stay where they land.
## - INK: strokes of a loaded brush, in a figure that says how somebody died (InkBlood).
##   They were painted, so they stay on the paper for as long as the level does.
## - FILM: what a camera would have caught of it: small dark drops, stretched by their own
##   speed, and wet spots where they fall. No line round them and no star.
## - BALLS: there is nothing to pull them down. They slow, and hang there.
##
## As much as the player asked for (Gore), and none at all at OFF. The tones are
## the blood ramp's, which each world's ramp sets: on the Moon it is not red
## (docs/journey.md). This file is one of the few that may draw in it
## (tests/unit/test_blood_ramp.gd).
##
## Presentation only: it reads the level's stone and writes nothing.

enum Style { COMIC, INK, BALLS, FILM }

const MAX_DROPS := 160
const MAX_MARKS := 220
## Kills whose strokes stay on the paper.
const MAX_PAINTINGS := 9
const GRAVITY := 300.0
const STAR_TIME := 0.42

var style := Style.COMIC
var design: WorldDesign

## {at, v, r}
var _drops: Array[Dictionary] = []
## Where the drops landed.
var _marks := Daub.new()
## {daub, age, times}: a kill's strokes, and when each piece of them is there.
var _paintings: Array[Dictionary] = []
## {at, dir, age, size}
var _stars: Array[Dictionary] = []
var _random := RandomNumberGenerator.new()
var _ink := InkBlood.new()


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
	_lay(_marks)
	var prince := design.game.player
	prince.hurt.connect(func(_left: int) -> void: _bleed_prince(0.35))
	prince.died.connect(func() -> void: _bleed_prince(0.8))


## What is dry lies under what still flies.
func _lay(daub: Daub) -> void:
	daub.show_behind_parent = true
	add_child(daub)


func clear() -> void:
	_drops.clear()
	_marks.forget(_marks.shapes())
	for painting: Dictionary in _paintings:
		(painting["daub"] as Daub).queue_free()
	_paintings.clear()
	_stars.clear()
	queue_redraw()


## How many marks there are of anything, for a test.
func count() -> int:
	return _drops.size() + _marks.shapes() + _paintings.size() + _stars.size()


func _on_told(foe: Foe, how: KillWays.Way, _coins: int) -> void:
	if not foe.bleeds():
		return
	var away := signf(foe.global_position.x - design.game.player.global_position.x)
	burst(foe.bounds().get_center() - Vector2(0.0, 4.0), away if away != 0.0 else 1.0, 1.0, how)


func _bleed_prince(share: float) -> void:
	var body := design.game.player.body_rect()
	burst(body.get_center(), -float(design.game.player.facing), share)


## Blood from `at`, thrown toward `way` (-1 or 1). `share` 1.0 is a kill's, and `how` the
## KillWays.Way it was; -1 is a wound.
func burst(at: Vector2, way: float, share: float, how: int = -1) -> void:
	if Gore.is_off():
		return
	var many := (1.0 if Gore.is_brutal() else 0.55) * share
	match style:
		Style.COMIC:
			_stars.append({"at": at, "way": way, "age": 0.0, "size": 10.0 + 14.0 * many})
			_throw(at, way, roundi(34.0 * many), Vector2(40.0, 190.0), Vector2(20.0, 170.0))
		Style.INK:
			var figure := _ink.choose(how)
			_paint(at, _ink.paint(figure, way, many))
			var drops: Array = InkBlood.DROPS[figure]
			_throw(at, way, roundi(26.0 * many), drops[0], drops[1])
		Style.FILM:
			_throw(at, way, roundi(60.0 * many), Vector2(20.0, 170.0), Vector2(0.0, 120.0), 0.3)
		Style.BALLS:
			_throw(at, way, roundi(40.0 * many), Vector2(8.0, 120.0), Vector2(-30.0, 90.0))
	queue_redraw()


func _throw(at: Vector2, way: float, how_many: int, across: Vector2, up: Vector2,
		size: float = 1.0) -> void:
	for i: int in how_many:
		var back := -0.4 if i % 6 == 5 else 1.0
		_drops.append({
			"at": at + Vector2(_random.randf_range(-3.0, 3.0), _random.randf_range(-4.0, 4.0)),
			"v": Vector2(way * back * _random.randf_range(across.x, across.y),
				-_random.randf_range(up.x, up.y)),
			"r": [0.8, 1.2, 1.7, 2.5][_random.randi_range(0, 3)] * size,
		})
	while _drops.size() > MAX_DROPS:
		_drops.pop_front()


## Puts a figure on the paper with its first piece still to come.
func _paint(at: Vector2, pieces: Array[Dictionary]) -> void:
	var daub := Daub.new()
	daub.position = at
	var times := PackedFloat32Array()
	for piece: Dictionary in pieces:
		if piece.has("at"):
			daub.dab(piece["at"], piece["radii"], piece["tone"])
		else:
			var c: PackedVector2Array = piece["corners"]
			daub.piece(c[0], c[1], c[2], c[3], piece["tone"])
		times.append(piece["time"])
	daub.reveal(0)
	_lay(daub)
	_paintings.append({"daub": daub, "age": 0.0, "times": times})
	if _paintings.size() > MAX_PAINTINGS:
		(_paintings.pop_front()["daub"] as Daub).queue_free()


func _physics_process(delta: float) -> void:
	if Flow.is_hitstopped() or design.game.phase == Game.Phase.PAUSED:
		return
	var moving := not _drops.is_empty() or not _stars.is_empty()
	for star: Dictionary in _stars:
		star["age"] += delta
	_stars = _stars.filter(func(star: Dictionary) -> bool: return star["age"] < STAR_TIME)
	for painting: Dictionary in _paintings:
		_grow(painting, delta)
	var left: Array[Dictionary] = []
	for drop: Dictionary in _drops:
		if _fly(drop, delta):
			left.append(drop)
	_drops = left
	if moving:
		queue_redraw()


## Lays down the pieces whose time has come.
func _grow(painting: Dictionary, delta: float) -> void:
	var times: PackedFloat32Array = painting["times"]
	if times.is_empty() or painting["age"] > times[-1]:
		return
	painting["age"] += delta
	(painting["daub"] as Daub).reveal(times.bsearch(painting["age"], false))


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
		_stain(now, drop["r"], wall)
		return false
	drop["at"] = now
	return now.y < design.level.world_size().y + 60.0


## Flat on a floor, long on a wall. In the Comic it has a line round it, which is a shape too.
func _stain(at: Vector2, r: float, wall: bool) -> void:
	var flat := Vector2(0.5, 1.5) if wall else Vector2(1.7, 0.5)
	var each := 1
	if style == Style.COMIC:
		_marks.dab(at, flat * (r + 0.8), Palette.ink)
		each = 2
	_marks.dab(at, flat * r, Palette.blood)
	_marks.forget(_marks.shapes() - MAX_MARKS * each)


func _draw() -> void:
	for drop: Dictionary in _drops:
		var r: float = drop["r"]
		match style:
			Style.INK:
				var v: Vector2 = drop["v"]
				draw_set_transform(drop["at"], v.angle(), Vector2(1.5, 0.8))
				draw_circle(Vector2.ZERO, r * 0.7, Palette.blood)
				draw_set_transform(Vector2.ZERO)
			Style.FILM:
				var v: Vector2 = drop["v"]
				draw_set_transform(drop["at"], v.angle(), Vector2(1.0 + v.length() * 0.012, 0.6))
				draw_circle(Vector2.ZERO, r, Palette.blood_dried.lerp(Palette.blood, 0.5))
				draw_set_transform(Vector2.ZERO)
			_:
				draw_circle(drop["at"], r + 0.8, Palette.ink)
				draw_circle(drop["at"], r, Palette.blood)
				if r > 1.5:
					draw_circle(drop["at"] - Vector2(r, r) * 0.35, r * 0.28, Palette.blood_wet)
	for star: Dictionary in _stars:
		_draw_star(star)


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
