class_name UiTone
extends RefCounted
## The colours of every page that is not played: a graphite ground, off-white
## words, and one red.
##
## They are deliberately no world's. The pages used to be set in Palette, which
## is a theme's to set, so the whole of the navigation was City Night -- and then
## opened doors into a comic, a brush painting and a moon in two tones. A frame
## that hangs pictures as different as those has to be none of them. So these
## come from a file of their own (themes/navigation/tones.json) and never follow
## the ramp: what changes from place to place is the picture (MenuWall), and the
## wall stays where it is.
##
## The red is the prince's: he is the one thing that is in every world. It marks
## what is chosen and nothing else.

const PATH := "res://themes/navigation/tones.json"

static var _tones: Dictionary = {}

## The wall, and the first thing on every page.
static var ground: Color:
	get: return _tone("ground")
## The row the cursor is on, and a plate over a picture.
static var panel: Color:
	get: return _tone("panel")
## A hairline, an empty cell, a border.
static var line: Color:
	get: return _tone("line")
static var text: Color:
	get: return _tone("text")
## Captions, hints, and rows the cursor is not on.
static var dim: Color:
	get: return _tone("dim")
## What is chosen.
static var mark: Color:
	get: return _tone("mark")
## A value that can be changed where the cursor is.
static var lit: Color:
	get: return _tone("lit")


static func with_alpha(colour: Color, alpha: float) -> Color:
	return Color(colour, colour.a * alpha)


static func _tone(called: String) -> Color:
	if _tones.is_empty():
		_tones = Worlds.tones(PATH).get("navigation", {})
	return _tones.get(called, Color.MAGENTA)
