class_name StripLife
extends PageLife
## What goes on in the pictures of the first page while he fights his way past them. A panel
## says which picture it has (`art=`), and no two of the six pages' panels have the same.
##
## It is a town, and it reads comics: at every kill the pigeons go up, the sleeper wakes, the
## searchlight comes round, and three people on a balcony hold up their marks.

const PICTURES: Array[String] = ["wires", "laundry", "search", "blimp", "crane", "billboard",
	"aerials", "sleeper", "bridge", "tanks", "jury", "moon"]
## How long the pigeons stay away.
const AWAY := 5.0
## Strokes of the figures on the jury's cards, in a box one wide and two high.
const FIGURES := {
	"0": [0, 0, 1, 0, 1, 2, 0, 2, 0, 0], "1": [0.2, 0.4, 0.6, 0, 0.6, 2],
	"9": [1, 1, 0, 1, 0, 0, 1, 0, 1, 2, 0, 2], "8": [0, 0, 1, 0, 1, 2, 0, 2, 0, 0, 0, 1, 1, 1],
	"3": [0, 0, 1, 0, 0.4, 0.9, 1, 1, 1, 2, 0, 2],
}
const MARKS: Array[String] = ["10", "9", "10", "8", "9", "3", "10", "9"]

## {what, box, look, no}
var _scenes: Array[Dictionary] = []
var _kills := 0


func set_up() -> void:
	var made_up := WorldGrammar.number_of(design.level.data) > 0
	for i: int in page.panels.size():
		var panel := page.panels[i]
		var what := panel.picture
		if what == "" and made_up:
			what = PICTURES[(i * 5 + panel.cells.size.x) % PICTURES.size()]
		var box := ComicPage.box_of(panel)
		box.size.y = page.ground_row(panel) * TILE - box.position.y
		var scene := {"what": what, "box": box, "look": page.look_of(panel), "no": i}
		_scenes.append(scene)
		var on := InkSheet.one(design, "Scene%d" % i, ComicPage.LIFE_Z - 1)
		_print(on, scene)
		_print_pencil(InkSheet.one(design, "Pencil%d" % i, WorldDesign.BACKDROP_Z - 1), i)
	_print_desk(InkSheet.one(design, "Desk", WorldDesign.BACKDROP_Z - 1))


func kill(at: Vector2) -> void:
	super(at)
	_kills += 1


func play() -> void:
	for scene: Dictionary in _scenes:
		var box: Rect2 = scene["box"]
		if not seen.intersects(box):
			continue
		match String(scene["what"]):
			"wires":
				_play_wires(scene)
			"laundry":
				_play_laundry(scene)
			"search":
				_play_search(scene)
			"blimp":
				_play_blimp(scene)
			"crane":
				_play_crane(scene)
			"billboard":
				_play_billboard(scene)
			"aerials":
				_play_cat(scene)
			"sleeper":
				_play_sleeper(scene)
			"bridge":
				_play_train(scene)
			"tanks":
				_play_drops(scene)
			"jury":
				_play_jury(scene)
			"moon":
				_play_smoke(scene)
	_play_plane()


## --- the tones of a panel ------------------------------------------------------

static func _tone(scene: Dictionary, called: String) -> Color:
	return (scene["look"] as Dictionary)[called]


## A shade darker than the nearest houses: in front of them, and still behind everything.
static func _dark(scene: Dictionary) -> Color:
	return _tone(scene, "near").darkened(0.28)


static func _at(scene: Dictionary, along: float, up: float) -> Vector2:
	var box: Rect2 = scene["box"]
	return Vector2(box.position.x + box.size.x * along, box.end.y - up)


## --- what stands still ---------------------------------------------------------

