class_name EveningGround
extends MoonGround
## The fourth part: the plain again, and the edge of the night walking over it.
##
## The edge is the only thing here that matters, so everything takes part in it: the hills are
## white on one side of it and gone on the other, stars come out behind it, shadows grow as it
## comes near, what was built to drink the light turns after it and folds, and along the line
## itself the dust stands up and glitters. One sees where the light is without looking at the
## floor.

const SLAB := 7.0
const GLITTER := 34

var _evenings: Array[Evening] = []
var _floors: Array[Daylit] = []
var _lit_floors: Node2D
var _dark_floors: Node2D
var _late: Node2D
## Which cells were lit a frame ago: Daylit -> how many.
var _were := {}
## Grains off a floor that has gone out: {at, v}
var _falling: Array[Dictionary] = []
var _boulders: Array[Vector3] = []
var _panels: Array[Vector2] = []
var _turned := {}


func paint() -> void:
	greeting = ["IT IS LIGHT HERE.", "NOT FOR LONG."]
	farewell = ["BEHIND THIS EDGE", "NOBODY SEES THE EARTH."]
	space("earth", Vector2(0.02, -0.27))
	space("earth_size", 19.0)
	space("dark", 0.55)
	var wide := design.level.world_size().x
	behind("Hills", 0.78, func(on: Node2D) -> void:
		hills(on, -300.0, wide * 0.25 + 300.0, 4.0, _crest, 0.34)).material = dust()
	behind("Rim", 0.55, func(on: Node2D) -> void:
		hills(on, -300.0, wide * 0.48 + 300.0, 24.0, _rim, 0.6)).material = dust()
	_lit_floors = design.painter("Lit", WorldDesign.TERRAIN_Z, _draw_lit)
	_lit_floors.material = dust()
	_dark_floors = design.painter("Unlit", WorldDesign.TERRAIN_Z - 1, _draw_unlit)
	_late = design.painter("Late", WorldDesign.TERRAIN_Z + 1, _draw_late)
	for run: Dictionary in floors():
		for x: int in range(int(run["x0"]) + 1, int(run["x1"]) - 1):
			var luck := die(x * 3.1)
			if luck > 0.7:
				_boulders.append(Vector3((x + die(x + 0.4)) * TILE, float(run["y"]) * TILE + 4.0
					+ 7.0 * die(x + 0.6), 1.6 + 3.0 * die(x + 0.1)))
			elif luck < 0.12:
				_panels.append(Vector2(x + 0.5, float(run["y"])) * TILE)


static func _crest(x: float) -> float:
	return 16.0 + 8.0 * sin(x * 0.014 + 2.0) + 4.0 * sin(x * 0.043) + 1.4 * sin(x * 0.17)


static func _rim(x: float) -> float:
	return 9.0 + 13.0 * pow(absf(sin(x * 0.009 + 0.5)), 6.0) + 3.0 * sin(x * 0.05) \
		+ 1.2 * sin(x * 0.23)


func live(delta: float) -> void:
	_evenings.clear()
	_floors.clear()
	for node: Node in design.game.entities().get_children():
		if node.is_queued_for_deletion():
			continue
		if node is Evening:
			_evenings.append(node as Evening)
		elif node is Daylit:
			_floors.append(node as Daylit)
	_evenings.sort_custom(func(a: Evening, b: Evening) -> bool: return a.start_x() < b.start_x())
	_tell_the_shaders()
	for floor_there: Daylit in _floors:
		_shed(floor_there)
	for i: int in range(_falling.size() - 1, -1, -1):
		var grain := _falling[i]
		grain["v"] = (grain["v"] as Vector2) + Vector2(0.0, 90.0 * delta)
		grain["at"] = (grain["at"] as Vector2) + (grain["v"] as Vector2) * delta
		if (grain["at"] as Vector2).y > design.level.world_size().y + 20.0:
			_falling.remove_at(i)
	for panel: Vector2 in _panels:
		var to := 1.0 if is_day(panel.x) else 0.0
		_turned[panel] = move_toward(float(_turned.get(panel, to)), to, delta * 0.8)
	_lit_floors.queue_redraw()
	_dark_floors.queue_redraw()
	_late.queue_redraw()


