class_name GooseRoom
extends RefCounted
## Now and then, by seed, a ruin has a plain door, and behind it a room with a
## goose in it (scripts/entities/plain_door.gd, goose.gd).
##
## The room is not under the ruin or beside its road. It is a box of stone past
## the end of it, further than the camera can see from the way out, and the pair
## of doors is the only way in. So nothing about the ruin changes for having one:
## its proof is the proof it would have had, and the door is one more thing on a
## wall. What has to be shown is the other direction, that whoever dies in there
## and comes back to the doorstep can still get out of the ruin (is_sound()).
##
## Drawn from a random stream of its own, as the secret is, and after everything
## else is placed: a ruin without a goose is byte for byte the ruin it was before
## there were any, and one with a goose is that ruin with a door in it.

## One ruin in this many.
const ODDS := 9
## Columns of open ground between the end of the ruin and the box, the walls of
## the box, and the floor inside it.
const APART := 16
const WALL := 10
const INSIDE := 17
const HEADROOM := 6
## The door stands in this part of the ruin's length.
const FROM := 0.25
const TO := 0.8


## Whether the stream rolls one, whatever comes of finding a place for its door.
static func rolls(stream_seed: int) -> bool:
	return posmod(hash([stream_seed, "goose"]), ODDS) == 0


## `canvas`, or a wider one with the door and the room in it.
static func build_onto(canvas: LevelGrammar.Canvas, beats: Array[Dictionary],
		placed: Dictionary, stream_seed: int) -> LevelGrammar.Canvas:
	if not rolls(stream_seed):
		return canvas
	var spots := _spots(canvas, beats)
	if spots.is_empty():
		return canvas
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([stream_seed, "goose", "door"])
	var spot := spots[rng.randi_range(0, spots.size() - 1)]
	var tail: Dictionary = beats[beats.size() - 1]
	var ground := LevelGrammar.stand_row(int(tail["exit"])) + 1
	var out := canvas.widened(APART + WALL * 2 + INSIDE)
	var box := canvas.cols + APART
	for x: int in range(canvas.cols, out.cols):
		out.fill_column(x, ground if x < box else 0, out.rows - 1, LevelGrammar.SOLID)
	var floor_row := out.rows - 5
	for x: int in range(box + WALL, box + WALL + INSIDE):
		out.fill_column(x, floor_row - HEADROOM + 1, floor_row, LevelGrammar.BACKDROP)
	out.set_cell(spot.x, spot.y, LevelGrammar.PLAIN_DOOR)
	out.set_cell(box + WALL + 1, floor_row, LevelGrammar.PLAIN_DOOR)
	out.set_cell(box + WALL + INSIDE - 4, floor_row, LevelGrammar.GOOSE)
	placed["goose"] = spot
	return out


## The door in the ruin is somewhere a run can go on from, with every wire as a
## respawn leaves it. True for a level with no door.
static func is_sound(level: AsciiLevel) -> bool:
	var step: Array[Vector2i] = []
	for mark: Dictionary in level.entities:
		if String(mark["kind"]) == "plain_door":
			step.append(mark["cell"])
	if step.is_empty():
		return true
	step.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.x < b.x)
	step.resize(1)
	return LevelReachability.prove_checkpoints(level, step).has(step[0])


## Floor three cells wide with nothing on it and headroom for a door, where the
## ruin is flat: a door in a guard's beat would be a door nobody can stand at.
static func _spots(canvas: LevelGrammar.Canvas,
		beats: Array[Dictionary]) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for spec: Dictionary in beats:
		if String(spec["id"]) != "terrace" and String(spec["id"]) != "relic_alcove":
			continue
		var x0 := int(spec["x"])
		for x: int in range(x0 + 1, x0 + int(spec["width"]) - 1):
			if x < canvas.cols * FROM or x > canvas.cols * TO:
				continue
			for y: int in range(3, canvas.rows - 1):
				if canvas.get_cell(x, y) == LevelGrammar.EMPTY and _has_room(canvas, x, y):
					out.append(Vector2i(x, y))
	return out


static func _has_room(canvas: LevelGrammar.Canvas, x: int, y: int) -> bool:
	for side: int in [-1, 0, 1]:
		if canvas.get_cell(x + side, y + 1) != LevelGrammar.SOLID:
			return false
		for up: int in 3:
			if canvas.get_cell(x + side, y - up) != LevelGrammar.EMPTY:
				return false
	return true
