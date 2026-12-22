class_name DuelImpacts
extends RefCounted
## The duel effects that are a body's weight, not the figure itself: the dust a
## jump leaves and lands in, the dust a roll throws up when it lands, the
## sparks a clash sprays, and the thud and grit a dive kick leaves when its heel
## hits the floor.
##
## Presentation only. Nothing here is read by the simulation, a replay or the
## netplay, so a rollback redraws them and no peer can disagree about them.
## FighterArt owns one of these, steps it on its own clock and draws it in the
## figure's own space, feet at the origin.
##
## Drawn in code, in the game's palette. The shapes came from pixelfx's
## impacts/heavy-landing, hit-spark and blunt-hit, but the project's art is
## generated from one palette, so they are ported here rather than imported.

enum Kind { DUST, RING, SPARK, FLARE, TRAIL }

## A knockdown or a death throws the body's own weight: more dust and sparks.

const MAX_LIVE := 80

const DUST_TTL := 0.55
## A jump's dust: gone before the next jump could land in it.
const STEP_TTL := 0.28
const DUST_GRAVITY := 40.0
const DUST_DRAG := 3.0
const RING_TTL := 0.34
const RING_REACH := 14.0
const SPARK_TTL := 0.3
const SPARK_GRAVITY := 260.0
const FLARE_TTL := 0.2
const TRAIL_TTL := 0.12

## Each live particle: position, velocity, age, life, and the kind's own numbers
## (size at birth and at death, and for sparks the length of the streak).
var _live: Array[Dictionary] = []


func step(delta: float) -> void:
	var kept: Array[Dictionary] = []
	for p: Dictionary in _live:
		p["age"] = float(p["age"]) + delta
		if float(p["age"]) >= float(p["ttl"]):
			continue
		var v: Vector2 = p["v"]
		if int(p["kind"]) == Kind.TRAIL:
			# A trail is a stretch of the blade's path: it stays where it was drawn.
			kept.append(p)
			continue
		if int(p["kind"]) == Kind.SPARK:
			v.y += SPARK_GRAVITY * delta
		else:
			# Dust and rings hang in the air: they fall slowly and slow down fast.
			v.y += DUST_GRAVITY * delta
			v *= maxf(0.0, 1.0 - DUST_DRAG * delta)
		p["v"] = v
		p["p"] = (p["p"] as Vector2) + v * delta
		kept.append(p)
	_live = kept


## How many effects are alive now: for the tests, and for a caller that wants to
## know whether there is anything to draw.
func count() -> int:
	return _live.size()


## A roll lands: a puff that rolls out both ways along the floor, and two rings
## of dust that run out along it and fade.
func roll_landing(at: Vector2) -> void:
	for side: float in [-1.0, 1.0]:
		_add(Kind.RING, at, Vector2(side * 38.0, 0.0), RING_TTL, 1.0, RING_REACH)
		_add(Kind.DUST, at + Vector2(side * 4.0, 0.0), Vector2(side * 24.0, -18.0),
			DUST_TTL, 2.0, 6.0)
	for i: int in 3:
		_add(Kind.DUST, at, Vector2(randf_range(-30.0, 30.0), randf_range(-26.0, -14.0)),
			DUST_TTL, 1.5, 4.0)


## A jump leaves the floor: one low puff kicked out behind, `facing` away.
func take_off(at: Vector2, facing: int) -> void:
	_add(Kind.DUST, at, Vector2(-24.0 * facing, -8.0), STEP_TTL, 1.0, 3.5, true)


## A jump lands: a puff to each side, wider the harder it came down. Small
## beside a roll's or a dive kick's, because it happens ten times as often and
## must never be what the eye goes to.
func jump_landing(at: Vector2, weight: float) -> void:
	for side: float in [-1.0, 1.0]:
		_add(Kind.DUST, at + Vector2(side * 3.0, 0.0),
			Vector2(side * lerpf(18.0, 42.0, weight), -9.0), STEP_TTL,
			1.2, lerpf(2.5, 5.0, weight), true)


## The figure has moved by `moved` since the last look. A jump's dust stays on
## the stone it was raised from: a runner lands at two pixels a frame, and dust
## that kept up with them read as smoke off their boots.
func carry(moved: Vector2) -> void:
	for p: Dictionary in _live:
		if bool(p["stays"]):
			p["p"] = (p["p"] as Vector2) - moved