func _print(on: InkSheet, scene: Dictionary) -> void:
	var dark := _dark(scene)
	var pane := _tone(scene, "pane")
	match String(scene["what"]):
		"wires":
			for along: float in [0.08, 0.5, 0.94]:
				var foot := _at(scene, along, 0.0)
				on.line(foot, foot - Vector2(0.0, 70.0), dark, 3.0)
				on.line(foot + Vector2(-9.0, -64.0), foot + Vector2(9.0, -64.0), dark, 2.4)
			for span: int in 2:
				for wire: int in 2:
					on.path(_wire(scene, span, wire), dark, 1.0)
		"laundry":
			for along: float in [0.1, 0.9]:
				var foot := _at(scene, along, 0.0)
				on.poly(from_foot(foot, [-15, 0, -15, -74, 0, -84, 15, -74, 15, 0]), dark)
				for i: int in 3:
					on.rect(Rect2(foot + Vector2(-9.0 + 11.0 * (i % 2), -64.0 + 19.0 * i),
						Vector2(7.0, 9.0)), pane if i != 1 else _tone(scene, "far"))
			for row: int in 2:
				on.path(_line(scene, row), dark, 0.9)
		"search":
			for along: float in [0.2, 0.74]:
				var foot := _at(scene, along, 0.0)
				on.poly(from_foot(foot, [-9, 0, -6, -13, 6, -13, 9, 0]), dark)
			for i: int in 26:
				var box: Rect2 = scene["box"]
				on.dab(box.position + Vector2(chance(i) * box.size.x, 8.0 + chance(i + 50) * 62.0),
					Vector2.ONE * (0.6 + 0.7 * chance(i + 9)), _tone(scene, "disc"))
		"crane":
			_print_crane(on, _at(scene, 0.66, 0.0), dark, pane)
		"billboard":
			var foot := _at(scene, 0.42, 0.0)
			for x: float in [-34.0, 34.0]:
				on.line(foot + Vector2(x, 0.0), foot + Vector2(x, -52.0), dark, 4.0)
			on.rect(Rect2(foot + Vector2(-54.0, -104.0), Vector2(108.0, 54.0)), dark)
			on.rect(Rect2(foot + Vector2(-50.0, -100.0), Vector2(100.0, 46.0)), _tone(scene, "far"))
			for i: int in 3:
				on.poly(from_foot(foot + Vector2(-32.0 + 32.0 * i, -104.0), [-5, 0, -3, -6, 3, -6, 5, 0]),
					dark)
		"aerials":
			_print_roofs(on, scene, dark, pane)
		"sleeper":
			var foot := _at(scene, 0.62, 0.0)
			on.poly(from_foot(foot, [-32, 0, -32, -78, -40, -78, 0, -112, 40, -78, 32, -78, 32, 0]), dark)
			on.rect(Rect2(foot + Vector2(18.0, -116.0), Vector2(9.0, 26.0)), dark)
			on.rect(Rect2(foot + Vector2(-26.0, -36.0), Vector2(14.0, 18.0)), _tone(scene, "far"))
			on.rect(Rect2(foot + Vector2(10.0, -36.0), Vector2(14.0, 18.0)), _tone(scene, "far"))
		"bridge":
			_print_bridge(on, scene, dark)
		"tanks":
			for along: float in [0.24, 0.82]:
				_print_tank(on, _at(scene, along, 0.0), dark, _tone(scene, "far"))
		"jury":
			var foot := _at(scene, 0.5, 0.0)
			on.poly(from_foot(foot, [-56, 0, -56, -112, -48, -118, 48, -118, 56, -112, 56, 0]), dark)
			for i: int in 3:
				on.rect(Rect2(foot + Vector2(-46.0 + 34.0 * i, -104.0), Vector2(24.0, 32.0)),
					_tone(scene, "far"))
				on.rect(Rect2(foot + Vector2(-46.0 + 34.0 * i, -48.0), Vector2(24.0, 24.0)),
					_tone(scene, "near"))
		"moon":
			for i: int in 3:
				var foot := _at(scene, 0.14 + 0.13 * i, 0.0)
				var tall := 74.0 + 18.0 * ((i * 2) % 3)
				on.poly(from_foot(foot, [-9, 0, -6, -tall, 6, -tall, 9, 0]), dark)
				on.rect(Rect2(foot + Vector2(-6.6, -tall + 5.0), Vector2(13.2, 5.0)), pane)


func _print_crane(on: InkSheet, foot: Vector2, dark: Color, pane: Color) -> void:
	for x: float in [-5.0, 5.0]:
		on.line(foot + Vector2(x, 0.0), foot + Vector2(x, -108.0), dark, 1.8)
	for i: int in 9:
		var way := 1.0 if i % 2 == 0 else -1.0
		on.line(foot + Vector2(-5.0 * way, -12.0 * i), foot + Vector2(5.0 * way, -12.0 * (i + 1)),
			dark, 1.2)
	on.line(foot + Vector2(-92.0, -108.0), foot + Vector2(40.0, -108.0), dark, 3.0)
	on.line(foot + Vector2(0.0, -124.0), foot + Vector2(-80.0, -108.0), dark, 1.0)
	on.line(foot + Vector2(0.0, -124.0), foot + Vector2(38.0, -108.0), dark, 1.0)
	on.line(foot + Vector2(0.0, -124.0), foot + Vector2(0.0, -108.0), dark, 2.0)
	on.rect(Rect2(foot + Vector2(26.0, -108.0), Vector2(15.0, 12.0)), dark)
	on.rect(Rect2(foot + Vector2(-8.0, -106.0), Vector2(16.0, 13.0)), dark)
	on.rect(Rect2(foot + Vector2(-6.0, -104.0), Vector2(7.0, 7.0)), pane)


