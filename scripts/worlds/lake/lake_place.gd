class_name LakePlace
extends Node2D
## Forest, mountain and lake: finished pictures, laid behind one another, and the water that
## mirrors them.
##
##     panorama   sky, mountains, the far shore and the lake, on its own slow pace
##     mist       over the far water
##     ground     what he walks on and the wood right behind it, photographed from the level
##                file by a camera that stands square to it, so a stone is where it holds
##     figures    in between, the game's own
##     water      from WATERLINE down, in front: the screen upside down
##     mist       again, thin, in front of everybody's feet
##     branches   an arm's length from the lens, out of focus, while he walks
##                in the wood; gone as soon as there is somebody to look at
##
## The ground is one picture for every CHUNK units and only those in view are drawn. Nothing
## in this file decides anything: the tiles do, as they do everywhere.

const TABLE := "res://themes/lake/ground.json"
const PANORAMA := preload("res://themes/lake/panorama.webp")
const FRONT := preload("res://themes/lake/front.webp")
const WATER := preload("res://themes/lake/water.gdshader")
const MIST := preload("res://themes/lake/mist.gdshader")
const LENS := preload("res://themes/lake/lens.gdshader")
const SWING := preload("res://themes/lake/swing.gdshader")

## Three units under the shore's floor.
const WATERLINE := 259.0
## In front of everybody it mirrors.
const WATER_Z := 6
## The panorama: units wide, how far down it the horizon is, and how much of the camera's
## way it goes along with.
const WIDE := 440.0
## The zoom that is said for. A camera that goes back or comes near changes how large the man
## is and hardly how large the mountain behind him is, so the panorama goes less than half of
## the way with the zoom.
const SAID_AT := 1.5
const STAYS := 0.4
const HORIZON := 0.62
const PACE_DOWN := 0.35
## Where the horizon is on the way: this far above the middle of the view, when the view is
## as low as it goes.
const HORIZON_ABOVE := 6.0
## The panes reach this far past the view, which sways after they are laid.
const SPARE := 6.0
## The branches by the lens: where each is when it is in the middle of the picture, how far
## down it they hang and how much of them is over its upper edge, as shares of its height,
## and how much faster than the wood they pass. Never as low as anybody's head.
const FRONT_AT: Array[float] = [470.0, 760.0, 1290.0, 1560.0]
const FRONT_TALL := 0.95
const FRONT_OVER := 0.55
const FRONT_PACE := 0.9
## How far off the camera stands, in widths of the view: what a turn moves the mountains by.
const THROW := 1.05
const BIRDS := 9
const BIRD_TIME := 7.0

var design: WorldDesign
## Which level the ground was photographed from (tools/lake/pack.py).
var made_for := ""
## How far the horizon is let down, in units: whoever is seen from below stands against the
## sky.
var low := 0.0
## How far round the camera has gone, in radians.
var turn := 0.0
## How much of the trees by the lens there is, 0 to 1.
var front := 1.0

var _seconds := 0.0
var _panorama: Sprite2D
var _water: ColorRect
var _water_look: ShaderMaterial
var _mists: Array[ColorRect] = []
var _lens: ShaderMaterial
var _swing: ColorRect
var _birds_from := Vector2.ZERO
var _birds_age := INF
var _flock: Node2D
var _fronts: Array[Sprite2D] = []
## Where the last thing went into the water and how hard, and how long ago.
var _splash := Vector2.ZERO
var _splashed := 99.0


