class_name FarGround
extends MoonGround
## The fifth part, and the rest: the side that never sees the Earth. Nothing outshines the
## stars here, so there are more of them than anywhere, and nobody says anything.
##
## The ground is older: crater over crater, and blocks that have come down the slopes and left
## their tracks. Far off something strikes, now and then, without a sound.

const STRIKES := 7.0
const DRIFTERS := 9

var _stones: Array[HouseStone] = []
var _houses: Node2D
var _late: Node2D
var _strike: Node2D
## Small stones thrown up where a large one has come down: {at, v, size}
var _thrown: Array[Dictionary] = []
var _lay := {}


func paint() -> void:
	greeting = []
	farewell = ["IT IS QUIET HERE.", "ONE MORE MIRROR."]
	space("earth_size", 0.0)
	space("dark", 0.5)
	space("road", 1.0)
	var wide := design.level.world_size().x
	_strike = behind("Strikes", 0.86, _draw_strike)
	behind("Highlands", 0.8, func(on: Node2D) -> void:
		hills(on, -300.0, wide * 0.22 + 300.0, 2.0, _crest, 0.12)).material = dust()
	behind("Old rims", 0.6, func(on: Node2D) -> void:
		hills(on, -300.0, wide * 0.42 + 300.0, 16.0, _rim, 0.22)).material = dust()
	_houses = design.painter("Houses", WorldDesign.TERRAIN_Z + 2, _draw_houses)
	_houses.material = dust()
	_late = design.painter("Late", WorldDesign.TERRAIN_Z + 3, _draw_late)
	_leave_things()


static func _crest(x: float) -> float:
	return 24.0 + 9.0 * absf(sin(x * 0.017)) + 6.0 * absf(sin(x * 0.041 + 1.0)) \
		+ 2.0 * sin(x * 0.2)


## Rims that have broken into one another.
static func _rim(x: float) -> float:
	var out := 0.0
	for i: int in 3:
		var pace := 170.0 + i * 67.0
		var t := fposmod(x + i * 53.0, pace) / pace
		out = maxf(out, (13.0 + i * 5.0) * pow(absf(2.0 * t - 1.0), 7.0))
	return 6.0 + out + 1.3 * sin(x * 0.17)


func _leave_things() -> void:
	var stones := dried("Stones", WorldDesign.TERRAIN_Z + 1)
	var left := dried("Left", WorldDesign.TERRAIN_Z - 1)
	for run: Dictionary in floors():
		var y := float(run["y"]) * TILE
		for x: int in range(int(run["x0"]) + 1, int(run["x1"])):
			var luck := die(x * 4.7 + y)
			if luck > 0.55:
				pebble(stones, Vector2((x + die(x + 3.0)) * TILE, y + 3.0 + 9.0 * die(x + 0.5)),
					1.2 + 2.8 * die(x + 0.2) * die(x + 0.8))
			elif luck < 0.14:
				_standing(left, Vector2((x + 0.5) * TILE, y), 14.0 + 26.0 * die(x + 0.9))
		_track(stones, run)
	_ear(left)


## Where a block has rolled: dents, evenly, and it lies at the end of them.
func _track(on: Daub, run: Dictionary) -> void:
	if int(run["x1"]) - int(run["x0"]) < 12:
		return
	var from := (int(run["x0"]) + 2.0) * TILE
	var y := float(run["y"]) * TILE + 13.0
	for i: int in 11:
		on.dab(Vector2(from + 14.0 + i * 8.0, y - i * 0.7), Vector2(2.6, 1.1), Palette.ink)
	pebble(on, Vector2(from, y + 1.0), 6.0)


## Splinters as high as a man, edges only: what stands behind is nothing to stand on.
func _standing(on: Daub, foot: Vector2, high: float) -> void:
	var lean := (die(foot.x) - 0.5) * high * 0.4
	var tip := foot + Vector2(lean, -high)
	var half := 3.0 + high * 0.1
	line(on, foot - Vector2(half, 0.0), tip, 0.7, Palette.paper)
	line(on, foot + Vector2(half, 0.0), tip, 0.7, Palette.paper)
	line(on, foot + Vector2(half * 0.2, 0.0), tip.lerp(foot, 0.3), 0.5, Palette.paper)


