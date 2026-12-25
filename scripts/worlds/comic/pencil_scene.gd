class_name PencilScene
extends RefCounted
## The landscape on the unfinished page (PencilPage): each thing in it twice, as a pencil
## line that is always there and as a shape in colour that shows where the colour has run.

const TILE := 16.0
const FAR := WorldDesign.BACKDROP_Z
## A range of hills: over the ground in front of it, how tall, how wide, and where it starts.
const FAR_RANGE: Array[float] = [62.0, 15.0, 150.0, 0.3]
const MID_RANGE: Array[float] = [38.0, 12.0, 105.0, 1.9]
const NEAR_RANGE: Array[float] = [12.0, 9.0, 70.0, 4.1]

var _page: PencilPage
var _tones: Dictionary
var _size := Vector2.ZERO
var _paint: InkSheet
var _pencil: InkSheet


func _init(page: PencilPage, tones: Dictionary) -> void:
	_page = page
	_tones = tones
	_size = page.design.level.world_size()


func draw_all() -> void:
	_paint = _page.painted("Sky", FAR)
	for i: int in 12:
		_paint.rect(Rect2(-40.0, _size.y * i / 12.0, _size.x + 80.0, _size.y / 12.0 + 0.1),
			(_tones["sky_high"] as Color).lerp(_tones["sky_low"], i / 11.0))
	_paint = _page.painted("Land", FAR + 1)
	_pencil = InkSheet.one(_page.design, "Pencil", FAR + 2)
	_perspective()
	_sun(sun_at(_size), 28.0)
	_hills(FAR_RANGE, "hill_far")
	_hills(MID_RANGE, "hill_mid")
	_hills(NEAR_RANGE, "hill_near")
	for i: int in int(_size.x / 150.0):
		var x := 60.0 + 150.0 * i + 40.0 * sin(i * 2.7)
		match i % 4:
			0, 2:
				_tree(Vector2(x, _height(x, NEAR_RANGE) + 4.0), 15.0 + 5.0 * (i % 3))
			1:
				_cloud(Vector2(x, _height(x, FAR_RANGE) - 26.0 - 8.0 * (i % 3)))
			3:
				_house(Vector2(x, _height(x, MID_RANGE) + 8.0))


static func sun_at(size: Vector2) -> Vector2:
	return Vector2(size.x * 0.9, 56.0)


## Lines to a point that is not on the page: how one can tell he meant it.
func _perspective() -> void:
	var blue := Color(_tones["line"], 0.45)
	var far := Vector2(_size.x * 0.55, 120.0)
	for i: int in 22:
		var foot := Vector2(_size.x * i / 21.0, _size.y)
		_pencil.line(far.lerp(foot, 0.1), foot, blue, 0.6)
	_pencil.line(Vector2(0.0, 120.0), Vector2(_size.x, 120.0), blue, 0.7)
	for x: float in [1.0, _size.x - 1.0]:
		_pencil.line(Vector2(x, 0.0), Vector2(x, _size.y), blue, 0.8)


## The hills go up where the road does: a range that did not would be all there is to see
## from the low road and nothing from the high one.
func _height(x: float, range_of: Array[float]) -> float:
	var data := _page.design.level.data
	var middle := int(x / TILE)
	var sum := 0.0
	for off: int in range(-14, 15, 2):
		var column := clampi(middle + off, 0, data.cols - 1)
		var y := 0
		while y < data.rows - 1 and not data.is_solid(column, y):
			y += 1
		sum += y * TILE
	return sum / 15.0 - range_of[0] - range_of[1] * (sin(x / range_of[2] + range_of[3])
		+ 0.4 * sin(x / range_of[2] * 2.3 + range_of[3] * 2.0))


