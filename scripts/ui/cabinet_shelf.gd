class_name CabinetShelf
extends RefCounted
## What stands in the cabinet: one object for every secret (Deeds.ALL), what is
## written on its card, and how it is drawn.
##
## Until the secret is found the object is its own silhouette and the card is
## a hint. A hint is true and is not a set of instructions; docs/secrets.md
## has those.

const CARDS: Dictionary = {
	Deeds.CABINET: {"name": "A KEY", "says": "IT OPENS THIS CABINET.",
		"hint": "YOU ARE IN IT."},
	Deeds.GERALD_HOME: {"name": "A HELMET", "says": "GERALD FOUND HIS WAY HOME.",
		"hint": "ONE GUARD LIVES ON."},
	Deeds.GERALD_WELL: {"name": "A BUCKET", "says": "GERALD STAYED IN THE WELL.",
		"hint": "A HEAD CAN FALL INTO A WELL."},
	Deeds.GOOSE: {"name": "AN EGG", "says": "THE GOOSE YIELDED.",
		"hint": "ENDLESS HAS A PLAIN DOOR."},
	Deeds.DOVES_FUNERAL: {"name": "A SMALL COFFIN", "says": "THE DOVES BURIED THEIR DEAD.",
		"hint": "DOVES REMEMBER RUNNING."},
	Deeds.DOVES_FORGIVEN: {"name": "A FEATHER", "says": "THE DOVES FORGAVE YOU.",
		"hint": "KNEEL BESIDE THE DOVES."},
	Deeds.STRIKE: {"name": "A SIGN", "says": "THE GUARDS LET YOU PASS.",
		"hint": "SPARE EVERY GUARD OF A CHAPTER."},
	Deeds.HONK: {"name": "A HORN", "says": "THE SAME AGAIN SILENCES IT.",
		"hint": "TITLE: LEFT RIGHT LEFT LEFT RIGHT."},
	Deeds.FRIDAY: {"name": "THE LETTER S", "says": "THE CAT PUSHED IT DOWN.",
		"hint": "COME BACK ON A FRIDAY THE 13TH."},
	Deeds.GERALD_EARTH: {"name": "A POSTCARD", "says": "GERALD IS BACK ON EARTH.",
		"hint": "AT THE LAST MIRROR, STRIKE."},
	Deeds.GERALD_ORBIT: {"name": "A SMALL MOON", "says": "GERALD STAYED ON THE MOON.",
		"hint": "AT THE LAST MIRROR, LEAVE HIM."},
	Deeds.TEA: {"name": "A CUP", "says": "TWO FIGHTERS HELD THEIR PEACE.",
		"hint": "A DUEL CAN ALSO STAND STILL."},
}