func _print_roofs(on: InkSheet, scene: Dictionary, dark: Color, pane: Color) -> void:
	for i: int in 3:
		var foot := _at(scene, 0.16 + 0.33 * i, 0.0)
		var tall := 44.0 + 14.0 * ((i * 2) % 3)
		on.rect(Rect2(foot + Vector2(-26.0, -tall), Vector2(52.0, tall)), dark)
		on.rect(Rect2(foot + Vector2(-17.0, -tall + 10.0), Vector2(8.0, 10.0)), pane)
		on.rect(Rect2(foot + Vector2(5.0, -tall + 10.0), Vector2(8.0, 10.0)), pane)
		var mast := foot + Vector2(-14.0 + 12.0 * i, -tall)
		on.line(mast, mast - Vector2(0.0, 34.0), dark, 1.6)
		for bar: int in 4:
			on.line(mast + Vector2(-10.0 + 2.0 * bar, -32.0 + 5.0 * bar),
				mast + Vector2(10.0 - 2.0 * bar, -32.0 + 5.0 * bar), dark, 1.0)


func _print_bridge(on: InkSheet, scene: Dictionary, dark: Color) -> void:
	var box: Rect2 = scene["box"]
	var deck := box.end.y - 40.0
	var last := Vector2.ZERO
	for i: int in 25:
		var t := float(i) / 24.0
		var hang := absf(fposmod(t * 2.0, 1.0) - 0.5) * 2.0
		var at := Vector2(box.position.x + 4.0 + (box.size.x - 8.0) * t, deck - 8.0 - 50.0 * hang * hang)
		if i > 0:
			on.line(last, at, dark, 1.6)
		on.line(at, Vector2(at.x, deck), dark, 0.7)
		last = at
	on.line(Vector2(box.position.x + 3.0, deck), Vector2(box.end.x - 3.0, deck), dark, 4.0)
	on.rect(Rect2(box.get_center().x - 5.0, deck - 64.0, 10.0, 104.0), dark)
	for i: int in 5:
		on.line(Vector2(box.get_center().x - 5.0, deck - 8.0 - 11.0 * i),
			Vector2(box.get_center().x + 5.0, deck - 14.0 - 11.0 * i), _tone(scene, "far"), 1.0)


func _print_tank(on: InkSheet, foot: Vector2, dark: Color, pale: Color) -> void:
	for x: float in [-13.0, 0.0, 13.0]:
		on.line(foot + Vector2(x * 1.3, 0.0), foot + Vector2(x, -52.0), dark, 2.0)
	on.line(foot + Vector2(-16.0, -8.0), foot + Vector2(14.0, -48.0), dark, 1.0)
	on.line(foot + Vector2(16.0, -8.0), foot + Vector2(-14.0, -48.0), dark, 1.0)
	on.poly(from_foot(foot, [-19, -52, -19, -84, 0, -98, 19, -84, 19, -52]), dark)
	for i: int in 3:
		on.line(foot + Vector2(-19.0, -58.0 - 10.0 * i), foot + Vector2(19.0, -58.0 - 10.0 * i), pale,
			0.8)


