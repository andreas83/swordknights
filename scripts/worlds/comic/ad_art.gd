class_name AdArt
extends RefCounted
## The pictures of the cut-out page: what the advertisements in the back of a cheap comic
## sell. Flat shapes on an InkSheet, standing on the foot of their panel.
##
## Made up, all of it. Nothing here is for sale and nothing here was. Some of it moves, and
## then CutoutLife draws it (LIVELY).

## What is drawn over and over instead of once.
const LIVELY: Array[String] = ["moustache", "boots", "dolls", "monocle", "jar", "rocket"]


static func draw(on: InkSheet, what: String, box: Rect2, look: Dictionary) -> void:
	var foot := Vector2(box.get_center().x, box.position.y + box.size.y)
	var tone: Color = look["near"]
	match what:
		"knights":
			for i: int in int(box.size.x / 22.0):
				_knight(on, Vector2(box.position.x + 14.0 + 22.0 * i, foot.y), tone)
		"trophy":
			_trophy(on, foot + Vector2(-box.size.x * 0.2, 0.0), tone)
		"muscle":
			_strongman(on, foot + Vector2(-box.size.x * 0.24, 0.0), tone)
		"ants":
			_ant_farm(on, foot + Vector2(box.size.x * 0.24, 0.0), tone)
	_print_price(on, box, tone, what)


## What it costs, on a star; and a tick from whoever had the page before.
static func _print_price(on: InkSheet, box: Rect2, tone: Color, what: String) -> void:
	if what == "" or box.size.x < 150.0:
		return
	var at := Vector2(box.end.x - 24.0, box.position.y + 24.0)
	var star := PackedVector2Array()
	for i: int in 20:
		star.append(at + Vector2.from_angle(TAU * i / 20.0 + 0.1) * (17.0 if i % 2 == 0 else 12.5))
	on.shape(star, Palette.light, tone, 1.4)
	var figures: Array = [["1", "0"], ["9", "9"], ["3", "0"], ["1", "9"]][what.length() % 4]
	for i: int in 2:
		on.path(_at(at + Vector2(-8.0 + 8.0 * i, -5.0), StripLife.FIGURES[figures[i]].map(
			func(v: float) -> float: return v * 5.0)), tone, 1.7)
	on.path(_arc(at, 22.0, 0.3, 5.9), Color(Palette.water, 0.75), 1.1)


## Before, and after. It is the same man.
static func _strongman(on: InkSheet, foot: Vector2, tone: Color) -> void:
	var pale := tone.lerp(Palette.paper, 0.55)
	on.shape(_at(foot, [-9, 0, -7, -22, 7, -22, 9, 0, 3, 0, 0, -14, -3, 0]), tone, Palette.ink, 1.4)
	on.shape(_at(foot, [-7, -22, -17, -44, -10, -52, 10, -52, 17, -44, 7, -22]), pale, Palette.ink,
		1.4)
	for side: float in [-1.0, 1.0]:
		on.path(_at(foot, [15 * side, -47, 27 * side, -46, 25 * side, -62]), Palette.ink, 8.0)
		on.path(_at(foot, [15 * side, -47, 27 * side, -46, 25 * side, -62]), pale, 5.4)
	on.line(foot + Vector2(-42.0, -66.0), foot + Vector2(42.0, -66.0), Palette.ink, 2.6)
	for side: float in [-1.0, 1.0]:
		on.poly(_ring(foot + Vector2(42.0 * side, -66.0), 9.0), Palette.ink)
		on.poly(_ring(foot + Vector2(42.0 * side, -66.0), 7.4), tone)
	on.poly(_ring(foot + Vector2(0.0, -58.0), 6.6), Palette.ink)
	on.poly(_ring(foot + Vector2(0.0, -58.0), 5.2), pale)
	on.line(foot + Vector2(-4.0, -56.0), foot + Vector2(4.0, -56.0), Palette.ink, 1.8)
	var thin := foot + Vector2(66.0, 0.0)
	on.path(_at(thin, [-3, 0, 0, -16, 3, 0]), Palette.ink, 2.0)
	on.path(_at(thin, [0, -16, 0, -34]), Palette.ink, 2.6)
	on.path(_at(thin, [-8, -18, 0, -32, 8, -18]), Palette.ink, 1.6)
	on.poly(_ring(thin + Vector2(0.0, -40.0), 5.4), Palette.ink)
	on.poly(_ring(thin + Vector2(0.0, -40.0), 4.0), Palette.paper)


## A town between two panes of glass. The ants are out (CutoutLife).
static func _ant_farm(on: InkSheet, foot: Vector2, tone: Color) -> void:
	var glass := Rect2(foot + Vector2(-38.0, -56.0), Vector2(76.0, 52.0))
	on.rect(glass.grow(3.0), Palette.ink)
	on.rect(glass, Palette.paper)
	on.rect(Rect2(glass.position + Vector2(0.0, 14.0), Vector2(76.0, 38.0)),
		tone.lerp(Palette.paper, 0.5))
	for tunnel: Array in [[-30, -42, -22, -30, -4, -28, 8, -16, 26, -14],
		[6, -42, 2, -34, 16, -26, 28, -30],
			[-22, -30, -26, -14, -10, -10]]:
		on.path(_at(foot, tunnel), Palette.paper, 4.0)
	on.rect(Rect2(foot + Vector2(-44.0, -5.0), Vector2(88.0, 5.0)), Palette.ink)


