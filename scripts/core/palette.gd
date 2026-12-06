class_name Palette
extends RefCounted
## The duotone palette taken from the concept art.
##
## Everything in the world is either lit gold or dropped into crimson shadow,
## with a small set of accents (water, foliage, cloth, steel) allowed to break
## the two-tone rule. The look comes from flat planes of colour and hard shadow
## edges, so keep the ramp small on purpose.
##
## SURFACE names colours by how they face the light rather than by hue —
## swapping that table re-lights the whole game.
##
## A THEME SETS THESE. They were constants while the game had one look, and
## every tone below still holds the look it was drawn in -- the reference ramp
## -- until apply() is handed another. They are static variables and not a
## resource passed around because a thousand drawing sites read them by name,
## and a theme is not something two things on one screen disagree about.
##
## The contract is the level's hour's: a ramp is applied BEFORE a scene is
## built, never under one that is standing. Everything that draws reads its
## tones as it draws or as it is made, so a scene built after apply() is in
## the new ramp throughout; one built before it would keep whatever it had
## already put into a texture, a gradient or a field.
##
## NOTHING MAY KEEP A TONE. A `const` cannot -- a tone is not a constant
## expression any more, so the compiler refuses it -- and that is why every
## `const RIM := Palette.SHADOW_WARM` in the art scripts became a getter. A
## `static var` could, and would hold the old ramp for the life of the process;
## tests/unit/test_palette_theme.gd fails a script that tries. In prose the
## tones keep their capitals (INK, SHADOW_DEEP): that is the name of the role,
## and the variable is its lower case.

static var ink := Color("2b0a14")
## One tone below SHADOW_DEEP: the darkest a lit-world SURFACE may go, so that
## stone in deep shade stays crimson. INK is for voids, joints and silhouettes.
static var shadow_pit := Color("4a0d1e")
static var shadow_deep := Color("7a1230")
static var shadow := Color("b32142")
static var shadow_warm := Color("d8452c")
static var mid := Color("e8702a")
static var light_warm := Color("f2a829")
static var light := Color("f7ce2e")
static var light_soft := Color("ffe873")
static var paper := Color("fff4c2")

static var water := Color("46c7b0")
static var water_deep := Color("1f8f86")
## Player two's cloth in shade and its cloak: the same two steps down from
## WATER_DEEP that CLOTH_DARK and SHADOW_DEEP are from CLOTH. Teal is water's and
## player two's, nobody else's (docs/art-direction.md).
static var water_shade := Color("12605d")
static var water_night := Color("0b3a3c")
static var foliage := Color("5fbf7a")
static var cloth := Color("c6354f")
static var cloth_dark := Color("8e1f38")
static var steel := Color("8c8fa3")
static var steel_dark := Color("5a5d70")
## The atlas's own three: one more step down for water, foliage and steel,
## which only the tile atlas paints, as the shade twin of the step above
## (tools/generate_tiles_png.py, SHADE_MAP). Nothing drawn at runtime reads
## them. They are here because the atlas reads its ramp from this file
## (tools/palette_ramp.py) where it used to carry a copy of it, and because a
## theme's terrain is baked from its ramp: one without these could not bake.
static var water_ink := Color("145a58")
static var foliage_dark := Color("2f7a4c")
static var steel_ink := Color("393b4a")

## Blood, and nothing else: the fifth rationed accent (docs/art-direction.md,
## "Colour discipline"). The architecture is crimson, so a crimson death
## vanished into it. This ramp is set apart by chroma, the one axis nothing
## else in the palette spends: a scarlet past the most saturated stone, at the
## hue of red rather than crimson's pink. Its tones still sit close in
## lightness to one of the stone's, so every mark carries two: the body reads
## on gold, dark stone and the night, and the dried tone reads where the body
## is weakest, on mid crimson. The numbers are in docs/art-direction.md and
## tests/unit/test_blood_ramp.gd holds them, and holds that only
## scripts/duel/gore.gd and scripts/world/bloodshed.gd ever draw with it.
static var blood := Color("c80810")
## Old blood: a pool after it has dried, the heart of a stain. Darker than
## SHADOW_PIT and turned toward brown, away from the stone's pink.
static var blood_dried := Color("3a0406")
## The wet glint: a pixel on a flying drop and the sunward edge of a fresh
## pool. A highlight only -- never a fill.
static var blood_wet := Color("ff6a55")

## Surfaces, named by how they face the sun. Getters, so that they are the
## ramp's tones whichever ramp is set, and never a copy of one.
static var surface_lit: Color:
	get:
		return light
static var surface_lit_soft: Color:
	get:
		return light_soft
static var surface_shade: Color:
	get:
		return shadow
static var surface_shade_deep: Color:
	get:
		return shadow_deep
