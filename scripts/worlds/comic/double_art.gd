class_name DoubleArt
extends WorldFoeArt
## The Double, printed twice: this is the magenta of him, and behind it, out of register,
## stands the cyan. Whichever is about to cut comes forward, and the other hangs back.

const APART := Vector2(4.5, -1.5)

## Set on the one that is only the other ink.
var is_ghost := false

var _other: DoubleArt


func _ready() -> void:
	super()
	if is_ghost or get_parent() == null or only != Severed.Part.NONE:
		return
	_other = DoubleArt.new()
	_other.is_ghost = true
	_other.name = "OtherInk"
	_other.style = in_ink(style, "cyan")
	_other.show_behind_parent = true
	style = in_ink(style, "magenta")
	get_parent().add_child.call_deferred(_other)


static func in_ink(from: FigureStyle, ink: String) -> FigureStyle:
	var tones: Dictionary = Worlds.tones(ComicPage.LOOKS)["plates"]
	var tone: Color = tones[ink]
	var out := FigureStyle.new()
	for key: String in ["limb", "trunk", "head", "hat", "blade", "casing", "ink", "steel",
			"steel_shade"]:
		out.set(key, from.get(key))
	out.body = tone
	out.body_shade = tone.darkened(0.3)
	out.hat_tone = tone
	out.hat_shade = tone.darkened(0.3)
	out.skin = tone.lerp(tones["paper"], 0.65)
	out.skin_shade = tone.lerp(tones["paper"], 0.3)
	return out


func _process(delta: float) -> void:
	super(delta)
	var he := _guard as Double
	if he == null:
		return
	var apart := APART if is_ghost else -APART
	if he.is_engaged():
		var mine := he.is_first() == is_ghost
		position = Vector2(0.0, apart.y * 0.4) if mine else apart * 1.5
		z_index = 1 if mine else 0
		modulate.a = 1.0 if mine else 0.55
	else:
		position = apart * (0.5 if he.is_alive() else 1.6)
		z_index = 0 if is_ghost else 1
		modulate.a = 0.9 if is_ghost else 1.0