func setup(for_design: WorldDesign) -> void:
	design = for_design
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_panorama = Sprite2D.new()
	_panorama.texture = PANORAMA
	_panorama.scale = Vector2.ONE * WIDE / PANORAMA.get_width()
	_panorama.z_index = WorldDesign.BACKDROP_Z
	add_child(_panorama)
	_flock = Node2D.new()
	_flock.z_index = WorldDesign.BACKDROP_Z + 1
	_flock.draw.connect(_draw_birds)
	add_child(_flock)
	_lay_ground()
	var noise := _noise()
	_mists = [_mist(noise, WorldDesign.BACKDROP_Z + 2, 0.55),
		_mist(noise, WATER_Z + 1, 0.08)]
	_water_look = ShaderMaterial.new()
	_water_look.shader = WATER
	_water_look.set_shader_parameter("deep", Palette.water_night)
	_water_look.set_shader_parameter("shine", Palette.paper)
	_water = _pane(_water_look, WATER_Z)
	for i: int in FRONT_AT.size():
		var tree := Sprite2D.new()
		tree.texture = FRONT
		tree.flip_h = i % 2 == 1
		tree.z_index = WATER_Z + 2
		add_child(tree)
		_fronts.append(tree)
	_lay_swing()
	_lay_lens()


func _lay_ground() -> void:
	var table := JSON.parse_string(FileAccess.get_file_as_string(TABLE)) as Dictionary
	made_for = String(table["level"])
	var chunks: Array = table["chunks"]
	for i: int in chunks.size():
		var picture := Sprite2D.new()
		picture.name = "Ground%d" % i
		picture.texture = load("res://themes/lake/ground_%d.webp" % i) as Texture2D
		picture.centered = false
		picture.scale = Vector2.ONE / float(table["ppu"])
		picture.position = Vector2(float(chunks[i][0]), float(chunks[i][1]))
		picture.z_index = WorldDesign.TERRAIN_Z
		add_child(picture)


func _noise() -> Texture2D:
	var made := NoiseTexture2D.new()
	made.width = 256
	made.height = 256
	made.seamless = true
	var how := FastNoiseLite.new()
	how.seed = 11
	how.frequency = 0.012
	how.fractal_octaves = 4
	made.noise = how
	return made


func _mist(noise: Texture2D, z: int, thick: float) -> ColorRect:
	var look := ShaderMaterial.new()
	look.shader = MIST
	look.set_shader_parameter("noise", noise)
	look.set_shader_parameter("tone", Palette.light_soft)
	look.set_shader_parameter("thick", thick)
	return _pane(look, z)


func _pane(look: ShaderMaterial, z: int) -> ColorRect:
	var pane := ColorRect.new()
	pane.material = look
	pane.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pane.z_index = z
	add_child(pane)
	return pane


func _lay_lens() -> void:
	var layer := CanvasLayer.new()
	layer.name = "Lens"
	layer.layer = 1
	_lens = ShaderMaterial.new()
	_lens.shader = LENS
	_lens.set_shader_parameter("dread", Palette.cloth_dark)
	var glass := ColorRect.new()
	glass.material = _lens
	glass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glass.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(glass)
	add_child(layer)


## Over the place and under everything that is written on the screen: words do not turn.
func _lay_swing() -> void:
	var layer := CanvasLayer.new()
	layer.name = "Swing"
	layer.layer = 0
	var round_him := ShaderMaterial.new()
	round_him.shader = SWING
	_swing = ColorRect.new()
	_swing.material = round_him
	_swing.visible = false
	_swing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_swing.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_swing)
	add_child(layer)


## How badly off he is, 0 to 1.
func show_hurt(share: float) -> void:
	_lens.set_shader_parameter("hurt", share)


## Something of `weight` went into the water at `x`.
func splash(x: float, weight: float) -> void:
	_splashed = 0.0
	_splash = Vector2(x, weight)


## Birds go up out of the wood at `from`.
func startle(from: Vector2) -> void:
	_birds_from = from
	_birds_age = 0.0


