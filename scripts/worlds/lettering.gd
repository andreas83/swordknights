class_name Lettering
extends RefCounted
## The big letters of a world: a word as tall as a man, a caption, a balloon.
##
## The game's typeface is a bitmap cut for three sizes (UiFont) and it stays what
## every page, menu and hint is set in. A world's own words are part of its
## picture -- a sound effect two tiles high, tilted, with a side to stand on --
## and no bitmap can be drawn at that size and at none other. So they are set in
## the engine's own outline face, thickened, slanted and outlined by the world,
## and rasterised at the size they have on the screen.

enum Cut { SHOUT, SPEECH, THIN }

static var _faces: Dictionary = {}


static func face(cut: Cut) -> Font:
	if _faces.has(cut):
		return _faces[cut]
	var made := FontVariation.new()
	made.base_font = ThemeDB.fallback_font
	match cut:
		Cut.SHOUT:
			made.variation_embolden = 1.5
			made.variation_transform = Transform2D(Vector2(1.0, 0.0), Vector2(0.16, 1.0),
				Vector2.ZERO)
		Cut.SPEECH:
			made.variation_embolden = 0.7
			made.variation_transform = Transform2D(Vector2(1.0, 0.0), Vector2(0.2, 1.0),
				Vector2.ZERO)
		Cut.THIN:
			made.variation_embolden = -0.35
			made.spacing_glyph = 1
	_faces[cut] = made
	return made


static func width(text: String, cut: Cut, size: int) -> float:
	return face(cut).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size).x


## How many screen pixels one unit of `on` is: what letters are rasterised for.
static func pixels(on: CanvasItem) -> float:
	if not on.is_inside_tree():
		return 1.0
	var scale := on.get_global_transform_with_canvas().get_scale().x \
		* on.get_viewport().get_screen_transform().get_scale().x
	return clampf(scale, 1.0, 16.0)


## `text` with its baseline's left end at `at`, over an outline `edge` units wide.
static func write(on: CanvasItem, text: String, at: Vector2, cut: Cut, size: int,
		fill: Color, edge: float = 0.0, ink: Color = Color.TRANSPARENT) -> void:
	if UiFont.listener.is_valid():
		UiFont.listener.call(text)
	var scale := pixels(on)
	if edge > 0.0:
		on.draw_string_outline(face(cut), at, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size,
			roundi(edge * 2.0), ink, 3, 0, 0, scale)
	on.draw_string(face(cut), at, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size, fill, 3, 0, 0,
		scale)
