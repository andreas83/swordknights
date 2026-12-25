class_name PencilLife
extends PageLife
## What the unfinished page does while nobody is looking at it. It does it in pencil, and in
## colour once the colour has come (PencilPage.is_painted()).
##
## A mill turns, a kite pulls, the sun has a face and an opinion. Flowers come up where the
## ground has been painted and nowhere else, and butterflies come to them. Under the ground,
## where the paper is still bare, somebody has drawn in the margins: two stick men have been
## at it since before he came, and when a guard falls one of them does too. Colour runs over
## all of that.
##
## It is the quiet page. Nothing here flashes, hurries or makes him look round.

const FLOWER_EVERY := 5
const FLOWER_TIME := 1.4

var _tones: Dictionary = {}
var _blue := Color.WHITE
var _size := Vector2.ZERO
## Feet of mills, and where a string is tied to something in the sky.
var _mills: Array[Vector2] = []
var _kites: Array[Vector2] = []
var _duels: Array[Vector2] = []
var _tops: Array[int] = []
## cell column -> the step its flower was let up at
var _up: Dictionary = {}


func set_up() -> void:
	_tones = (page as PencilPage).tones()
	_blue = _tones["line"]
	_size = design.level.world_size()
	var data := design.level.data
	for x: int in data.cols:
		_tops.append(_top(data, x))
	for i: int in int(_size.x / 620.0) + 1:
		var x := 420.0 + 620.0 * i
		if x < _size.x - 80.0:
			_mills.append(Vector2(x, _ground(x) + 6.0))
		x += 300.0
		if x < _size.x - 80.0:
			_kites.append(Vector2(x, _ground(x) - 4.0))
	_print_margins(InkSheet.one(design, "Margins", ComicPage.LIFE_Z))
	_print_mills()


static func _top(data: AsciiLevel, x: int) -> int:
	for y: int in data.rows:
		if data.is_solid(x, y):
			return y
	return data.rows


func _ground(x: float) -> float:
	return _tops[clampi(int(x / TILE), 0, _tops.size() - 1)] * TILE


func _wet(at: Vector2) -> bool:
	var data := design.level.data
	var cell := Vector2i(at / TILE)
	if cell.x < 0 or cell.y < 0 or cell.x >= data.cols or cell.y >= data.rows:
		return false
	return (page as PencilPage).is_painted(cell)


## --- what stands still ------------------------------------------------------------

## Sums, a cube, a ring from a cup, a game nobody won. No two alike on one screen.
func _print_margins(on: InkSheet) -> void:
	var soft := Color(_blue, 0.6)
	var no := 0
	for x: int in range(6, _tops.size() - 8, 11):
		var deep := (design.level.data.rows - _tops[x]) * TILE
		if deep < 80.0:
			continue
		var at := Vector2(x * TILE + 24.0, _ground(x * TILE) + 58.0)
		match no % 6:
			0:
				for i: int in 2:
					on.line(at + Vector2(-5.0 + 10.0 * i, -15.0), at + Vector2(-5.0 + 10.0 * i, 15.0), soft, 0.9)
					on.line(at + Vector2(-15.0, -5.0 + 10.0 * i), at + Vector2(15.0, -5.0 + 10.0 * i), soft, 0.9)
				for p: Vector2 in [Vector2(-10.0, -10.0), Vector2(0.0, 0.0), Vector2(10.0, -10.0)]:
					on.line(at + p - Vector2(3.0, 3.0), at + p + Vector2(3.0, 3.0), soft, 0.9)
					on.line(at + p + Vector2(-3.0, 3.0), at + p + Vector2(3.0, -3.0), soft, 0.9)
				for p: Vector2 in [Vector2(10.0, 10.0), Vector2(-10.0, 10.0), Vector2(0.0, -10.0)]:
					on.outline(ring(at + p, 3.2, 12), soft, 0.9)
			1, 4:
				_duels.append(at + Vector2(0.0, 10.0))
				on.line(at + Vector2(-26.0, 10.0), at + Vector2(26.0, 10.5), soft, 0.8)
			2:
				on.outline(from_foot(at, [-11, 11, -11, -7, 7, -7, 7, 11]), soft, 0.9)
				on.outline(from_foot(at, [-4, 4, -4, -14, 14, -14, 14, 4]), soft, 0.9)
				for p: Vector2 in [Vector2(-11.0, 11.0), Vector2(-11.0, -7.0), Vector2(7.0, -7.0),
						Vector2(7.0, 11.0)]:
					on.line(at + p, at + p + Vector2(7.0, -7.0), soft, 0.9)
			3:
				var cup := Color(_tones["wood"], 0.28)
				on.path(ring(at, 19.0, 30).slice(0, 27), cup, 2.6)
				on.path(ring(at + Vector2(1.0, 0.6), 17.0, 30).slice(6, 22), cup, 0.9)
			5:
				var curl := PackedVector2Array()
				for i: int in 60:
					curl.append(at + Vector2.from_angle(i * 0.36) * (1.0 + i * 0.27))
				on.path(curl, soft, 0.9)
		no += 1


