class_name LakeOpening
extends CanvasLayer
## How the Lake begins: one move of a camera, filmed beforehand like everything here
## (tools/lake/studio/flight.py). A mountain, until a drop falls into it and it was only the
## mirror; over the water, through the mist, to the man on the shore. The mist closes, and
## when it opens he is in the wood and somebody has hold of him.
##
## The game stands still behind it. Any press at all ends it, the first time as well as the
## tenth, and that press is not a move of his.

signal done()

const FILM := "res://themes/lake/opening.ogv"
const LENS := preload("res://themes/lake/lens.gdshader")
## Over the game, its display and its touch controls; under the wipe.
const LAYER := 90
## When the mist begins to close, in seconds of the film, and how long it takes; how long it
## takes to open; and how long it takes to close on somebody in a hurry.
const CLOSES := 4.85
const CLOSING := 0.65
const OPENING := 1.5
const HURRY := 0.3
## Nothing is waited for longer than this, whatever the film does.
const LONGEST := 8.0
## What is heard, and when.
const HEARD := {
	0.75: [&"glass_charge", {"pitch": 1.5, "volume_db": -12.0}],
	1.9: [&"wind", {"pitch": 0.7, "volume_db": -8.0}],
	3.1: [&"wind", {"pitch": 1.1, "volume_db": -5.0}],
}

enum Stage { FILM, CLOSING, OPENING, OVER }

var stage := Stage.FILM

var _game: Game
var _film: VideoStreamPlayer
var _mist: ColorRect
var _look: ShaderMaterial
var _time := 0.0
var _closing := CLOSING
var _heard := 0
var _was := Node.PROCESS_MODE_INHERIT


## Plays it over `game`. Null where there is nobody to see it, or nothing to see.
static func over(game: Game) -> LakeOpening:
	if DisplayServer.get_name() == "headless" or not ResourceLoader.exists(FILM):
		return null
	return start(game, load(FILM) as VideoStream)


static func start(game: Game, stream: VideoStream) -> LakeOpening:
	var made := LakeOpening.new()
	made.name = "Opening"
	made._game = game
	made._build(stream)
	made._was = game.process_mode
	game.process_mode = Node.PROCESS_MODE_DISABLED
	game.add_child(made)
	return made


func _build(stream: VideoStream) -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	var dark := _cover(ColorRect.new()) as ColorRect
	dark.color = Palette.ink
	var frame := _cover(AspectRatioContainer.new()) as AspectRatioContainer
	frame.ratio = 16.0 / 9.0
	frame.stretch_mode = AspectRatioContainer.STRETCH_COVER
	_film = VideoStreamPlayer.new()
	_film.expand = true
	_film.stream = stream
	frame.add_child(_film)
	var glass := _cover(ColorRect.new()) as ColorRect
	_look = ShaderMaterial.new()
	_look.shader = LENS
	glass.material = _look
	_mist = _cover(ColorRect.new()) as ColorRect
	_mist.color = Palette.with_alpha(Palette.light_soft, 0.0)


func _cover(pane: Control) -> Control:
	pane.set_anchors_preset(Control.PRESET_FULL_RECT)
	pane.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(pane)
	return pane


func _ready() -> void:
	if _film.stream != null:
		_film.play()


## Whoever leaves the level in the middle of it leaves nothing standing still.
func _exit_tree() -> void:
	_let_go()


func _input(event: InputEvent) -> void:
	if stage != Stage.FILM and stage != Stage.CLOSING:
		return
	var press := (event is InputEventKey or event is InputEventMouseButton
		or event is InputEventScreenTouch or event is InputEventJoypadButton)
	if not press or event.is_echo():
		return
	get_viewport().set_input_as_handled()
	if event.is_pressed():
		skip()


func skip() -> void:
	if stage == Stage.FILM:
		_close(HURRY)


func _close(over_seconds: float) -> void:
	stage = Stage.CLOSING
	_closing = over_seconds
	_time = 0.0


func _process(delta: float) -> void:
	_time += delta
	match stage:
		Stage.FILM:
			var at := maxf(_film.stream_position, 0.0) if _film.is_playing() else _time
			_look.set_shader_parameter("seconds", at)
			_say(at)
			if at >= CLOSES or _time > LONGEST:
				_close(CLOSING)
		Stage.CLOSING:
			_mist.color.a = smoothstep(0.0, 1.0, _time / _closing)
			if _time >= _closing:
				_open()
		Stage.OPENING:
			_mist.color.a = 1.0 - smoothstep(0.0, 1.0, _time / OPENING)
			if _time >= OPENING:
				stage = Stage.OVER
				queue_free()


## The game begins behind the closed mist.
func _open() -> void:
	stage = Stage.OPENING
	_time = 0.0
	_mist.color.a = 1.0
	for pane: Node in get_children():
		if pane != _mist:
			pane.queue_free()
	_let_go()
	done.emit()


func _let_go() -> void:
	if _game != null:
		_game.process_mode = _was
		_game = null


func _say(at: float) -> void:
	var when: Array = HEARD.keys()
	while _heard < when.size() and at >= float(when[_heard]):
		var said: Array = HEARD[when[_heard]]
		GameAudio.cue(said[0], said[1])
		_heard += 1
