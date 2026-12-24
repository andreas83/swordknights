class_name LakeBreath
extends Node2D
## Breath in cold air: a puff before every mouth that is still breathing, quicker after a
## run and when there is less of him left.
##
## A puff is remembered as where and when, so nothing here is kept in step with anything.

const EVERY := 3.4
const HURRIED := 1.2
const LASTS := 1.5
const MOUTH := Vector2(2.6, 0.8)
const MOST := 24

var design: WorldDesign

## {at, way, age}
var _puffs: Array[Dictionary] = []
var _next: Dictionary = {}


func _process(delta: float) -> void:
	for puff: Dictionary in _puffs:
		puff["age"] += delta
	_puffs = _puffs.filter(func(puff: Dictionary) -> bool: return puff["age"] < LASTS)
	var him := design.game.player
	if him.is_alive():
		var tired := clampf(absf(him.velocity.x) / Tuning.RUN_SPEED, 0.0, 1.0)
		tired = maxf(tired, 1.0 - float(him.health) / float(maxi(1, him.max_health)))
		var art := him.get_node(^"PlayerArt") as PlayerArt
		_breathe(him, art._head, float(him.facing), tired, delta)
	for node: Node in get_tree().get_nodes_in_group(Foe.GROUP):
		var guard := node as Patrol
		if guard == null or guard.level != design.level or not guard.is_alive():
			continue
		var art := guard.get_node_or_null(^"Art") as LakeGuard
		if art != null and art.index >= 0:
			var head := art.film.heads[art.index]
			_breathe(guard, Vector2(head.x * guard.facing, head.y), float(guard.facing), 0.2, delta)
	queue_redraw()


func _breathe(who: Node2D, head: Vector2, way: float, tired: float, delta: float) -> void:
	var id := who.get_instance_id()
	var left := float(_next.get(id, 0.4)) - delta
	if left <= 0.0:
		left = lerpf(EVERY, HURRIED, tired)
		if _puffs.size() < MOST:
			_puffs.append({"at": who.global_position + head + MOUTH * Vector2(way, 1.0),
				"way": way, "age": 0.0})
	_next[id] = left


func _draw() -> void:
	for puff: Dictionary in _puffs:
		var t := float(puff["age"]) / LASTS
		var way: float = puff["way"]
		for i: int in 5:
			var far := (2.0 + 7.0 * sqrt(t)) * (0.35 + 0.16 * i)
			var at := (puff["at"] as Vector2) + Vector2(way * far,
				-3.0 * t * t - sin(i * 2.1) * 0.9 * t)
			draw_circle(at, 0.5 + (1.6 + 0.4 * i) * t, Palette.with_alpha(Palette.paper,
				0.13 * (1.0 - t) * minf(1.0, t * 8.0)), true, -1.0, true)
