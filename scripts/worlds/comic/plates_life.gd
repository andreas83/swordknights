class_name PlatesLife
extends PageLife
## What moves on the page that is out of register, and it moves out of register too: every
## figure is printed from both plates, a hand's width apart, and each goes pale while its
## floors are away. So whoever watches the lantern in the picture knows what the floor will
## do, and nobody has to.
##
## One thing to a frame, high up and in grey, and none of them twice: crows, a branch that
## sheds, lanterns, a carp, a face that is shocked at everything. In the margin is what a
## printer puts there: a cross to lay the plates by, which they have not been, and a bar of
## the inks.

const KINDS: Array[String] = ["lanterns", "crows", "face", "branch", "carp", "umbrella", "bamboo",
	"streamers", "moths", "bell", "drops"]
const PETALS := 9
## The frames reach further up than anybody sees from the floor: things hang this far down.
const HANGS := 80.0

var _tones: Dictionary = {}
var _inks := Vector2.ONE
## {box, kind, no}
var _frames: Array[Dictionary] = []


func set_up() -> void:
	_tones = (page as PlatesPage).tones()
	var on := InkSheet.one(design, "Margin", WorldDesign.TERRAIN_Z)
	for i: int in page.panels.size():
		var panel := page.panels[i]
		var box := ComicPage.box_of(panel)
		box.size.y = page.ground_row(panel) * TILE - box.position.y
		_frames.append({"box": box, "kind": KINDS[i % KINDS.size()], "no": i})
		_print_margin(on, box, i)


func _print_margin(on: InkSheet, box: Rect2, no: int) -> void:
	var ink: Color = _tones["ink"]
	var at := Vector2(box.get_center().x + 14.0, box.position.y - 13.0)
	for plate: Array in [["cyan", Vector2(2.0, 1.2)], ["magenta", Vector2(-2.0, -0.8)],
		["ink", Vector2.ZERO]]:
		var tone: Color = _tones[plate[0]]
		var mid: Vector2 = at + (plate[1] as Vector2)
		on.outline(ring(mid, 5.0, 18), tone, 0.9)
		on.line(mid - Vector2(8.0, 0.0), mid + Vector2(8.0, 0.0), tone, 0.9)
		on.line(mid - Vector2(0.0, 8.0), mid + Vector2(0.0, 8.0), tone, 0.9)
	if no % 2 == 0:
		var from := at + Vector2(26.0, -4.0)
		for i: int in 6:
			var tone: Color = [_tones["cyan"], _tones["magenta"], ink, _tones["grey"], _tones["cyan"],
				_tones["magenta"]][i]
			on.rect(Rect2(from + Vector2(9.0 * i, 0.0), Vector2(8.0, 8.0)),
				tone if i < 4 else tone.lerp(_tones["paper"], 0.6))
	else:
		on.line(Vector2(box.position.x + 32.0, at.y - 5.0), Vector2(box.position.x + 32.0, at.y + 7.0),
			ink,
			0.8)
		on.line(Vector2(box.position.x + 24.0, at.y + 7.0), Vector2(box.position.x + 32.0, at.y + 7.0),
			ink,
			0.8)


## White chalk: it is a black floor.
func dust() -> Array[Color]:
	return [_tones["paper"], _tones["ink"]]


func play() -> void:
	_inks = (page as PlatesPage).inks()
	for frame: Dictionary in _frames:
		var box: Rect2 = frame["box"]
		if not seen.intersects(box):
			continue
		box = box.grow_individual(0.0, -HANGS, 0.0, 0.0)
		var at := Vector2(box.get_center().x, box.position.y)
		var stirred := stir(box.get_center(), 200.0)
		var t := seconds() + int(frame["no"]) * 3.7
		match String(frame["kind"]):
			"lanterns":
				_play_lanterns(at, box, t, stirred)
			"crows":
				_play_crows(at, box, t, stirred)
			"face":
				_play_face(at + Vector2(0.0, 74.0), t, stirred)
			"branch":
				_play_branch(box, t, stirred)
			"carp":
				_play_carp(at + Vector2(0.0, 66.0), t, stirred)
			"umbrella":
				_play_umbrella(at, box, t, stirred)
			"bamboo":
				_play_bamboo(box, t, stirred)
			"streamers":
				_play_streamers(at, box, t, stirred)
			"moths":
				_play_moths(at + Vector2(0.0, 58.0), t, stirred)
			"bell":
				_play_bell(at, t, stirred)
			"drops":
				_play_drops(box, t, stirred)


