class_name TowerLife
extends PageLife
## Who is still up in the house on the third page. Nobody comes out.
##
## A window with somebody behind it is printed here, over the ones the paper's shader has:
## a cat on a sill, a trombone, two who are not on speaking terms, one who walks up and down.
## They are black on yellow and as flat as the glass, so nobody takes them for a guard; and
## when somebody is killed on their landing the dark windows round it go on, and there is a
## head in each.
##
## The rest is weather. It rains on every ledge, a cloud goes over the moon, the gutters
## run, and a landing in the street is a landing in a puddle.

## The windows as noir.gdshader has them: a bay's width, and the glass in it, up from the
## floor.
const BAY := 52.0
const GLASS := Rect2(14.0, 26.0, 24.0, 43.0)
const SASH := 46.0
const SPLASHES := 16
## Out of a hundred windows, those with somebody to see.
const HOME := 0.46
const MANY := 9

var _tones: Dictionary = {}
var _left_wall := 0.0
var _bays := 0
var _street := 0.0
var _roof := 0.0
var _storeys := 0
## Tops of stone and gratings that are open to the page: where rain lands.
var _ledges: Array[Vector2] = []


func set_up() -> void:
	_tones = page.look_of(page.panels[0])
	var data := design.level.data
	var size := design.level.world_size()
	_left_wall = 2.0 * TILE
	_bays = int((size.x - 4.0 * TILE) / BAY)
	_street = TowerPage.street_row(data) * TILE
	_roof = TowerPage.roof_row(data) * TILE
	_storeys = int((_street - _roof) / TowerPage.STOREY)
	for y: int in range(1, data.rows):
		for x: int in range(2, data.cols - 2):
			var kind := data.kind_at(x, y)
			if kind in [Tiles.Kind.SOLID, Tiles.Kind.PLATFORM] \
					and data.kind_at(x, y - 1) == Tiles.Kind.EMPTY:
				_ledges.append(Vector2(x, y) * TILE)
	var on := InkSheet.one(design, "House", WorldDesign.TERRAIN_Z)
	_print_pipes(on)
	_print_roof(on)
	_print_street(on)


## A drainpipe down each side of the front, with a bracket to a storey.
func _print_pipes(on: InkSheet) -> void:
	var dim: Color = _tones["far"]
	var right := design.level.world_size().x - 2.0 * TILE
	for x: float in [_left_wall + 5.0, right - 5.0]:
		on.line(Vector2(x, _roof + TILE), Vector2(x, _street), _tones["night"], 4.4)
		on.line(Vector2(x - 0.8, _roof + TILE), Vector2(x - 0.8, _street), dim, 1.0)
		for i: int in _storeys:
			var y := _street - TowerPage.STOREY * (i + 0.42)
			on.line(Vector2(x - 4.0, y), Vector2(x + 4.0, y), dim, 1.6)


## Pots, an aerial and a tin cockerel, against the sky and in its own tone.
func _print_roof(on: InkSheet) -> void:
	var tone: Color = (_tones["wall"] as Color).lerp(_tones["night"], 0.35)
	for stack: Array in [[150.0, 3], [388.0, 2]]:
		var foot := Vector2(float(stack[0]), _roof)
		var pots := int(stack[1])
		on.poly(from_foot(foot, [-9 * pots, 0, -8 * pots, -34, 8 * pots, -34, 9 * pots, 0]), tone)
		for i: int in pots:
			var x := (i - (pots - 1) * 0.5) * 14.0
			on.poly(from_foot(foot + Vector2(x, -34.0), [-4, 0, -3, -13, 3, -13, 4, 0]), tone)
	var mast := Vector2(262.0, _roof)
	on.line(mast, mast + Vector2(0.0, -64.0), tone, 2.0)
	for i: int in 4:
		on.line(mast + Vector2(-13.0 + 2.0 * i, -62.0 + 7.0 * i), mast + Vector2(13.0 - 2.0 * i,
			-62.0 + 7.0 * i), tone, 1.3)


## A lamp nobody has mended, and what the rain has left lying.
func _print_street(on: InkSheet) -> void:
	var tone: Color = _tones["night"]
	var foot := Vector2(_left_wall + 236.0, _street)
	on.line(foot, foot + Vector2(0.0, -66.0), tone, 3.4)
	on.path(from_foot(foot, [0, -64, 4, -74, 15, -76]), tone, 2.6)
	on.poly(from_foot(foot, [9, -76, 21, -76, 24, -69, 6, -69]), tone)
	on.poly(from_foot(foot, [-6, 0, -4, -7, 4, -7, 6, 0]), tone)


