class_name PlainDoor
extends Node2D
## A plain door. Up, standing at it, goes through.
##
## Doors come in pairs: the one in the ruin, and the one in the room behind it,
## which is walled in on every side and stands past the end of the level
## (LevelGenerator, "The goose"). Which is which is only which stands further
## east. Neither is on the way to anywhere, so the reachability proof is not
## told about them: to it the room is stone nobody can get into, and a ruin that
## can be finished can be finished without ever trying the handle.
##
## Dying in the room comes back to the doorstep, not to the last torch: he was
## standing there a moment ago, and the generator proves that the way out can be
## reached from it.
##
## The music stops at the threshold, for as long as he is in there.

signal cue(voice: StringName, options: Dictionary)

const GROUP := &"plain_doors"
const SIZE := Vector2(16.0, 27.0)
## Frames up has to be held, so that a parry in the doorway is only a parry.
const KNOCK_FRAMES := 8
## The room's west wall is this far from its door's middle.
const ROOM_WEST := 28.0

var level: Level

## A door that has not seen the stick let go since he came to stand here does
## not answer it: he would walk straight back out of the one he came in by.
var _let_go := false
var _held := 0
var _near := false
var _inside := false


func place(site: EntitySite) -> void:
	position = site.at
	level = site.level
	add_to_group(GROUP)


func bounds() -> Rect2:
	return Rect2(position - Vector2(SIZE.x * 0.5, SIZE.y), SIZE)


func other() -> PlainDoor:
	for node: Node in get_tree().get_nodes_in_group(GROUP):
		var door := node as PlainDoor
		if door != null and door != self and door.level == level \
				and not door.is_queued_for_deletion():
			return door
	return null


## The one in the room, rather than the one that leads to it.
func is_inner() -> bool:
	var twin := other()
	return twin != null and twin.position.x < position.x


func meet(contact: Contact) -> void:
	var inner := is_inner()
	if inner:
		_keep_quiet(contact.feet.x > position.x - ROOM_WEST)
	var here := contact.alive and contact.grounded \
		and bounds().has_point(contact.feet - Vector2(0.0, 4.0))
	if here != _near:
		_near = here
		queue_redraw()
	if not here:
		_let_go = false
		_held = 0
		return
	if not contact.up:
		_let_go = true
		_held = 0
		return
	if not _let_go or contact.has_blade():
		return
	_held += 1
	if _held < KNOCK_FRAMES:
		return
	var twin := other()
	if twin != null and contact.go_through(twin.position, Vector2.INF if inner else position):
		cue.emit(&"masonry", {"pitch": 1.5, "volume_db": -10.0})


func _keep_quiet(inside: bool) -> void:
	if inside == _inside:
		return
	_inside = inside
	GameAudio.set_mood(Mix.MOOD_SILENCE if inside else Mix.MOOD_DEFAULT, self)


func _draw() -> void:
	var w := SIZE.x
	var top := -SIZE.y
	draw_rect(Rect2(-w * 0.5 - 1.0, top - 1.0, w + 2.0, SIZE.y + 1.0), Palette.ink)
	draw_rect(Rect2(-w * 0.5, top, w, SIZE.y), Palette.shadow_warm)
	for x: float in [-3.0, 2.0]:
		draw_rect(Rect2(x, top, 1.0, SIZE.y), Palette.shadow_deep)
	for y: float in [top + 5.0, -7.0]:
		draw_rect(Rect2(-w * 0.5, y, w, 2.0), Palette.shadow)
	draw_rect(Rect2(-w * 0.5, top, w, 1.0), Palette.mid)
	draw_rect(Rect2(4.0, -13.0, 2.0, 2.0), Palette.light)
	# The only thing about it that is not plain.
	draw_line(Vector2(-12.0, -1.0), Vector2(-8.0, -2.0), Palette.paper, 1.0)
	draw_rect(Rect2(-10.0, -2.0, 2.0, 1.0), Palette.light_soft)
	if _near:
		UiFont.draw_text(self, "UP", Vector2(0.0, top - 10.0), UiFont.Cut.MICRO,
			Palette.paper, UiFont.Align.CENTER, 0.7)
