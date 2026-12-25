class_name MenuPictures
extends RefCounted
## The pictures the pages hang: every chapter, every world, every strip and a ruin, as
## the game draws them.
##
## They are photographs of the game and not drawings of it: tools/menu_pictures.sh
## plays each place and keeps one frame, without a display and without blood, because
## a page is seen by a player of any age (PlayerAge). Drawn in advance rather than live
## because a title screen has to be there at once, on a phone, and six worlds are six
## worlds' shaders. A world that is not built yet has a piece of its concept picture.
##
## A place that is drawn in the player's theme has one picture for each theme, and the
## one in use is shown. A world with a design of its own has one: it is a place, not a
## paint. The Last Light, among the worlds, shows its first chapter (SHOWS).

const DIR := "res://assets/menu/"
const ENDLESS := "endless"
## What a place without a picture of its own shows.
const SHOWS := {"last_light": "sun_terrace"}
## What to keep in view, as a share of the picture's width and height, where a page has
## room for a slice of it: him, mostly, and whoever he has met.
const FOCUS := {
	"last_light": Vector2(0.50, 0.42),
	"sun_terrace": Vector2(0.50, 0.42),
	"long_arcade": Vector2(0.49, 0.42),
	"aqueduct": Vector2(0.49, 0.42),
	"mirror_tower": Vector2(0.51, 0.42),
	"sun_well": Vector2(0.52, 0.42),
	"eclipse": Vector2(0.44, 0.60),
	"comic": Vector2(0.54, 0.70),
	"comic_2": Vector2(0.55, 0.50),
	"comic_3": Vector2(0.54, 0.55),
	"comic_4": Vector2(0.51, 0.58),
	"comic_5": Vector2(0.42, 0.36),
	"comic_6": Vector2(0.57, 0.50),
	"china": Vector2(0.53, 0.62),
	"china_2": Vector2(0.58, 0.44),
	"china_3": Vector2(0.50, 0.50),
	"china_4": Vector2(0.36, 0.46),
	"china_5": Vector2(0.49, 0.50),
	"china_6": Vector2(0.52, 0.58),
	"moon": Vector2(0.52, 0.52),
	"moon_2": Vector2(0.55, 0.62),
	"moon_3": Vector2(0.48, 0.34),
	"moon_4": Vector2(0.60, 0.52),
	"moon_5": Vector2(0.45, 0.50),
	"moon_6": Vector2(0.42, 0.55),
	"egypt": Vector2(0.27, 0.35),
	"lake": Vector2(0.49, 0.62),
	"city_night_2000": Vector2(0.80, 0.62),
	"strip_tug": Vector2(0.36, 0.55),
	"strip_well": Vector2(0.22, 0.60),
	"strip_floodgates": Vector2(0.30, 0.60),
	"strip_aqueduct": Vector2(0.31, 0.62),
	"strip_roofs": Vector2(0.28, 0.62),
	ENDLESS: Vector2(0.48, 0.42),
}


## The picture of `place` in theme `theme`, or its only one; "" when there is none.
static func path(place: String, theme: StringName = GameTheme.current) -> String:
	var shown := String(SHOWS.get(place, place))
	for name: String in ["%s_%s" % [shown, theme], shown]:
		var at := DIR + name + ".webp"
		if ResourceLoader.exists(at):
			return at
	return ""


## The pictures of the duel strips that `choice` may be: itself, or all of them for
## RANDOM.
static func strips(choice: String) -> Array[String]:
	var out: Array[String] = []
	for id: String in DuelStrips.IDS:
		if choice in [id, DuelStrips.RANDOM]:
			out.append("strip_" + id)
	return out


static func focus(place: String) -> Vector2:
	return FOCUS.get(place, Vector2(0.5, 0.5))


## The part of a picture `size` large that fills `room`, enlarged `zoom` times, with
## `at` (focus()) as near the middle as its edges allow.
static func crop(size: Vector2, room: Vector2, zoom: float, at: Vector2) -> Rect2:
	if room.x <= 0.0 or room.y <= 0.0:
		return Rect2()
	var scale := maxf(room.x / size.x, room.y / size.y) * zoom
	var part := room / scale
	return Rect2((at * size - part * 0.5).clamp(Vector2.ZERO, size - part), part)
