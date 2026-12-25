class_name PageLife
extends InkSheet
## What moves on a page of the Comic that nobody has to mind: pigeons on a wire, a face in
## a window, somebody's washing.
##
## All of it is one sheet, wiped and printed again twelve times a second -- 2006 drew its
## figures on twos -- so a whole page's worth of small life is one draw call, and none of it
## is a node. What is off the screen is not printed.
##
## Presentation only. It reads the prince and is told of three things, a kill, a landing and
## something heavy coming down (`kill()`, `land()`, `thud()`), and nothing in the simulation
## can read it back. What stands still belongs to it too, but on sheets of its own, printed
## once (`set_up()`).
##
## It must never look like something to stand on, to fight or to pick up. So it is flat, in
## the tones of the picture behind, without the line of ink that everything has here which
## matters.

const TILE := 16.0
const EVERY := 1.0 / 12.0
## A landing softer than this raises nothing.
const LANDS := 150.0
const PUFF_TIME := 0.42
## How long after a kill a page is still talking about it.
const STIR := 2.6

var page: ComicPage
var design: WorldDesign
## Steps since the page was opened.
var step := 0
## The rectangle worth printing in.
var seen := Rect2()
## {at, age, big}: dust, where somebody came down.
var puffs: Array[Dictionary] = []
## The last kill: where, and how long ago.
var killed_at := Vector2.INF
var since_kill := INF
var since_thud := INF

var _left := 0.0


func open(on_page: ComicPage) -> void:
	page = on_page
	design = on_page.design
	set_up()


## --- for a page to say --------------------------------------------------------

## What stands still.
func set_up() -> void:
	pass


## One picture of what does not.
func play() -> void:
	pass


## What dust is made of here, and its edge.
func dust() -> Array[Color]:
	return [Palette.paper, Palette.ink]


## --- what it is told ----------------------------------------------------------

func kill(at: Vector2) -> void:
	killed_at = at
	since_kill = 0.0


func land(at: Vector2, speed: float) -> void:
	if speed >= LANDS:
		puffs.append({"at": at, "age": 0.0, "big": clampf(speed / 300.0, 0.6, 1.2)})


func thud(at: Vector2) -> void:
	since_thud = 0.0
	puffs.append({"at": at, "age": 0.0, "big": 1.5})


func start_over() -> void:
	puffs.clear()
	since_kill = INF
	since_thud = INF


## 1 at a kill and 0 when it is forgotten, for whatever is within `reach` of it.
func stir(at: Vector2, reach: float = 260.0) -> float:
	if since_kill > STIR or at.distance_to(killed_at) > reach:
		return 0.0
	return 1.0 - since_kill / STIR


## --- time ---------------------------------------------------------------------

func _process(delta: float) -> void:
	if design.game.phase == Game.Phase.PAUSED:
		return
	_left -= delta
	if _left > 0.0:
		return
	_left = maxf(_left + EVERY, 0.0)
	print_again()


## The next picture.
func print_again() -> void:
	step += 1
	since_kill += EVERY
	since_thud += EVERY
	seen = design.shown(30.0)
	_wipe()
	play()
	for puff: Dictionary in puffs:
		puff["age"] = float(puff["age"]) + EVERY
	puffs.assign(puffs.filter(func(puff: Dictionary) -> bool: return float(puff["age"]) < PUFF_TIME))
	for puff: Dictionary in puffs:
		_draw_puff(puff)
	queue_redraw()


func _wipe() -> void:
	_points.clear()
	_colours.clear()
	_indices.clear()
	_index_ends.clear()
	_point_ends.clear()


func seconds() -> float:
	return step * EVERY


## Low, and out to both sides: his feet stay clear.
func _draw_puff(puff: Dictionary) -> void:
	var t := float(puff["age"]) / PUFF_TIME
	var big := float(puff["big"])
	var tones := dust()
	var at: Vector2 = puff["at"]
	for way: float in [-1.0, 1.0]:
		for i: int in 2:
			var off := Vector2(way * (7.0 + 13.0 * t + 6.0 * i) * big, -2.0 - 3.0 * t * (2 - i))
			var r := (3.4 - i) * big * (1.0 - t * 0.75)
			dab(at + off, Vector2.ONE * (r + 1.0), tones[1])
			dab(at + off, Vector2.ONE * r, tones[0])


## --- helpers ------------------------------------------------------------------

## Something between 0 and 1 that is always the same for `n`.
static func chance(n: float) -> float:
	return fposmod(sin(n * 91.345 + 3.1) * 47453.5453, 1.0)


func shows(at: Vector2, round_it: float = 40.0) -> bool:
	return seen.grow(round_it).has_point(at)


## Rounder than a dab, for what is larger than a coin.
static func disc(on: InkSheet, at: Vector2, r: float, tone: Color, corners: int = 22) -> void:
	on.poly(ring(at, r, corners), tone)


static func ring(at: Vector2, r: float, corners: int = 22) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i: int in corners:
		out.append(at + Vector2.from_angle(TAU * i / corners) * r)
	return out


## Points given as x, y, x, y from `foot`.
static func from_foot(foot: Vector2, flat: Array, size: float = 1.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i: int in flat.size() / 2:
		out.append(foot + Vector2(flat[i * 2], flat[i * 2 + 1]) * size)
	return out


## A small bird from the side: sitting, or with its wings `up` from -1 to 1.
static func bird(on: InkSheet, at: Vector2, way: float, tone: Color, flies: bool, up: float,
		size: float = 1.0) -> void:
	on.dab(at + Vector2(0.0, -3.0) * size, Vector2(4.2, 2.6) * size, tone)
	on.dab(at + Vector2(3.6 * way, -5.8 + (0.0 if flies else up)) * size, Vector2(1.9, 1.8) * size,
		tone)
	on.line(at + Vector2(5.0 * way, -5.6 + (0.0 if flies else up)) * size,
		at + Vector2(7.4 * way, -5.0 + (0.0 if flies else up)) * size, tone, 1.2 * size)
	on.line(at + Vector2(-3.0 * way, -3.0) * size, at + Vector2(-8.0 * way, -1.8) * size, tone,
		2.0 * size)
	if flies:
		on.piece(at + Vector2(-2.4, -4.0) * size, at + Vector2(2.4, -4.0) * size,
			at + Vector2(-0.4 * way, -4.0 - 8.0 * up) * size,
			at + Vector2(-2.6 * way, -4.0 - 8.6 * up) * size, tone)
