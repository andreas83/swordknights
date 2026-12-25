class_name RainLife
extends RefCounted
## Who lives under the roofs of the rain, and what they have left on them: smoke, washing on
## a line, jars, pots, chimes, a cat; a shadow that goes past a window, and a light that is put
## out when there is dying overhead.
##
## All of it is small, stands behind him, and none of it is as wide or as black as a floor.

const SMOKE := 7
## How long somebody takes to go past a window, and how often one of them does.
const PASSES := 2.6
const WAITS := 11.0

var sheet: RainSheet
## {at, wide, dark}: dark counts from 0 once its light is out.
var windows: Array[Dictionary] = []
var _chimneys: Array[Vector2] = []
## {from, to, many}
var _washing: Array[Dictionary] = []
var _chimes: Array[Vector2] = []
## {at, gone, way}
var _cats: Array[Dictionary] = []
var _rung := 0.0


func dress(for_sheet: RainSheet) -> void:
	sheet = for_sheet
	var ink_at := sheet.dried("OnTheRoofs", WorldDesign.TERRAIN_Z - 1)
	var which := 0
	for run: Dictionary in sheet.runs:
		var from := Vector2(run["x0"], run["y"]) * Tuning.TILE
		var to := Vector2(run["x1"] + 1, run["y"]) * Tuning.TILE
		if to.x - from.x < 80.0:
			continue
		var x := from.x + 26.0 + 30.0 * ChinaSheet.die(from.x)
		while x < to.x - 58.0:
			var foot := Vector2(x, from.y)
			var on: Daub = ink_at.call(x)
			match which % 6:
				0:
					_chimney(on, foot)
				1:
					_line(on, foot, 40.0 + 16.0 * ChinaSheet.die(x))
				2:
					_jars(on, foot)
				3:
					_cats.append({"at": foot + Vector2(30.0, 0.0), "gone": 0.0, "way": 1.0})
					_ridge(on, foot)
				4:
					_pots(on, foot)
				5:
					_umbrella(on, foot)
			which += 1
			x += 92.0 + 74.0 * ChinaSheet.die(x)
		_chimes.append(to + Vector2(-17.0, 13.0))


## --- what stands there -----------------------------------------------------------------

func _chimney(on: Daub, foot: Vector2) -> void:
	on.piece(foot + Vector2(-5.0, -15.0), foot + Vector2(5.0, -15.4), foot + Vector2(6.0, 1.0),
		foot + Vector2(-6.0, 1.0), Palette.shadow)
	on.piece(foot + Vector2(-7.0, -18.0), foot + Vector2(7.0, -18.4), foot + Vector2(6.4, -14.6),
		foot + Vector2(-6.4, -14.4), Palette.shadow_deep)
	for i: int in 3:
		var y := -4.0 - 3.6 * i
		ChinaSheet.stroke(on, PackedVector2Array([foot + Vector2(-5.0, y), foot + Vector2(5.0, y)]), 0.5,
			0.5, Palette.shadow_deep)
	_chimneys.append(foot + Vector2(0.0, -18.0))


func _line(on: Daub, foot: Vector2, wide: float) -> void:
	for x: float in [0.0, wide]:
		ChinaSheet.stroke(on, PackedVector2Array([foot + Vector2(x, 1.0), foot + Vector2(x + 0.6, -14.0),
			foot + Vector2(x, -30.0)]), 1.7, 1.2, Palette.shadow_deep)
	var from := foot + Vector2(0.0, -28.0)
	var to := foot + Vector2(wide, -28.0)
	ChinaSheet.stroke(on, PackedVector2Array([from, from.lerp(to, 0.5) + Vector2(0.0, 2.4), to]), 0.6,
		0.6, Palette.shadow_deep)
	_washing.append({"from": from, "to": to, "many": 2 + int(3.0 * ChinaSheet.die(foot.x))})


func _jars(on: Daub, foot: Vector2) -> void:
	for i: int in 2:
		var at := foot + Vector2(14.0 * i, 0.6)
		var tall := 13.0 - 4.0 * i
		on.dab(at + Vector2(0.0, -tall * 0.46), Vector2(tall * 0.44, tall * 0.47),
			Palette.shadow if i == 0 else Palette.shadow_deep)
		on.piece(at + Vector2(-tall * 0.32, -tall - 0.6), at + Vector2(tall * 0.32, -tall - 0.6),
			at + Vector2(tall * 0.26, -tall + 1.6), at + Vector2(-tall * 0.26, -tall + 1.6),
			Palette.ink)


## The beast that keeps fire off a house, at the end of its ridge.
func _ridge(on: Daub, foot: Vector2) -> void:
	ChinaSheet.stroke(on, ChinaSheet.curve(PackedVector2Array([foot + Vector2(0.0, 1.0),
		foot + Vector2(-2.0, -8.0), foot + Vector2(4.0, -13.0), foot + Vector2(8.0, -9.0)])), 5.0,
		1.0, Palette.shadow_deep)
	for i: int in 3:
		ChinaSheet.stroke(on, PackedVector2Array([foot + Vector2(-1.0 + i, -6.0 - 2.4 * i),
			foot + Vector2(-6.0 + i, -8.0 - 3.2 * i)]), 1.5, 0.4, Palette.shadow_deep)