func _process(delta: float) -> void:
	_seconds += delta
	_splashed += delta
	_birds_age += delta
	var seen := design.shown(0.0)
	var size := design.level.world_size()
	_place_panorama(seen, size)
	_lens.set_shader_parameter("seconds", fposmod(_seconds, 60.0))
	_water.visible = seen.end.y > WATERLINE
	if _water.visible:
		_water.position = Vector2(seen.position.x - SPARE, WATERLINE)
		_water.size = Vector2(seen.size.x + SPARE * 2.0, seen.end.y - WATERLINE + SPARE)
		_water_look.set_shader_parameter("size", _water.size)
		_water_look.set_shader_parameter("unit", Vector2.ONE / seen.size)
		_water_look.set_shader_parameter("left", _water.position.x)
		_water_look.set_shader_parameter("seconds", _seconds)
		_water_look.set_shader_parameter("splash", Vector3(_splash.x, _splashed, _splash.y))
	for i: int in _mists.size():
		var pane := _mists[i]
		var top := _horizon(seen, size) - 14.0 if i == 0 else WATERLINE - 44.0
		pane.position = Vector2(seen.position.x - SPARE, top)
		pane.size = Vector2(seen.size.x + SPARE * 2.0, 62.0)
		var look := pane.material as ShaderMaterial
		look.set_shader_parameter("size", pane.size)
		look.set_shader_parameter("left", seen.position.x * (0.1 if i == 0 else 1.1))
		look.set_shader_parameter("seconds", _seconds)
	_swing.visible = absf(turn) > 0.002
	if _swing.visible:
		(_swing.material as ShaderMaterial).set_shader_parameter("turn", turn)
	_place_fronts(seen)
	_flock.visible = _birds_age < BIRD_TIME
	if _flock.visible:
		_flock.queue_redraw()


## They keep their size on the screen, as the mountains do.
func _place_fronts(seen: Rect2) -> void:
	var tall := seen.size.y * FRONT_TALL
	for i: int in _fronts.size():
		var tree := _fronts[i]
		var off := FRONT_AT[i] - seen.get_center().x - tan(turn) * seen.size.x * 0.5
		tree.visible = front > 0.01 and absf(off) * (1.0 + FRONT_PACE) < seen.size.x + tall
		tree.scale = Vector2.ONE * tall / FRONT.get_height()
		tree.modulate.a = front
		tree.position = Vector2(seen.get_center().x + off * (1.0 + FRONT_PACE),
			seen.position.y + tall * 0.5 - seen.size.y * FRONT_OVER)


## World height of the horizon for the view `seen`.
func _horizon(seen: Rect2, size: Vector2) -> float:
	var lowest := size.y - seen.size.y * 0.5
	return seen.get_center().y + low - HORIZON_ABOVE + (lowest - seen.get_center().y) * PACE_DOWN * 0.4


func _place_panorama(seen: Rect2, size: Vector2) -> void:
	var wide := WIDE * pow(seen.size.y * SAID_AT / 180.0, STAYS)
	var tall := wide * PANORAMA.get_height() / PANORAMA.get_width()
	_panorama.scale = Vector2.ONE * wide / PANORAMA.get_width()
	var room := maxf(0.0, wide - seen.size.x - SPARE * 2.0)
	var share := clampf((seen.get_center().x - seen.size.x * 0.5)
		/ maxf(1.0, size.x - seen.size.x), 0.0, 1.0)
	# He is the middle the camera goes round, so what is behind him goes the other way.
	var past := clampf(room * (0.5 - share) + tan(turn) * seen.size.x * THROW,
		-room * 0.5, room * 0.5)
	_panorama.position = Vector2(seen.get_center().x + past,
		_horizon(seen, size) + tall * (0.5 - HORIZON))


func _draw_birds() -> void:
	var seen := design.shown(0.0)
	for i: int in BIRDS:
		var late := _birds_age - 0.12 * i
		if late < 0.0:
			continue
		var way := 1.0 if i % 3 != 0 else -0.6
		var at := _birds_from + Vector2(way * (18.0 * late + 4.0 * i),
			-26.0 * late - 5.0 * sin(i * 2.4) - 20.0)
		if not seen.has_point(at):
			continue
		var flap := sin(late * 17.0 + i) * 1.1
		var reach := 1.7 - late * 0.1
		_flock.draw_polyline(PackedVector2Array([at + Vector2(-reach, -flap), at,
			at + Vector2(reach, -flap)]), Palette.with_alpha(Palette.water_ink, 0.8), 0.45, true)
