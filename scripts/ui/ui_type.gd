class_name UiType
extends RefCounted
## The face the pages are set in, and the only way a page puts words on screen.
##
## Alcazar (UiFont) is a bitmap cut for one place: a sun-bleached city, at five and
## seven pixels. It stays the game's own hand -- the name on the title screen, the
## display while somebody plays. The pages are read rather than looked at, they lead
## to places that are not that city, and on a phone a five-pixel letter is a smear
## next to an outline drawn at the screen's own resolution. So they have one plain
## outline face, in capitals, at three sizes: the engine's own, the one Lettering
## thickens and slants into the worlds' voices.
##
## It answers the calls UiFont answers, in the same cuts and from the same top left of
## the capitals, so a layout is stacked in the same way in both.

## The point size of each cut, and what a capital of it measures in canvas units.
const SIZE: Array[int] = [7, 10, 17]
const CAP: Array[float] = [5.0, 7.0, 12.0]
const WEIGHT: Array[float] = [0.2, 0.4, 0.5]

static var _faces: Array[FontVariation] = []


static func face(cut: UiFont.Cut) -> Font:
	if _faces.is_empty():
		for weight: float in WEIGHT:
			var made := FontVariation.new()
			made.base_font = ThemeDB.fallback_font
			made.variation_embolden = weight
			_faces.append(made)
	return _faces[cut]


static func cap(cut: UiFont.Cut) -> float:
	return CAP[cut]


static func width(text: String, cut: UiFont.Cut) -> float:
	return face(cut).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, SIZE[cut]).x


## The first of `options` that fits in `room`, or the last one regardless
## (UiFont.fit()).
static func fit(options: PackedStringArray, room: float, cut: UiFont.Cut) -> String:
	for option: String in options:
		if width(option, cut) <= room:
			return option
	return "" if options.is_empty() else options[options.size() - 1]


## Draws `text` with the top of its capitals at `at.y`, and returns the width used.
## `at.x` is its left, middle or right, by `align`.
static func draw_text(into: CanvasItem, text: String, at: Vector2, cut: UiFont.Cut,
		colour: Color, align: UiFont.Align = UiFont.Align.LEFT) -> float:
	if text.is_empty():
		return 0.0
	if UiFont.listener.is_valid():
		UiFont.listener.call(text)
	var used := width(text, cut)
	var left := at.x
	match align:
		UiFont.Align.CENTER:
			left -= used * 0.5
		UiFont.Align.RIGHT:
			left -= used
	into.draw_string(face(cut), Vector2(left, at.y + CAP[cut]), text,
		HORIZONTAL_ALIGNMENT_LEFT, -1.0, SIZE[cut], colour, TextServer.JUSTIFICATION_NONE,
		TextServer.DIRECTION_AUTO, TextServer.ORIENTATION_HORIZONTAL, Lettering.pixels(into))
	return used