## Two blades met: sparks thrown off the blade's tip, falling as they go.
func clash_spray(at: Vector2) -> void:
	for i: int in 10:
		var angle := randf_range(-PI * 0.95, -PI * 0.05)
		var speed := randf_range(60.0, 190.0)
		_add(Kind.SPARK, at, Vector2(cos(angle), sin(angle)) * speed, SPARK_TTL, 3.0, 0.0)


## The blade's path during a thrust: a stroke from where the tip was to where it
## is now, bright at the tip and gone within a few frames.
func trail(from: Vector2, to: Vector2) -> void:
	_add(Kind.TRAIL, from, to - from, TRAIL_TTL, 1.0, 0.0)


## A foe is struck down: a flare where the blow lands, a burst of sparks off the
## body, and dust kicked up as it hits the floor.
func hit_burst(at: Vector2) -> void:
	_add(Kind.FLARE, at + Vector2(0.0, -10.0), Vector2.ZERO, FLARE_TTL, 3.0, 7.0)
	for i: int in 6:
		var angle := randf_range(-PI * 0.9, -PI * 0.1)
		var speed := randf_range(80.0, 170.0)
		_add(Kind.SPARK, at + Vector2(0.0, -10.0), Vector2(cos(angle), sin(angle)) * speed,
			SPARK_TTL, 3.0, 0.0)
	for side: float in [-1.0, 1.0]:
		_add(Kind.RING, at, Vector2(side * 30.0, 0.0), DUST_TTL, 2.0, 11.0)


## A fighter falls: a long slow thud of dust and a shower of sparks, bigger than
## a hit.
func death_burst(at: Vector2) -> void:
	_add(Kind.FLARE, at + Vector2(0.0, -8.0), Vector2.ZERO, 0.3, 4.0, 9.0)
	for i: int in 12:
		var angle := randf_range(-PI * 0.95, -PI * 0.05)
		var speed := randf_range(60.0, 220.0)
		_add(Kind.SPARK, at + Vector2(0.0, -8.0), Vector2(cos(angle), sin(angle)) * speed,
			SPARK_TTL * 1.3, 3.0, 0.0)
	for i: int in 6:
		_add(Kind.DUST, at + Vector2(randf_range(-8.0, 8.0), 0.0),
			Vector2(randf_range(-30.0, 30.0), randf_range(-30.0, -10.0)),
			DUST_TTL * 1.4, 3.0, 8.0)


## The heel meets the floor: a white flare at the contact, and a thud of dust
## that swells, rises a little and drifts off.
func dive_impact(at: Vector2) -> void:
	_add(Kind.FLARE, at, Vector2.ZERO, FLARE_TTL, 4.0, 9.0)
	for side: float in [-1.0, 1.0]:
		_add(Kind.RING, at, Vector2(side * 22.0, 0.0), DUST_TTL, 2.0, 9.0)
	for i: int in 4:
		_add(Kind.DUST, at + Vector2(randf_range(-5.0, 5.0), 0.0),
			Vector2(randf_range(-16.0, 16.0), randf_range(-22.0, -10.0)),
			DUST_TTL, 2.0, 5.0)


func _add(kind: int, at: Vector2, velocity: Vector2, ttl: float,
		size_from: float, size_to: float, stays: bool = false) -> void:
	if _live.size() >= MAX_LIVE:
		_live.pop_front()
	_live.append({
		"kind": kind, "p": at, "v": velocity, "age": 0.0, "ttl": ttl,
		"from": size_from, "to": size_to, "stays": stays,
	})


## Draws every live effect onto `canvas`, a CanvasItem in the figure's space.
func draw(canvas: CanvasItem) -> void:
	for p: Dictionary in _live:
		var t := float(p["age"]) / float(p["ttl"])
		match int(p["kind"]):
			Kind.DUST:
				_draw_dust(canvas, p, t)
			Kind.RING:
				_draw_ring(canvas, p, t)
			Kind.SPARK:
				_draw_spark(canvas, p, t)
			Kind.FLARE:
				_draw_flare(canvas, p, t)
			Kind.TRAIL:
				_draw_trail(canvas, p, t)