static var surface_bevel: Color:
	get:
		return light_warm
static var surface_edge: Color:
	get:
		return shadow_warm

## Sky gradient, top to bottom.
static var sky_stops: Array[Color]:
	get:
		return [shadow_deep, shadow, mid, light_warm]
const SKY_OFFSETS: Array[float] = [0.0, 0.45, 0.78, 1.0]
## The same bands at the last room's dusk: ink overhead, fire at the horizon.
static var dusk_sky_stops: Array[Color]:
	get:
		return [ink, ink, shadow_deep, shadow_warm]
## And at night: ink all the way down to the last of the glow on the horizon
## (TimeOfDay, docs/campaign.md "Time of day").
static var night_sky_stops: Array[Color]:
	get:
		return [ink, ink, ink, shadow_pit]

## Every tone a ramp carries, by the name apply() sets it under. A ramp names
## all of them and nothing else: a theme that forgot its blood would draw the
## reference's, and nobody would see it until a death on that theme.
const TONES: Array[StringName] = [
	&"ink",
	&"shadow_pit",
	&"shadow_deep",
	&"shadow",
	&"shadow_warm",
	&"mid",
	&"light_warm",
	&"light",
	&"light_soft",
	&"paper",
	&"water",
	&"water_deep",
	&"water_shade",
	&"water_night",
	&"foliage",
	&"cloth",
	&"cloth_dark",
	&"steel",
	&"steel_dark",
	&"water_ink",
	&"foliage_dark",
	&"steel_ink",
	&"blood",
	&"blood_dried",
	&"blood_wet",
]

## How many times a ramp has been set. Anything that bakes tones into a
## texture or a cache keys the bake on this, so a second theme in one run does
## not draw in the first's.
static var version := 0

## The ramp the game was drawn in: the tones above as the script loaded, kept
## so that reset() has something to put back.
static var _reference: Dictionary = ramp()


## The tones as they stand, by name.
static func ramp() -> Dictionary:
	var script := Palette as Script
	var out := {}
	for tone: StringName in TONES:
		out[tone] = script.get(tone)
	return out


## One tone by its name, for a theme's recipe, which names tones as data
## (GameTheme.CATALOGUE, "sky").
static func tone(tone_name: StringName) -> Color:
	return (Palette as Script).get(tone_name)


## Sets every tone from `theme_ramp` (tone name -> Color). All of it or none:
## a ramp missing a tone, carrying one this palette does not have, or holding
## something that is not a colour is refused whole, with the palette untouched,
## because half a theme is a look nobody designed.
##
## Each tone is read back after it is set. Object.set() on a typed property
## drops a wrongly typed value without a word (CLAUDE.md), and a ramp that
## silently failed to apply is a level drawn in the wrong theme with nothing
## in the log.
static func apply(theme_ramp: Dictionary) -> bool:
	for tone: StringName in TONES:
		if not theme_ramp.has(tone) or not theme_ramp[tone] is Color:
			push_error("palette: the ramp has no colour for '%s'" % tone)
			return false
	for key: Variant in theme_ramp:
		if not TONES.has(StringName(str(key))):
			push_error("palette: the ramp names a tone there is none of, '%s'" % key)
			return false
	var script := Palette as Script
	var ok := true
	for tone: StringName in TONES:
		script.set(tone, theme_ramp[tone])
		if script.get(tone) != theme_ramp[tone]:
			push_error("palette: '%s' did not take the ramp's colour" % tone)
			ok = false
	version += 1
	return ok


## A ramp as a theme's file holds it: one JSON object, tone name to "rrggbb".
## The same file bakes the theme's atlas (tools/generate_tiles_png.py --ramp),
## which is the point of it being a file both languages read and not a script.
## Returns an empty dictionary, and says why, for text that is not that; what
## it returns is not yet checked for being a whole ramp -- apply() does that.
static func ramp_from_json(text: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(text)
	if not parsed is Dictionary:
		push_error("palette: a ramp file is one JSON object, tone name to \"rrggbb\"")
		return {}
	var out := {}
	for key: Variant in parsed as Dictionary:
		var value: Variant = (parsed as Dictionary)[key]
		if not value is String or not (value as String).is_valid_html_color():
			push_error("palette: the ramp's '%s' is not a colour (\"rrggbb\")" % key)
			return {}
		out[StringName(str(key))] = Color(value as String)
	return out


## Back to the ramp the game was drawn in.
static func reset() -> void:
	apply(_reference)


## Whether the reference ramp is the one set: what a test asks before it ends,
## and what anything that must not run themed asks before it starts.
static func is_reference() -> bool:
	return ramp() == _reference


static func with_alpha(color: Color, alpha: float) -> Color:
	return Color(color.r, color.g, color.b, alpha)
