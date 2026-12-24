class_name AdArt
extends RefCounted
## The pictures of the cut-out page: what the advertisements in the back of a cheap comic
## sell. Flat shapes on an InkSheet, standing on the foot of their panel.
##
## Made up, all of it. Nothing here is for sale and nothing here was.


static func draw(on: InkSheet, what: String, box: Rect2, look: Dictionary) -> void:
	var foot := Vector2(box.get_center().x, box.position.y + box.size.y)
	var tone: Color = look["near"]
	match what:
		"knights":
			for i: int in int(box.size.x / 22.0):
				_knight(on, Vector2(box.position.x + 14.0 + 22.0 * i, foot.y), tone)
		"monocle":
			_monocle(on, foot + Vector2(box.size.x * 0.22, -34.0), tone)
		"moustache":
			_moustache(on, foot + Vector2(0.0, -34.0), tone)
		"boots":
			_boots(on, foot + Vector2(box.size.x * 0.2, 0.0), tone)
		"dolls":
			for i: int in int(box.size.x / 20.0):
				_doll(on, Vector2(box.position.x + 12.0 + 20.0 * i, foot.y - 2.0), tone)
		"trophy":
			_trophy(on, foot + Vector2(-box.size.x * 0.2, 0.0), tone)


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


static func _monocle(on: InkSheet, at: Vector2, tone: Color) -> void:
	on.poly(_ring(at, 23.0), Palette.ink)
	on.poly(_ring(at, 20.5), tone)
	on.poly(_ring(at, 17.0), Palette.paper)
	for i: int in 3:
		on.path(_arc(at, 13.0 - 4.0 * i, 0.4 + i, 5.0 + i), tone, 1.8)
	on.line(at + Vector2(16.0, 16.0), at + Vector2(24.0, 34.0), Palette.ink, 2.0)


static func _moustache(on: InkSheet, at: Vector2, tone: Color) -> void:
	for side: float in [-1.0, 1.0]:
		var half := PackedVector2Array()
		for p: Vector2 in [Vector2(0.0, -4.0), Vector2(9.0, -10.0), Vector2(20.0, -6.0),
				Vector2(31.0, 2.0), Vector2(42.0, -5.0), Vector2(36.0, 9.0), Vector2(22.0, 11.0),
				Vector2(9.0, 7.0), Vector2(0.0, 3.0)]:
			half.append(at + Vector2(p.x * side, p.y))
		on.shape(half, tone, Palette.ink, 1.6)


static func _boots(on: InkSheet, foot: Vector2, tone: Color) -> void:
	for i: int in 2:
		var at := foot + Vector2(-26.0 + 30.0 * i, -2.0 - 6.0 * i)
		on.shape(_at(at, [0, 0, 0, -30, 11, -30, 11, -10, 24, -6, 24, 0]), tone, Palette.ink, 1.6)
		on.rect(Rect2(at + Vector2(0.0, -30.0), Vector2(11.0, 5.0)), Palette.paper)
		# The spring under each. It is what one pays for.
		for turn: int in 3:
			on.line(at + Vector2(4.0, 1.0 + turn * 2.4), at + Vector2(20.0, 2.4 + turn * 2.4),
				Palette.ink, 1.2)


## One of a row, hand in hand, with a dotted line between.
static func _doll(on: InkSheet, foot: Vector2, tone: Color) -> void:
	on.shape(_at(foot, [-6, 0, -4, -15, -10, -13, -10, -17, -3, -21, 3, -21, 10, -17, 10, -13, 4, -15,
		6, 0, 1, 0, 0, -8, -1, 0]), Palette.paper, tone, 1.2)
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
