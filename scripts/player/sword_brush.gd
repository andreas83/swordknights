class_name SwordBrush
extends RefCounted
## What a sword is painted with: the tones and the line of the place it is drawn in.
##
## The outline and the parts of a sword are SwordArt's and the same everywhere, so that a
## player knows his by its shape in the Comic and on the Moon as well as at home. What a
## world owns is this, as it owns the brush for a figure (FigureStyle, which mixes one).

var steel := Color.WHITE
var steel_shade := Color.WHITE
## The ground edge, and the light that runs along it.
var shine := Color.WHITE
## Fullers, notches and whatever else is cut into the steel.
var cut := Color.BLACK
## Guard and pommel, and the binding of the grip.
var metal := Color.WHITE
var metal_shade := Color.WHITE
var grip := Color.BLACK
var binding := Color.WHITE
var ink := Color.BLACK
## The line round every part, in units; 0 for none.
var casing := 0.4
## How thick everything is drawn for its length: one in the hand, where a true blade would
## be a hair, and more in the armoury, where the whole sword is that much larger.
var girth := 1.0


## The game's own look, in whatever ramp is set.
static func plain() -> SwordBrush:
	var brush := SwordBrush.new()
	brush.steel = Palette.steel.lerp(Palette.paper, 0.42)
	brush.steel_shade = Palette.steel_dark
	brush.shine = Palette.paper
	brush.cut = Palette.steel_dark.lerp(Palette.ink, 0.35)
	brush.metal = Palette.light_warm
	brush.metal_shade = Palette.mid.lerp(Palette.ink, 0.35)
	brush.grip = Palette.cloth_dark
	brush.binding = Palette.light_warm.lerp(Palette.cloth_dark, 0.45)
	brush.ink = Palette.ink
	return brush


## The light on polished metal.
func glow() -> Color:
	return metal.lerp(shine, 0.7)


## Hot in a swing, and burning with FURY.
func heated(hot: bool, furious: bool) -> SwordBrush:
	if furious:
		steel = Palette.light
		steel_shade = Palette.light_warm
		shine = Palette.paper
	if hot and casing > 0.0: # ink does not glow
		steel = steel.lerp(Color.WHITE, 0.45)
	return self