## Somebody listened here, where it is quietest. It has not heard anything for a long time.
func _ear(on: Daub) -> void:
	var foot := Vector2(80.0 * TILE, INF)
	foot.y = floor_under(foot.x)
	if foot.y == INF:
		return
	var hub := foot + Vector2(0.0, -30.0)
	line(on, foot + Vector2(-9.0, 0.0), hub, 0.9, Palette.paper)
	line(on, foot + Vector2(9.0, 0.0), hub, 0.9, Palette.paper)
	line(on, foot + Vector2(-5.0, -13.0), foot + Vector2(5.0, -13.0), 0.7, Palette.paper)
	var before := Vector2.ZERO
	for i: int in 13:
		var a := lerpf(-1.1, 1.1, i / 12.0)
		var at := hub + Vector2(-6.0 + 17.0 * (1.0 - cos(a)) * 1.3, sin(a) * 25.0).rotated(0.7)
		if i > 0:
			line(on, before, at, 0.9, Palette.paper)
		if i % 6 == 0:
			line(on, at, hub + Vector2(16.0, 0.0).rotated(0.7), 0.5, Palette.paper)
		before = at


func live(delta: float) -> void:
	_stones.clear()
	for node: Node in design.game.entities().get_children():
		if node is HouseStone and not node.is_queued_for_deletion():
			var there := node as HouseStone
			_stones.append(there)
			var id := there.get_instance_id()
			if there.lies != _lay.get(id, there.lies) and not there.is_under_way() \
					and there.lies != HouseStone.Lies.BACK:
				_came_down(there)
			_lay[id] = there.lies
	for i: int in range(_thrown.size() - 1, -1, -1):
		var bit := _thrown[i]
		bit["v"] = (bit["v"] as Vector2) + Vector2(0.0, 130.0 * delta)
		bit["at"] = (bit["at"] as Vector2) + (bit["v"] as Vector2) * delta
		if (bit["v"] as Vector2).y > 0.0 and (design.level.is_solid_at(bit["at"])
				or (bit["at"] as Vector2).y > design.level.world_size().y):
			_thrown.remove_at(i)
	_houses.queue_redraw()
	_late.queue_redraw()
	_strike.queue_redraw()


func _came_down(there: HouseStone) -> void:
	var foot := there.body().end.y
	for x: float in [there.body().position.x, there.body().get_center().x, there.body().end.x]:
		trace.ring(Vector2(x, foot))
	for i: int in 16:
		var side := die(i + seconds) * 2.0 - 1.0
		_thrown.append({"at": Vector2(there.body().get_center().x + side * there.size.x * 0.5,
			foot - 2.0), "v": Vector2(side * 46.0, -40.0 - 70.0 * die(i * 1.7)),
			"size": 0.8 + 1.4 * die(i + 0.4)})


## Drawn from the light side to the dark one, and split where frost would have split it.
func _draw_houses(on: Node2D) -> void:
	for there: HouseStone in _stones:
		var box := there.body()
		if not box.intersects(design.shown(30.0)):
			continue
		var shape := _outline(box)
		var middle := box.position + box.size * Vector2(0.4, 0.36)
		for i: int in shape.size():
			var a := shape[i]
			var b := shape[(i + 1) % shape.size()]
			var turned := (((a + b) * 0.5 - box.get_center()) / box.size).dot(Vector2(0.9, 1.0))
			var far := clampf(0.1 + turned * 0.85, 0.0, 0.62)
			var points := PackedVector2Array([middle, a, b])
			var grain := PackedVector2Array([middle - box.position, a - box.position,
				b - box.position])
			on.draw_polygon(points, PackedColorArray([Color(0.06, 1.0, 1.0), Color(far, 1.0, 1.0),
				Color(far, 1.0, 1.0)]), grain)


