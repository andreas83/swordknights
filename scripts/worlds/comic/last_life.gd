class_name LastLife
extends PageLife
## The desk of the man who drew the others, behind the way to his page: much too large, flat,
## and in the one tone he is in himself.
##
## The five pages are pinned up over it, each with somebody the size of a comma going across
## it. Then there is a jar of pencils, a cup that has been cold since the third page and steams
## for the look of it, a lamp, a clock, a calendar with the days crossed out, and what he has
## thrown away. It all jumps a little when something heavy comes down.
##
## On his own page there is nothing but crumbs of rubber: there the hand is what one looks at.

## From one thing to the next, in pixels.
const APART := 176.0
const FROM := 96.0
const THINGS: Array[String] = ["page0", "jar", "page1", "lamp", "page2", "cup", "waste", "calendar",
	"page3", "clock", "bottle", "page4", "carrot"]
const CRUMBS := 14

## {kind, at}
var _things: Array[Dictionary] = []
var _arena := 0.0
var _floor := 0.0
var _soft := Color.WHITE
var _line := Color.BLACK
var _base := Color.WHITE


func set_up() -> void:
	var data := design.level.data
	for mark: Dictionary in data.entities:
		if String(mark["kind"]) == "pen_hand":
			var hand: Vector2i = mark["cell"]
			_floor = (hand.y + 1) * TILE
			var x := hand.x
			while x > 0 and not data.is_solid(x, hand.y):
				x -= 1
			_arena = (x + 1) * TILE
	var i := 0
	while FROM + APART * i < _arena - 90.0:
		var x := FROM + APART * i
		_things.append({"kind": THINGS[i % THINGS.size()], "at": Vector2(x, _ground(x))})
		i += 1


## The floor there, or the nearer side of a gutter.
func _ground(x: float) -> float:
	var data := design.level.data
	var best := data.rows
	for off: int in range(-3, 4):
		var column := clampi(int(x / TILE) + off, 0, data.cols - 1)
		for y: int in range(3, data.rows):
			if data.is_solid(column, y) and not data.is_solid(column, y - 1):
				best = mini(best, y)
				break
	return best * TILE


func dust() -> Array[Color]:
	return [Palette.paper, Palette.ink]


func play() -> void:
	var his := page as LastPage
	_base = his.tone("base")
	_line = his.tone("him")
	_soft = _base.lerp(_line, 0.4)
	for thing: Dictionary in _things:
		var at: Vector2 = thing["at"]
		if not shows(at, 170.0):
			continue
		if since_thud < 0.5:
			at.y -= 5.0 * absf(sin(since_thud * TAU * 2.0)) * (1.0 - since_thud * 2.0)
		var stirred := stir(at)
		var kind := String(thing["kind"])
		if kind.begins_with("page"):
			_play_page(at - Vector2(0.0, 74.0), int(kind.right(1)), stirred)
			continue
		match kind:
			"jar":
				_play_jar(at, stirred)
			"lamp":
				_play_lamp(at, stirred)
			"cup":
				_play_cup(at)
			"waste":
				_play_waste(at, stirred)
			"calendar":
				_play_calendar(at - Vector2(0.0, 74.0))
			"clock":
				_play_clock(at - Vector2(0.0, 78.0), stirred)
			"bottle":
				_play_bottle(at)
			"carrot":
				_play_carrot(at)
	if seen.end.x > _arena:
		_play_crumbs()


## --- pinned up ----------------------------------------------------------------------

## One of the five, a hand high, and he is still on his way across it.
func _play_page(at: Vector2, no: int, stirred: float) -> void:
	var lean := Transform2D(0.05 * sin(no * 2.0) + 0.02 * sin(seconds() + no) + 0.16 * stirred
		* sin(seconds() * 9.0), at - Vector2(0.0, 44.0))
	var sheet := lean * from_foot(Vector2.ZERO, [-31, 0, 31, 0, 31, 84, -31, 84])
	poly(lean * from_foot(Vector2(3.0, 3.0), [-31, 0, 31, 0, 31, 84, -31, 84]), _soft)
	poly(sheet, _base.lerp(Palette.paper, 0.72))
	outline(sheet, _line, 1.2)
	var boxes: Array[Rect2] = []
	match no:
		0:
			for row: int in 3:
				var cut := [24.0, 34.0, 18.0][row] as float
				boxes.append(Rect2(-26.0, 6.0 + 25.0 * row, cut, 21.0))
				boxes.append(Rect2(-23.0 + cut, 6.0 + 25.0 * row, 49.0 - cut, 21.0))
		1:
			for row: int in 5:
				boxes.append(Rect2(-26.0, 6.0 + 15.0 * row, 52.0, 11.0))
		2:
			boxes.append(Rect2(-14.0, 6.0, 28.0, 72.0))
		3:
			boxes.append(Rect2(-26.0, 26.0, 52.0, 34.0))
		_:
			for i: int in 4:
				boxes.append(Rect2(-26.0 + 26.0 * (i % 2), 6.0 + 37.0 * (i / 2), 23.0, 33.0))
	for i: int in boxes.size():
		var box := boxes[i]
		if (i + no) % 2 == 0:
			poly(lean * PackedVector2Array([box.position, Vector2(box.end.x, box.position.y), box.end,
				Vector2(box.position.x, box.end.y)]), Color(_soft, 0.8))
		outline(lean * PackedVector2Array([box.position, Vector2(box.end.x, box.position.y), box.end,
			Vector2(box.position.x, box.end.y)]), _line, 0.8)
	var t := fposmod(seconds() * 0.22 + no * 0.13, 1.0)
	var on := boxes[int(t * boxes.size())]
	var part := fposmod(t * boxes.size(), 1.0)
	var him := Vector2(lerpf(on.position.x + 3.0, on.end.x - 3.0, part), on.end.y - 2.0)
	if no == 2:
		him = Vector2(6.0 * sin(t * 40.0), lerpf(on.end.y, on.position.y + 6.0, part))
	elif no == 4:
		him.x = lerpf(on.end.x - 3.0, on.position.x + 3.0, part)
	line(lean * him, lean * (him - Vector2(0.0, 4.0 + float(step % 2))), _line, 2.2)
	disc(self, lean * Vector2(0.0, 3.0), 2.6, _line, 10)


