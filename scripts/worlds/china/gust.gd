class_name Gust
extends Mechanism
## Wind across a stretch of a level, in beats: still, a warning, and then it blows.
##
## Three things make it fair. **It is seen before it is felt:** for TELL_TIME the grass
## lies down and the first strokes cross the page, and nothing pushes yet. **It is never
## strong enough to beat a run,** only to shorten a jump. **It leaves time:** what is
## between two blows is longer than the longest thing there is to do in one of these
## stretches, a bridge that falls behind him (tests/unit/test_world_china.gd measures the
## level against that). So the proof may ignore it: whoever waits crosses in still air.
##
## Down holds: a crouched man is not moved, nor is one who hangs. A man in the air is moved
## most. It moves him through Contact.blown and never touches his velocity, so his jump is
## the arc it always was, in air that is itself moving.
##
## `;! mark W gust way=left still=3.6` on a run of cells: it blows in all the columns of the run.

const STILL_TIME := 3.6
const TELL_TIME := 1.0
const BLOW_TIME := 1.3
## Units a second, on his feet and off them.
const PUSH_STANDING := 20.0
const PUSH_FLYING := 46.0
const MAX_STROKES := 26

enum Air { STILL, TELL, BLOW }

var air: Air = Air.STILL
var way := -1.0

var _still := STILL_TIME
var _clock := 0.0
var _seconds := 0.0


func _setup() -> void:
	way = 1.0 if String(params.get("way", "left")) == "right" else -1.0
	_still = float(params.get("still", STILL_TIME))
	air = Air.STILL
	_clock = 0.0


## The columns it blows in, all of their height.
func area() -> Rect2:
	var from := cells[0].x
	var to := cells[0].x
	for cell: Vector2i in cells:
		from = mini(from, cell.x)
		to = maxi(to, cell.x)
	return Rect2(from * TILE, -400.0, (to - from + 1) * TILE, level.world_size().y + 800.0)


## Time in which nothing pushes, from the end of one blow to the start of the next.
func calm() -> float:
	return _still + warn(TELL_TIME)


## How hard, 0 to 1, with the edges of a real one.
func strength() -> float:
	match air:
		Air.TELL:
			return 0.35 * clampf(_clock / warn(TELL_TIME), 0.0, 1.0)
		Air.BLOW:
			return minf(1.0, minf(_clock * 8.0, (BLOW_TIME - _clock) * 5.0))
	return 0.0


func _physics_process(delta: float) -> void:
	_clock += delta
	_seconds += delta
	match air:
		Air.STILL:
			if _clock >= _still:
				_turn(Air.TELL)
				cue.emit(&"cloth", {"pitch": 0.5, "volume_db": -8.0})
		Air.TELL:
			if _clock >= warn(TELL_TIME):
				_turn(Air.BLOW)
				cue.emit(&"cloth", {"pitch": 0.35, "volume_db": -2.0})
		Air.BLOW:
			if _clock >= BLOW_TIME:
				_turn(Air.STILL)
	queue_redraw()


func _turn(to: Air) -> void:
	air = to
	_clock = 0.0


func meet(contact: Contact) -> void:
	if air != Air.BLOW or not contact.alive or not contact.blown.is_valid():
		return
	if not area().has_point(contact.feet):
		return
	var speed := PUSH_STANDING if contact.grounded else PUSH_FLYING
	contact.blown.call(way * speed * strength() / 60.0)


## Long dry strokes, along the wind.
func _draw() -> void:
	var hard := strength()
	if hard <= 0.0:
		return
	var over := area()
	var middle := position
	for i: int in MAX_STROKES:
		var die := fposmod(sin(float(i) * 12.9898) * 43758.5, 1.0)
		var span := over.size.x + 120.0
		var x := fposmod(die * span + _seconds * way * (260.0 + 160.0 * die), span) - 60.0
		var y := float(cells[0].y) * TILE + 200.0 * fposmod(die * 7.3, 1.0)
		var from := Vector2(over.position.x + x, y) - middle
		var long := 18.0 + 40.0 * die
		var points := PackedVector2Array()
		for step: int in 7:
			var t := float(step) / 6.0
			points.append(from + Vector2(-way * long * t, sin(t * 4.0 + die * 9.0) * 2.0))
		draw_polyline(points, Palette.with_alpha(Palette.shadow, 0.5 * hard), 0.5 + die * 0.7)