## Somebody has left it open to dry.
func _umbrella(on: Daub, foot: Vector2) -> void:
	var tip := foot + Vector2(-9.0, -12.0)
	var way := Vector2(-0.72, -0.69)
	var side := way.orthogonal()
	var before := foot + Vector2(-9.0, 1.0)
	for i: int in 8:
		var a := PI * (i + 1) / 8.0
		var here := foot + Vector2(2.0, -6.0) + side * cos(a) * 14.0 + way * sin(a) * 9.0
		if i > 0:
			on.piece(before, here, foot + Vector2(2.0, -6.0), foot + Vector2(2.0, -6.0),
				Palette.shadow if i % 2 == 0 else Palette.shadow_warm)
		before = here
	ChinaSheet.stroke(on, PackedVector2Array([tip + way * 2.0, foot + Vector2(17.0, 0.0)]), 1.0, 0.8,
		Palette.shadow_deep)


func _pots(on: Daub, foot: Vector2) -> void:
	for i: int in 3:
		var at := foot + Vector2(9.5 * i, 0.0)
		on.piece(at + Vector2(-3.2, -5.6), at + Vector2(3.2, -5.6), at + Vector2(2.2, 0.8),
			at + Vector2(-2.2, 0.8), Palette.shadow if i % 2 == 0 else Palette.shadow_deep)
		for k: int in 6:
			var luck := ChinaSheet.die(at.x + k)
			sheet.bunch(at.x, WorldDesign.TERRAIN_Z - 1).blade(at + Vector2(0.0, -5.0),
				Vector2((luck - 0.5) * 11.0, -6.0 - 8.0 * ChinaSheet.die(luck + k)), 1.1, 1.6, 0.5,
				Palette.shadow_deep)


## --- what goes on ----------------------------------------------------------------------

func ring(push: float) -> void:
	_rung = maxf(_rung, push)


## The light nearest to it goes out, if there is one.
func put_out(at: Vector2) -> bool:
	var nearest := {}
	for window: Dictionary in windows:
		var far := (window["at"] as Vector2).distance_to(at)
		if float(window["dark"]) <= 0.0 and far < 190.0 \
				and (nearest.is_empty() or far < (nearest["at"] as Vector2).distance_to(at)):
			nearest = window
	if not nearest.is_empty():
		nearest["dark"] = 0.01
	return not nearest.is_empty()


func step(delta: float) -> void:
	_rung = maxf(0.0, _rung - delta * 0.7)
	for window: Dictionary in windows:
		if float(window["dark"]) > 0.0:
			window["dark"] += delta
	for cat: Dictionary in _cats:
		var him := sheet.design.game.player.position
		if float(cat["gone"]) > 0.0:
			cat["gone"] += delta
		elif (cat["at"] as Vector2).distance_to(him) < 58.0:
			scare(cat, him)


func scare(cat: Dictionary, from: Vector2) -> void:
	if float(cat["gone"]) <= 0.0:
		cat["gone"] = 0.01
		cat["way"] = 1.0 if from.x < (cat["at"] as Vector2).x else -1.0


func scare_all(from: Vector2) -> void:
	for cat: Dictionary in _cats:
		if (cat["at"] as Vector2).distance_to(from) < 240.0:
			scare(cat, from)


func draw(on: WetInk, seen: Rect2, wet: float) -> void:
	var near := seen.grow(70.0)
	for window: Dictionary in windows:
		if near.has_point(window["at"]):
			_behind_the_window(on, window)
	for top: Vector2 in _chimneys:
		if near.has_point(top):
			_smoke(on, top, wet)
	for line: Dictionary in _washing:
		if near.has_point(line["from"]):
			_wash(on, line, wet)
	for at: Vector2 in _chimes:
		if near.has_point(at):
			_chime(on, at)
	for cat: Dictionary in _cats:
		if near.has_point(cat["at"]) and float(cat["gone"]) < 1.4:
			_cat(on, cat)


func _behind_the_window(on: WetInk, window: Dictionary) -> void:
	var at: Vector2 = window["at"]
	var wide: float = window["wide"]
	var dark: float = window["dark"]
	if dark > 0.0:
		on.piece(at, at + Vector2(wide, 0.4), at + Vector2(wide, 17.0), at + Vector2(0.0, 16.6),
			Palette.with_alpha(Palette.shadow_deep, 0.86 * smoothstep(0.35, 0.7, dark)))
		return
	var t := (fposmod(sheet.seconds + at.x, WAITS + PASSES) - WAITS) / PASSES
	if t < 0.0:
		return
	var x := at.x + lerpf(-3.0, wide + 3.0, t)
	var tone := Palette.with_alpha(Palette.shadow, 0.62)
	var a := maxf(at.x, x - 3.6)
	var b := minf(at.x + wide, x + 3.6)
	if b > a:
		on.piece(Vector2(a + 0.6, at.y + 8.0), Vector2(b - 0.6, at.y + 8.0), Vector2(b, at.y + 16.6),
			Vector2(a, at.y + 16.6), tone)
	if x > at.x + 2.2 and x < at.x + wide - 2.2:
		on.dab(Vector2(x, at.y + 5.6), Vector2(2.1, 2.5), tone)