## From where to where it is day, one after the other over the whole ground: every stretch
## has its own light, and speaks for the ground from the end of the one before to its own.
func days() -> PackedVector2Array:
	var out := PackedVector2Array()
	var from := -Evening.EVER
	for evening: Evening in _evenings:
		var to := evening.end_x()
		out.append(Vector2(maxf(from, evening.day.x), minf(to + 0.1, evening.day.y))
			if evening.day.y > from and evening.day.x < to else Vector2.ZERO)
		from = to
	out.append(Vector2(from, Evening.EVER))
	while out.size() < 4:
		out.append(Vector2.ZERO)
	return out


func is_day(x: float) -> bool:
	for day: Vector2 in days():
		if x > day.x and x < day.y:
			return true
	return false


func _tell_the_shaders() -> void:
	var now := days()
	var first := Vector4(now[0].x, now[0].y, now[1].x, now[1].y)
	var more := Vector4(now[2].x, now[2].y, now[3].x, now[3].y)
	space("days", first)
	space("more_days", more)
	for node: Node in design.get_children():
		var piece := node as Node2D
		var material_there := piece.material as ShaderMaterial if piece != null else null
		if material_there != null and material_there.shader == DUST:
			material_there.set_shader_parameter("days", first)
			material_there.set_shader_parameter("more_days", more)
			material_there.set_shader_parameter("shift", piece.position.x)


## What was a floor comes down as grains, a few for every cell of it.
func _shed(floor_there: Daylit) -> void:
	var id := floor_there.get_instance_id()
	var before: Array = _were.get(id, [])
	var now: Array[bool] = []
	for i: int in floor_there.cells.size():
		now.append(floor_there.is_lit(i))
		if i < before.size() and bool(before[i]) and not now[i]:
			for k: int in 5:
				_falling.append({"at": (Vector2(floor_there.cells[i]) + Vector2(k / 5.0, 0.2)) * TILE,
					"v": Vector2((die(k + i) - 0.5) * 12.0, -14.0 * die(k + i * 1.7))})
	_were[id] = now


func _draw_lit(on: Node2D) -> void:
	var points := PackedVector2Array()
	var tones := PackedColorArray()
	var order := PackedInt32Array()
	var seen := design.shown(30.0)
	for floor_there: Daylit in _floors:
		for i: int in floor_there.cells.size():
			var box := Mechanism.cell_rect(floor_there.cells[i])
			if not floor_there.is_lit(i) or not seen.intersects(box):
				continue
			var from := points.size()
			for corner: Vector2 in [Vector2.ZERO, Vector2(TILE, 0.0), Vector2(TILE, SLAB),
					Vector2(0.0, SLAB)]:
				points.append(box.position + corner)
				tones.append(Color(0.02 if corner.y == 0.0 else 0.5, 1.0, 1.0))
			order.append_array(PackedInt32Array([from, from + 1, from + 2, from, from + 2,
				from + 3]))
	if not order.is_empty():
		RenderingServer.canvas_item_add_triangle_array(on.get_canvas_item(), order, points,
			tones, points)


## Only its edge, and that in dots: here is where it would be.
func _draw_unlit(on: Node2D) -> void:
	var seen := design.shown(30.0)
	for floor_there: Daylit in _floors:
		for i: int in floor_there.cells.size():
			var box := Mechanism.cell_rect(floor_there.cells[i])
			if floor_there.is_lit(i) or not seen.intersects(box):
				continue
			for k: int in 4:
				square(box.position + Vector2(2.0 + k * 4.0, 0.5), 0.42, 0.0, Palette.paper)
				if k % 2 == 0:
					square(box.position + Vector2(4.0 + k * 4.0, SLAB), 0.36, 0.0, Palette.paper)
	flush(on)