func dust() -> Array[Color]:
	return [(_tones["pale"] as Color).lerp(_tones["far"], 0.35), _tones["night"]]


func play() -> void:
	for floor_no: int in _storeys:
		var foot := _street - TowerPage.STOREY * floor_no
		if foot < seen.position.y or foot - TowerPage.STOREY > seen.end.y:
			continue
		for bay: int in _bays:
			_play_window(bay, floor_no, Vector2(_left_wall + BAY * bay, foot))
	_play_rain()
	if seen.position.y < _roof:
		_play_roof()
	if seen.end.y > _street - 60.0:
		_play_street()


## --- the windows ------------------------------------------------------------------

func _play_window(bay: int, floor_no: int, corner: Vector2) -> void:
	var no := bay * 7.0 + floor_no * 31.0
	var middle := corner + Vector2(GLASS.get_center().x, -GLASS.get_center().y)
	var stirred := stir(middle, 150.0)
	var home := chance(no) < HOME
	if not home and stirred <= 0.0:
		return
	var glass := Rect2(corner + Vector2(GLASS.position.x, -GLASS.end.y), GLASS.size)
	rect(glass, _tones["pane"])
	var foot := Vector2(middle.x, corner.y - GLASS.position.y)
	if stirred > 0.0:
		_play_head(foot, glass, no)
	else:
		# One storey never has the same neighbour twice.
		_play_somebody((bay * 2 + floor_no * 5) % MANY, foot, glass, no)
	var night: Color = _tones["night"]
	line(Vector2(glass.position.x, corner.y - SASH - 1.2), Vector2(glass.end.x, corner.y - SASH - 1.2),
		night, 2.4)
	line(Vector2(middle.x, glass.position.y), Vector2(middle.x, glass.end.y), night, 1.6)


## Whoever it is has come to look, and looks at him.
func _play_head(foot: Vector2, glass: Rect2, no: float) -> void:
	var night: Color = _tones["night"]
	var him := design.game.player.global_position
	var lean := clampf((him.x - foot.x) / 60.0, -1.0, 1.0) * 4.0
	var bob := 1.2 * sin(seconds() * 5.0 + no)
	poly(from_foot(foot, [-9, 0, -7, -8, 0, -11, 7, -8, 9, 0]), night)
	var head := foot + Vector2(lean, -16.0 + bob)
	disc(self, head, 5.4, night, 14)
	match int(no) % 3:
		0:
			poly(from_foot(head, [-5, -3, 0, -13, 5, -3]), night)
			dab(head + Vector2(0.0, -12.0), Vector2(1.8, 1.8), night)
		1:
			for i: int in 3:
				dab(head + Vector2(-4.0 + 4.0 * i, -5.0), Vector2(2.4, 2.4), night)
	for side: float in [-1.0, 1.0]:
		dab(head + Vector2(side * 2.0 + lean * 0.4, -0.6), Vector2(1.1, 1.5), _tones["pane"])
	if since_kill < 0.5:
		rect(Rect2(glass.position, Vector2(glass.size.x, glass.size.y * (1.0 - since_kill * 2.0))),
			_tones["night"])