## A puff of dust: three overlapping discs, a warm lit core on a darker body,
## so it reads as a soft cloud rather than a flat dot. It swells and thins.
func _draw_dust(canvas: CanvasItem, p: Dictionary, t: float) -> void:
	var at: Vector2 = p["p"]
	var r := lerpf(float(p["from"]), float(p["to"]), _ease_out(t))
	var fade := (1.0 - t) * (1.0 - t)
	var body := Palette.with_alpha(Palette.mid, fade * 0.45)
	var lit := Palette.with_alpha(Palette.light_warm, fade * 0.6)
	canvas.draw_circle(at, r, body)
	canvas.draw_circle(at + Vector2(-r * 0.3, -r * 0.3), r * 0.6, lit)
	canvas.draw_circle(at + Vector2(r * 0.35, r * 0.1), r * 0.45, body)


## A ring of dust lying on the floor: a flat arc that runs out from the feet,
## bright at its front edge and thinning behind it, drawn twice for a glow.
func _draw_ring(canvas: CanvasItem, p: Dictionary, t: float) -> void:
	var at: Vector2 = p["p"]
	var reach := lerpf(float(p["from"]), float(p["to"]), _ease_out(t))
	var fade := 1.0 - t
	var points := PackedVector2Array()
	for i: int in 13:
		var k := float(i) / 12.0
		points.append(Vector2(at.x + (k * 2.0 - 1.0) * reach,
			at.y - sin(k * PI) * reach * 0.22))
	canvas.draw_polyline(points, Palette.with_alpha(Palette.mid, fade * 0.35), 2.0)
	canvas.draw_polyline(points, Palette.with_alpha(Palette.light_soft, fade * 0.85), 1.0)


## A spark: a short streak along its way, hottest at birth and cooling to amber
## as it falls. Its length follows its speed, so a fast one is a line, not a dot.
func _draw_spark(canvas: CanvasItem, p: Dictionary, t: float) -> void:
	var at: Vector2 = p["p"]
	var v: Vector2 = p["v"]
	var tail := at - v.normalized() * clampf(v.length() * 0.02, 1.0, 3.0)
	# Opaque colours, not alpha: alpha over the dusk turns a spark brown.
	var hot := Palette.light_soft if t < 0.4 else Palette.light_warm
	if t > 0.7:
		hot = Palette.shadow_warm
	canvas.draw_line(tail, at, hot, 1.0)
	if t < 0.25:
		canvas.draw_circle(at, 1.0, Palette.with_alpha(Palette.paper, 1.0 - t * 4.0))


## The flash where a heel meets stone: a glow, a white core, long rays and a
## ring that opens out and is gone.
func _draw_flare(canvas: CanvasItem, p: Dictionary, t: float) -> void:
	var at: Vector2 = p["p"]
	var size := lerpf(float(p["from"]), float(p["to"]), _ease_out(t))
	var alpha := 1.0 - t
	canvas.draw_circle(at, size * 1.2, Palette.with_alpha(Palette.light_warm, alpha * 0.12))
	canvas.draw_arc(at, size * (0.8 + t), PI, TAU, 12,
		Palette.with_alpha(Palette.light_soft, alpha * 0.7), 1.0)
	canvas.draw_circle(at, size * 0.45, Palette.with_alpha(Palette.paper, alpha))
	for ray: Vector2 in [Vector2(1, 0), Vector2(0, 1), Vector2(0.7, -0.7), Vector2(0.7, 0.7)]:
		var len := size * (1.0 if absf(ray.y) < 0.01 or absf(ray.x) < 0.01 else 0.6)
		canvas.draw_line(at - ray * len, at + ray * len,
			Palette.with_alpha(Palette.light_soft, alpha), 1.0)


func _draw_trail(canvas: CanvasItem, p: Dictionary, t: float) -> void:
	var from: Vector2 = p["p"]
	var to := from + (p["v"] as Vector2)
	# A faint halo, and an opaque core that cools: alpha alone turns it brown.
	canvas.draw_line(from, to, Palette.with_alpha(Palette.mid, (1.0 - t) * 0.25), 3.0)
	var core := Palette.paper if t < 0.5 else Palette.light_soft
	canvas.draw_line(from, to, core, 1.0)


func _ease_out(t: float) -> float:
	return 1.0 - (1.0 - t) * (1.0 - t)
