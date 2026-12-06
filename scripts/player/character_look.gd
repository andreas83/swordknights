class_name CharacterLook
extends RefCounted
## One player's look: the stick's colours, and nothing else to choose.
##
## Purely presentation. A look changes what PlayerArt draws and nothing that
## the body, the hitbox, the tuning or the networked simulation can see. The
## adventure's stick and the duel's stick are the same figure with the same
## body; the duel paints each seat in its team colour (FighterArt.seat), so the
## outfit is the adventure's choice only.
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

## The body's colour: lit cloth, shade cloth and the darker plane behind. The
## adventure's choice; the duel swaps in the seat's team colour.
const OUTFITS: Array[Dictionary] = [
	{"id": "crimson", "name": "CRIMSON",
		"cloth": Palette.CLOTH, "dark": Palette.CLOTH_DARK, "back": Palette.SHADOW_DEEP},
	{"id": "ember", "name": "EMBER",
		"cloth": Palette.SHADOW_WARM, "dark": Palette.SHADOW, "back": Palette.SHADOW_PIT},
	{"id": "saffron", "name": "SAFFRON",
		"cloth": Palette.MID, "dark": Palette.SHADOW_WARM, "back": Palette.SHADOW_PIT},
	{"id": "wine", "name": "WINE",
		"cloth": Palette.SHADOW, "dark": Palette.SHADOW_PIT, "back": Palette.INK},
]

## The head's colour, lit and shaded, on the same gold-to-crimson scale as the
## world, so a face under this sun is lit by it like every other surface.
const SKINS: Array[Dictionary] = [
	{"id": "crimson", "name": "CRIMSON", "lit": Palette.CLOTH, "shade": Palette.CLOTH_DARK},
	{"id": "sand", "name": "SAND", "lit": Palette.LIGHT_SOFT, "shade": Palette.LIGHT_WARM},
	{"id": "amber", "name": "AMBER", "lit": Palette.LIGHT_WARM, "shade": Palette.MID},
	{"id": "copper", "name": "COPPER", "lit": Palette.MID, "shade": Palette.SHADOW_WARM},
	{"id": "umber", "name": "UMBER", "lit": Palette.SHADOW_WARM, "shade": Palette.SHADOW},
]

## The keys a look is saved under, in the order the editor lists them.
const FIELDS: Array[String] = ["figure", "outfit", "skin"]

var figure: int = Figure.STICK
var outfit := 0
var skin := 0


## The option table behind a field, so the editor and the loader walk the same
## lists.
static func options(field: String) -> Array[Dictionary]:
	match field:
		"figure":
			return FIGURES
		"outfit":
			return OUTFITS
		"skin":
			return SKINS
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


## Puts this look on a figure. A FighterArt re-imposes its seat's team colour
## after this (FighterArt.dress).
func dress(art: PlayerArt) -> void:
	var body := option("outfit")
	var head := option("skin")
	art.cloth = body["cloth"]
	art.cloth_dark = body["dark"]
	art.cloak_shade = body["back"]
	art.accent = Palette.LIGHT_WARM
	var stick := StickCostume.new()
	stick.head_lit = head["lit"]
	stick.head_shade = head["shade"]
	art.costume = stick
	art.queue_redraw()
