class_name EclipseLessons
extends RefCounted
## What the King's fight says it wants, a phase at a time.
##
## Each phase opens to one move and rings off everything else (Eclipse), and
## each move was taught by a foe of an earlier chapter. The owner played it on
## a phone and could not have known that: the second phase was won only by
## being told the answer. So a phase begins with a line that says what to look
## at, and the move itself is spelt out once the player has shown they need it
## -- they died in this phase, or STUCK seconds went by without a wound.
##
## The words name the stick and the buttons as the touch controls and the
## README do: UP is up on a stick and on a key.

## Seconds without a wound before the move is spelt out, and again after each
## as many.
const STUCK := 20.0

## Phase -> [what to look at, what to press]. Plain arrays: declared as
## Array[PackedStringArray] the constant compiles, its rows stay plain arrays,
## and reading a word through the declared type gives "" without an error.
const LINES: Array[Array] = [
	["HIS CROWN IS NOT ARMOUR.", "OFF A GALLERY: DOWN + SWORD IN THE AIR"],
	["HE THROWS THE LIGHT. THROW IT BACK.", "UP + SWORD AS EACH BOLT ARRIVES"],
	["WHEN HIS EYES LIGHT UP, HE LEAPS.", "IN HIS LEAP: AWAY + SWORD. THEN CUT HIM."],
	["ALL OF IT, AT ONCE.", "UP + SWORD AS THE LIGHT ARRIVES"],
]

var _waited := 0.0


## Phase `phase` begins. `memory` is the King's post's, which outlives a death:
## a phase begun twice was died in. [line, move], the move empty the first time.
func begin(phase: int, memory: Dictionary) -> PackedStringArray:
	_waited = 0.0
	var again := int(memory.get("begun", -1)) == phase
	memory["begun"] = phase
	return _words(phase, again)


func wounded() -> void:
	_waited = 0.0


## One step of the fight. [line, move] on the frame the player has been stuck
## long enough, else empty.
func wait(phase: int, delta: float) -> PackedStringArray:
	_waited += delta
	if _waited < STUCK:
		return []
	_waited = 0.0
	return _words(phase, true)


func _words(phase: int, press: bool) -> PackedStringArray:
	var row := LINES[phase]
	return PackedStringArray([String(row[0]), String(row[1]) if press else ""])
