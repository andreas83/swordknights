class_name SketchArt
extends WorldFoeArt
## A guard in pencil, and the ink coming up in him: the same figure in two sets of tones,
## the blue one until there is enough of him to be drawn over.

var _pen: FigureStyle
var _pencil: FigureStyle


func _process(delta: float) -> void:
	var sketch := _guard as Sketch
	if sketch != null and _pen == null:
		_pen = style
		_pencil = _in_pencil(style)
	if sketch != null:
		var share := sketch.share()
		style = _pen if share >= 1.0 else _pencil
		modulate.a = sketch.drawn
		if share > 0.0 and share < 1.0 and fposmod(share * 7.0, 1.0) < share:
			style = _pen
	super(delta)


static func _in_pencil(from: FigureStyle) -> FigureStyle:
	var tones: Dictionary = Worlds.tones(ComicPage.LOOKS)["pencil"]
	var out := FigureStyle.new()
	for key: String in ["limb", "trunk", "head", "hat", "blade"]:
		out.set(key, from.get(key))
	out.casing = 0.7
	out.ink = tones["note"]
	for key: String in ["skin", "skin_shade", "body", "body_shade", "hat_tone", "hat_shade", "steel",
			"steel_shade"]:
		out.set(key, tones["paper"])
	return out