func _play_somebody(who: int, foot: Vector2, glass: Rect2, no: float) -> void:
	var night: Color = _tones["night"]
	var t := seconds() + no
	match who:
		0:
			_cat(foot, t)
		1:
			# A trombone, and the slide goes where the tune does.
			_bust(foot + Vector2(-6.0, 0.0), 0.0)
			var out := 5.0 + 4.0 * sin(t * 3.1)
			line(foot + Vector2(-3.0, -15.0), foot + Vector2(3.0 + out * 0.8, -12.0), night, 1.4)
			line(foot + Vector2(-3.0, -12.6), foot + Vector2(3.0 + out * 0.8, -9.6), night, 1.4)
			poly(from_foot(foot, [-2, -17, 5, -22, 7, -17, -2, -14]), night)
		2:
			# Up and down, up and down.
			var x := fposmod(t * 9.0, 60.0)
			x = x - 15.0 if x < 30.0 else 45.0 - x
			if absf(x) < 6.0:
				_bust(foot + Vector2(x, 0.0), 0.0)
		3:
			# They are not talking.
			_bust(foot + Vector2(-7.0, 0.0), -1.5)
			_bust(foot + Vector2(7.0, 0.0), 1.5 if fposmod(t, 7.0) > 1.2 else -1.5)
		4:
			_plant(foot, t)
		5:
			_bowl(foot, t)
		6:
			# A candle, and somebody who will finish this chapter.
			_bust(foot + Vector2(-5.0, 0.0), 1.0)
			line(foot + Vector2(7.0, 0.0), foot + Vector2(7.0, -8.0), night, 2.6)
			dab(foot + Vector2(7.0 + 0.7 * sin(t * 11.0), -11.0), Vector2(1.6, 2.8), _tones["pale"])
			poly(from_foot(foot, [-3, -5, 3, -8, 3, -2, -3, 0]), night)
		7:
			# A clock with a long case and all the time in the world.
			rect(Rect2(foot + Vector2(-6.0, -34.0), Vector2(12.0, 34.0)), night)
			disc(self, foot + Vector2(0.0, -28.0), 4.0, _tones["pane"], 12)
			line(foot + Vector2(0.0, -28.0), foot + Vector2(0.0, -28.0)
				+ Vector2.from_angle(t * 0.4) * 3.2, night, 1.0)
			var swing := foot + Vector2(3.0 * sin(t * PI), -7.0)
			line(foot + Vector2(0.0, -20.0), swing, _tones["pane"], 1.0)
			dab(swing, Vector2(1.8, 1.8), _tones["pane"])
		8:
			# A blind that will not stay where it is put.
			var down := 12.0 + 9.0 * (0.5 + 0.5 * sin(t * 0.7)) + (6.0 if step % 47 < 2 else 0.0)
			rect(Rect2(glass.position, Vector2(glass.size.x, down)), _tones["far"])
			line(Vector2(foot.x + 7.0, glass.position.y + down), Vector2(foot.x + 7.0,
				glass.position.y + down + 5.0), night, 1.0)


## Shoulders, and a head that looks `way`.
func _bust(foot: Vector2, way: float) -> void:
	var night: Color = _tones["night"]
	poly(from_foot(foot, [-6, 0, -5, -9, 0, -12, 5, -9, 6, 0]), night)
	disc(self, foot + Vector2(way * 0.6, -16.0), 4.2, night, 12)
	dab(foot + Vector2(way * 2.6, -15.4), Vector2(2.0, 1.2), night)


func _cat(foot: Vector2, t: float) -> void:
	var night: Color = _tones["night"]
	poly(from_foot(foot, [-6, 0, -6, -8, -2, -14, 3, -12, 5, 0]), night)
	var head := foot + Vector2(-2.0 + sin(t * 0.7), -17.0)
	disc(self, head, 4.0, night, 12)
	for side: float in [-1.0, 1.0]:
		poly(from_foot(head, [side * 0.6, -3, side * 3.4, -7.4, side * 4, -1.6]), night)
		if fposmod(t, 4.3) > 0.2:
			dab(head + Vector2(side * 1.6, -0.4), Vector2(0.7, 1.2), _tones["pane"])
	var flick := 3.4 * sin(t * 2.3)
	path(from_foot(foot, [4, -1, 8, -2, 9.5, -6, 8 + flick * 0.6, -11]), night, 1.8)


func _plant(foot: Vector2, t: float) -> void:
	var night: Color = _tones["night"]
	poly(from_foot(foot, [-5, 0, -6, -8, 6, -8, 5, 0]), night)
	for i: int in 5:
		var tip := Vector2(-10.0 + 5.0 * i + 0.8 * sin(t + i), -20.0 - 5.0 * (2 - absi(i - 2)))
		path(PackedVector2Array([foot + Vector2(0.0, -8.0), foot + Vector2(tip.x * 0.4, tip.y * 0.8),
			foot + tip]), night, 1.6)
		dab(foot + tip, Vector2(2.8, 1.5), night)


## One goldfish. It has seen all this.
func _bowl(foot: Vector2, t: float) -> void:
	var night: Color = _tones["night"]
	disc(self, foot + Vector2(0.0, -9.0), 9.6, night, 18)
	disc(self, foot + Vector2(0.0, -9.0), 8.2, _tones["far"], 18)
	var way := 1.0 if cos(t * 0.8) > 0.0 else -1.0
	var at := foot + Vector2(4.4 * sin(t * 0.8), -8.0 + sin(t * 1.9))
	dab(at, Vector2(2.8, 1.7), _tones["pane"])
	poly(from_foot(at, [-2 * way, 0, -5 * way, -2, -5 * way, 2]), _tones["pane"])