## What the draughtsman did not rub out: pale blue lines across the gutters, a ring at each
## corner; and in a gutter wide enough for one, the panel he never drew.
func _print_pencil(on: InkSheet, i: int) -> void:
	var pencil := Palette.with_alpha(Palette.water, 0.32)
	var box := ComicPage.box_of(page.panels[i])
	for y: float in [box.position.y + 1.0, box.end.y + 5.0, box.end.y + 8.0]:
		on.line(Vector2(box.position.x - 30.0, y), Vector2(box.end.x + 30.0, y - 2.0), pencil, 0.6)
	for x: float in [box.position.x - 3.0, box.end.x + 3.0]:
		on.line(Vector2(x, box.position.y - 26.0), Vector2(x + 2.0, box.end.y + 60.0), pencil, 0.6)
		_pencil_ring(on, Vector2(x, box.end.y + 18.0), 4.0, pencil)
	if i + 1 >= page.panels.size():
		return
	var next := ComicPage.box_of(page.panels[i + 1])
	var room := next.position.x - box.end.x
	if room < 9.0 * TILE:
		return
	var plan := Rect2(box.end.x + 22.0, minf(box.position.y, next.position.y) + 14.0, room - 44.0,
		116.0)
	for off: float in [0.0, 2.0]:
		on.line(plan.position + Vector2(-8.0, off), Vector2(plan.end.x + 8.0, plan.position.y - off),
			pencil, 0.9)
		on.line(Vector2(plan.position.x - 8.0, plan.end.y + off), plan.end + Vector2(8.0, -off), pencil,
			0.9)
		on.line(plan.position + Vector2(off, -8.0), Vector2(plan.position.x - off, plan.end.y + 8.0),
			pencil, 0.9)
		on.line(Vector2(plan.end.x + off, plan.position.y - 8.0), plan.end + Vector2(-off, 8.0), pencil,
			0.9)
	on.line(plan.position, plan.end, Color(pencil, 0.18), 0.6)
	on.line(Vector2(plan.end.x, plan.position.y), Vector2(plan.position.x, plan.end.y),
		Color(pencil, 0.18), 0.6)
	# Two people and what they would have said.
	for side: float in [-1.0, 1.0]:
		var foot := Vector2(plan.get_center().x + 46.0 * side, plan.end.y - 6.0)
		if plan.size.x < 150.0 and side > 0.0:
			continue
		_pencil_ring(on, foot + Vector2(0.0, -47.0), 9.0, pencil)
		on.line(foot + Vector2(0.0, -38.0), foot + Vector2(0.0, -17.0), pencil, 0.9)
		on.line(foot + Vector2(0.0, -17.0), foot + Vector2(-8.0, 0.0), pencil, 0.9)
		on.line(foot + Vector2(0.0, -17.0), foot + Vector2(8.0, 0.0), pencil, 0.9)
		on.line(foot + Vector2(0.0, -34.0), foot + Vector2(-20.0 * side, -26.0), pencil, 0.9)
		on.line(foot + Vector2(-20.0 * side, -26.0), foot + Vector2(-34.0 * side, -46.0), pencil, 0.9)
		var said := PackedVector2Array()
		for corner: int in 21:
			said.append(foot + Vector2(-8.0 * side, -80.0)
				+ Vector2.from_angle(TAU * corner / 20.0) * Vector2(27.0, 11.0))
		for corner: int in 20:
			on.line(said[corner], said[corner + 1], pencil, 0.8)
		for row: int in 2:
			on.line(foot + Vector2(-8.0 * side - 16.0, -83.0 + 6.0 * row),
				foot + Vector2(-8.0 * side + 14.0, -83.5 + 6.0 * row), pencil, 0.7)


func _pencil_ring(on: InkSheet, at: Vector2, r: float, tone: Color) -> void:
	var round_it := ring(at, r, 16)
	for i: int in 16:
		on.line(round_it[i], round_it[(i + 1) % 16], tone, 0.7)


## What lies about on the white: a ring from a cup, shavings, the corners of a tape.
func _print_desk(on: InkSheet) -> void:
	var size := design.level.world_size()
	var brown := Palette.shadow_warm.lerp(Palette.paper, 0.72)
	var count := int(size.x / 420.0) + 1
	for i: int in count:
		var at := Vector2(200.0 + 420.0 * i + 60.0 * chance(i), size.y - 44.0 - 20.0 * chance(i + 7))
		match i % 3:
			0:
				on.path(ring(at, 21.0, 26), brown, 2.6)
				on.path(ring(at + Vector2(2.0, 1.0), 18.6, 26), Color(brown, 0.6), 1.0)
			1:
				for curl: int in 5:
					var from := at + Vector2(9.0 * curl, 7.0 * chance(curl + i))
					on.path(PackedVector2Array([from, from + Vector2(3.0, -4.0), from + Vector2(7.0, -3.0),
						from + Vector2(7.0, 1.0)]), brown.darkened(0.12), 1.8)
			2:
				on.piece(at + Vector2(0.0, -4.0), at + Vector2(70.0, -10.0), at + Vector2(70.4, -5.0),
					at + Vector2(0.4, 1.0), Palette.light)
				on.piece(at + Vector2(70.0, -10.0), at + Vector2(70.4, -5.0), at + Vector2(80.0, -8.4),
					at + Vector2(80.0, -8.6), Palette.shadow_warm)
	for panel: ComicPage.Frame in page.panels:
		# One strip of tape to a corner, which is all that holds a panel up.
		var tape := Palette.with_alpha(Palette.light, 0.5)
		var at := panel.outline[0] + Vector2(2.0, 2.0)
		on.piece(at + Vector2(-15.0, 6.0), at + Vector2(6.0, -15.0), at + Vector2(12.0, -9.0),
			at + Vector2(-9.0, 12.0), tape)


