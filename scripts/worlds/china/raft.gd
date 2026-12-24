class_name Raft
extends Carrier
## A bamboo raft on a slow river: it lies at its bank until somebody steps on it, pushes off
## half a second later, and takes him along its way to the other end. Empty, it drifts home.
##
## Whatever hangs low over the water does not wait for him. A bridge a body's height over
## the raft passes over a crouched man, stops a standing one while the raft goes on without
## him, and can be hopped onto and walked over: three answers, and all three are visible
## from the bank.
##
## `;! mark = raft wide=4` on every cell of its way, drawn in the row of the floor. `from=right`
## for one that lies at the right end. `flow=1` for one the current takes to and fro whether
## or not anybody is on it.
##
## The proof takes all of its way for a one-way floor: whoever waits has it under him
## at every cell of it, sooner or later, and it always comes back.

const SPEED := 50.0
const PUSH_OFF := 30
## Frames it waits empty before it goes home, and at either end of a flow.
const WAIT_EMPTY := 100
const WAIT_FLOWING := 80

var wide := 4
## 0 at the end it lies at, 1 at the other.
var stop := 0
var moving := false

var _from_right := false
var _flows := false
var _ridden := 0
var _idle := 0
## Nobody has got off since it arrived: a rider who stands still is not taken back.
var _fresh := true
var _aboard := false
## The end he got on at, or the one it had come from.
var _boarded := 0


func _setup() -> void:
	wide = int(params.get("wide", 4))
	_from_right = String(params.get("from", "left")) == "right"
	_flows = String(params.get("flow", "")) != ""
	span = wide * TILE
	top_left = Vector2(_x_of(0), cells[0].y * TILE)
	build_plank()


static func reach(mark: Dictionary, model: ReachModel) -> void:
	model.fixed_cells(Mechanism.mark_cells(mark), Tiles.Kind.PLATFORM)


## Where the raft's left edge is at `end`.
func _x_of(end: int) -> float:
	var over := path()
	return over.position.x if (end == 0) != _from_right else over.end.x - span


func is_under_way() -> bool:
	return _aboard and (moving or stop == _boarded)


func meet(contact: Contact) -> void:
	var was := _aboard
	_aboard = carries(contact)
	if _aboard and not was:
		_boarded = 1 - stop if moving else stop
	if not moving:
		_rest()
	if not moving:
		return
	var goal := _x_of(stop)
	travel(Vector2(move_toward(top_left.x, goal, SPEED / 60.0), top_left.y), contact)
	if is_equal_approx(top_left.x, goal):
		moving = false
		_ridden = 0
		_idle = 0
		_fresh = false


func _rest() -> void:
	if not _aboard:
		_fresh = true
		_ridden = 0
	elif _fresh:
		_ridden += 1
	if not _aboard or _flows:
		_idle += 1
	if _flows:
		if _idle >= WAIT_FLOWING:
			_push_off()
	elif _ridden >= PUSH_OFF or (stop == 1 and _idle >= WAIT_EMPTY):
		_push_off()


func _push_off() -> void:
	stop = 1 - stop
	moving = true
	cue.emit(&"cloth", {"pitch": 0.6, "volume_db": -10.0})


## Seven stems side by side, seen from the side: one long stroke and its ends, two lashings,
## and what it does to the water.
func _draw() -> void:
	var at := top_left - position
	for i: int in 3:
		var stem := PackedVector2Array()
		for k: int in 9:
			stem.append(at + Vector2(lerpf(-3.0 + i, span + 4.0 - 2.0 * i, k / 8.0),
				1.3 + 2.5 * i + 0.35 * sin(k * 1.7 + i * 2.0)))
		draw_polyline(stem, Palette.ink if i == 0 else Palette.shadow_deep, 2.4)
	for i: int in wide - 1:
		var x := at.x + (i + 1) * TILE + 1.0
		draw_line(Vector2(x, 0.2), Vector2(x - 1.0, 7.6), Palette.paper, 0.8)