## --- the weather ------------------------------------------------------------------

func _play_rain() -> void:
	if _ledges.is_empty():
		return
	var tone: Color = (_tones["pale"] as Color).lerp(_tones["far"], 0.3)
	for i: int in SPLASHES * 5:
		var beat := step + i * 3
		var at := _ledges[int(chance(i * 1.7 + floorf(beat / 4.0)) * _ledges.size()) % _ledges.size()]
		at.x += TILE * chance(i + floorf(beat / 4.0) * 0.3)
		if not seen.has_point(at):
			continue
		var t := beat % 4
		for side: float in [-1.0, 1.0]:
			line(at + Vector2(side * (1.0 + t), -1.0 - t * 0.6), at + Vector2(side * (2.6 + t * 1.6),
				-3.0 - t * 0.5), tone, 0.8)


func _play_roof() -> void:
	var dim: Color = _tones["far"]
	# The moon has company.
	var size := design.level.world_size()
	for i: int in 2:
		var x := fposmod(seconds() * (5.0 + 2.0 * i) + 210.0 * i, size.x + 160.0) - 80.0
		var at := Vector2(x, 58.0 + 26.0 * i)
		for puff: Array in [[-24, 2, 13, 5], [-6, -2, 17, 8], [15, 1, 15, 6]]:
			dab(at + Vector2(puff[0], puff[1]), Vector2(puff[2], puff[3]), _tones["night"])
	for i: int in 3:
		var t := seconds() * 0.8 + i * 2.1
		var at := Vector2(size.x * 0.66 + 60.0 * sin(t + i), 60.0 + 20.0 * sin(t * 1.7 + i))
		var up := 3.0 * sin(seconds() * 13.0 + i)
		path(from_foot(at, [-7, -up, -3, up * 0.4 - 1, 0, 0, 3, up * 0.4 - 1, 7, -up]), _tones["night"],
			1.8)
	# Smoke, from whoever has coal.
	for stack: float in [136.0, 381.0]:
		for i: int in 5:
			var t := fposmod(seconds() * 0.3 + i * 0.2, 1.0)
			dab(Vector2(stack + 16.0 * t + 3.0 * sin(t * 9.0 + i), _roof - 50.0 - 46.0 * t),
				Vector2(3.0 + 6.0 * t, 2.4 + 3.6 * t), Palette.with_alpha(dim, 0.8 * (1.0 - t)))
	# The cockerel, who shows where the wind is and, when there is a fight, does not.
	var mast := Vector2(262.0, _roof - 66.0)
	var turn := cos(seconds() * 0.5 + 9.0 * stir(mast) * seconds())
	var tone: Color = (_tones["wall"] as Color).lerp(_tones["night"], 0.35)
	var cock := PackedVector2Array()
	for p: Vector2 in from_foot(Vector2.ZERO, [-10, -9, -6, -6, 0, -5, 4, -11, 8, -11, 10, -8, 7, -7,
		5,
			-1, 0, 1, -5, 0]):
		cock.append(mast + Vector2(p.x * turn, p.y))
	poly(cock, tone)


## Steam from a grating, and rings in what lies about.
func _play_street() -> void:
	var pale: Color = _tones["far"]
	for i: int in 6:
		var t := fposmod(seconds() * 0.35 + i / 6.0, 1.0)
		dab(Vector2(_left_wall + 292.0 + 9.0 * sin(t * 5.0 + i), _street - 4.0 - 44.0 * t),
			Vector2(4.0 + 8.0 * t, 3.0 + 5.0 * t), Palette.with_alpha(pale, 0.55 * (1.0 - t)))
	var lamp := Vector2(_left_wall + 251.0, _street - 68.0)
	if chance(floorf(seconds() * 7.0)) > 0.25:
		poly(PackedVector2Array([lamp + Vector2(-7.0, 0.0), lamp + Vector2(7.0, 0.0),
			lamp + Vector2(26.0, 68.0), lamp + Vector2(-26.0,
				68.0)]), Palette.with_alpha(_tones["pane"], 0.16))
		dab(lamp, Vector2(5.0, 2.2), _tones["pane"])
	for i: int in 3:
		var at := Vector2(_left_wall + 30.0 + 122.0 * i, _street + 8.0)
		var t := fposmod(seconds() * 0.9 + i * 0.37, 1.0)
		dab(at, Vector2(15.0, 2.6), pale)
		dab(at, Vector2(13.0 * t, 2.2 * t), _tones["night"])