## --- what moves -----------------------------------------------------------------

## The wire `wire` between two poles, hanging.
func _wire(scene: Dictionary, span: int, wire: int) -> PackedVector2Array:
	var from := _at(scene, [0.08, 0.5][span], 64.0) + Vector2(-8.0 + 16.0 * wire, 0.0)
	var to := _at(scene, [0.5, 0.94][span], 64.0) + Vector2(-8.0 + 16.0 * wire, 0.0)
	var out := PackedVector2Array()
	for i: int in 9:
		var t := i / 8.0
		out.append(from.lerp(to, t) + Vector2(0.0, 46.0 * t * (1.0 - t)))
	return out


func _play_wires(scene: Dictionary) -> void:
	var gone := since_kill if stir(_at(scene, 0.5, 60.0), 400.0) > 0.0 or since_kill < AWAY else INF
	for i: int in 7:
		var wire := _wire(scene, i % 2, i / 4)
		var at := wire[1 + (i * 3) % 7]
		var way := 1.0 if i % 3 else -1.0
		if gone < AWAY and (_kills > 0):
			var t := gone - 0.05 * i
			if t < 1.4:
				var off := Vector2(way * 90.0 * t, -70.0 * t - 20.0 * t * t)
				if (scene["box"] as Rect2).grow(-6.0).has_point(at + off):
					bird(self, at + off, way, _dark(scene), true, 1.0 if (step + i) % 2 else -0.7)
			elif t > AWAY - 1.0:
				var back := (AWAY - gone) * 60.0
				if (scene["box"] as Rect2).grow(-6.0).has_point(at + Vector2(-way * back, -back)):
					bird(self, at + Vector2(-way * back, -back), way, _dark(scene), true,
						1.0 if (step + i) % 2 else -0.5)
			continue
		var peck := 3.0 if chance(i * 7.0 + floorf(step / 9.0)) > 0.8 else 0.0
		bird(self, at, way if chance(i + floorf(step / 31.0)) > 0.3 else -way, _dark(scene), false, peck)


func _line(scene: Dictionary, row: int) -> PackedVector2Array:
	var from := _at(scene, 0.1, 72.0 - 24.0 * row)
	var to := _at(scene, 0.9, 72.0 - 24.0 * row)
	var out := PackedVector2Array()
	for i: int in 11:
		var t := i / 10.0
		out.append(from.lerp(to, t) + Vector2(0.0, 30.0 * t * (1.0 - t)))
	return out


## Shirts, stockings and one pair of very large drawers.
func _play_laundry(scene: Dictionary) -> void:
	var tones: Array[Color] = [_tone(scene, "pane"), _tone(scene, "disc").lerp(_tone(scene, "far"),
		0.4),
		_tone(scene, "far")]
	for row: int in 2:
		var line := _line(scene, row)
		for i: int in range(2, 9):
			if (i + row) % 5 == 4:
				continue
			var at := line[i]
			var sway := 2.6 * sin(seconds() * 1.7 + i * 0.8 + row) + 5.0 * stir(at) * sin(seconds() * 9.0
				+ i)
			var tone := tones[(i + row) % 3]
			match (i * 2 + row) % 3:
				0:
					poly(PackedVector2Array([at + Vector2(-6.0, 0.0), at + Vector2(6.0, 0.0),
						at + Vector2(10.0, 5.0), at + Vector2(6.0, 7.0), at + Vector2(6.0 + sway, 17.0),
						at + Vector2(-6.0 + sway, 17.0), at + Vector2(-6.0, 7.0), at + Vector2(-10.0, 5.0)]),
						tone)
				1:
					for leg: float in [-4.0, 2.0]:
						piece(at + Vector2(leg, 0.0), at + Vector2(leg + 3.0, 0.0),
							at + Vector2(leg + 3.0 + sway, 13.0), at + Vector2(leg + sway, 13.0), tone)
						piece(at + Vector2(leg + sway, 11.0), at + Vector2(leg + 6.0 + sway, 12.0),
							at + Vector2(leg + 6.0 + sway, 15.0), at + Vector2(leg + sway, 15.0), tone)
				2:
					poly(PackedVector2Array([at + Vector2(-9.0, 0.0), at + Vector2(9.0, 0.0),
						at + Vector2(12.0 + sway, 15.0), at + Vector2(2.0 + sway, 15.0), at + Vector2(0.0, 8.0),
						at + Vector2(-2.0 + sway, 15.0), at + Vector2(-12.0 + sway, 15.0)]), tone)