## The tower of a mill, once in pencil and once in what comes after it.
func _print_mills() -> void:
	var paint := (page as PencilPage).painted("Mills", ComicPage.LIFE_Z)
	var pencil := InkSheet.one(design, "MillLines", ComicPage.LIFE_Z)
	for foot: Vector2 in _mills:
		var tower := from_foot(foot, [-15, 0, -9, -46, 9, -46, 15, 0])
		var cap := from_foot(foot, [-11, -46, -8, -55, 0, -59, 8, -55, 11, -46])
		var door := from_foot(foot, [-4, 0, -4, -11, 4, -11, 4, 0])
		paint.poly(tower, _tones["sky_low"])
		paint.poly(cap, _tones["roof"])
		paint.poly(door, _tones["wood"])
		for one: PackedVector2Array in [tower, cap, door]:
			pencil.outline(one, _blue, 1.0)
		pencil.outline(ring(foot + Vector2(0.0, -30.0), 4.0, 12), _blue, 0.8)


func start_over() -> void:
	super()
	_up.clear()


## Crumbs of rubber.
func dust() -> Array[Color]:
	return [(_tones["paper"] as Color).lerp(_blue, 0.14), _blue]


func play() -> void:
	for foot: Vector2 in _mills:
		if shows(foot, 80.0):
			_play_mill(foot + Vector2(0.0, -49.0))
	for i: int in _kites.size():
		if shows(_kites[i], 130.0):
			_play_kite(_kites[i], i)
	for i: int in _duels.size():
		if shows(_duels[i]) and not _wet(_duels[i]):
			_play_duel(_duels[i], i)
	_play_sun()
	_play_birds()
	_play_flowers()
	_play_snail()


## --- in the sky -------------------------------------------------------------------

func _play_mill(hub: Vector2) -> void:
	var wet := _wet(hub)
	var turn := seconds() * 0.55
	for i: int in 4:
		var out := Vector2.from_angle(turn + TAU * i / 4.0)
		var side := out.orthogonal()
		var sail := PackedVector2Array([hub + out * 7.0, hub + out * 7.0 + side * 8.0,
			hub + out * 34.0 + side * 8.0, hub + out * 34.0])
		if wet:
			poly(sail, _tones["paper"])
		outline(sail, _blue, 0.8)
		line(hub, hub + out * 36.0, _tones["wood"] if wet else _blue, 1.4)
		for step_out: float in [14.0, 21.0, 28.0]:
			line(hub + out * step_out, hub + out * step_out + side * 8.0, _blue, 0.6)
	disc(self, hub, 2.6, _tones["wood"] if wet else _blue, 10)


