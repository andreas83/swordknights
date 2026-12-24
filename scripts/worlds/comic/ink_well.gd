class_name InkWell
extends Mechanism
## A bottle somebody has left standing on the page with the top off. Whoever runs into it
## knocks it over, and the ink runs along the pencil (PencilLine) and makes it so.
##
## A plate in every rule: a latched wire, pressed by being where it is. It is tipped once,
## and what is drawn stays drawn.
##
##     ;! channel a latch
##     ;! mark N inkwell channel=a

const FALL := 0.3

var _since := -1.0


func _setup() -> void:
	if is_tipped():
		_since = FALL


static func wired() -> bool:
	return false


func is_tipped() -> bool:
	return bus != null and bus.is_on(channel)


func box() -> Rect2:
	return Rect2(Vector2(cells[0]) * TILE + Vector2(3.0, 2.0), Vector2(10.0, 14.0))


func meet(contact: Contact) -> void:
	if is_tipped() or not contact.alive:
		return
	if contact.body.intersects(box()) or (contact.has_blade() and contact.blade.intersects(box())):
		_since = 0.0
		cue.emit(&"bonk", {"pitch": 1.6, "volume_db": -6.0})
		bus.press(channel, self)


static func reach(mark: Dictionary, model: ReachModel) -> void:
	var at: Array[Vector2i] = [Mechanism.mark_cells(mark)[0]]
	model.latch_on_stand(at, Mechanism.mark_channel(mark))


func _process(delta: float) -> void:
	if _since >= 0.0 and _since < FALL:
		_since += delta
		queue_redraw()


## A square bottle with a label, upright; then on its side with a blot in front of it.
func _draw() -> void:
	var t := clampf(_since / FALL, 0.0, 1.0)
	if t > 0.0:
		var blot := PackedVector2Array()
		for i: int in 18:
			var a := TAU * i / 18.0
			blot.append(Vector2(9.0, -0.6) + Vector2(cos(a) * (9.0 + 2.0 * sin(i * 2.3)), sin(a) * 2.2)
				* t)
		draw_colored_polygon(blot, Palette.ink)
	draw_set_transform(Vector2(-2.0 * t, -6.4 * t), PI * 0.5 * t * t)
	draw_rect(Rect2(-6.4, -11.4, 12.8, 11.4), Palette.ink)
	draw_rect(Rect2(-3.6, -15.0, 7.2, 5.0), Palette.ink)
	draw_rect(Rect2(-5.0, -10.0, 10.0, 8.6), Palette.water)
	draw_rect(Rect2(-5.0, -7.0 if t < 0.5 else -3.0, 10.0, 5.6 if t < 0.5 else 1.6), Palette.ink)
	draw_rect(Rect2(-3.4, -7.6, 6.8, 4.4), Palette.paper)
	draw_line(Vector2(-2.2, -5.4), Vector2(2.2, -5.4), Palette.ink, 0.8)
	draw_rect(Rect2(-2.4, -14.0, 4.8, 3.0), Palette.steel)
	draw_set_transform(Vector2.ZERO)
