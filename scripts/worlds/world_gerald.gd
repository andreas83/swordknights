class_name WorldGerald
extends Node2D
## Gerald's head, waiting beside the way out of a world. He says at most four
## short lines and rolls on through the glass.
##
## In every one of them he is a head: that is how the way through the worlds starts
## (docs/journey.md), at every amount of blood. Nothing here bleeds.

const WAITS_AT := 34.0
const EARSHOT := 120.0
const LINE_TIME := 2.1
const BREATH := 0.3
const ROLL_TIME := 0.8
const RADIUS := 3.4

var design: WorldDesign
## Which side of the glass he waits on (WorldDesign.side_to_wait()): -1.0 is the left.
var side := -1.0

var _art: FoeArt
var _lines: Array[String] = []
var _next := 0
var _clock := 0.0
var _line := ""
var _rolling := -1.0


func _ready() -> void:
	_lines = design.geralds_lines()
	z_index = 4
	var dressed := design.foe_art(null)
	_art = dressed if dressed != null else PatrolArt.new()
	_art.only = Severed.Part.HEAD
	_art.loose_facing = side
	_art.position = Vector2(0.0, -RADIUS)
	add_child(_art)


## What he is saying, or "".
func line() -> String:
	return _line


func has_gone() -> bool:
	return _rolling >= ROLL_TIME


func _physics_process(delta: float) -> void:
	if Flow.is_hitstopped() or design.game.phase == Game.Phase.PAUSED or has_gone():
		return
	if _rolling >= 0.0:
		_roll(delta)
		return
	if _next == 0 and (_is_held_up()
			or global_position.distance_to(design.game.player.global_position) > EARSHOT):
		return
	if _line != "":
		# The words stay in the picture while the picture moves.
		queue_redraw()
	_clock -= delta
	if _clock > 0.0:
		if _clock <= BREATH and _line != "":
			_line = ""
			queue_redraw()
		return
	if _next >= _lines.size():
		_rolling = 0.0
		return
	_line = _lines[_next]
	_next += 1
	_clock = LINE_TIME
	GameAudio.cue(&"mutter")
	queue_redraw()


## Somebody still keeps the door: that is no time to talk.
func _is_held_up() -> bool:
	return get_tree().get_first_node_in_group(ExitDoor.HELD_SHUT) != null


func _roll(delta: float) -> void:
	_rolling += delta
	var t := clampf(_rolling / ROLL_TIME, 0.0, 1.0)
	_art.position = Vector2(-side * WAITS_AT * t, -RADIUS - sin(t * PI) * 16.0)
	_art.rotation = -side * t * TAU * 1.5
	if t >= 1.0:
		visible = false
		GameAudio.cue(&"masonry", {"pitch": 2.6, "volume_db": -8.0})


func _draw() -> void:
	if _line != "":
		design.speak(self, Vector2(0.0, -12.0), _line)
