class_name Costume
extends RefCounted
## What draws a figure on the skeleton PlayerArt poses. One is worn: the stick
## (scripts/player/stick_costume.gd).
##
## ## Why the drawing is a layer and not PlayerArt's own
##
## PlayerArt does three jobs: it turns a state into a **pose** (`_posture()`),
## turns the pose into a **rig** of points (`_rig()`), and has the figure drawn
## on that rig. Everything that makes a pose read -- the lean, the stride, the
## arm angles, the sword's arc, the squash on a landing -- lives in the first
## two, and a pose added to player_art.gd has to reach every figure, and the
## duel's fighter, without anyone remembering to copy it. So what a figure
## looks like is kept out of them. A costume draws the figure's layers, in
## PlayerArt's order, and nothing else:
##
##     back   behind the limbs
##     leg    one call a leg, both behind the body
##     arm    the far one behind the body, the near one over it
##     body   over the legs and the far arm
##     head   over everything
##
## It bends every limb at PlayerArt's own joints. The sword, the ledge grip
## and the contact shadow are not a costume's: the duel's sword is drawn along
## the rect the simulation fights with, and no figure may move that.
##
## The layer was built for the game's first figures, a hooded prince and a
## robed heroine, so that the second would not be a second PlayerArt
## (docs/character.md, "History: the robed figures"). They are gone and the
## seam stays: it is why the stick was a file and not a fork, and where
## another figure would go.
##
## A costume reads the rig PlayerArt has just built, through PlayerArt's own
## underscore fields and helpers. They are underscore-named because nothing
## *outside the drawing* should read them; a costume is the drawing, in a file
## of its own. A pose field a new layer needs is added to `_pose()` and read
## here: never special-case a state inside a layer.

## How many frames this costume has drawn, and the box around what it drew on
## the last one, in the art node's space. A test reads them to prove a figure
## was drawn rather than assuming it; nothing in the game does.
var frames_drawn := 0
var drawn := Rect2()


## Behind the limbs, and the first layer of every frame: the count and the box
## start here, so a costume with a back layer of its own calls this first.
func draw_back(art: PlayerArt, _pose: Dictionary) -> void:
	frames_drawn += 1
	drawn = Rect2(art._hip, Vector2.ZERO)


func draw_body(_art: PlayerArt, _pose: Dictionary) -> void:
	pass


func draw_head(_art: PlayerArt, _pose: Dictionary) -> void:
	pass


## One leg, hip to `knee` to `foot`; `back` is the far one.
func draw_leg(_art: PlayerArt, _knee: Vector2, _foot: Vector2, _back: bool) -> void:
	pass


## What his sword is painted with. Which one it is, how long, where, and which way it
## points are PlayerArt's: a costume may only say what it is made of.
func sword_brush() -> SwordBrush:
	return SwordBrush.plain()


## Draws one grain of what he kicks up or strikes off (PlayerFx), and says so. False leaves
## it a square of the game's own.
func draw_grain(_on: CanvasItem, _at: Vector2, _v: Vector2, _size: float, _age: float,
		_kind: PlayerFx.Kind) -> bool:
	return false


## Whether the figure has hands of its own that are seen to hold things: a ledge, on which
## PlayerArt draws knuckles for one that has not, and the sword, which is then on the near
## side of the body whenever the hand is.
func has_hands() -> bool:
	return false


## Draws sword `id` itself, from `hilt` to `tip`, and says so. False leaves it to SwordArt.
## Where it lies and how long it is are not a costume's to change.
func draw_sword(_art: PlayerArt, _id: StringName, _hilt: Vector2, _tip: Vector2,
		_hot: bool) -> bool:
	return false


## What a stroke leaves in the air: `outer` is where the point has been and `inner` what of
## the blade behind it still shows, oldest first, coming to nothing at the old end.
func draw_swoosh(art: PlayerArt, outer: PackedVector2Array, inner: PackedVector2Array) -> void:
	ribbon(art, outer, inner, Palette.with_alpha(Palette.light_soft, 0.45), 1.0)
	ribbon(art, outer, inner, Palette.with_alpha(Palette.paper, 0.85), 0.4)


## The band between two lines, or the `share` of it nearest `outer`, a piece at a time:
## whole it could cross itself, which the renderer refuses.
static func ribbon(on: CanvasItem, outer: PackedVector2Array, inner: PackedVector2Array,
		tone: Color, share: float) -> void:
	for i: int in outer.size() - 1:
		var a := outer[i]
		var b := outer[i + 1]
		var c := b.lerp(inner[i + 1], share)
		var d := a.lerp(inner[i], share)
		for piece: PackedVector2Array in [PackedVector2Array([a, b, c]),
				PackedVector2Array([a, c, d])]:
			if absf((piece[1] - piece[0]).cross(piece[2] - piece[0])) > 0.02:
				on.draw_colored_polygon(piece, tone)


## One arm, shoulder to `hand`; `back` is the far one.
func draw_arm(_art: PlayerArt, _hand: Vector2, _back: bool) -> void:
	pass