## The object for `deed`, standing with the middle of its foot on `at`, about
## twenty units high. Dark all through until it is `found`.
static func draw(into: CanvasItem, deed: String, at: Vector2, found: bool) -> void:
	var dark := Palette.with_alpha(Palette.ink, 0.9)
	var c := func(tone: Color) -> Color: return tone if found else dark
	match deed:
		Deeds.CABINET:
			into.draw_arc(at + Vector2(0.0, -14.0), 3.5, 0.0, TAU, 16, c.call(Palette.light), 2.0)
			into.draw_rect(Rect2(at + Vector2(-1.0, -10.0), Vector2(2.0, 10.0)), c.call(Palette.light))
			into.draw_rect(Rect2(at + Vector2(1.0, -4.0), Vector2(3.0, 1.0)), c.call(Palette.light))
			into.draw_rect(Rect2(at + Vector2(1.0, -2.0), Vector2(4.0, 1.0)), c.call(Palette.light))
		Deeds.GERALD_HOME:
			_poly(into, at, [-6, -4, -5, -10, -2, -13, 2, -13, 5, -10, 6, -4], c.call(Palette.shadow))
			_poly(into, at, [-1, -13, 0, -19, 1, -13], c.call(Palette.light))
			into.draw_rect(Rect2(at + Vector2(-7.0, -5.0), Vector2(14.0, 2.0)), c.call(Palette.mid))
			into.draw_rect(Rect2(at + Vector2(-4.0, -3.0), Vector2(8.0, 3.0)), c.call(Palette.ink))
		Deeds.GERALD_WELL:
			_poly(into, at, [-5, 0, -7, -10, 7, -10, 5, 0], c.call(Palette.shadow_warm))
			into.draw_rect(Rect2(at + Vector2(-6.0, -7.0), Vector2(12.0, 1.0)), c.call(Palette.mid))
			into.draw_arc(at + Vector2(0.0, -10.0), 7.0, PI, TAU, 16, c.call(Palette.light_soft), 1.0)
		Deeds.GOOSE:
			_oval(into, at + Vector2(0.0, -7.0), Vector2(5.5, 7.0), c.call(Palette.paper))
			_oval(into, at + Vector2(-1.5, -9.0), Vector2(1.5, 2.5), c.call(Palette.light_soft))
		Deeds.DOVES_FUNERAL:
			_poly(into, at, [-10, 0, -10, -6, 10, -6, 10, 0], c.call(Palette.shadow_warm))
			into.draw_rect(Rect2(at + Vector2(-11.0, -8.0), Vector2(22.0, 2.0)), c.call(Palette.mid))
			into.draw_line(at + Vector2(-3.0, -9.0), at + Vector2(4.0, -11.0), c.call(Palette.paper), 1.0)
		Deeds.DOVES_FORGIVEN:
			_poly(into, at, [-1, 0, -5, -9, -2, -18, 3, -19, 3, -10, 1, 0], c.call(Palette.paper))
			into.draw_line(at, at + Vector2(1.0, -16.0), c.call(Palette.shadow_warm), 1.0)
		Deeds.STRIKE:
			into.draw_rect(Rect2(at + Vector2(-0.5, -12.0), Vector2(1.0, 12.0)), c.call(Palette.mid))
			into.draw_rect(Rect2(at + Vector2(-9.0, -20.0), Vector2(18.0, 9.0)), c.call(Palette.light_soft))
			if found:
				UiFont.draw_text(into, "NO", at + Vector2(0.0, -18.0), UiFont.Cut.MICRO,
					Palette.ink, UiFont.Align.CENTER)
		Deeds.HONK:
			_oval(into, at + Vector2(-6.0, -4.0), Vector2(4.0, 4.0), c.call(Palette.shadow_warm))
			_poly(into, at, [-3, -5, 5, -8, 9, -11, 9, 1, 5, -2, -3, -3], c.call(Palette.light))
		Deeds.FRIDAY:
			if found:
				UiFont.draw_text(into, "S", at + Vector2(0.0, -UiFont.cap(UiFont.Cut.DISPLAY)),
					UiFont.Cut.DISPLAY, Palette.paper, UiFont.Align.CENTER, 0.8)
			else:
				into.draw_rect(Rect2(at + Vector2(-5.0, -14.0), Vector2(10.0, 14.0)), dark)
		Deeds.GERALD_EARTH:
			into.draw_rect(Rect2(at + Vector2(-9.0, -13.0), Vector2(18.0, 12.0)), c.call(Palette.paper))
			into.draw_rect(Rect2(at + Vector2(4.0, -11.0), Vector2(3.0, 4.0)), c.call(Palette.cloth))
			for i: int in 3:
				into.draw_rect(Rect2(at + Vector2(-7.0, -10.0 + 3.0 * i), Vector2(8.0, 1.0)),
					c.call(Palette.mid))
		Deeds.GERALD_ORBIT:
			_oval(into, at + Vector2(0.0, -9.0), Vector2(6.0, 6.0), c.call(Palette.light_soft))
			_oval(into, at + Vector2(-2.0, -11.0), Vector2(1.5, 1.5), c.call(Palette.mid))
			into.draw_arc(at + Vector2(0.0, -9.0), 9.5, -0.5, PI * 0.9, 14, c.call(Palette.paper), 1.0)
		Deeds.TEA:
			_poly(into, at, [-4, 0, -6, -8, 6, -8, 4, 0], c.call(Palette.paper))
			into.draw_arc(at + Vector2(6.0, -5.0), 2.5, -PI * 0.5, PI * 0.5, 8,
				c.call(Palette.paper), 1.0)
			into.draw_rect(Rect2(at + Vector2(-8.0, -1.0), Vector2(16.0, 1.0)), c.call(Palette.light_soft))


static func _poly(into: CanvasItem, at: Vector2, flat: Array, colour: Color) -> void:
	var points := PackedVector2Array()
	for i: int in flat.size() / 2:
		points.append(at + Vector2(flat[i * 2], flat[i * 2 + 1]))
	into.draw_colored_polygon(points, colour)


static func _oval(into: CanvasItem, centre: Vector2, half: Vector2, colour: Color) -> void:
	var points := PackedVector2Array()
	for i: int in 18:
		points.append(centre + Vector2.from_angle(TAU * i / 18.0) * half)
	into.draw_colored_polygon(points, colour)
