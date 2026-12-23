class_name CharacterLook
extends RefCounted
## One player's look: the stick's colours, and a hat for whoever has found one.
##
## Purely presentation. A look changes what PlayerArt draws and nothing that
## the body, the hitbox, the tuning or the networked simulation can see. The
## adventure's stick and the duel's stick are the same figure with the same
## body; the duel paints each seat's body in its team colour (FighterArt.seat),
## so the outfit is the adventure's choice only. The skin is both's: a duel
## draws the head a player chose, on whichever seat they sit in.
##
## Every option is a Palette colour: a whole ramp that already stands in the
## four-tones relationship the art direction asks for, not a hue. See
## docs/art-direction.md.
##
## ## History
##
## The prince and the heroine were robed figures with outfit, sash, hair and
## skin choices. Only the stick is left. Its outfit is the body's colour and its
## skin is the head's. Old files and handshakes that name retired fields or
## figures fall back to the stick, the same way an unknown id always has.

## The one figure.
enum Figure { STICK }

const FIGURES: Array[Dictionary] = [
	{"id": "stick", "name": "STICK"},
]

## The body's colour: lit cloth for the near limbs and shade cloth for the
## far. The adventure's choice; the duel swaps in the seat's team colour.
static var outfits: Array[Dictionary]:
	get:
		return [
			{"id": "crimson", "name": "CRIMSON",
				"cloth": Palette.cloth, "dark": Palette.cloth_dark},
			{"id": "ember", "name": "EMBER",
				"cloth": Palette.shadow_warm, "dark": Palette.shadow},
			{"id": "saffron", "name": "SAFFRON",
				"cloth": Palette.mid, "dark": Palette.shadow_warm},
			{"id": "wine", "name": "WINE",
				"cloth": Palette.shadow, "dark": Palette.shadow_pit},
		]

## The head's colour, lit and shaded, on the same gold-to-crimson scale as the
## world, so a face under this sun is lit by it like every other surface.
##
## The first is no skin: it is the head in its side's colour, the stick all of
## one cloth, and `team` says so. The adventure's side is crimson. A duel's is
## the seat's, so there this head is crimson in one seat and sea-green in the
## other, and it is the only one that changes -- the four skins are no team's
## colour, which is what lets a duel draw them on either seat
## (tests/unit/test_duel_seats_distinct.gd holds both halves).
static var skins: Array[Dictionary]:
	get:
		return [
			{"id": "crimson", "name": "CRIMSON", "team": true,
				"lit": Palette.cloth, "shade": Palette.cloth_dark},
			{"id": "sand", "name": "SAND", "lit": Palette.light_soft, "shade": Palette.light_warm},
			{"id": "amber", "name": "AMBER", "lit": Palette.light_warm, "shade": Palette.mid},
			{"id": "copper", "name": "COPPER", "lit": Palette.mid, "shade": Palette.shadow_warm},
			{"id": "umber", "name": "UMBER", "lit": Palette.shadow_warm, "shade": Palette.shadow},
		]

## What is on the head. A hat with a `deed` is on nobody's list until that is done
## (Deeds): the wardrobe says nothing of it before (WardrobeScreen).
const HATS: Array[Dictionary] = [
	{"id": "none", "name": "NONE"},
	{"id": "guard", "name": "GERALD'S", "deed": Deeds.GERALD_HOME,
		"says": ["THE FRONT IS AT THE BACK", "BACK TO FRONT"]},
	{"id": "goose", "name": "THE GOOSE", "deed": Deeds.GOOSE,
		"says": ["IT CHOSE YOU", "IT CHOSE YOU"]},
]

## The keys a look is saved under, in the order the editor lists them.
const FIELDS: Array[String] = ["figure", "outfit", "skin", "hat"]

var figure: int = Figure.STICK
var outfit := 0
var skin := 0
var hat := 0


## The option table behind a field, so the editor and the loader walk the same
## lists.
static func options(field: String) -> Array[Dictionary]:
	match field:
		"figure":
			return FIGURES
		"outfit":
			return outfits
		"skin":
			return skins
		"hat":
			return HATS
	return []


func duplicate_look() -> CharacterLook:
	var copy := CharacterLook.new()
	for field: String in FIELDS:
		copy.set_index(field, index_of(field))
	return copy


func index_of(field: String) -> int:
	match field:
		"figure":
			return figure
		"outfit":
			return outfit
		"skin":
			return skin
		"hat":
			return hat
	return 0


## Out-of-range values wrap, so stepping past either end of a list cycles.
func set_index(field: String, value: int) -> void:
	var count := options(field).size()
	if count == 0:
		return
	match field:
		"figure":
			figure = wrapi(value, 0, count)
		"outfit":
			outfit = wrapi(value, 0, count)
		"skin":
			skin = wrapi(value, 0, count)
		"hat":
			hat = wrapi(value, 0, count)


func option(field: String) -> Dictionary:
	return options(field)[index_of(field)]


func equals(other: CharacterLook) -> bool:
	return other != null and to_ids() == other.to_ids()


## The look as ids, for the file.
func to_ids() -> Dictionary:
	var out := {}
	for field: String in FIELDS:
		out[field] = String(option(field)["id"])
	return out


## Reads ids back. A field that is missing, of the wrong type or names nothing
## keeps its default. Returns how many fields were taken from `ids`.
func take_ids(ids: Dictionary) -> int:
	var taken := 0
	for field: String in FIELDS:
		var value: Variant = ids.get(field)
		if typeof(value) != TYPE_STRING and typeof(value) != TYPE_STRING_NAME:
			continue
		var table := options(field)
		for i: int in table.size():
			if String(table[i]["id"]) == String(value):
				set_index(field, i)
				taken += 1
				break
	return taken


## A new look read from ids by take_ids(): the default, with each field that
## names an option replaced. For ids from anywhere not trusted -- the other
## player's handshake above all (scripts/net/protocol.gd).
static func from_ids(ids: Dictionary) -> CharacterLook:
	var look := CharacterLook.new()
	look.take_ids(ids)
	return look


## True when the head is its side's colour and not a skin (`skins`).
func has_team_head() -> bool:
	return bool(option("skin").get("team", false))


## Puts this look on a figure. A FighterArt puts its seat's team colour on
## after this (FighterArt.dress): over the body, and over a head that is a
## side's colour.
func dress(art: PlayerArt) -> void:
	var body := option("outfit")
	var head := option("skin")
	art.cloth = body["cloth"]
	art.cloth_dark = body["dark"]
	var stick := StickCostume.new()
	stick.head_lit = head["lit"]
	stick.head_shade = head["shade"]
	stick.team_head = has_team_head()
	stick.hat = String(option("hat")["id"])
	art.costume = stick
	art.queue_redraw()
