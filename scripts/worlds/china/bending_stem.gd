class_name BendingStem
extends Carrier
## A stem of bamboo that takes his weight: whoever stands in its crown is let down in an arc
## to the far side of the ravine, and it whips back up when he steps off.
##
## Nothing about it is timed against him. It gives as soon as somebody is on it, slowly at
## first, stays down for as long as he stands there and is up again a second and a half after
## he has gone. What it asks is to be believed: the crown looks like the end of the way
## and is the beginning of it. A red ribbon hangs from every stem that holds.
##
## `;! mark = stem bend=right reach=9 drop=3` on the two cells of the crown. `reach` and
## `drop` are how many cells over and down it lets him.
##
## The proof takes the crown and a stair of one-way floors along the arc: riding it is
## stepping down that stair, and it always comes back for the next one (Raft has the same
## argument). The stair has to be out of a hop's reach from anywhere but the crown, which
## tests/unit/test_china_bamboo.gd asks of the level by taking the stems away.

## Frames of weight before it gives, and frames of no weight before it goes back.
const GIVE := 16
const LINGER := 24
## Frames the whole bend takes: so many, and so many more a cell.
const BEND_FRAMES := 44.0
const BEND_PER_CELL := 6.0
const BACK := 1.7

## 0 upright, 1 let down.
var bent := 0.0
## The ribbon's red, from whoever paints this world.
var ribbon := Color.TRANSPARENT

var _way := 1.0
var _over := 9
var _down := 3
var _held := 0
var _left := 0
var _aboard := false
var _home := Vector2.ZERO
var _root := Vector2.ZERO
## What is left of the whip when it is back.
var _shiver := 0.0
var _seconds := 0.0


func _setup() -> void:
	_way = -1.0 if String(params.get("bend", "right")) == "left" else 1.0
	_over = int(params.get("reach", 9))
	_down = int(params.get("drop", 3))
	span = cells.size() * TILE
	_home = Vector2(cells[0]) * TILE
	top_left = _home
	var foot := cells[0]
	while foot.y < level.data.rows - 1 and not level.data.is_solid(foot.x, foot.y):
		foot.y += 1
	_root = Vector2(_home.x + span * 0.5, foot.y * TILE + 3.0) - position
	build_plank()


static func reach(mark: Dictionary, model: ReachModel) -> void:
	model.fixed_cells(along(mark), Tiles.Kind.PLATFORM)


## Every cell the crown is over on its way.
static func along(mark: Dictionary) -> Array[Vector2i]:
	var own := Mechanism.mark_cells(mark)
	var given: Dictionary = mark["params"]
	var way := -1 if String(given.get("bend", "right")) == "left" else 1
	var over := int(given.get("reach", 9))
	var out: Array[Vector2i] = []
	for step: int in over + 1:
		var t := float(step) / over
		var down := roundi(int(given.get("drop", 3)) * (1.0 - sqrt(1.0 - t * t)))
		for cell: Vector2i in own:
			var at := cell + Vector2i(step * way, down)
			if not out.has(at):
				out.append(at)
	return out


func is_under_way() -> bool:
	return _aboard and bent < 1.0


func meet(contact: Contact) -> void:
	_seconds += 1.0 / 60.0
	_aboard = carries(contact)
	_held = _held + 1 if _aboard else 0
	_left = 0 if _aboard else _left + 1
	var pace := 1.0 / (BEND_FRAMES + BEND_PER_CELL * _over)
	var was := bent
	if _held > GIVE:
		bent = minf(1.0, bent + pace)
	elif _left > LINGER:
		bent = maxf(0.0, bent - pace * BACK)
	if bent != was:
		if was == 0.0:
			cue.emit(&"cloth", {"pitch": 0.45, "volume_db": -7.0})
		if bent == 0.0:
			_shiver = 1.0
			cue.emit(&"cloth", {"pitch": 1.5, "volume_db": -12.0})
		travel(_at(bent), contact)
	elif _shiver > 0.0 or _aboard:
		queue_redraw()
	_shiver = maxf(0.0, _shiver - 0.02)


## Where the crown is when it is `much` bent: slow, fast, slow, round its foot.
func _at(much: float) -> Vector2:
	var t := smoothstep(0.0, 1.0, much)
	return _home + Vector2(_way * _over * TILE * sin(t * PI * 0.5),
		_down * TILE * (1.0 - cos(t * PI * 0.5)))


## The stem from its foot to its crown, jointed; the crown, with leaves under whoever stands
## there; and the ribbon.
func _draw() -> void:
	var at := top_left - position
	var tip := at + Vector2(span * 0.5, 4.0)
	tip.x += sin(_seconds * 26.0) * 2.4 * _shiver
	var tall := absf(_root.y - (_home.y - position.y))
	var through := Vector2(_root.x, _root.y - tall * (0.62 + 0.5 * bent))
	var last := _root
	var many := 15
	for i: int in many:
		var t := float(i + 1) / many
		var here := _root.lerp(through, t).lerp(through.lerp(tip, t), t)
		var way := (here - last).normalized()
		var side := Vector2(-way.y, way.x)
		var wide := lerpf(4.6, 2.6, t)
		draw_line(last + way * 0.7, here, Palette.ink, wide)
		draw_line(here - side * wide * 0.72, here + side * wide * 0.72, Palette.ink, 1.1)
		last = here
	draw_line(at + Vector2(-2.0, 1.4), at + Vector2(span + 2.0, 1.4), Palette.ink, 2.6)
	for i: int in 13:
		var luck := ChinaSheet.die(i * 3.7 + _home.x)
		var from := at + Vector2(span * (float(i) + 0.5) / 13.0, 2.0)
		var leaf := Vector2((luck - 0.5) * 20.0 - _way * bent * 5.0, 6.0 + 9.0 * luck)
		leaf.x += sin(_seconds * 1.7 + i) * 0.7
		var across := Vector2(-leaf.y, leaf.x).normalized() * 1.5
		draw_colored_polygon(PackedVector2Array([from, from + leaf * 0.4 + across,
			from + leaf, from + leaf * 0.4 - across]), Palette.ink)
	var tail := at + Vector2(span * 0.5 - _way * 9.0, 3.0)
	for i: int in 2:
		var line := PackedVector2Array()
		for k: int in 6:
			line.append(tail + Vector2(sin(_seconds * 2.2 + k * 0.8 + i) * 0.5 * k
				- _way * bent * k * 1.2 + i * 2.0, k * (3.6 - i * 0.7)))
		draw_polyline(line, ribbon, 1.9)