func _play_calendar(at: Vector2) -> void:
	var top := at - Vector2(0.0, 40.0)
	rect(Rect2(top + Vector2(-34.0, 0.0), Vector2(68.0, 66.0)), _base.lerp(Palette.paper, 0.6))
	rect(Rect2(top + Vector2(-34.0, 0.0), Vector2(68.0, 11.0)), _line)
	outline(from_foot(top, [-34, 0, 34, 0, 34, 66, -34, 66]), _line, 1.2)
	var crossed := 11 + int(seconds() * 0.12) % 8
	for i: int in 20:
		var mid := top + Vector2(-25.0 + 12.5 * (i % 5), 19.0 + 12.0 * (i / 5))
		if i < crossed:
			line(mid - Vector2(3.4, 3.4), mid + Vector2(3.4, 3.4), _line, 1.3)
			line(mid + Vector2(-3.4, 3.4), mid + Vector2(3.4, -3.4), _line, 1.3)
		else:
			dab(mid, Vector2(1.4, 1.4), _soft)
	outline(ring(top + Vector2(25.0, 55.0), 6.6, 14), _line, 1.6)


## It is always five to.
func _play_clock(at: Vector2, stirred: float) -> void:
	disc(self, at, 34.0, _line, 32)
	disc(self, at, 30.0, _base.lerp(Palette.paper, 0.6), 32)
	for i: int in 12:
		var out := Vector2.from_angle(TAU * i / 12.0)
		line(at + out * 24.0, at + out * 28.0, _line, 2.0 if i % 3 == 0 else 1.0)
	var tick := floorf(seconds() * (1.0 + 5.0 * stirred))
	line(at, at + Vector2.from_angle(-PI * 0.5 - TAU / 12.0) * 21.0, _line, 2.4)
	line(at, at + Vector2.from_angle(-PI * 0.5 - TAU / 72.0) * 14.0, _line, 3.4)
	line(at, at + Vector2.from_angle(TAU * (56.0 + 0.7 * fposmod(tick, 2.0)) / 60.0 - PI * 0.5) * 25.0,
		_soft, 1.2)
	disc(self, at, 2.6, _line, 10)


## --- standing about ---------------------------------------------------------------

func _play_jar(foot: Vector2, stirred: float) -> void:
	for i: int in 6:
		var lean := -0.34 + 0.13 * i + (0.02 + 0.09 * stirred) * sin(seconds() * (1.2 + 7.0 * stirred)
			+ i * 2.0)
		var out := Vector2.from_angle(-PI * 0.5 + lean)
		var from := foot + Vector2(-13.0 + 5.2 * i, -34.0)
		var long := 48.0 + 21.0 * chance(i * 1.9)
		var tone := _line if i % 2 == 0 else _soft
		line(from, from + out * long, tone, 5.4)
		var side := out.orthogonal() * 2.7
		poly(PackedVector2Array([from + out * long - side, from + out * (long + 9.0),
			from + out * long + side]),
			_line if i % 3 else _soft)
	rect(Rect2(foot + Vector2(-23.0, -46.0), Vector2(46.0, 46.0)), _soft)
	rect(Rect2(foot + Vector2(-26.0, -49.0), Vector2(52.0, 6.0)), _line)
	rect(Rect2(foot + Vector2(-23.0, -30.0), Vector2(46.0, 4.0)), _line)