## Two beams that look for him everywhere but where he is, until somebody screams.
func _play_search(scene: Dictionary) -> void:
	var box: Rect2 = scene["box"]
	for i: int in 2:
		var lamp := _at(scene, [0.2, 0.74][i], 13.0)
		var aim := -PI * 0.5 + 0.55 * sin(seconds() * 0.6 + i * 2.2)
		if stir(lamp) > 0.0:
			aim = lerp_angle(aim, lamp.angle_to_point(killed_at - Vector2(0.0, 12.0)),
				minf(1.0, since_kill * 6.0))
		var out := Vector2.from_angle(aim)
		var far := (lamp.y - box.position.y - 4.0) / maxf(0.3, -out.y)
		far = minf(far, ((box.end.x - 6.0 - lamp.x) if out.x > 0.0 else (lamp.x - box.position.x - 6.0))
			/ maxf(0.05, absf(out.x)))
		var side := out.orthogonal()
		var tone := Color(_tone(scene, "disc"), 0.34)
		piece(lamp - side * 3.0, lamp + side * 3.0, lamp + out * far + side * 12.0,
			lamp + out * far - side * 12.0, tone)


## Very slow, very fat, and with something on a rope behind it.
func _play_blimp(scene: Dictionary) -> void:
	var box: Rect2 = scene["box"]
	var span := box.size.x - 110.0
	var along := absf(fposmod(seconds() * 0.018 + 0.35, 1.0) * 2.0 - 1.0)
	var way := -1.0 if fposmod(seconds() * 0.018 + 0.35, 1.0) < 0.5 else 1.0
	var at := box.position + Vector2(55.0 + span * along, 34.0 + 2.5 * sin(seconds() * 1.3))
	var tone := _tone(scene, "near")
	var body := PackedVector2Array()
	for i: int in 22:
		body.append(at + Vector2.from_angle(TAU * i / 22.0) * Vector2(30.0, 11.0))
	poly(body, tone)
	poly(PackedVector2Array([at + Vector2(-26.0 * way, 0.0), at + Vector2(-38.0 * way, -11.0),
		at + Vector2(-32.0 * way, 0.0), at + Vector2(-38.0 * way, 11.0)]), tone)
	rect(Rect2(at + Vector2(-8.0, 9.0), Vector2(16.0, 6.0)), _dark(scene))
	for i: int in 3:
		rect(Rect2(at + Vector2(-6.0 + 5.0 * i, 10.6), Vector2(3.0, 2.4)), _tone(scene, "pane"))
	line(at + Vector2(-20.0 * way, -4.0), at + Vector2(20.0 * way, -4.0), _tone(scene, "far"), 1.4)
	if stir(at, 400.0) > 0.0:
		# He throws out what he has. It is confetti.
		for i: int in 14:
			var t := since_kill + chance(i) * 0.4
			var bit := at + Vector2((chance(i + 3.0) - 0.5) * 120.0 * minf(1.0, t), 14.0 + 46.0 * t)
			if box.grow(-5.0).has_point(bit):
				rect(Rect2(bit, Vector2(2.6, 1.0 + 1.8 * absf(sin(step + i)))),
					_tone(scene, ["pane", "disc", "near"][i % 3]))


func _play_crane(scene: Dictionary) -> void:
	var foot := _at(scene, 0.66, 0.0)
	var hook := foot + Vector2(-62.0 + 16.0 * sin(seconds() * 0.35), -106.0)
	var loose := 0.09 + 0.5 * maxf(0.0, 1.0 - since_thud / 3.0) + 0.14 * stir(foot)
	var out := Vector2.from_angle(PI * 0.5 + loose * sin(seconds() * 2.4))
	var load_at := hook + out * 40.0
	line(hook, load_at, _dark(scene), 1.0)
	var side := out.orthogonal()
	piece(load_at - side * 11.0, load_at + side * 11.0, load_at + side * 11.0 + out * 13.0,
		load_at - side * 11.0 + out * 13.0, _tone(scene, "near"))
	line(load_at - side * 11.0, load_at + side * 11.0 + out * 13.0, _tone(scene, "pane"), 1.2)


