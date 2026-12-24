class_name BigLetter
extends Mechanism
## One letter of the last two words in the book, as large as a house. It is nothing until
## he writes it (PenHand), and then it comes down and is stone.
##
##     ;! mark C letter text=E turn=0
##
## It shakes over its place for the length of a warning, with its shadow on the ground, and
## it does not come down while anybody is under it or near: there is nothing here to be
## killed by, only something to be stood on.
##
## The proof does not know of it. A way out may not need it, and it may not shut anybody
## in: both words are lower than he can reach, step for step, from either side.

const THE_END := &"the_end"
const SHAKE_TIME := Patrol.WINDUP_TIME
const FALL_TIME := 0.25
const HIGH := 210.0
const NEAR := 25.0

enum Stand { UNSAID, HANGING, FALLING, STANDING }

var stand := Stand.UNSAID

var _since := 0.0


func _ready() -> void:
	add_to_group(THE_END)
	visible = false


func turn() -> int:
	return int(params.get("turn", "0"))


func box() -> Rect2:
	var out := cell_rect(cells[0])
	for cell: Vector2i in cells:
		out = out.merge(cell_rect(cell))
	return out


func is_standing() -> bool:
	return stand == Stand.STANDING


func write() -> void:
	if stand == Stand.UNSAID:
		_to(Stand.HANGING)
		visible = true


func meet(contact: Contact) -> void:
	_since += 1.0 / 60.0
	match stand:
		Stand.HANGING:
			var under := box().grow_individual(NEAR, HIGH, NEAR, 200.0)
			var clear := not contact.alive or not under.intersects(contact.body) \
				or contact.body.end.y <= box().position.y - 30.0
			if _since >= warn(SHAKE_TIME) and clear:
				_to(Stand.FALLING)
		Stand.FALLING:
			if _since >= FALL_TIME and not (contact.alive and contact.body.intersects(box())):
				_to(Stand.STANDING)
				set_kind(Tiles.Kind.SOLID)
				impact.emit(box().get_center(), 2, 2.6, 0.6)
				cue.emit(&"land_hard", {"pitch": 0.7 + 0.05 * turn()})


func _to(next: Stand) -> void:
	stand = next
	_since = 0.0


## --- drawing ------------------------------------------------------------------

func _process(_delta: float) -> void:
	if visible and _since < 1.0:
		queue_redraw()


func _up() -> Vector2:
	match stand:
		Stand.HANGING:
			return Vector2(sin(_since * 55.0) * 1.6, -HIGH)
		Stand.FALLING:
			var t := clampf(_since / FALL_TIME, 0.0, 1.0)
			return Vector2(0.0, -HIGH * (1.0 - t * t))
	return Vector2.ZERO


## Its shadow, and the letter in the colours of every other word in the book.
func _draw() -> void:
	const SIZE := 48
	var whole := box()
	whole.position -= position
	if stand != Stand.STANDING:
		var share := clampf(_since / SHAKE_TIME, 0.0, 1.0) if stand == Stand.HANGING else 1.0
		draw_rect(Rect2(whole.position.x + whole.size.x * 0.5 * (1.0 - share), whole.end.y - 3.0,
			whole.size.x * share, 3.0), Palette.cloth)
	var font := Lettering.face(Lettering.Cut.SHOUT)
	var text := String(params.get("text", "E"))
	var wide := Lettering.width(text, Lettering.Cut.SHOUT, SIZE)
	var room := whole.size - Vector2(5.0, 6.0)
	var fit := Vector2(room.x / wide, room.y / (SIZE * 0.72))
	var at := whole.position + Vector2(2.0, 1.5 + room.y) + _up()
	var sharp := Lettering.pixels(self) * maxf(fit.x, fit.y)
	for step: int in 5:
		draw_set_transform(at + Vector2(0.8, 1.1) * step, 0.0, fit)
		draw_char_outline(font, Vector2.ZERO, text, SIZE, 7, Palette.ink, sharp)
	for step: int in 4:
		draw_set_transform(at + Vector2(0.8, 1.1) * (4 - step), 0.0, fit)
		draw_char(font, Vector2.ZERO, text, SIZE, Palette.light_warm.darkened(0.45), sharp)
	draw_set_transform(at, 0.0, fit)
	draw_char_outline(font, Vector2.ZERO, text, SIZE, 3, Palette.paper, sharp)
	draw_char(font, Vector2.ZERO, text, SIZE, Palette.light, sharp)
	draw_set_transform(Vector2.ZERO)