func _play_lamp(foot: Vector2, stirred: float) -> void:
	var nod := 3.0 * sin(seconds() * 0.7) + 9.0 * stirred * sin(seconds() * 8.0)
	var elbow := foot + Vector2(-30.0, -62.0)
	var head := foot + Vector2(18.0, -104.0 + nod)
	poly(PackedVector2Array([head + Vector2(-2.0, 13.0), head + Vector2(30.0, 3.0),
		foot + Vector2(92.0, 0.0),
		foot + Vector2(8.0, 0.0)]), Color(Palette.paper, 0.2 + 0.03 * sin(step * 1.7)))
	line(foot + Vector2(-8.0, -4.0), elbow, _line, 4.0)
	line(elbow, head, _line, 4.0)
	disc(self, elbow, 5.0, _line, 12)
	poly(from_foot(head, [-10, 2, 2, -14, 17, -12, 34, 2, -4, 16]), _line)
	poly(from_foot(foot, [-28, 0, -24, -8, 10, -8, 14, 0]), _line)


func _play_cup(foot: Vector2) -> void:
	outline(ring(foot + Vector2(28.0, -22.0), 11.0, 16), _line, 5.0)
	poly(from_foot(foot, [-22, 0, -27, -42, 27, -42, 22, 0]), _soft)
	poly(from_foot(foot, [-25.8, -32, -27, -42, 27, -42, 25.8, -32]), _line)
	for i: int in 3:
		var curl := PackedVector2Array()
		for j: int in 7:
			curl.append(foot + Vector2(-12.0 + 12.0 * i + 4.0 * sin(j * 0.9 - seconds() * 2.2 + i),
				-48.0 - 7.0 * j))
		path(curl, Color(_line, 0.55), 1.8)


## Page seven, in several versions. Now and then one falls off the heap.
func _play_waste(foot: Vector2, stirred: float) -> void:
	for i: int in 6:
		var at := foot + Vector2([-30.0, -8.0, 14.0, 34.0, -18.0, 5.0][i],
			[-10.0, -11.0, -10.0, -9.0, -27.0,
			-28.0][i])
		if i == 5:
			var t := clampf(fposmod(seconds(), 9.0) - 6.5 + 2.0 * stirred, 0.0, 1.0)
			at += Vector2(46.0 * t, 19.0 * t * t)
		_ball(at, 11.0 + 2.0 * chance(i), i + (seconds() if i == 5 else 0.0))


func _ball(at: Vector2, r: float, turn: float) -> void:
	var edge := PackedVector2Array()
	for i: int in 9:
		edge.append(at + Vector2.from_angle(TAU * i / 9.0 + turn) * r * (0.82 + 0.3 * chance(i * 2.7)))
	poly(edge, _base.lerp(Palette.paper, 0.55))
	outline(edge, _line, 1.2)
	line(edge[0], at, _line, 0.8)
	line(at, edge[3], _line, 0.8)
	line(at, edge[6], _line, 0.8)


func _play_bottle(foot: Vector2) -> void:
	poly(from_foot(foot, [-27, 0, -29, -30, -13, -42, 13, -42, 29, -30, 27, 0]), _line)
	rect(Rect2(foot + Vector2(-11.0, -53.0), Vector2(22.0, 12.0)), _soft)
	rect(Rect2(foot + Vector2(-19.0, -26.0), Vector2(38.0, 16.0)), _base.lerp(Palette.paper, 0.6))
	var t := fposmod(seconds() * 0.5, 1.0)
	var lip := foot + Vector2(29.0, -30.0)
	path(PackedVector2Array([foot + Vector2(12.0, -42.0), lip, lip + Vector2(0.0, 12.0)]), _line, 3.0)
	dab(lip + Vector2(0.6, 12.0 + 18.0 * t * t), Vector2(2.4, 3.4) * (0.6 + 0.4 * t), _line)
	dab(foot + Vector2(30.0, -1.6), Vector2(9.0 + 2.0 * t, 1.8), _line)


## His lunch.
func _play_carrot(foot: Vector2) -> void:
	dab(foot + Vector2(0.0, -4.0), Vector2(46.0, 5.0), _line)
	dab(foot + Vector2(0.0, -7.0), Vector2(40.0, 4.0), _soft)
	poly(from_foot(foot, [-26, -13, 6, -23, 12, -21, 9, -17, 13, -14, 9, -10, 4, -8]), _line)
	for i: int in 3:
		line(foot + Vector2(-26.0, -13.0), foot + Vector2(-40.0 - 3.0 * i, -24.0 + 9.0 * i
			+ 1.5 * sin(seconds() + i)), _soft, 2.6)


## What the rubber has left, along the foot of the page. It hops under the hand.
func _play_crumbs() -> void:
	var hop := maxf(0.0, 1.0 - since_thud * 2.0)
	for i: int in CRUMBS:
		var x := _arena + 20.0 + (design.level.world_size().x - _arena - 40.0) * chance(i * 1.3)
		var at := Vector2(x, _floor - 1.6 - 9.0 * hop * chance(i * 5.0) * absf(sin(since_thud * 9.0 + i)))
		dab(at, Vector2(2.4 + chance(i), 1.2), _soft)
