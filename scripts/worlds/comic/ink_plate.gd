class_name InkPlate
extends Mechanism
## What is printed from only one plate. A page in colour goes through the press once for
## every ink, and on this one the press has slipped: what is cyan is there while the cyan
## is, and what is magenta while the magenta is.
##
##     ;! mark a plate_ink ink=c           a floor of one ink
##     ;! mark b plate_ink ink=m as=wall   a wall of the other
##
## The two take turns, and each stays on a good while after the other has come: PERIOD
## frames a round, THERE of them there and the rest away, half a round apart. So for
## `overlap()` frames in every half round both are there, which is when one steps from the
## one to the other. Everything on a page is on the one beat, and a plate that is about to
## go shakes for the length of a warning.
##
## No guard sets foot on one of his own will (CrumblingStone.FLEETING); one who is on it all
## the same goes with it. It never comes back round the prince.
##
## The proof reads a floor of it as stone and a wall of it as air: that is what they are if
## one waits. That one can get off in time is not the proof's to say. No run of one ink is
## longer than he runs in half of what it lasts (LONGEST; tests/unit/test_comic_plates.gd).

signal took(foe: Foe, way: KillWays.Way)

const PERIOD := 200
const THERE := 146
const SHAKE_TIME := Patrol.WINDUP_TIME
const RATE := 60.0
## Tiles of one ink in a row.
const LONGEST := 6
## How far the ink is from its line.
const SLIP := Vector2(2.6, 1.6)

var clock := 0

var _there := false


func _ready() -> void:
	add_to_group(CrumblingStone.FLEETING)


func _setup() -> void:
	_there = is_due()
	if _there:
		set_kind(Tiles.Kind.SOLID)


static func reach(mark: Dictionary, model: ReachModel) -> void:
	var wall := String((mark["params"] as Dictionary).get("as", "")) == "wall"
	model.fixed_cells(Mechanism.mark_cells(mark), Tiles.Kind.EMPTY if wall else Tiles.Kind.SOLID)


## Frames in every half round in which both inks are there.
static func overlap() -> int:
	return THERE - PERIOD / 2


func is_cyan() -> bool:
	return String(params.get("ink", "c")) == "c"


## Where ink `cyan` is in its round at frame `at`.
static func phase(cyan: bool, at: int) -> int:
	return posmod(at + (0 if cyan else PERIOD / 2), PERIOD)


func is_due() -> bool:
	return phase(is_cyan(), clock) < THERE


func is_there() -> bool:
	return _there


## Frames it has left, 0 while it is away.
func left() -> int:
	return maxi(0, THERE - phase(is_cyan(), clock)) if _there else 0


func is_shaking() -> bool:
	return _there and left() <= roundi(warn(SHAKE_TIME) * RATE)


func box() -> Rect2:
	var out := cell_rect(cells[0])
	for cell: Vector2i in cells:
		out = out.merge(cell_rect(cell))
	return out


func meet(contact: Contact) -> void:
	clock += 1
	if is_due() == _there:
		return
	if _there:
		_go()
	elif not (contact.alive and contact.body.intersects(box())):
		_there = true
		set_kind(Tiles.Kind.SOLID)
		cue.emit(&"cloth", {"pitch": 0.9 if is_cyan() else 1.2, "volume_db": -14.0})


func _go() -> void:
	_there = false
	var top := box()
	for foe: Foe in Weight.foes(self):
		if foe.level == level and Weight.foe_on(foe, top.position.y, top.position.x, top.end.x,
				true):
			took.emit(foe, KillWays.Way.FALL)
	set_kind(Tiles.Kind.EMPTY)


## --- drawing ------------------------------------------------------------------

func _process(_delta: float) -> void:
	queue_redraw()


## A black line and a colour that has missed it. Away, there is only where the line was.
func _draw() -> void:
	var tones: Dictionary = Worlds.tones(ComicPage.LOOKS)["plates"]
	var tone: Color = tones["cyan" if is_cyan() else "magenta"]
	var whole := box()
	whole.position -= position
	if not _there:
		var corners := PackedVector2Array([whole.position, Vector2(whole.end.x, whole.position.y),
			whole.end, Vector2(whole.position.x, whole.end.y)])
		for i: int in 4:
			draw_dashed_line(corners[i], corners[(i + 1) % 4], Color(tone, 0.75), 1.3, 3.0)
		return
	var shake := Vector2(sin(clock * 2.1) * 1.5, 0.0) if is_shaking() else Vector2.ZERO
	var slip := (SLIP if is_cyan() else -SLIP) + shake
	draw_rect(whole, tones["paper"])
	draw_rect(Rect2(whole.position + slip, whole.size), tone)
	var dark := tone.darkened(0.35)
	for i: int in int(whole.size.x / 4.0):
		for j: int in int(whole.size.y / 4.0):
			if (i + j) % 2 == 0 and j > 0:
				draw_circle(whole.position + slip + Vector2(2.0 + 4.0 * i, 2.0 + 4.0 * j), 0.95, dark)
	draw_rect(Rect2(whole.position + shake, whole.size), tones["ink"], false, 2.4)
