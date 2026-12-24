extends SceneTree
## Every sword in the prince's hand in one world, as one sheet: a column a sword, a row a
## moment. What docs/swords.png is made with, a run a world.
##
##     xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1920x1080 \
##       --script tools/sword_rack.gd -- --world comic --out /tmp/comic.png
##
## `reference` is the game without a world. The prince is posed in a real level under that
## world's own design, because a sword is painted by the world and not by a sheet.

const GAME := preload("res://scenes/game.tscn")
const POSES: Array[String] = ["idle", "attack-strike", "parry"]
const CROP := Vector2(46.0, 40.0)
## Frames for the camera and the blend between two poses.
const SETTLE := 16

var _world := "reference"
var _out := "user://swords.png"
var _game: Game
var _sheet: Image
var _step := -1
var _wait := 30


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	for i: int in range(0, args.size() - 1, 2):
		match args[i]:
			"--world":
				_world = args[i + 1]
			"--out":
				_out = args[i + 1]
	_game = GAME.instantiate() as Game
	if _world != "reference":
		GameTheme.use(StringName(_world))
		var level := "res://levels/world_%s.txt" % _world
		_game.level_source = AsciiLevel.from_file(level if FileAccess.file_exists(level)
			else "res://levels/roofs_01.txt")
	root.add_child(_game)


func _process(_delta: float) -> bool:
	if _step < 0 and _wait == 20:
		_empty_the_stage()
	if _step >= 0:
		_pin()
	_wait -= 1
	if _wait > 0:
		return false
	if _step >= 0:
		_take()
	_step += 1
	_wait = SETTLE
	if _step < Swords.ALL.size() * POSES.size():
		return false
	_sheet.save_png(_out)
	print("wrote %s" % _out)
	return true


func _empty_the_stage() -> void:
	for foe: Foe in Weight.foes(_game.entities()):
		foe.queue_free()
	for layer: Node in _game.find_children("*", "CanvasLayer", true, false):
		if (layer as CanvasLayer).layer > 0:
			(layer as CanvasLayer).visible = false
	_game.player.set_physics_process(false)


func _pin() -> void:
	var wanted := POSES[_step / Swords.ALL.size()]
	for pose: Dictionary in PoseCatalogue.prince_table():
		if pose["name"] == wanted:
			PoseCatalogue.pin_player(_game.player, pose, _game.player.position, float(pose["t"]))
	_game.player.wear(Swords.make(Swords.ALL.keys()[_step % Swords.ALL.size()]))


func _take() -> void:
	var image := root.get_texture().get_image()
	var to_pixels := root.get_final_transform() * _game.player.get_global_transform_with_canvas()
	var size := Vector2i(CROP * to_pixels.get_scale().y)
	var from := Vector2i(to_pixels.origin - Vector2(size) * Vector2(0.45, 0.78))
	if _sheet == null:
		_sheet = Image.create(size.x * Swords.ALL.size(), size.y * POSES.size(), false,
			image.get_format())
	_sheet.blit_rect(image, Rect2i(from, size), Vector2i(size.x * (_step % Swords.ALL.size()),
		size.y * (_step / Swords.ALL.size())))