func _draw_late(on: Node2D) -> void:
	var seen := design.shown(60.0)
	var now := days()
	for stone_there: Vector3 in _boulders:
		if stone_there.x > seen.position.x and stone_there.x < seen.end.x and is_day(stone_there.x):
			_draw_boulder(Vector2(stone_there.x, stone_there.y), stone_there.z, now)
	for panel: Vector2 in _panels:
		if panel.x > seen.position.x and panel.x < seen.end.x:
			_draw_panel(panel, float(_turned.get(panel, 1.0)))
	for day: Vector2 in now:
		for edge: float in [day.x, day.y]:
			if edge > seen.position.x and edge < seen.end.x and not _is_shore(edge):
				_draw_edge(edge, seen)
	for grain: Dictionary in _falling:
		square(grain["at"], 0.6, 0.0, Palette.paper)
	flush(on)


func _is_shore(x: float) -> bool:
	for evening: Evening in _evenings:
		if absf(evening.end_x() - x) < 1.0:
			return true
	return false


## Its shadow is as long as the night is near.
func _draw_boulder(at: Vector2, size: float, now: PackedVector2Array) -> void:
	var near := 400.0
	for day: Vector2 in now:
		if at.x > day.x and at.x < day.y:
			near = minf(at.x - day.x, day.y - at.x)
	var long := size * lerpf(9.0, 2.5, clampf(near / 260.0, 0.0, 1.0))
	_slab(at + Vector2(0.0, -size * 0.2), at + Vector2(long, 1.6), size * 0.7, Palette.ink)
	square(at + Vector2(0.0, -size * 0.4), size * 0.62, 0.5, Palette.ink)
	square(at + Vector2(-0.3, -size * 0.46), size * 0.62 - 0.6, 0.5, Palette.paper)


## A thing that drinks light: it leans to where the light is, and folds when there is none.
func _draw_panel(foot: Vector2, open: float) -> void:
	var top := foot + Vector2(0.0, -21.0)
	_slab(foot, top, 1.0, Palette.paper)
	_slab(foot + Vector2(-4.0, 0.0), foot + Vector2(4.0, 0.0), 1.2, Palette.paper)
	var lean := Vector2.from_angle(lerpf(-1.45, -0.65, open))
	var half := lerpf(5.0, 13.0, open)
	for line_at: int in 3:
		var off := lean.orthogonal() * (line_at - 1) * lerpf(0.9, 2.6, open)
		_slab(top + off - lean * half, top + off + lean * half, 0.8, Palette.paper)
	for end: float in [-1.0, 1.0]:
		var reach := lean.orthogonal() * lerpf(0.9, 2.6, open)
		_slab(top + lean * half * end - reach, top + lean * half * end + reach, 0.8, Palette.paper)


func _slab(a: Vector2, b: Vector2, wide: float, tone: Color) -> void:
	var side := (b - a).normalized().orthogonal() * wide * 0.5
	var from := _corners.size()
	_corners.append_array(PackedVector2Array([a - side, a + side, b + side, b - side]))
	_tones.append_array(PackedColorArray([tone, tone, tone, tone]))
	_order.append_array(PackedInt32Array([from, from + 1, from + 2, from, from + 2, from + 3]))


## The dust stands up along the line between light and dark, and hangs there.
func _draw_edge(x: float, seen: Rect2) -> void:
	for i: int in GLITTER:
		var t := fposmod(die(i) + seconds * (0.05 + 0.08 * die(i + 0.3)), 1.0)
		var foot := floor_under(x)
		var base := foot if foot != INF else seen.end.y
		var at := Vector2(x + (die(i + 0.6) - 0.5) * 13.0 + 2.0 * sin(seconds + i),
			base - t * t * 120.0)
		if fposmod(die(i + 0.9) + seconds * 0.7, 1.0) > 0.35:
			square(at, 0.55 * (1.2 - t), 0.0, Palette.paper)