## --- the press ----------------------------------------------------------------------

## A shape from both plates, and the grey one's line, which is where it should have been.
func _print_shape(points: PackedVector2Array, wide: float = 1.3) -> void:
	for plate: int in 2:
		var there := _inks.x if plate == 0 else _inks.y
		if there <= 0.02:
			continue
		var tone: Color = _tones["cyan" if plate == 0 else "magenta"]
		var off := Vector2(2.4, 1.4) * (1.0 if plate == 0 else -1.0)
		var moved := PackedVector2Array()
		for p: Vector2 in points:
			moved.append(p + off)
		poly(moved, Color(tone, 0.62 * there))
	outline(points, _line_tone(), wide)


func _print_line(points: PackedVector2Array, wide: float) -> void:
	for plate: int in 2:
		var tone: Color = _tones["cyan" if plate == 0 else "magenta"]
		var there := _inks.x if plate == 0 else _inks.y
		var off := Vector2(2.0, 1.2) * (1.0 if plate == 0 else -1.0)
		for i: int in points.size() - 1:
			line(points[i] + off, points[i + 1] + off, Color(tone, 0.7 * there), wide)
	path(points, _line_tone(), maxf(1.0, wide * 0.5))


func _line_tone() -> Color:
	return (_tones["ink"] as Color).lerp(_tones["grey"], 0.45)


## --- one to a frame ------------------------------------------------------------------

func _play_lanterns(at: Vector2, box: Rect2, t: float, stirred: float) -> void:
	var many := maxi(2, int(box.size.x / 74.0))
	for i: int in many:
		var peg := Vector2(at.x + (i - (many - 1) * 0.5) * 62.0, at.y + 4.0)
		var swing := (0.12 + 0.35 * stirred) * sin(t * (1.6 + 2.0 * stirred) + i)
		var hang := Transform2D(swing, peg)
		var long := 26.0 + 14.0 * (i % 2)
		line(peg - Vector2(0.0, HANGS), peg, _line_tone(), 1.0)
		line(peg, hang * Vector2(0.0, long), _line_tone(), 1.0)
		_print_shape(hang * from_foot(Vector2(0.0, long),
			[-5, 0, -12, 6, -14, 15, -12, 24, -5, 30, 5, 30, 12, 24,
			14, 15, 12, 6, 5, 0]))
		for rib: float in [8.0, 15.0, 22.0]:
			line(hang * Vector2(-12.5, long + rib), hang * Vector2(12.5, long + rib), _line_tone(), 0.7)
		line(hang * Vector2(0.0, long + 30.0), hang * Vector2(0.0, long + 40.0), _line_tone(), 1.4)


## On a wire, until somebody dies under it.
func _play_crows(at: Vector2, box: Rect2, t: float, stirred: float) -> void:
	var wide := box.size.x * 0.5 - 34.0
	var wire := PackedVector2Array()
	for i: int in 9:
		var u := i / 4.0 - 1.0
		wire.append(at + Vector2(wide * u, 44.0 + 12.0 * (1.0 - u * u)))
	path(wire, _line_tone(), 1.0)
	for i: int in 5:
		var u := -0.66 + 0.33 * i + 0.06 * sin(i * 4.0)
		var on_wire := at + Vector2(wide * u, 44.0 + 12.0 * (1.0 - u * u))
		var up := 1.0 - absf(1.0 - 2.0 * stirred) if stirred > 0.0 else 0.0
		var spot := on_wire + Vector2(26.0 * up * sin(i * 2.0 + t), -30.0 * up)
		var way := 1.0 if chance(i + floorf(t / 3.0)) > 0.5 else -1.0
		bird(self, spot, way, _line_tone(), up > 0.0, sin(step * 1.7 + i), 1.5)


