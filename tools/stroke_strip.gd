extends SceneTree
## Plays a few seconds of swordplay in the real game, from a list of keys, and saves the
## frames round the prince: how a stroke is judged as movement and not as a pose.
##
## tests/character_poses.gd pins one moment of a state, which cannot show whether the end of
## one stroke is the start of the next. This presses the buttons on a floor and films it, one
## picture a step of the simulation.
##
##     ... --fixed-fps 60 --script tools/stroke_strip.gd -- --keys "30:A,44:A,58:A" \
##       --from 28 --to 90 --out /tmp/strokes
##
## --keys is frame:buttons or first-last:buttons, the buttons being L R U D J and A for the
## sword. --theme draws it as a theme or a world does, --foe puts a guard that many tiles
## in front of him, and --film foe looks at the guard.

const GAME := "res://scenes/game.tscn"
const COLUMN := 8
const FEET_ROW := 9
const ROWS := 12
const WIDTH := 40
const BITS := {
	"L": PlayerInput.BIT_LEFT, "R": PlayerInput.BIT_RIGHT, "U": PlayerInput.BIT_UP,
	"D": PlayerInput.BIT_DOWN, "J": PlayerInput.BIT_JUMP, "A": PlayerInput.BIT_ATTACK,
}
## What is cut out of the picture round his feet, in world units.
const BOX := Rect2(-28.0, -36.0, 60.0, 42.0)


class Keys extends PlayerInput:
	## Each first frame, last frame, bits.
	var spans: Array[Array] = []
	var frame := 0

	func poll() -> void:
		var bits := 0
		for span: Array in spans:
			if frame >= int(span[0]) and frame <= int(span[1]):
				bits |= int(span[2])
		frame += 1
		apply_bits(bits)


var _game: Game
var _eye := Camera2D.new()
var _keys := Keys.new()
var _from := 0
var _to := 60
var _zoom := 3.0
var _foe := 0
var _on_foe := false
var _out := "user://strokes"
var _saved := -1


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	for i: int in range(0, args.size() - 1):
		var value := args[i + 1]
		match args[i]:
			"--keys":
				_read_keys(value)
			"--from":
				_from = int(value)
			"--to":
				_to = int(value)
			"--zoom":
				_zoom = float(value)
			"--foe":
				_foe = int(value)
			"--out":
				_out = value
			"--film":
				_on_foe = value == "foe"
			"--theme":
				GameTheme.use(StringName(value))
	DirAccess.make_dir_recursive_absolute(_out)
	var data := AsciiLevel.new()
	data.parse(_floor())
	_game = (load(GAME) as PackedScene).instantiate() as Game
	_game.level_source = data
	root.add_child(_game)
	root.add_child(_eye)


func _process(_delta: float) -> bool:
	if _game.player.input != _keys:
		_game.player.input = _keys
	_eye.zoom = Vector2.ONE * _zoom
	_eye.global_position = _subject().global_position + Vector2(0.0, -16.0)
	_eye.make_current()
	_game.level.foreground_map.visible = false
	for node: Node in _game.get_children():
		if node is CanvasLayer and (node as CanvasLayer).layer > 0:
			(node as CanvasLayer).visible = false
	var now := _keys.frame
	if now > _from and now != _saved:
		_saved = now
		_capture(now)
	return now > _to


func _floor() -> String:
	var rows := PackedStringArray(["; Strokes"])
	for row: int in ROWS:
		var line := ".".repeat(WIDTH) if row < FEET_ROW + 1 else "#".repeat(WIDTH)
		line = line.replace(".", " ")
		if row == FEET_ROW:
			line = _put(_put(line, COLUMN, "@"), WIDTH - 2, "D")
			if _foe > 0:
				line = _put(line, COLUMN + _foe, "p")
		rows.append(line)
	return "\n".join(rows) + "\n"


static func _put(line: String, at: int, glyph: String) -> String:
	return line.substr(0, at) + glyph + line.substr(at + 1)


func _read_keys(list: String) -> void:
	for part: String in list.split(",", false):
		var halves := part.split(":")
		var span := halves[0].split("-")
		var bits := 0
		for letter: String in halves[1]:
			bits |= int(BITS[letter])
		_keys.spans.append([int(span[0]), int(span[span.size() - 1]), bits])


func _capture(frame: int) -> void:
	var image := root.get_texture().get_image()
	var scale := root.get_final_transform().get_scale() * _zoom
	var middle := Vector2(image.get_size()) * 0.5 + Vector2(0.0, 16.0) * scale
	var box := Rect2(middle + BOX.position * scale, BOX.size * scale)
	image.get_region(Rect2i(box)).save_png("%s/%04d.png" % [_out, frame])


func _subject() -> Node2D:
	if _on_foe:
		for node: Node in get_nodes_in_group(Foe.GROUP):
			return node as Node2D
	return _game.player