func _hills(range_of: Array[float], tone: String) -> void:
	var step := 12.0
	var last := Vector2(-20.0, _height(-20.0, range_of))
	while last.x < _size.x + 20.0:
		var next := Vector2(last.x + step, _height(last.x + step, range_of))
		_paint.piece(last, next, Vector2(next.x + 0.2, _size.y), Vector2(last.x, _size.y), _tones[tone])
		_pencil.line(last, next, _tones["line"], 1.1)
		if int(last.x / step) % 7 == 0:
			_pencil.line(last + Vector2(0.0, 5.0), last + Vector2(-9.0, 17.0),
				Color(_tones["line"], 0.6), 0.6)
		last = next


func _sun(at: Vector2, r: float) -> void:
	_paint.poly(_ring(at, r), _tones["sun"])
	_pencil.outline(_ring(at, r), _tones["line"], 1.0)
	_pencil.outline(_ring(at, r + 4.0), Color(_tones["line"], 0.5), 0.6)
	for i: int in 12:
		var out := Vector2.from_angle(TAU * i / 12.0)
		_pencil.line(at + out * (r + 9.0), at + out * (r + 18.0), _tones["line"], 0.9)


func _tree(foot: Vector2, r: float) -> void:
	var top := foot - Vector2(0.0, 26.0 + r)
	_paint.rect(Rect2(foot.x - 3.0, top.y, 6.0, foot.y - top.y), _tones["wood"])
	_paint.poly(_ring(top, r), _tones["leaf"])
	_paint.poly(_ring(top + Vector2(-r * 0.7, r * 0.5), r * 0.62), _tones["leaf"])
	_paint.poly(_ring(top + Vector2(r * 0.7, r * 0.45), r * 0.66), _tones["leaf"])
	var blue: Color = _tones["line"]
	_pencil.line(foot + Vector2(-3.0, 0.0), Vector2(foot.x - 3.0, top.y + r), blue, 1.0)
	_pencil.line(foot + Vector2(3.0, 0.0), Vector2(foot.x + 3.0, top.y + r), blue, 1.0)
	_pencil.outline(_ring(top, r), blue, 1.0)
	_pencil.outline(_ring(top + Vector2(-r * 0.7, r * 0.5), r * 0.62), Color(blue, 0.7), 0.8)
	_pencil.outline(_ring(top + Vector2(r * 0.7, r * 0.45), r * 0.66), Color(blue, 0.7), 0.8)


func _cloud(at: Vector2) -> void:
	for lump: Vector3 in [Vector3(-16.0, 3.0, 9.0), Vector3(-3.0, -3.0, 13.0),
			Vector3(13.0, 2.0, 10.0)]:
		_paint.poly(_ring(at + Vector2(lump.x, lump.y), lump.z), _tones["paper"])
		_pencil.outline(_ring(at + Vector2(lump.x, lump.y), lump.z), Color(_tones["line"], 0.8), 0.8)


func _house(foot: Vector2) -> void:
	var wall := PackedVector2Array([foot + Vector2(-16.0, 0.0), foot + Vector2(-16.0, -20.0),
		foot + Vector2(16.0, -20.0), foot + Vector2(16.0, 0.0)])
	var roof := PackedVector2Array([foot + Vector2(-20.0, -20.0), foot + Vector2(0.0, -36.0),
		foot + Vector2(20.0, -20.0)])
	var door := PackedVector2Array([foot + Vector2(-4.0, 0.0), foot + Vector2(-4.0, -12.0),
		foot + Vector2(4.0, -12.0), foot + Vector2(4.0, 0.0)])
	_paint.poly(wall, _tones["sky_low"])
	_paint.poly(roof, _tones["roof"])
	_paint.poly(door, _tones["wood"])
	for shape: PackedVector2Array in [wall, roof, door]:
		_pencil.outline(shape, _tones["line"], 1.0)
	_pencil.line(foot + Vector2(-26.0, -20.0), foot + Vector2(26.0, -20.0), Color(_tones["line"],
		0.5), 0.6)


func _ring(at: Vector2, r: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i: int in 26:
		out.append(at + Vector2.from_angle(TAU * i / 26.0) * r)
	return out