## She has read ahead.
func _play_face(at: Vector2, t: float, stirred: float) -> void:
	var line_tone := _line_tone()
	_print_shape(from_foot(at, [-27, -26, -29, 2, -20, 24, 0, 38, 20, 24, 29, 2, 27, -26, 0, -40]))
	_print_shape(from_foot(at, [-34, 12, -36, -22, -22, -44, 0, -50, 22, -44, 36, -22, 34, 12, 27,
		-14, 14, -22, 8,
		-12, -2, -24, -12, -12, -20, -20, -28, -10]))
	var him := design.game.player.global_position
	var look := (him - at).normalized() * 2.6
	var shut := stirred <= 0.0 and fposmod(t, 3.6) < 0.16
	for side: float in [-1.0, 1.0]:
		var eye := at + Vector2(side * 12.0, 2.0)
		if shut:
			line(eye + Vector2(-6.0, 0.0), eye + Vector2(6.0, 0.0), line_tone, 1.6)
			continue
		var tall := 6.0 + 3.0 * stirred
		dab(eye, Vector2(6.0, tall), _tones["paper"])
		outline(PackedVector2Array([eye + Vector2(-6.0, 0.0), eye + Vector2(-3.0, -tall),
			eye + Vector2(3.0,
			-tall), eye + Vector2(6.0, 0.0), eye + Vector2(3.0, tall), eye
				+ Vector2(-3.0, tall)]), line_tone, 1.0)
		dab(eye + look, Vector2(2.6, 3.6) * (1.0 - 0.55 * stirred), line_tone)
	dab(at + Vector2(0.0, 22.0), Vector2(3.0 + 2.0 * stirred, 1.2 + 6.0 * stirred), line_tone)
	var drip := fposmod(t * 0.5, 1.0)
	if stirred > 0.0 or drip < 0.7:
		var drop := at + Vector2(33.0, -14.0 + 24.0 * drip)
		poly(from_foot(drop, [0, -7, 3.4, 0, 2.4, 3, -2.4, 3, -3.4, 0]), Color(_tones["cyan"], 0.7))


func _play_branch(box: Rect2, t: float, stirred: float) -> void:
	var root := box.position + Vector2(14.0, 6.0)
	var sway := 2.0 * sin(t * 0.9) + 4.0 * stirred * sin(t * 8.0)
	var tip := root + Vector2(minf(124.0, box.size.x * 0.6), 30.0 + sway)
	var knee := root.lerp(tip, 0.5) + Vector2(0.0, -9.0)
	_print_line(PackedVector2Array([root, knee, tip]), 4.0)
	_print_line(PackedVector2Array([knee, knee + Vector2(26.0, -14.0 + sway * 0.5)]), 2.4)
	for i: int in 9:
		var at := root.lerp(knee, i / 4.0) if i < 5 else knee.lerp(tip, (i - 4) / 4.0)
		at += Vector2(0.0, -5.0 + 9.0 * chance(i * 2.0))
		for leaf: int in 5:
			dab(at + Vector2.from_angle(TAU * leaf / 5.0 + i) * 3.4, Vector2(2.5, 2.5),
				Color(_tones["magenta"], 0.25 + 0.6 * _inks.y))
	for i: int in PETALS + int(9.0 * stirred):
		var u := fposmod(t * 0.17 + chance(i * 3.0), 1.0)
		var at := root + Vector2((tip.x - root.x) * chance(i) + 44.0 * u + 7.0 * sin(t * 2.0 + i),
			24.0 + (box.size.y - 60.0) * u)
		var turn := Vector2.from_angle(t * 2.4 + i) * 3.0
		piece(at - turn, at + turn.orthogonal() * 0.4, at + turn, at - turn.orthogonal() * 0.4,
			Color(_tones["magenta"], (0.25 + 0.6 * _inks.y) * (1.0 - u)))


