class_name FoeRim
extends RefCounted
## The line of light round a foe, in a theme whose stone is too near his own tone
## to show him without it.
##
## A foe is drawn in the ramp's dark end -- near-black, one warm point -- and in
## the Alcázar that is what makes him: a dark figure on a burning wall. City
## Night's walls are the dark end. Its Caracal was navy on navy, with an amber
## eye among a hundred amber windows, and a foe that cannot be seen is a tell
## that cannot be read. So the theme says which tone rims him (GameTheme,
## `foe_rim`), the way the low light of a street catches an edge, and the
## reference says none and draws exactly what it always did: no group, no
## material, not a pixel moved.
##
## Round the whole figure rather than redrawn part by part in each foe's art,
## because it has to hold for every foe there is and the next one. The foe's
## canvas item is made a canvas group, what CanvasGroup the node does for
## itself, and the shader rims what the group flattens to.
##
## tests/unit/test_foe_rim.gd holds the tone to a distance from every dark
## stone of its theme and from the foe himself, and every foe to wearing it.

const SHADER := preload("res://assets/foe_rim.gdshader")
## Room round the figure's own bounds for the line, in world units.
const MARGIN := 4.0


## Rims `foe` as the theme in use says. True when it says anything.
static func dress(foe: CanvasItem) -> bool:
	var tone: StringName = GameTheme.recipe()["foe_rim"]
	if tone == &"":
		return false
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter(&"rim", Palette.tone(tone))
	foe.material = material
	RenderingServer.canvas_item_set_canvas_group_mode(foe.get_canvas_item(),
		RenderingServer.CANVAS_GROUP_MODE_TRANSPARENT, MARGIN, true, MARGIN)
	return true
