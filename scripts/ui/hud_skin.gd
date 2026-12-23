class_name HudSkin
extends RefCounted
## A world's display: what stands in the corner instead of the game's marks
## (Hud.skin). This one draws nothing, which is a display too: there are worlds
## without one, and they say how the prince is on the prince himself.
##
## It reads the Hud, which is told of every change as it always was, and keeps
## nothing the game would have to know.


func draw(_hud: Hud, _content: Rect2) -> void:
	pass


## Whether what draw() shows is changing by itself. The Hud is otherwise drawn when it is
## told something, and a line that types itself would stop in the middle.
func is_moving() -> bool:
	return false


## The card a level opens on, in `band` (Hud.card() has its words). False leaves it to
## the game's own.
func draw_card(_hud: Hud, _band: Rect2, _alpha: float) -> bool:
	return false


## What the game has to teach, in `band`: `lines` are the lesson and the buttons for it,
## the second maybe empty. False leaves it to the game's own.
func draw_lesson(_hud: Hud, _band: Rect2, _alpha: float, _lines: Array[String]) -> bool:
	return false