## One of a hundred, still on the stand he was cast with.
static func _knight(on: InkSheet, foot: Vector2, tone: Color) -> void:
	var pale := tone.lerp(Palette.paper, 0.55)
	on.shape(_at(foot, [-8, 0, -7, -3, 7, -3, 8, 0]), pale, tone, 1.0)
	on.shape(_at(foot, [-4, -3, -3, -14, 3, -14, 4, -3, 1, -3, 0, -8, -1, -3]), pale, tone, 1.0)
	on.shape(_at(foot, [-5, -13, -4, -24, 4, -24, 5, -13]), pale, tone, 1.0)
	on.shape(_at(foot, [-3, -24, -3, -31, 0, -34, 3, -31, 3, -24]), pale, tone, 1.0)
	on.line(foot + Vector2(-2.0, -28.0), foot + Vector2(3.0, -28.0), tone, 1.2)
	on.line(foot + Vector2(7.0, -4.0), foot + Vector2(7.0, -38.0), tone, 1.6)
	on.shape(_at(foot, [-9, -22, -3, -22, -3, -15, -6, -11, -9, -15]), pale, tone, 1.0)


## `turn` is how far the spiral has gone round.
static func monocle(on: InkSheet, at: Vector2, tone: Color, turn: float) -> void:
	on.poly(_ring(at, 23.0), Palette.ink)
	on.poly(_ring(at, 20.5), tone)
	on.poly(_ring(at, 17.0), Palette.paper)
	for i: int in 3:
		on.path(_arc(at, 13.0 - 4.0 * i, turn + 0.4 + i, turn + 5.0 + i), tone, 1.8)
	on.line(at + Vector2(16.0, 16.0), at + Vector2(24.0, 34.0), Palette.ink, 2.0)


## `curl` lifts its ends.
static func moustache(on: InkSheet, at: Vector2, tone: Color, curl: float) -> void:
	for side: float in [-1.0, 1.0]:
		var half := PackedVector2Array()
		for p: Vector2 in [Vector2(0.0, -4.0), Vector2(9.0, -10.0), Vector2(20.0, -6.0),
				Vector2(31.0, 2.0), Vector2(42.0, -5.0), Vector2(36.0, 9.0), Vector2(22.0, 11.0),
				Vector2(9.0, 7.0), Vector2(0.0, 3.0)]:
			half.append(at + Vector2(p.x * side, p.y - curl * maxf(0.0, p.x - 18.0) / 24.0))
		on.shape(half, tone, Palette.ink, 1.6)


## `up` is how high each of the two is just now.
static func boots(on: InkSheet, foot: Vector2, tone: Color, up: Array[float]) -> void:
	for i: int in 2:
		var at := foot + Vector2(-26.0 + 30.0 * i, -8.0 - up[i])
		on.shape(_at(at, [0, 0, 0, -30, 11, -30, 11, -10, 24, -6, 24, 0]), tone, Palette.ink, 1.6)
		on.rect(Rect2(at + Vector2(0.0, -30.0), Vector2(11.0, 5.0)), Palette.paper)
		# The spring under each. It is what one pays for.
		var coil := (7.0 + up[i]) / 3.0
		for turn: int in 3:
			on.line(at + Vector2(4.0, 1.0 + turn * coil), at + Vector2(20.0, 1.0 + (turn + 0.6) * coil),
				Palette.ink, 1.2)


## One of a row, hand in hand, with a dotted line between.
## `wave` lifts her hands.
static func doll(on: InkSheet, foot: Vector2, tone: Color, wave: float) -> void:
	on.shape(_at(foot, [-6, 0, -4, -15, -10, -13 - wave, -10, -17 - wave, -3, -21, 3, -21, 10,
		-17 - wave, 10, -13 - wave, 4, -15, 6, 0, 1, 0, 0, -8, -1, 0]), Palette.paper, tone, 1.2)
	on.dab(foot + Vector2(0.0, -26.0), Vector2(5.6, 5.6), tone)
	on.dab(foot + Vector2(0.0, -26.0), Vector2(4.4, 4.4), Palette.paper)
	on.dab(foot + Vector2(-1.4, -26.5), Vector2(0.8, 0.8), tone)
	on.dab(foot + Vector2(1.4, -26.5), Vector2(0.8, 0.8), tone)


static func _trophy(on: InkSheet, foot: Vector2, tone: Color) -> void:
	on.shape(_at(foot, [-12, 0, -12, -5, -4, -8, -3, -16, -12, -24, -14, -40, 14, -40, 12, -24, 3, -16,
		4, -8, 12, -5, 12, 0]), tone, Palette.ink, 1.6)
	on.path(_arc(foot + Vector2(-14.0, -32.0), 7.0, 1.6, 4.8), Palette.ink, 2.0)
	on.path(_arc(foot + Vector2(14.0, -32.0), 7.0, -1.6, 1.6), Palette.ink, 2.0)


## Round enough for something two tiles across: a dab is for small things.
static func _ring(at: Vector2, r: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i: int in 36:
		out.append(at + Vector2.from_angle(TAU * i / 36.0) * r)
	return out


static func _at(foot: Vector2, flat: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i: int in flat.size() / 2:
		out.append(foot + Vector2(flat[i * 2], flat[i * 2 + 1]))
	return out


static func _arc(at: Vector2, r: float, from: float, to: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i: int in 13:
		out.append(at + Vector2.from_angle(lerpf(from, to, float(i) / 12.0)) * r)
	return out
