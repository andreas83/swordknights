class_name RiverLife
extends WetInk
## What lies and moves on the river's water: rings where a fish has come up or a foot has come
## down, the wake of a raft, pads and a few buds of lotus, and what falls in.
##
## It is painted over the mirror (RiverSheet.WATER_Z), pale and under the line of the banks: a
## pad is no place to stand, and does not look like one.

const RING_TIME := 2.4
const MOST := 14
const PAD_EVERY := 210.0

var sheet: RiverSheet
var surface := 0.0

## {x, age, size, down}
var _rings: Array[Dictionary] = []
## A fish in the air: {x, age}.
var _fish: Array[Dictionary] = []
var _next := 1.5
## Who has gone in already.
var _in := {}


## A ring at `x`, `size` 1 for a man's landing, after `late` seconds.
func disturb(x: float, size: float, late: float = 0.0) -> void:
	if _rings.size() >= MOST:
		_rings.pop_front()
	_rings.append({"x": x, "age": -late, "size": size, "down": 5.0 + 6.0 * ChinaSheet.die(x)})


## Something frightens them: two of them, one after the other.
func jump(x: float) -> void:
	for i: int in 2:
		_fish.append({"x": x + (70.0 + 34.0 * i) * (1.0 if ChinaSheet.die(x + i) > 0.5 else -1.0),
			"age": -0.35 * i})


func count() -> int:
	return _rings.size() + _fish.size()


func _process(delta: float) -> void:
	wipe()
	var seen := sheet.design.shown(0.0)
	_next -= delta
	if _next <= 0.0:
		_next = 1.3 + 2.2 * ChinaSheet.die(sheet.seconds)
		disturb(seen.position.x + seen.size.x * ChinaSheet.die(sheet.seconds + 3.0), 0.35)
	_who_falls_in()
	_pads(seen)
	_wakes(seen)
	for one: Dictionary in _rings:
		one["age"] += delta
		_spread(one)
	_rings.assign(_rings.filter(func(one: Dictionary) -> bool: return one["age"] < RING_TIME))
	for fish: Dictionary in _fish:
		fish["age"] += delta
		_leaps(fish)
	_fish.assign(_fish.filter(func(fish: Dictionary) -> bool: return fish["age"] < 0.8))


func _over_water(x: float) -> bool:
	var data := sheet.design.level.data
	return not data.is_solid(floori(x / Tuning.TILE), roundi((surface + 8.0) / Tuning.TILE))


func _spread(one: Dictionary) -> void:
	var age: float = one["age"]
	if age < 0.0 or not _over_water(one["x"]):
		return
	var t := age / RING_TIME
	var at := Vector2(one["x"], surface + float(one["down"]))
	for k: int in 2:
		var wide := (5.0 + 34.0 * sqrt(t)) * float(one["size"]) * (1.0 - 0.38 * k)
		ring(at, Vector2(wide, wide * 0.15), 0.8 * (1.0 - t) + 0.15,
			Palette.with_alpha(Palette.shadow, 0.7 * (1.0 - t)))


## Out in an arc and in again, and the ring it leaves.
func _leaps(fish: Dictionary) -> void:
	var t := float(fish["age"]) / 0.62
	if t < 0.0 or t > 1.0 or not _over_water(fish["x"]):
		return
	var at := Vector2(float(fish["x"]) + 16.0 * t, surface + 2.0 - 15.0 * sin(t * PI))
	var way := Vector2(16.0, -15.0 * PI * cos(t * PI)).normalized()
	leaf(at - way * 3.4, at + way * 3.0, 2.3, Palette.shadow_deep)
	leaf(at - way * 2.6, at - way * 5.6 + way.orthogonal() * 1.4, 1.4, Palette.shadow_deep)
	if t > 0.92 and not fish.has("done"):
		fish["done"] = true
		disturb(at.x, 0.5)


## Whoever goes through the line, on foot or no longer.
func _who_falls_in() -> void:
	var fallen: Array[Node2D] = []
	for foe: Node in get_tree().get_nodes_in_group(Foe.GROUP):
		if (foe as Foe).level == sheet.design.level:
			fallen.append(foe as Node2D)
	fallen.append(sheet.design.game.player)
	for who: Node2D in fallen:
		var id := who.get_instance_id()
		if who.global_position.y < surface + 6.0:
			_in.erase(id)
		elif not _in.has(id):
			_in[id] = true
			disturb(who.global_position.x, 1.5)
			disturb(who.global_position.x, 1.0, 0.25)
			sheet.motes.throw(Vector2(who.global_position.x, surface), 18, Palette.shadow_warm,
				{"spread": Vector2(6.0, 1.0), "speed": Vector2(46.0, 130.0), "fall": 420.0,
				"life": 0.9, "long": 3.0, "wide": 1.3})


## Two lines that run out behind whatever is under way.
func _wakes(seen: Rect2) -> void:
	for node: Node in sheet.design.game.entities().get_children():
		var raft := node as Raft
		if raft == null or not raft.moving or not seen.grow(90.0).intersects(raft.plank()):
			continue
		var over := raft.plank()
		var way := 1.0 if raft._x_of(raft.stop) > raft.top_left.x else -1.0
		var bow := over.end.x if way > 0.0 else over.position.x
		for k: int in 3:
			var shake := sin(sheet.seconds * 5.0 + k * 2.0)
			var from := Vector2(bow - way * (6.0 + 15.0 * k), surface + 2.6 + 3.2 * k)
			line(from, from + Vector2(-way * (26.0 + 10.0 * k + 5.0 * shake), 1.0), 0.9, 0.2,
				Palette.with_alpha(Palette.shadow_warm, 0.75 - 0.18 * k))


## In threes and fives, well down in the water, with room between them.
func _pads(seen: Rect2) -> void:
	for i: int in range(floori(seen.position.x / PAD_EVERY), ceili(seen.end.x / PAD_EVERY) + 1):
		var luck := ChinaSheet.die(i * 5.7 + 1.0)
		if luck < 0.35:
			continue
		for k: int in 2 + int(luck * 4.0):
			var x := (i + luck) * PAD_EVERY * 0.9 + 15.0 * k + 9.0 * ChinaSheet.die(i + k * 2.0)
			if not (_over_water(x - 10.0) and _over_water(x + 10.0)):
				continue
			var y := surface + 26.0 + 15.0 * ChinaSheet.die(x) + 0.5 * sin(sheet.seconds * 1.1 + x)
			var half := 5.0 + 4.0 * ChinaSheet.die(x + 1.0)
			var tone := Palette.mid if k % 2 == 0 else Palette.light_warm
			dab(Vector2(x, y), Vector2(half, half * 0.26), tone)
			line(Vector2(x, y), Vector2(x + half * 0.9, y - half * 0.1), 0.2, 1.1, Palette.paper)
			if k == 1:
				var bud := Vector2(x + 7.0, y - 10.0 + sin(sheet.seconds * 0.9 + x) * 0.4)
				line(Vector2(x + 6.0, y + 1.0), bud, 0.7, 0.7, Palette.shadow_warm)
				leaf(bud + Vector2(0.0, 1.6), bud + Vector2(0.5, -4.6), 3.2, Palette.shadow_warm)