## Flat on top, because that is where he stands; the rest of it broken.
func _outline(box: Rect2) -> PackedVector2Array:
	var out := PackedVector2Array([box.position + Vector2(1.0, 0.0),
		Vector2(box.end.x - 1.0, box.position.y)])
	var luck := box.size.x
	for y: float in [0.3, 0.62]:
		out.append(Vector2(box.end.x - 5.0 * die(luck + y), box.position.y + box.size.y * y))
	out.append_array(PackedVector2Array([box.end - Vector2(7.0, 0.0),
		Vector2(box.position.x + 5.0, box.end.y)]))
	for y: float in [0.7, 0.34]:
		out.append(Vector2(box.position.x + 5.0 * die(luck + y + 3.0),
			box.position.y + box.size.y * y))
	return out


func _draw_late(on: Node2D) -> void:
	var seen := design.shown(30.0)
	for there: HouseStone in _stones:
		if there.lies == HouseStone.Lies.HERE and there.goal().intersects(seen):
			_dots(there.goal())
		if there.body().intersects(seen):
			_split(there.body())
	for bit: Dictionary in _thrown:
		square(bit["at"], float(bit["size"]) + 0.5, 0.4, Palette.ink)
		square(bit["at"], float(bit["size"]), 0.4, Palette.paper)
	# Stones that left the ground once and have not made up their mind to come down.
	for i: int in DRIFTERS:
		var at := Vector2(fposmod(die(i) * 900.0 + seconds * (1.0 + 2.0 * die(i + 0.5))
			- seen.position.x * 0.12, seen.size.x) + seen.position.x,
			seen.position.y + 34.0 + 62.0 * die(i + 0.2) + 3.0 * sin(seconds * 0.2 + i))
		square(at, 0.8 + 1.1 * die(i + 0.7), seconds * 0.2 * (die(i + 0.1) - 0.5), Palette.paper)
	flush(on)


func _dots(box: Rect2) -> void:
	var around := (box.size.x + box.size.y) * 2.0
	var many := int(around / 5.0)
	for i: int in many:
		var t := around * i / many
		var at := box.position
		if t < box.size.x:
			at += Vector2(t, 0.0)
		elif t < box.size.x + box.size.y:
			at += Vector2(box.size.x, t - box.size.x)
		elif t < box.size.x * 2.0 + box.size.y:
			at += Vector2(box.size.x * 2.0 + box.size.y - t, box.size.y)
		else:
			at += Vector2(0.0, around - t)
		square(at, 0.5, 0.0, Palette.paper)


func _split(box: Rect2) -> void:
	var at := box.position + Vector2(box.size.x * 0.58, 0.0)
	for i: int in 6:
		var next := at + Vector2((die(i + box.size.x) - 0.42) * 9.0, box.size.y * 0.13)
		var side := Vector2(1.1 - i * 0.16, 0.0)
		var from := _corners.size()
		_corners.append_array(PackedVector2Array([at - side, at + side, next + side, next - side]))
		_tones.append_array(PackedColorArray([Palette.ink, Palette.ink, Palette.ink, Palette.ink]))
		_order.append_array(PackedInt32Array([from, from + 1, from + 2, from, from + 2,
			from + 3]))
		at = next


## A light on the ground, far off, and a ring that goes out from it. No sound.
func _draw_strike(on: Node2D) -> void:
	var turn := floorf(seconds / STRIKES)
	var t := fposmod(seconds, STRIKES)
	if t > 2.6:
		return
	var at := Vector2(design.game.player.position.x * 0.14 + (die(turn) - 0.5) * 240.0, -24.0)
	if t < 0.12:
		square(at, 2.6, PI * 0.25, Palette.paper)
	for i: int in 13:
		var a := PI + PI * i / 12.0
		var gone := t * 11.0
		square(at + Vector2(cos(a) * gone * 1.5, sin(a) * gone + t * t * 5.0), 0.5 * (1.0 - t / 2.7),
			0.0, Palette.paper)
	flush(on)