## A pair of eyes, larger than anybody needs. Whatever they are selling, he is it.
func _play_billboard(scene: Dictionary) -> void:
	var middle := _at(scene, 0.42, 77.0)
	var shut := stir(middle) > 0.75 or step % 47 < 2
	var him := design.game.player.global_position - Vector2(0.0, 12.0)
	for side: float in [-1.0, 1.0]:
		var eye := middle + Vector2(23.0 * side, 0.0)
		if shut:
			line(eye + Vector2(-16.0, 0.0), eye + Vector2(16.0, 0.0), _dark(scene), 3.0)
			continue
		var white := PackedVector2Array()
		for i: int in 18:
			white.append(eye + Vector2.from_angle(TAU * i / 18.0) * Vector2(17.0, 13.0))
		poly(white, _tone(scene, "pane"))
		disc(self, eye + (him - eye).normalized() * Vector2(8.0, 5.0), 6.0, _dark(scene), 14)
		line(eye + Vector2(-16.0, -17.0 - 2.0 * side), eye + Vector2(16.0, -17.0 + 2.0 * side),
			_dark(scene), 2.6)


## On the middle roof, with her back to it all.
func _play_cat(scene: Dictionary) -> void:
	var fright := stir(_at(scene, 0.5, 60.0))
	var at := _at(scene, 0.55, 72.0) - Vector2(0.0, 12.0 * maxf(0.0, fright - 0.8) * 5.0)
	var tone := _dark(scene)
	dab(at + Vector2(0.0, -6.0), Vector2(5.4, 7.0), tone)
	dab(at + Vector2(0.0, -14.6), Vector2(4.4, 4.0), tone)
	for side: float in [-1.0, 1.0]:
		poly(from_foot(at + Vector2(2.6 * side, -17.0), [-2, 0, 0.4 * side, -5, 2, 0]), tone)
		if fright > 0.0 or chance(floorf(step / 14.0)) > 0.5:
			dab(at + Vector2(1.8 * side, -14.8), Vector2(1.0, 1.0 + fright), _tone(scene, "pane"))
	var tail := PackedVector2Array()
	for i: int in 7:
		tail.append(at + Vector2(5.0 + 2.2 * i, -1.0 - i * (1.0 + fright * 1.6)
			- 2.4 * sin(seconds() * 2.6 + i * 0.7)))
	path(tail, tone, 2.0 + 2.6 * fright)


## Somebody asleep on the top floor. It takes a kill to wake him, and then he has a look.
func _play_sleeper(scene: Dictionary) -> void:
	var window := _at(scene, 0.62, 62.0)
	var awake := stir(window) > 0.0
	rect(Rect2(window + Vector2(-13.0, -14.0), Vector2(26.0, 26.0)),
		_tone(scene, "pane") if awake else _tone(scene, "near"))
	if awake:
		var up := minf(1.0, since_kill * 4.0) * 13.0
		dab(window + Vector2(0.0, 14.0 - up), Vector2(6.0, 6.6), _dark(scene))
		poly(from_foot(window + Vector2(0.0, 9.0 - up), [-6, 0, 2, -9, 12, -3, 6, 0]), _dark(scene))
		return
	line(window + Vector2(0.0, -14.0), window + Vector2(0.0, 12.0), _dark(scene), 1.6)
	for i: int in 3:
		var t := fposmod(seconds() * 0.35 + i / 3.0, 1.0)
		var at := window + Vector2(16.0 + 20.0 * t + 3.0 * sin(t * 9.0), -16.0 - 32.0 * t)
		var big := 2.0 + 3.4 * t
		path(PackedVector2Array([at, at + Vector2(big, 0.0), at + Vector2(0.0, big), at + Vector2(big,
			big)]), _tone(scene, "disc"), 1.3)


func _play_train(scene: Dictionary) -> void:
	var box: Rect2 = scene["box"]
	var t := fposmod(seconds() * 34.0, box.size.x * 2.2)
	for car: int in 4:
		var x := box.position.x + t - car * 21.0
		if x < box.position.x + 5.0 or x + 18.0 > box.end.x - 5.0:
			continue
		rect(Rect2(x, box.end.y - 53.0, 18.0, 11.0), _tone(scene, "near") if car > 0 else _dark(scene))
		for i: int in 3:
			rect(Rect2(x + 2.4 + 5.0 * i, box.end.y - 50.4, 3.0, 4.0), _tone(scene, "pane"))


