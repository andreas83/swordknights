class_name InkMotes
extends WetInk
## The small loose things of a sheet: needles, leaves, grit, drops, snow. Thrown up by
## whatever happens -- somebody falls, somebody lands, the wind blows -- they come down again
## and are gone. One draw call, however many there are, and never more than MOST.
##
## Presentation only: they pass through stone and nobody feels them.

const MOST := 90

## What pulls them sideways, in units a second.
var wind := 0.0

## {at, v, age, life, long, wide, tone, fall, drag, spin}
var _loose: Array[Dictionary] = []
var _random := RandomNumberGenerator.new()


func _init() -> void:
	_random.seed = 4242


func count() -> int:
	return _loose.size()


## `how`: life, long, wide, fall (pull down), drag (share of speed lost a second), spread
## (Vector2: half the box they start in), speed (Vector2: half the range sideways, most up).
func throw(at: Vector2, many: int, tone: Color, how: Dictionary) -> void:
	var spread: Vector2 = how.get("spread", Vector2(6.0, 1.0))
	var speed: Vector2 = how.get("speed", Vector2(30.0, 40.0))
	for i: int in many:
		if _loose.size() >= MOST:
			_loose.pop_front()
		_loose.append({
			"at": at + Vector2(_random.randf_range(-spread.x, spread.x),
				_random.randf_range(-spread.y, spread.y)),
			"v": Vector2(_random.randf_range(-speed.x, speed.x), -speed.y * _random.randf()),
			"age": 0.0,
			"life": float(how.get("life", 1.0)) * _random.randf_range(0.6, 1.0),
			"long": float(how.get("long", 2.0)) * _random.randf_range(0.6, 1.1),
			"wide": float(how.get("wide", 1.0)),
			"tone": tone,
			"fall": float(how.get("fall", 200.0)),
			"drag": float(how.get("drag", 0.5)),
			"spin": _random.randf_range(-5.0, 5.0),
		})


func _process(delta: float) -> void:
	if _loose.is_empty() and shapes() == 0:
		return
	wipe()
	var left: Array[Dictionary] = []
	for mote: Dictionary in _loose:
		mote["age"] += delta
		var t := float(mote["age"]) / float(mote["life"])
		if t >= 1.0:
			continue
		var v: Vector2 = mote["v"]
		v *= maxf(0.0, 1.0 - float(mote["drag"]) * delta)
		v.y += float(mote["fall"]) * delta
		mote["v"] = v
		mote["at"] += (v + Vector2(wind, 0.0)) * delta
		left.append(mote)
		var tone: Color = mote["tone"]
		tone.a *= 1.0 - t * t
		var along := Vector2.from_angle(float(mote["spin"]) * (1.0 + float(mote["age"]))) \
			* float(mote["long"]) * 0.5
		leaf(mote["at"] - along, mote["at"] + along, mote["wide"], tone)
	_loose = left
