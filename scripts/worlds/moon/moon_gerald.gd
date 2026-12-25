class_name MoonGerald
extends WorldGerald
## The last of Gerald, on the last world: he does not roll on, because there is nothing
## behind this mirror that is his. He waits, and it is the player's to decide.
##
## A blade that reaches him sends him home, to the Earth that hangs over the level. Through
## the mirror without it, and he stays up here and goes round for ever. Both are kept
## (Deeds), and neither is said to be the right one.

const FLIGHT_TIME := 3.2
const LAST_WORDS: Array[String] = ["THAT IS THE EARTH.", "MY BODY IS THERE.",
	"STRIKE ME HOME, OR LEAVE ME."]

var gone_home := false

var _flight := 0.0
var _from := Vector2.ZERO


func _ready() -> void:
	super()
	design.game.level_completed.connect(func(_t: float, _r: int, _n: int) -> void:
		if not gone_home:
			Deeds.record(Deeds.GERALD_ORBIT))


func _physics_process(delta: float) -> void:
	if gone_home:
		_flight = minf(1.0, _flight + delta / FLIGHT_TIME)
		_art.position = _from + Vector2(150.0 * _flight, -210.0 * _flight)
		_art.rotation += delta * 5.0
		_art.scale = Vector2.ONE * (1.0 - _flight)
		return
	var blade := design.game.player.attack_rect()
	# He is low, and a swing is not: anything over him that would take his hat off.
	var over_him := Rect2(global_position - Vector2(6.0, 18.0), Vector2(12.0, 18.0))
	if blade.size != Vector2.ZERO and blade.intersects(over_him):
		_send_home()
		return
	super(delta)
	# The words are over, and he is still there.
	if _rolling >= 0.0:
		_rolling = -1.0
		_line = _lines[-1]
		_clock = INF


func _send_home() -> void:
	gone_home = true
	_from = _art.position
	_line = ""
	queue_redraw()
	Deeds.record(Deeds.GERALD_EARTH)
	(design as MoonDesign).voice.say(MoonVoice.HOME, 2)
	GameAudio.cue(&"sword_hit", {"pitch": 0.6})

