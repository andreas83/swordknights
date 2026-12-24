class_name ShoutedWord
extends FoeProjectile
## A word on its way along a corridor (Crier), as high as a standing man's head. It is a
## shot like any other -- parried it goes back, a crouch lets it by -- until it meets a
## wall. Then it says so (`stuck`), and the page puts it there to be stood on.

signal stuck(text: String, at: Vector2)

const SPEED := 118.0

var word := "HEY!"


func _init() -> void:
	size = Vector2(26.0, 9.0)


func spend() -> void:
	if not is_spent() and level != null and level.is_solid_at(global_position):
		stuck.emit(word, global_position - velocity.normalized() * 14.0)
	super()


func _process(_delta: float) -> void:
	queue_redraw()


## The word, growing as it comes, and the rings of it behind.
func _draw() -> void:
	var way := signf(velocity.x)
	var grown := clampf((LIFE - life) / 0.18, 0.4, 1.0)
	for i: int in 3:
		var at := -way * (17.0 + 5.0 * i)
		draw_arc(Vector2(at + way * 7.0, 0.0), 8.0, (PI if way > 0.0 else 0.0) - 0.7,
			(PI if way > 0.0 else 0.0) + 0.7, 8, Color(Palette.paper, 0.8 - 0.22 * i), 1.6)
	var size_now := int(15.0 * grown)
	var half := Lettering.width(word, Lettering.Cut.SHOUT, size_now) * 0.5
	Lettering.write(self, word, Vector2(-half, 5.5 * grown), Lettering.Cut.SHOUT, size_now,
		Palette.cloth if not reflected else Palette.light, 2.6, Palette.paper)
