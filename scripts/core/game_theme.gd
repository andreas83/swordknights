class_name GameTheme
extends RefCounted
## Which place the game is drawn as: the Alcázar it was made in, or another.
##
## A theme is the look of a place and nothing a jump can measure
## (docs/roadmap.md): a ramp for Palette, the atlas baked from that ramp, and
## a recipe for what a ramp cannot say -- which silhouettes stand on the
## horizon, which tones the sky's bands take, whether it is a sun or a moon up
## there. It changes no number in a tuning table, so every level and every
## duel strip plays in every theme and every proof about them holds.
##
## Not `Theme`: Godot's UI owns that name.
##
## use() is the one door, and it keeps Palette's contract: call it before a
## scene is built, never under one that is standing.
##
## The atlas is swapped inside the game's one TileSet (Level.TILE_SET). A
## Resource is shared by everything that references it, which CLAUDE.md warns
## about and which is here exactly what is wanted: there is one theme at a
## time, for everything on screen. The same 53 tiles sit in the same cells of
## every theme's atlas, so the TileSet's collision and custom data are the
## reference's untouched; only what is painted in the cells differs
## (tools/generate_tiles_png.py --style).

const REFERENCE := &"alcazar"
## What a player who has chosen nothing plays in. Not the reference: that is the
## theme every other is measured against, and what a tool or a test that never
## boots the game is drawn in; this is only the first impression.
const DEFAULT := &"city_night"

## The worlds of the second journey are themes too, in a table of their own
## (Worlds.CATALOGUE): put on by a chapter through the same use(), and never
## offered as a player's choice, because a world is a place and not a paint. A
## recipe with a `design` brings the code that draws it (WorldDesign).
##
## `ramp`: the theme's ramp file, or "" for the ramp palette.gd declares.
## `atlas`: the tile atlas baked from that ramp.
## `skyline`: which silhouettes ParallaxSky builds.
## `sky`: the sky's four bands by tone, top to bottom, or [] for the palette's
## own, which move with the level's hour.
## `foe_rim`: the tone a foe is outlined in (FoeRim), or &"" where the stone is
## bright enough to show a dark figure by itself.
## `moon`: a moon where the reference has its sun.
const CATALOGUE := {
	&"alcazar": {
		"name": "THE ALCAZAR", "ramp": "", "atlas": "res://assets/tiles.png",
		"skyline": &"domes", "sky": [], "moon": false, "foe_rim": &"",
	},
	&"city_night": {
		"name": "CITY NIGHT", "ramp": "res://themes/city_night/ramp.json",
		"atlas": "res://themes/city_night/tiles.png",
		"skyline": &"towers", "sky": [&"ink", &"shadow_pit", &"shadow_deep", &"shadow_warm"],
		"moon": true, "foe_rim": &"light_warm",
	},
}

## Where the player's choice is kept (SETTINGS, THEME), through UserData like
## every other save, so a test run never reads or writes the player's own.
const PATH := "user://theme.cfg"
const SECTION := "theme"

## The theme in use. Read it; set it through use().
static var current: StringName = REFERENCE


static func ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for id: StringName in CATALOGUE:
		out.append(id)
	return out


## The recipe of the theme in use.
static func recipe() -> Dictionary:
	return recipe_of(current)


## The recipe of theme or world `id`; empty when there is neither.
static func recipe_of(id: StringName) -> Dictionary:
	return CATALOGUE.get(id, Worlds.CATALOGUE.get(id, {}))


## Draws everything built from here on as theme `id`. All of it or none: a
## theme whose ramp or atlas will not load leaves the one in use untouched,
## because a new ramp over the old atlas is a look nobody designed.
static func use(id: StringName) -> bool:
	var entry := recipe_of(id)
	if entry.is_empty():
		push_error("theme: there is no theme '%s'" % id)
		return false
	var atlas := load(String(entry["atlas"])) as Texture2D
	var source := Level.TILE_SET.get_source(0) as TileSetAtlasSource
	if atlas == null or source == null:
		push_error("theme: '%s' has no atlas at %s" % [id, entry["atlas"]])
		return false
	var ramp_path := String(entry["ramp"])
	if ramp_path == "":
		Palette.reset()
	else:
		var ramp := Palette.ramp_from_json(FileAccess.get_file_as_string(ramp_path))
		if not Palette.apply(ramp):
			push_error("theme: '%s' has no whole ramp at %s" % [id, ramp_path])
			return false
	source.texture = atlas
	current = id
	return true


## The theme the player chose, or DEFAULT when nothing usable is saved:
## no file, a file that is not one, or the id of a theme this build does not
## have -- a save outlives the build that wrote it.
static func saved_choice() -> StringName:
	var file := ConfigFile.new()
	if file.load(UserData.at(PATH)) != OK:
		return DEFAULT
	var id := StringName(str(file.get_value(SECTION, "id", DEFAULT)))
	return id if CATALOGUE.has(id) else DEFAULT


## Keeps `id` as the player's choice. It does not use it: use() does.
static func save_choice(id: StringName) -> Error:
	var file := ConfigFile.new()
	file.set_value(SECTION, "id", String(id))
	return file.save(UserData.at(PATH))


## The theme after `id` in the catalogue, `by` steps on, round the end.
static func step(id: StringName, by: int) -> StringName:
	var all := ids()
	return all[posmod(maxi(all.find(id), 0) + by, all.size())]


## Back to the theme the game was made in.
static func reset() -> void:
	use(REFERENCE)


static func is_reference() -> bool:
	return current == REFERENCE and Palette.is_reference()
