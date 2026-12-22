class_name FoeArt
extends Node2D
## What every foe's drawing shares: it can lose a part, and draw that part
## alone.
##
## `lost` is what the body in front of you is missing. `only` turns a second
## copy of the same art into the missing part: no foe behind it, one part
## drawn about its own middle, moved by a Severed. Both go through the drawing
## the foe always had, so a head cannot look different for being on the floor.
##
## A foe loses its head unless it says it has more to lose (parts()).

var lost: Severed.Part = Severed.Part.NONE
var only: Severed.Part = Severed.Part.NONE
## Which way a loose part faces: the way its owner did.
var loose_facing := 1.0


## What this body can lose, the likeliest first.
func parts() -> Array[Severed.Part]:
	return [Severed.Part.HEAD]


## A copy of this art that is only `part`. The body stops drawing it.
func loose(part: Severed.Part, facing: float) -> FoeArt:
	var copy := (get_script() as GDScript).new() as FoeArt
	copy.only = part
	copy.loose_facing = facing
	lost = part
	queue_redraw()
	return copy


func has_lost(part: Severed.Part) -> bool:
	return lost == part