## Up a fall that is not there.
func _play_carp(at: Vector2, t: float, stirred: float) -> void:
	var spine := PackedVector2Array()
	for i: int in 9:
		spine.append(at + Vector2(-42.0 + 10.5 * i,
			(3.0 + i * 0.8) * sin(t * (2.4 + 4.0 * stirred) - i * 0.7)
			- 14.0 * stirred))
	var girth: Array[float] = [3.0, 10.0, 13.5, 14.0, 12.0, 9.0, 6.0, 3.4, 2.0]
	var body := PackedVector2Array()
	for i: int in 9:
		body.append(spine[i] - Vector2(0.0, girth[i]))
	for i: int in range(8, -1, -1):
		body.append(spine[i] + Vector2(0.0, girth[i]))
	_print_shape(body)
	var tail := spine[8]
	_print_shape(PackedVector2Array([tail, tail + Vector2(20.0, -13.0), tail + Vector2(14.0, 0.0),
		tail + Vector2(20.0, 13.0)]))
	for i: int in range(2, 7):
		path(_arc(spine[i], girth[i] * 0.6, -1.0, 1.0), _line_tone(), 0.8)
	outline(ring(spine[1] + Vector2(-1.0, -3.0), 2.6, 10), _line_tone(), 1.2)
	for i: int in 3:
		var up := fposmod(t * 0.6 + i / 3.0, 1.0)
		outline(ring(spine[0] + Vector2(-9.0 - 3.0 * i, -28.0 * up), 1.6 + 1.6 * up, 10), _line_tone(),
			0.8)


