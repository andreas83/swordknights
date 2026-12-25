class_name LakeReel
extends CanvasLayer
## The Lake's films: a few seconds each, made beforehand like everything here
## (tools/lake/studio/), and the only times its camera leaves the side of the level.
##
## The opening: a mountain, until a drop falls into it and it was only the mirror; over the
## water, through the mist, to the man on the shore. The ice: his steps from below, and what
## they do to it. The shoulder: who is waiting. The glass: the way out, and who is no longer
## in it.
##
## The game stands still behind a film. Any press at all ends it, the first time as well as
## the tenth, and that press is not a move of his.

signal done()

enum Film { OPENING, ICE, SHOULDER, GLASS }

const LENS := preload("res://themes/lake/lens.gdshader")
## Over the game, its display and its touch controls; under the wipe.
const LAYER := 90
## Of each: the file; when the mist begins to close, in its seconds, and how long that takes;
## how long it takes to open again, which is short where somebody may be coming; and what is
## heard, and when. The steps under the ice are his, and it gives at two seconds.
const FILMS := {
	Film.OPENING: {"file": "res://themes/lake/opening.ogv",
		"closes": 4.85, "closing": 0.65, "opening": 1.5, "heard": {
		0.75: [&"glass_charge", {"pitch": 1.5, "volume_db": -12.0}],
		1.9: [&"wind", {"pitch": 0.7, "volume_db": -8.0}],
		3.1: [&"wind", {"pitch": 1.1, "volume_db": -5.0}]}},
	Film.ICE: {"file": "res://themes/lake/ice.ogv",
		"closes": 2.75, "closing": 0.4, "opening": 0.6, "heard": {
		0.02: [&"land_soft", {"pitch": 0.45, "volume_db": -6.0}],
		0.5: [&"land_soft", {"pitch": 0.42, "volume_db": -5.0}],
		1.0: [&"land_soft", {"pitch": 0.45, "volume_db": -4.0}],
		1.5: [&"land_soft", {"pitch": 0.42, "volume_db": -3.0}],
		2.0: [&"land_hard", {"pitch": 0.5, "volume_db": -4.0}],
		2.03: [&"shatter", {"pitch": 0.6, "volume_db": -9.0}]}},
	Film.SHOULDER: {"file": "res://themes/lake/shoulder.ogv",
		"closes": 3.0, "closing": 0.4, "opening": 0.5, "heard": {
		0.02: [&"wind", {"pitch": 0.6, "volume_db": -7.0}],
		1.6: [&"cloth", {"pitch": 0.7, "volume_db": -9.0}]}},
	Film.GLASS: {"file": "res://themes/lake/glass.ogv",
		"closes": 3.8, "closing": 0.6, "opening": 1.0, "heard": {
		0.6: [&"wind", {"pitch": 0.7, "volume_db": -9.0}],
		2.75: [&"glass_charge", {"pitch": 0.8, "volume_db": -8.0}]}},
}
## How long the mist takes to close on somebody in a hurry.
const HURRY := 0.3
## A film that cuts into his run finds a thumb already on its way down: that one is not
## somebody in a hurry.
const GRACE := 0.4
## Nothing is waited for longer than this, whatever the film does.
const LONGEST := 8.0

enum Stage { FILM, CLOSING, OPENING, OVER }

var film := Film.OPENING
var stage := Stage.FILM

var _game: Game
var _film: VideoStreamPlayer
var _mist: ColorRect
var _look: ShaderMaterial
var _time := 0.0
var _closing := HURRY
var _heard := 0
var _was := Node.PROCESS_MODE_INHERIT


## Plays `which` over `game`. Null where there is nobody to see it, or nothing to see.
static func over(game: Game, which: Film) -> LakeReel:
	var file: String = FILMS[which]["file"]
	if DisplayServer.get_name() == "headless" or not ResourceLoader.exists(file):
		return null
	return start(game, which, load(file) as VideoStream)


static func start(game: Game, which: Film, stream: VideoStream) -> LakeReel:
	var made := LakeReel.new()
	made.name = "Reel"
	made.film = which
	made._game = game
	made._build(stream)
	made._was = game.process_mode
	# A finger lifted while the game stands still is lifted unheard.
	TouchControls.let_go(game)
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
	if event.is_pressed() and (film == Film.OPENING or _time > GRACE):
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
			if at >= float(FILMS[film]["closes"]) or _time > LONGEST:
				_close(float(FILMS[film]["closing"]))
		Stage.CLOSING:
			_mist.color.a = smoothstep(0.0, 1.0, _time / _closing)
			if _time >= _closing:
				_open()
		Stage.OPENING:
			var opens := float(FILMS[film]["opening"])
			_mist.color.a = 1.0 - smoothstep(0.0, 1.0, _time / opens)
			if _time >= opens:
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
	var heard: Dictionary = FILMS[film]["heard"]
	var when: Array = heard.keys()
	while _heard < when.size() and at >= float(when[_heard]):
		var said: Array = heard[when[_heard]]
		GameAudio.cue(said[0], said[1])
		_heard += 1
