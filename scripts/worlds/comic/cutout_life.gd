class_name CutoutLife
extends PageLife
## What moves on the cut-out page: the advertisements, which would do anything to be looked
## at, and the ants, who have come for the paste.
##
## Its paper is loose. A piece that comes out of the page takes a handful of snippets with
## it, a kill makes the paper dolls throw up their hands and one of a hundred tin knights
## fall over, and the ants run wherever it is heavy underfoot.

## Snippets a cut lets go, and how long one takes to come down.
const SNIPS := 11
const SNIP_TIME := 1.6

## {what, box, tone, no}
var _ads: Array[Dictionary] = []
var _pieces: Array[CutPiece] = []
var _cut: Dictionary = {}
## {at, age, no}
var _snips: Array[Dictionary] = []


func set_up() -> void:
	var on := InkSheet.one(design, "Things", WorldDesign.TERRAIN_Z)
	for i: int in page.panels.size():
		var panel := page.panels[i]
		var box := ComicPage.box_of(panel)
		box.size.y = page.ground_row(panel) * TILE - box.position.y
		_ads.append({"what": panel.picture, "box": box, "tone": page.look_of(panel)["near"], "no": i})
	_print_things(on)


## A page that has been in a drawer: the binder's holes, two staples, a cup, and somebody's
## sums.
func _print_things(on: InkSheet) -> void:
	var size := design.level.world_size()
	var blue := Color(Palette.water, 0.7)
	for i: int in int(size.y / 130.0) + 1:
		for x: float in [15.0, size.x - 15.0]:
			disc(on, Vector2(x, 60.0 + 130.0 * i), 6.4, Palette.ink)
			disc(on, Vector2(x, 60.6 + 130.0 * i), 5.2, Palette.shadow_warm.darkened(0.5))
	for i: int in 2:
		var at := Vector2(size.x * 0.5, size.y * (0.18 + 0.6 * i))
		on.line(at + Vector2(-9.0, 0.0), at + Vector2(9.0, 0.0), Palette.steel_dark, 1.6)
	for panel: ComicPage.Frame in page.panels:
		if panel.head == "" or chance(panel.cells.position.x + panel.cells.position.y) < 0.4:
			continue
		var from := ComicPage.box_of(panel).position + Vector2(5.0, 19.0)
		var wide := minf(panel.cells.size.x * TILE - 14.0, panel.head.length() * 9.0)
		on.path(PackedVector2Array([from, from + Vector2(wide * 0.5, 1.6), from + Vector2(wide, -0.6)]),
			blue, 1.3)


func meet(piece_of_it: CutPiece) -> void:
	_pieces.append(piece_of_it)


func start_over() -> void:
	super()
	_cut.clear()
	_snips.clear()


func play() -> void:
	for ad: Dictionary in _ads:
		if seen.intersects(ad["box"]):
			_play_ad(ad)
	_play_ants()
	_play_snips()


## --- the advertisements --------------------------------------------------------

func _play_ad(ad: Dictionary) -> void:
	var box: Rect2 = ad["box"]
	var tone: Color = ad["tone"]
	var foot := Vector2(box.get_center().x, box.end.y)
	var stirred := stir(foot, 300.0)
	match String(ad["what"]):
		"moustache":
			var twitch := 9.0 if step % 38 in [0, 1, 4, 5] else 0.0
			AdArt.moustache(self, foot + Vector2(0.0, -34.0), tone, twitch + 14.0 * stirred)
		"boots":
			var up: Array[float] = []
			for i: int in 2:
				up.append(absf(sin(seconds() * (2.6 + 5.0 * stirred) + i * 1.3)) * (7.0 + 9.0 * stirred))
			AdArt.boots(self, foot + Vector2(box.size.x * 0.2, 0.0), tone, up)
		"dolls":
			for i: int in int(box.size.x / 20.0):
				var wave := 10.0 * stirred if stirred > 0.0 \
					else 4.0 * maxf(0.0, sin(seconds() * 1.6 - i * 0.6))
				AdArt.doll(self, Vector2(box.position.x + 12.0 + 20.0 * i, foot.y - 2.0), tone, wave)
		"monocle":
			AdArt.monocle(self, foot + Vector2(box.size.x * 0.22, -34.0), tone, seconds() * 1.4)
		"knights":
			_play_knight(box, tone)
		"jar":
			_play_ghost(foot + Vector2(box.size.x * 0.1, 0.0), tone, stirred)
		"rocket":
			_play_rocket(Vector2(box.position.x + 54.0, foot.y), box, tone)
		"ants":
			_play_tunnels(foot + Vector2(box.size.x * 0.24, 0.0))
		"trophy":
			_glint(foot + Vector2(-box.size.x * 0.2 - 6.0, -34.0))
		"muscle":
			_glint(foot + Vector2(-box.size.x * 0.24 + 38.0, -70.0))