## Its tail says where the wind is. Whoever holds the string has gone home for tea.
func _play_kite(peg: Vector2, no: int) -> void:
	var t := seconds() * 0.7 + no * 2.0
	var at := peg + Vector2(46.0 + 13.0 * sin(t), -96.0 + 9.0 * sin(t * 1.7))
	var lean := 0.5 + 0.14 * sin(t * 1.3)
	var wet := _wet(at)
	var kite := Transform2D(lean, at) * PackedVector2Array([Vector2(0.0, -14.0), Vector2(9.0, -2.0),
		Vector2(0.0, 13.0), Vector2(-9.0, -2.0)])
	if wet:
		poly(PackedVector2Array([kite[0], kite[1], kite[3]]), _tones["roof"])
		poly(PackedVector2Array([kite[1], kite[2], kite[3]]), _tones["sun"])
	outline(kite, _blue, 1.0)
	line(kite[0], kite[2], _blue, 0.7)
	line(kite[1], kite[3], _blue, 0.7)
	path(PackedVector2Array([peg, peg.lerp(at, 0.5) + Vector2(5.0, 12.0), at]), Color(_blue, 0.7), 0.6)
	var last := kite[2]
	for i: int in 6:
		var next := kite[2] + Vector2(-5.0 * (i + 1), 4.0 * (i + 1) + 3.4 * sin(t * 4.0 - i))
		line(last, next, _blue, 0.8)
		if i % 2 == 1:
			line(next + Vector2(-2.6, -2.0), next + Vector2(2.6, 2.0), _blue, 1.5)
		last = next


## The one from the scene behind (PencilScene): awake, once it has a colour.
func _play_sun() -> void:
	var at := PencilScene.sun_at(_size)
	if not shows(at):
		return
	var shut := step % 41 < 2 or stir(at, 400.0) > 0.4
	for side: float in [-1.0, 1.0]:
		var eye := at + Vector2(side * 9.0, -4.0)
		if shut:
			line(eye + Vector2(-3.0, 0.0), eye + Vector2(3.0, 0.0), _blue, 1.4)
		else:
			var to := (design.game.player.global_position - at).normalized() * 1.4
			dab(eye + to, Vector2(1.8, 2.6), _blue)
	path(from_foot(at, [-8, 7, -4, 10, 0, 11, 4, 10, 8, 7]), _blue, 1.2)


func _play_birds() -> void:
	for flock: int in int(_size.x / 900.0) + 1:
		var lead := Vector2(fposmod(seconds() * 15.0 + 830.0 * flock, _size.x + 200.0) - 100.0, 0.0)
		lead.y = maxf(30.0, _ground(clampf(lead.x, 0.0, _size.x - 1.0)) - 128.0) + 6.0 * sin(seconds()
			* 0.6)
		if not shows(lead, 90.0):
			continue
		for i: int in 5:
			var at := lead + Vector2(-13.0 * absf(i - 2.0), (i - 2.0) * 8.0)
			var up := 3.4 * sin(seconds() * 6.5 + i * 1.1)
			path(from_foot(at, [-6, -up, -2, -1, 0, 0.6, 2, -1, 6, -up]), _blue, 1.1)


## --- on the ground ----------------------------------------------------------------

## One lunges, one gives way; and over again.
func _play_duel(foot: Vector2, no: int) -> void:
	var beat := (step + no * 5) % 24
	var push := sin(beat / 24.0 * TAU) * 4.0
	var dead := stir(foot, 420.0) > 0.0
	for side: float in [-1.0, 1.0]:
		var at := foot + Vector2(side * 11.0 + push, 0.0)
		if dead and (side > 0.0) == (no % 2 == 0):
			line(at + Vector2(0.0, -1.5), at + Vector2(side * 12.0, -1.5), _blue, 1.0)
			outline(ring(at + Vector2(side * 15.0, -3.0), 3.0, 10), _blue, 0.9)
			continue
		var lunge := -side * (3.0 if push * side < 0.0 else 0.0)
		var hip := at + Vector2(lunge * 0.4, -8.0)
		var neck := hip + Vector2(lunge * 0.7, -8.0)
		line(at + Vector2(-4.0, 0.0), hip, _blue, 1.0)
		line(at + Vector2(4.0, 0.0), hip, _blue, 1.0)
		line(hip, neck, _blue, 1.0)
		outline(ring(neck + Vector2(0.0, -3.4), 3.0, 10), _blue, 0.9)
		var hand := neck + Vector2(-side * 6.0, 2.0 - (6.0 if dead else 0.0))
		line(neck + Vector2(0.0, 1.5), hand, _blue, 1.0)
		line(hand, hand + Vector2(-side * 9.0, -9.0 if dead else -3.0 + 3.0 * sin(beat * 0.9)), _blue,
			0.9)


