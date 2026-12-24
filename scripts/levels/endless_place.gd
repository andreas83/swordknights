class_name EndlessPlace
extends RefCounted
## Where Endless is played: the ruins it began in, China, or the Comic.
##
## A run is in one place from its first level to its last, and each has a record of its own
## (EndlessRecord). What a place is called, what its levels are called and which picture
## stands for it is said here, for the page that asks (EndlessSelect) and for the run
## (GeneratedGame). What its levels are made of is WorldGenerator's; the ruins' are
## LevelGenerator's, as they have always been.

const RUINS := &"ruins"

const PLACES: Array[Dictionary] = [
	{
		"id": RUINS, "title": "The Ruins", "picture": MenuPictures.ENDLESS,
		"line": "Every ruin leads down to the next",
		"one": "RUIN", "many": "RUINS", "restart": "RESTART RUIN",
	},
	{
		"id": &"china", "title": "China", "picture": "china",
		"line": "Cliffs, river and bamboo",
		"one": "PART", "many": "PARTS", "restart": "RESTART PART",
	},
	{
		"id": &"comic", "title": "The Comic", "picture": "comic",
		"line": "A new page after every page",
		"one": "PAGE", "many": "PAGES", "restart": "RESTART PAGE",
	},
]

## The place chosen on the page. Lives for the app's run and no longer.
static var chosen: StringName = RUINS


static func count() -> int:
	return PLACES.size()


static func at(index: int) -> Dictionary:
	return PLACES[index]


## The row of `id` in PLACES; the ruins' for a name nobody knows.
static func index_of(id: StringName) -> int:
	for i: int in PLACES.size():
		if PLACES[i]["id"] == id:
			return i
	return 0


static func named(id: StringName) -> Dictionary:
	return PLACES[index_of(id)]
