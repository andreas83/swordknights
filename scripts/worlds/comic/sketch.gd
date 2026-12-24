class_name Sketch
extends Patrol
## A guard in pencil: somebody has blocked him in and gone for a coffee.
##
## He is not there yet. Nothing touches him and he touches nobody, and he hangs in the air
## over the ground he is meant to stand on, which has not been drawn either. When it is
## (PencilLine), the ink runs up into him as well: WAKE seconds in which he is black to the
## knees, to the chest, to the hat, and can be cut down like anybody who is not looking.
## Then he is a guard like the rest.

const WAKE := 0.9

var inked := true
## Somebody has the pencil on him still (PenHand), and has got this far.
var held := false
var drawn := 1.0
var waking := 0.0


func place(site: EntitySite) -> void:
	super(site)
	inked = _has_ground()


func _has_ground() -> bool:
	return level.kind_at_world(position + Vector2(0.0, 4.0)) \
		in [Tiles.Kind.SOLID, Tiles.Kind.PLATFORM]


## How much of him is ink, from the feet up.
func share() -> float:
	return 1.0 if inked else clampf(waking / warn(WAKE), 0.0, 1.0)


func bounds() -> Rect2:
	return super() if inked or waking > 0.0 else Rect2()


func is_guard() -> bool:
	return true


func _physics_process(delta: float) -> void:
	if inked or not is_alive():
		super(delta)
		return
	if held:
		return
	if waking > 0.0 or _has_ground():
		waking += delta
		inked = waking >= warn(WAKE)