## It goes up while it is dry, and lies down in the rain.
func _smoke(on: WetInk, top: Vector2, wet: float) -> void:
	for i: int in SMOKE:
		var t := fposmod(sheet.seconds * 0.16 + float(i) / SMOKE, 1.0)
		var at := top + Vector2((8.0 + 26.0 * wet) * t + 5.0 * sin(t * 5.0 + sheet.seconds * 0.5),
			-46.0 * t * (1.0 - 0.7 * wet))
		on.dab(at, Vector2(2.0 + 7.0 * t, 1.6 + 4.0 * t), Palette.with_alpha(Palette.mid,
			0.42 * (1.0 - t) * minf(1.0, t * 6.0)))


func _wash(on: WetInk, line: Dictionary, wet: float) -> void:
	var from: Vector2 = line["from"]
	var to: Vector2 = line["to"]
	var many: int = line["many"]
	for i: int in many:
		var t := (i + 0.22) / many
		var u := (i + 0.84) / many
		var a := from.lerp(to, t) + Vector2(0.0, 9.6 * t * (1.0 - t))
		var b := from.lerp(to, u) + Vector2(0.0, 9.6 * u * (1.0 - u))
		var deep := 11.0 + 6.0 * ChinaSheet.die(from.x + i)
		var tone := Palette.light if i % 2 == 0 else Palette.mid
		var hang := Vector2.ZERO
		for k: int in 3:
			var blows := (1.3 - 0.8 * wet) * sin(sheet.seconds * 1.9 + i * 1.3 - k * 0.9 + from.x) \
				+ sheet.lean * 5.0 + 2.0 * _rung * sin(sheet.seconds * 11.0 + i)
			var next := hang + Vector2(blows, deep / 3.0)
			on.piece(a + hang, b + hang, b + next, a + next, tone)
			hang = next


## Three tubes and what strikes them.
func _chime(on: WetInk, at: Vector2) -> void:
	var swing := (0.06 + 0.7 * _rung) * sin(sheet.seconds * (2.0 + 5.0 * _rung) + at.x)
	on.line(at, at + Vector2(swing * 3.0, 4.0), 0.6, 0.6, Palette.ink)
	for i: int in 3:
		var from := at + Vector2(swing * 3.0 - 2.6 + 2.6 * i, 4.0)
		on.line(from, from + Vector2(swing * (6.0 + 2.0 * i), 7.0 + 1.4 * (i % 2)), 1.2, 1.2,
			Palette.ink)


func _cat(on: WetInk, cat: Dictionary) -> void:
	var at: Vector2 = cat["at"]
	var gone: float = cat["gone"]
	var way: float = cat["way"]
	var tone := Palette.with_alpha(Palette.ink, clampf(1.4 - gone, 0.0, 1.0) if gone > 0.4 else 1.0)
	if gone <= 0.0:
		on.leaf(at + Vector2(-3.4, 0.6), at + Vector2(1.4, -9.0), 6.4, tone)
		on.dab(at + Vector2(1.6, -9.6), Vector2(2.3, 2.0), tone)
		for ear: float in [0.4, 2.9]:
			on.leaf(at + Vector2(ear, -10.4), at + Vector2(ear + 0.1, -13.4), 1.5, tone)
		var tip := at + Vector2(-8.4, -3.0 - 2.0 * sin(sheet.seconds * 1.3 + at.x))
		on.line(at + Vector2(-2.4, -0.6), at + Vector2(-6.4, -0.4), 1.4, 1.1, tone)
		on.line(at + Vector2(-6.4, -0.4), tip, 1.1, 0.7, tone)
		return
	# Along the roof, and over the far side of it.
	at += Vector2(way * 120.0 * gone, -4.0 * absf(sin(gone * 15.0)) - 7.0 * minf(1.0, gone * 3.0)
		+ 16.0 * gone * gone)
	on.leaf(at + Vector2(-way * 7.0, -1.0), at + Vector2(way * 5.0, -1.8), 4.0, tone)
	on.dab(at + Vector2(way * 6.0, -3.0), Vector2(2.1, 1.8), tone)
	on.line(at + Vector2(-way * 6.0, -1.4), at + Vector2(-way * 13.0, -5.0), 1.3, 0.6, tone)
	for leg: float in [-4.0, 3.0]:
		on.line(at + Vector2(way * leg, -0.4), at + Vector2(way * (leg + 4.0 * sin(gone * 30.0 + leg)),
			4.0), 1.2, 0.7, tone)