## It has been going to drip for years; a panel falling over makes it rain.
func _play_drops(scene: Dictionary) -> void:
	for i: int in 2:
		var tank := _at(scene, [0.24, 0.82][i], 50.0)
		var many := 1 + int(5.0 * maxf(0.0, 1.0 - since_thud / 2.0)) + int(3.0 * stir(tank))
		for d: int in many:
			var t := fposmod(seconds() * 0.9 + d * 0.37 + i * 0.5, 1.0)
			dab(tank + Vector2(-9.0 + 5.0 * d, 46.0 * t * t), Vector2(1.2, 2.0), _tone(scene, "pane"))
	for i: int in 4:
		var turn := seconds() * (0.5 + 0.1 * i) + i * 1.7
		var at := _at(scene, 0.5 + 0.32 * sin(turn), 92.0 + 16.0 * sin(turn * 2.3))
		var flap := 1.0 if (step + i) % 4 < 2 else -0.5
		for side: float in [-1.0, 1.0]:
			poly(PackedVector2Array([at, at + Vector2(5.0 * side, -3.6 * flap), at + Vector2(9.0 * side,
				-1.0 * flap), at + Vector2(5.0 * side, 1.6)]), _dark(scene))
		dab(at, Vector2(1.5, 2.4), _dark(scene))


## Three people with nothing to do all day but this.
func _play_jury(scene: Dictionary) -> void:
	var foot := _at(scene, 0.5, 0.0)
	var up := stir(foot, 300.0)
	var dark := _dark(scene)
	for i: int in 3:
		var at := foot + Vector2(-34.0 + 34.0 * i, -72.0)
		var bob := 1.2 * sin(seconds() * (1.1 + 0.3 * i) + i)
		dab(at + Vector2(0.0, -13.0 + bob), Vector2(5.0, 5.6), dark)
		piece(at + Vector2(-5.0, -9.0 + bob), at + Vector2(5.0, -9.0 + bob), at + Vector2(9.0, 0.0),
			at + Vector2(-9.0, 0.0), dark)
		if i == 1:
			rect(Rect2(at + Vector2(-5.6, -22.0 + bob), Vector2(11.2, 5.0)), dark)
		if up <= 0.0:
			continue
		var rise := minf(1.0, since_kill * 5.0 - i * 0.4) * 24.0
		if rise <= 0.0:
			continue
		var card := at + Vector2(0.0, -8.0 - rise)
		line(at + Vector2(6.0, -4.0), card + Vector2(4.0, 8.0), dark, 2.0)
		rect(Rect2(card - Vector2(9.5, 9.5), Vector2(19.0, 18.0)), dark)
		rect(Rect2(card - Vector2(8.0, 8.0), Vector2(16.0, 15.0)), _tone(scene, "disc"))
		_write_mark(card, MARKS[(_kills * 3 + i) % MARKS.size()], dark)


func _write_mark(at: Vector2, said: String, tone: Color) -> void:
	var wide := said.length() * 7.0 - 2.5
	for i: int in said.length():
		var from := at + Vector2(-wide * 0.5 + 7.0 * i, -5.0)
		path(from_foot(from, FIGURES[said[i]], 4.5), tone, 1.6)


func _play_smoke(scene: Dictionary) -> void:
	for i: int in 3:
		var top := _at(scene, 0.14 + 0.13 * i, 74.0 + 18.0 * ((i * 2) % 3))
		for puff: int in 4:
			var t := fposmod(seconds() * 0.22 + puff * 0.25 + i * 0.11, 1.0)
			var at := top + Vector2(34.0 * t * t + 3.0 * sin(t * 8.0 + i), -4.0 - 34.0 * t)
			if (scene["box"] as Rect2).grow(-8.0).has_point(at):
				dab(at, Vector2.ONE * (3.0 + 6.0 * t), Color(_tone(scene, "far"), 1.0 - t * 0.6))


## Somebody has folded a page he did not like. It goes down in whichever gutter is near.
func _play_plane() -> void:
	var i := int(seconds() / 9.0)
	var t := fposmod(seconds(), 9.0) / 9.0
	var gaps: Array[float] = []
	for panel: int in page.panels.size() - 1:
		var from := ComicPage.box_of(page.panels[panel]).end.x
		var to := ComicPage.box_of(page.panels[panel + 1]).position.x
		if to - from > 30.0 and to > seen.position.x and from < seen.end.x:
			gaps.append((from + to) * 0.5)
	if gaps.is_empty():
		return
	var at := Vector2(gaps[i % gaps.size()] + 12.0 * sin(t * 22.0),
		lerpf(seen.position.y, seen.end.y, t))
	var way := signf(cos(t * 22.0))
	var grey := Palette.steel.lerp(Palette.paper, 0.45)
	poly(PackedVector2Array([at + Vector2(9.0 * way, 3.0), at + Vector2(-8.0 * way, -3.0),
		at + Vector2(-5.0 * way, 1.0)]), grey)
	poly(PackedVector2Array([at + Vector2(9.0 * way, 3.0), at + Vector2(-5.0 * way, 1.0),
		at + Vector2(-7.0 * way, 5.0)]), grey.darkened(0.2))