## One knight of the hundred is not glued to his stand.
func _play_knight(box: Rect2, tone: Color) -> void:
	var many := int(box.size.x / 22.0)
	var at := Vector2(box.position.x + 14.0 + 22.0 * (many / 2) + 11.0, box.end.y)
	var over := 0.0
	if stir(at) > 0.0:
		over = PI * 0.5 * clampf(since_kill * 3.0, 0.0, 1.0) * clampf((STIR - since_kill) * 2.0, 0.0, 1.0)
	else:
		over = 0.1 * sin(seconds() * 2.2)
	var turn := Transform2D(over, at)
	var pale := tone.lerp(Palette.paper, 0.35)
	shape(turn * PackedVector2Array([Vector2(-4.0, 0.0), Vector2(-3.0, -14.0), Vector2(-5.0, -24.0),
		Vector2(-3.0, -31.0), Vector2(0.0, -34.0), Vector2(3.0, -31.0), Vector2(5.0, -24.0),
		Vector2(3.0, -14.0), Vector2(4.0, 0.0)]), pale, tone, 1.0)
	line(turn * Vector2(-2.0, -28.0), turn * Vector2(3.0, -28.0), tone, 1.2)


## He knocks on the glass. Shaken, he is very small.
func _play_ghost(foot: Vector2, tone: Color, stirred: float) -> void:
	var glass := PackedVector2Array([foot + Vector2(-20.0, 0.0), foot + Vector2(-23.0, -8.0),
		foot + Vector2(-23.0, -42.0), foot + Vector2(-14.0, -50.0), foot + Vector2(14.0, -50.0),
		foot + Vector2(23.0, -42.0), foot + Vector2(23.0, -8.0), foot + Vector2(20.0, 0.0)])
	shape(glass, Palette.paper, Palette.ink, 1.8)
	rect(Rect2(foot + Vector2(-16.0, -58.0), Vector2(32.0, 8.0)), Palette.ink)
	rect(Rect2(foot + Vector2(-14.0, -56.4), Vector2(28.0, 5.0)), tone)
	var big := 1.0 - 0.5 * stirred
	var at := foot + Vector2(7.0 * sin(seconds() * 0.9) + 2.0 * stirred * sin(step * 2.0),
		-9.0 - 5.0 * absf(sin(seconds() * 1.3)))
	var body := PackedVector2Array()
	for p: Vector2 in [Vector2(-9.0, 0.0), Vector2(-9.0, -18.0), Vector2(-5.0, -26.0),
		Vector2(0.0, -28.0),
			Vector2(5.0, -26.0), Vector2(9.0, -18.0), Vector2(9.0, 0.0), Vector2(5.0, -4.0),
			Vector2(0.0, 0.0), Vector2(-5.0, -4.0)]:
		body.append(at + p * big)
	shape(body, tone.lerp(Palette.paper, 0.6), tone, 1.3)
	for side: float in [-1.0, 1.0]:
		dab(at + Vector2(3.4 * side, -18.0) * big, Vector2(1.5, 2.2 + stirred), Palette.ink)
	dab(at + Vector2(0.0, -11.0) * big, Vector2(1.6, 1.4 + 2.0 * stirred), Palette.ink)
	line(foot + Vector2(-17.0, -40.0), foot + Vector2(-17.0, -12.0), Palette.with_alpha(tone, 0.4),
		2.4)