## They come up behind the colour, in the grass and no higher than a shin.
func _play_flowers() -> void:
	var first := maxi(0, int(seen.position.x / TILE))
	var last := mini(_tops.size() - 1, int(seen.end.x / TILE))
	for x: int in range(first - first % FLOWER_EVERY, last + 1, FLOWER_EVERY):
		var column := clampi(x + int(chance(x) * 4.0), 0, _tops.size() - 1)
		var foot := Vector2((column + 0.2 + 0.6 * chance(x + 0.5)) * TILE, _tops[column] * TILE)
		if not _wet(foot - Vector2(0.0, 4.0)):
			_up.erase(x)
			continue
		if not _up.has(x):
			_up[x] = step
		var grown := clampf((step - int(_up[x])) * EVERY / FLOWER_TIME, 0.0, 1.0)
		var him := design.game.player.global_position
		var bend := clampf(1.0 - absf(him.x - foot.x) / 18.0, 0.0, 1.0) * signf(foot.x - him.x) \
			if absf(him.y - foot.y) < 20.0 else 0.0
		var tip := foot + Vector2(1.2 * sin(seconds() * 1.4 + x) + 5.0 * bend, -10.0 * grown
			* (1.0 - 0.3 * absf(bend)))
		line(foot, tip, _tones["leaf"], 1.2)
		for i: int in 5:
			dab(tip + Vector2.from_angle(TAU * i / 5.0 + x) * 2.2 * grown, Vector2.ONE * 1.5 * grown,
				_tones[["roof", "paper", "sun"][x / FLOWER_EVERY % 3]])
		dab(tip, Vector2.ONE * 1.3 * grown, _tones["wood"])
		if x / FLOWER_EVERY % 3 == 0 and grown >= 1.0:
			_play_butterfly(foot, x)


func _play_butterfly(round_it: Vector2, no: int) -> void:
	var t := seconds() * 0.8 + no
	var at := round_it + Vector2(22.0 * sin(t), -26.0 + 9.0 * sin(t * 2.3) - 24.0 * stir(round_it))
	var open_by := 0.35 + 0.65 * absf(sin(seconds() * 7.0 + no))
	for side: float in [-1.0, 1.0]:
		dab(at + Vector2(side * 2.4 * open_by, -1.0), Vector2(2.4 * open_by, 2.6), _tones["sun"])
		dab(at + Vector2(side * 1.8 * open_by, 2.0), Vector2(1.7 * open_by, 1.8), _tones["roof"])
	line(at + Vector2(0.0, -2.5), at + Vector2(0.0, 3.0), _tones["line"], 0.9)


## It set out for the mirror some time ago, along the underside of the ground.
func _play_snail() -> void:
	var x := 230.0 + fposmod(seconds() * 1.6, _size.x - 300.0)
	var at := Vector2(x, _ground(x) + 34.0)
	if not shows(at) or _wet(at):
		return
	line(at + Vector2(-60.0, 0.0), at + Vector2(-9.0, 0.0), Color(_blue, 0.35), 1.6)
	path(from_foot(at, [-9, 0, 9, 0, 11, -5]), _blue, 1.4)
	for i: int in 2:
		line(at + Vector2(10.0, -5.0),
			at + Vector2(11.0 + 3.0 * i, -9.0 + 0.6 * sin(seconds() * 2.0 + i)),
			_blue, 0.7)
	outline(ring(at + Vector2(-1.0, -5.0), 5.0, 14), _blue, 1.0)
	outline(ring(at + Vector2(-0.4, -4.6), 2.4, 10), _blue, 0.8)
