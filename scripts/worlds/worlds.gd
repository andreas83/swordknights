class_name Worlds
extends RefCounted
## The worlds of the second journey as recipes for GameTheme: what CATALOGUE
## there holds for a theme, and `design`, the script that draws the place
## (WorldDesign).
##
## Kept apart from the themes because the two answer different questions. A
## theme is a paint the player chooses, over levels that are drawn one way; a
## world is a place a chapter goes to, drawn in a way of its own, and it is
## never on the settings' list. Its code is in scripts/worlds/ and its data in
## themes/, one directory each.
##
## `atlas` is the reference's in every one of them: a world hides the tile maps
## and draws its terrain itself, so the atlas is only what the tile set collides
## with (tests/unit/test_world_designs.gd holds the maps to being hidden).

const CATALOGUE := {
	&"comic": {
		"name": "THE COMIC", "ramp": "res://themes/comic/ramp.json",
		"atlas": "res://assets/tiles.png", "skyline": &"domes", "sky": [], "moon": false,
		"foe_rim": &"", "design": "res://scripts/worlds/comic/comic_design.gd",
	},
	&"china": {
		"name": "CHINA", "ramp": "res://themes/china/ramp.json",
		"atlas": "res://assets/tiles.png", "skyline": &"domes", "sky": [], "moon": false,
		"foe_rim": &"", "design": "res://scripts/worlds/china/china_design.gd",
	},
	&"lake": {
		"name": "THE LAKE", "ramp": "res://themes/lake/ramp.json",
		"atlas": "res://assets/tiles.png", "skyline": &"domes", "sky": [], "moon": false,
		"foe_rim": &"", "design": "res://scripts/worlds/lake/lake_design.gd",
	},
	&"moon": {
		"name": "THE MOON", "ramp": "res://themes/moon/ramp.json",
		"atlas": "res://assets/tiles.png", "skyline": &"domes", "sky": [], "moon": false,
		"foe_rim": &"", "design": "res://scripts/worlds/moon/moon_design.gd",
	},
}


static func ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for id: StringName in CATALOGUE:
		out.append(id)
	return out


## A world's data file, one JSON object of named groups of "rrggbb" tones, as
## colours: what its ramp has no tone for.
static func tones(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	var out := {}
	if not parsed is Dictionary:
		push_error("worlds: %s is not one JSON object" % path)
		return out
	for group: String in parsed as Dictionary:
		var made := {}
		var from := (parsed as Dictionary)[group] as Dictionary
		for key: String in from:
			made[key] = Color(String(from[key]))
		out[group] = made
	return out