func _arc(at: Vector2, r: float, from: float, to: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i: int in 7:
		out.append(at + Vector2.from_angle(lerpf(from, to, i / 6.0)) * r)
	return out


## Somebody has let go of it.
func _play_umbrella(at: Vector2, box: Rect2, t: float, stirred: float) -> void:
	var room := maxf(10.0, box.size.x * 0.5 - 60.0)
	var hub := at + Vector2(room * sin(t * 0.4), 52.0 + 9.0 * sin(t * 1.1) - 16.0 * stirred)
	var lean := Transform2D(0.4 * sin(t * 0.8) + 2.0 * stirred * sin(t * 3.0), hub)
	_print_shape(lean * from_foot(Vector2.ZERO, [-31, 6, -26, -8, -14, -18, 0, -22, 14, -18, 26, -8,
		31, 6, 21,
		2, 10, 6, 0, 2, -10, 6, -21, 2]))
	for x: float in [-10.0, 0.0, 10.0]:
		line(lean * Vector2(0.0, -22.0), lean * Vector2(x, 4.0), _line_tone(), 0.8)
	path(lean * from_foot(Vector2.ZERO, [0, 2, 0, 32, 3, 36, 7, 33]), _line_tone(), 1.8)


func _play_bamboo(box: Rect2, t: float, stirred: float) -> void:
	for i: int in 4:
		var foot := Vector2(box.position.x + box.size.x * (0.2 + 0.2 * i), box.end.y - 6.0)
		var tall := box.size.y * (0.66 + 0.09 * (i % 3))
		var bend := 7.0 * sin(t * 0.8 + i) + 14.0 * stirred * sin(t * 6.0 + i)
		var last := foot
		for joint: int in range(1, 7):
			var u := joint / 6.0
			var next := foot + Vector2(bend * u * u + 5.0 * u, -tall * u)
			line(last, next, Color(_tones["grey"], 0.9), 4.0 - 2.0 * u)
			line(next + Vector2(-3.0, 0.0), next + Vector2(3.0, 0.0), _line_tone(), 1.0)
			if joint > 3:
				for side: float in [-1.0, 1.0]:
					var leaf := next + Vector2(side * 17.0, 7.0 + 3.0 * sin(t * 1.7 + joint + side))
					var tone: Color = _tones["cyan" if side < 0.0 else "magenta"]
					var there := _inks.x if side < 0.0 else _inks.y
					poly(PackedVector2Array([next, next.lerp(leaf, 0.5) + Vector2(0.0, -2.8), leaf,
						next.lerp(leaf, 0.5) + Vector2(0.0, 1.6)]), Color(tone, 0.2 + 0.6 * there))
			last = next


func _play_streamers(at: Vector2, box: Rect2, t: float, stirred: float) -> void:
	var many := int(box.size.x / 58.0)
	for i: int in many:
		var top := Vector2(at.x + (i - (many - 1) * 0.5) * 48.0, at.y + 4.0)
		line(top - Vector2(0.0, HANGS), top, _line_tone(), 1.0)
		var left := PackedVector2Array()
		var right := PackedVector2Array()
		var long := 5 + i % 3
		for j: int in long + 1:
			var off := (2.0 + j) * sin(t * (1.8 + 4.0 * stirred) - j * 0.6 + i) * 0.7
			left.append(top + Vector2(-8.0 + off, 9.0 * j))
			right.append(top + Vector2(8.0 + off, 9.0 * j))
		left.append((left[-1] + right[-1]) * 0.5 + Vector2(0.0, -6.0))
		right.reverse()
		left.append_array(right)
		_print_shape(left)


## Round a bulb, which is the only one of them who knows what it is doing.
func _play_moths(at: Vector2, t: float, stirred: float) -> void:
	line(at - Vector2(0.0, 58.0 + HANGS), at - Vector2(0.0, 12.0), _line_tone(), 1.4)
	_print_shape(ring(at, 11.0, 18))
	for i: int in 12:
		var out := Vector2.from_angle(TAU * i / 12.0 + t * 0.2)
		line(at + out * 17.0, at + out * (22.0 + 3.0 * sin(t * 5.0 + i) + 14.0 * stirred), _line_tone(),
			1.0)
	for i: int in 5:
		var turn := t * (1.3 + 0.2 * i) + i * 1.3
		var spot := at + Vector2(cos(turn) * (32.0 + 5.0 * i), sin(turn * 1.4) * (20.0 + 3.0 * i))
		var open_by := 0.4 + 0.6 * absf(sin(step * 1.3 + i))
		for side: float in [-1.0, 1.0]:
			poly(from_foot(spot, [0, -1, side * 7 * open_by, -6, side * 6 * open_by, 2, 0, 2]), _line_tone())


## It rings by itself. It rings more when it has reason to.
func _play_bell(at: Vector2, t: float, stirred: float) -> void:
	var swing := Transform2D((0.1 + 0.4 * stirred) * sin(t * (1.5 + 3.0 * stirred)),
		at + Vector2(0.0, 4.0))
	line(at - Vector2(0.0, HANGS), at + Vector2(0.0, 4.0), _line_tone(), 2.0)
	line(at + Vector2(0.0, 4.0), swing * Vector2(0.0, 26.0), _line_tone(), 2.0)
	_print_shape(swing * from_foot(Vector2(0.0, 26.0), [-6, 0, -13, 8, -15, 34, -19, 40, 19, 40, 15,
		34, 13, 8, 6,
		0]))
	line(swing * Vector2(-14.0, 38.0), swing * Vector2(14.0, 38.0), _line_tone(), 1.0)
	dab(swing * Vector2(0.0, 69.0), Vector2(4.0, 4.0), _line_tone())
	if stirred > 0.0:
		for i: int in 3:
			var r := 28.0 + 12.0 * i + 10.0 * fposmod(t * 2.0, 1.0)
			for side: float in [0.0, PI]:
				path(_arc(at + Vector2(0.0, 50.0), r, side - 0.35, side + 0.35), _line_tone(), 1.0)


## The black plate leaks.
func _play_drops(box: Rect2, t: float, stirred: float) -> void:
	for i: int in int(box.size.x / 19.0):
		var x := box.position.x + 34.0 + 19.0 * i
		if x > box.end.x - 6.0:
			break
		var long := 7.0 + 17.0 * chance(i * 2.3) + 3.0 * sin(t * 0.7 + i) + 9.0 * stirred
		var top := box.position.y + 2.0
		line(Vector2(x, top - HANGS), Vector2(x, top + 2.0), _line_tone(), 2.6)
		poly(PackedVector2Array([Vector2(x - 6.0, top), Vector2(x - 2.2, top + 6.0), Vector2(x - 2.0,
			top + long), Vector2(x + 2.0, top + long), Vector2(x + 2.2, top + 6.0), Vector2(x + 6.0, top)]),
			_line_tone())
		dab(Vector2(x, top + long), Vector2(3.2, 3.8), _line_tone())
		var fall := fposmod(t * 0.45 + chance(i), 1.0)
		if chance(i * 7.0) > 0.5 and fall < 0.6:
			dab(Vector2(x, top + long + 170.0 * fall * fall), Vector2(1.8, 2.8),
				Color(_line_tone(), 1.0 - fall))