## It goes up as far as the paper does, on a string, and comes down again.
func _play_rocket(foot: Vector2, box: Rect2, tone: Color) -> void:
	var t := fposmod(seconds(), 5.0)
	var room := box.size.y - 42.0
	var up := 0.0
	if t > 2.4:
		up = room * minf(1.0, pow((t - 2.4) * 1.4, 2.0)) * (1.0 if t < 4.2 else 1.0 - (t - 4.2) / 0.8)
	var at := foot - Vector2(0.0, 4.0 + up)
	shape(from_foot(at, [-6, 0, -7, -20, 0, -36, 7, -20, 6, 0]), Palette.paper, Palette.ink, 1.5)
	poly(from_foot(at, [-6.4, -21, 0, -35, 6.4, -21]), tone)
	poly(from_foot(at, [-6, -9, -13, 2, -6, 0]), tone)
	poly(from_foot(at, [6, -9, 13, 2, 6, 0]), tone)
	dab(at + Vector2(0.0, -15.0), Vector2(2.6, 2.6), Palette.ink)
	if t > 2.0 and t < 4.2:
		for i: int in 3:
			dab(at + Vector2(-5.0 + 5.0 * i, 4.0 + 3.0 * ((step + i) % 3)), Vector2(3.0, 2.6),
				Palette.light if i % 2 == 0 else tone)


## What is glass or silver catches the light, now and then.
func _glint(at: Vector2) -> void:
	var t := step % 33
	if t > 4:
		return
	var big := [3.0, 7.0, 9.0, 6.0, 2.0][t] as float
	poly(PackedVector2Array([at + Vector2(0.0, -big), at + Vector2(1.4, -1.4), at + Vector2(big, 0.0),
		at + Vector2(1.4, 1.4), at + Vector2(0.0, big), at + Vector2(-1.4, 1.4), at + Vector2(-big, 0.0),
		at + Vector2(-1.4, -1.4)]), Palette.paper)


## --- the ants --------------------------------------------------------------------

func _play_tunnels(foot: Vector2) -> void:
	for i: int in 5:
		var t := fposmod(seconds() * 0.12 + i * 0.2, 1.0)
		var way := PackedVector2Array([Vector2(-30.0, -42.0), Vector2(-22.0, -30.0), Vector2(-4.0, -28.0),
			Vector2(8.0, -16.0), Vector2(26.0, -14.0)])
		var leg := mini(3, int(t * 4.0))
		_ant(foot + way[leg].lerp(way[leg + 1], t * 4.0 - leg), (way[leg + 1] - way[leg]).normalized())


## A line of them, in the paper under each row, under the feet of everybody and nowhere near
## as large. They go for the staples.
func _play_ants() -> void:
	for ad: Dictionary in _ads:
		var box: Rect2 = ad["box"]
		if int(ad["no"]) % 3 != 0 or not seen.grow(30.0).has_point(Vector2(box.get_center().x,
			box.end.y)):
			continue
		var hurry := 1.0 + 5.0 * maxf(0.0, 1.0 - since_thud / 2.0)
		for i: int in 9:
			var x := box.position.x + fposmod(seconds() * 9.0 * hurry + 13.0 * i, box.size.x - 8.0) + 4.0
			var at := Vector2(x, box.end.y + 21.0 + 1.6 * sin(x * 0.13 + i))
			if not design.level.is_solid_at(at) or not design.level.is_solid_at(at + Vector2(8.0, 0.0)):
				continue
			_ant(at, Vector2.RIGHT)


func _ant(at: Vector2, way: Vector2) -> void:
	for i: int in 3:
		dab(at + way * (1.7 * i - 1.7), Vector2(1.0, 0.8), Palette.ink)


## --- what comes off -----------------------------------------------------------------

func _play_snips() -> void:
	_pieces.assign(_pieces.filter(is_instance_valid))
	for one: CutPiece in _pieces:
		if one.stand != CutPiece.Stand.FALLING or _cut.has(one.post):
			continue
		_cut[one.post] = true
		var box := one.printed_box()
		for i: int in SNIPS:
			_snips.append({"age": 0.0, "no": i, "at": Vector2(
				box.position.x + box.size.x * chance(i + box.position.x), box.position.y)})
	for snip: Dictionary in _snips:
		snip["age"] = float(snip["age"]) + EVERY
		var t := float(snip["age"])
		var i := int(snip["no"])
		var at: Vector2 = snip["at"]
		at += Vector2((chance(i) - 0.5) * 60.0 * t + 6.0 * sin(t * 6.0 + i), 34.0 * t * t - 16.0 * t)
		var side := Vector2.from_angle(t * 5.0 + i) * (3.4 - t)
		piece(at - side, at + side.orthogonal() * 0.5, at + side, at - side.orthogonal() * 0.5,
			Palette.paper if i % 2 else Palette.light_soft)
	_snips.assign(_snips.filter(func(snip: Dictionary) -> bool: return float(snip["age"]) < SNIP_TIME))
