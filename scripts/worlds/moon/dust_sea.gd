class_name DustSea
extends Mechanism
## Dust so fine that it flows, a tile of it between two shores: it carries whoever moves and
## swallows whoever stands still.
##
## He goes in slowly, to the waist, for a second and a quarter, and is seen to; a few steps
## bring him up again. Past the waist it lets go of him and he falls through, into whatever is
## underneath. That is a way or a death, and which of the two can be seen beforehand: over a
## cave the dust runs down in threads.
##
## Nobody who lives here sets foot on it (CrumblingStone.FLEETING). But an astronaut leaps where
## somebody stands, and has to kneel when he is down, and a guard who is hit goes where the blow
## sends him: whoever comes down on it goes under.
##
## `;! mark = dust` on the cells of its surface. The proof takes it for the one-way floor it
## is: it holds whoever goes over it, and down and jump go through it at once, as through any.

## Units a second he goes in while he stands, and comes up while he moves.
const SINKS := 13.0
const RISES := 46.0
## Slower than this is standing. A walk is forty.
const STILL := 22.0
## As deep as it holds him.
const WAIST := 16.0
const LET_GO := 26
## Whoever else comes down on it.
const TAKES := 22.0

## How deep he is in it, in units.
var depth := 0.0

var _plank: StaticBody2D
var _gone := 0
var _was_on := false
## Foes on their way under: instance id -> {foe, depth}.
var _taken := {}


static func reach(mark: Dictionary, model: ReachModel) -> void:
	model.fixed_cells(Mechanism.mark_cells(mark), Tiles.Kind.PLATFORM)


func _setup() -> void:
	add_to_group(CrumblingStone.FLEETING)
	set_kind(Tiles.Kind.PLATFORM)
	_plank = _body


## The dust, from shore to shore, in world units.
func surface() -> Rect2:
	return Rect2(Vector2(cells[0]) * TILE, Vector2(cells.size() * TILE, TILE))


## Somebody stands in it now, and where.
func holds_him(contact: Contact) -> bool:
	var over := surface()
	return contact.grounded and contact.alive and contact.body.end.x > over.position.x \
		and contact.body.position.x < over.end.x \
		and absf(contact.feet.y - over.position.y - depth) <= 3.0


func meet(contact: Contact) -> void:
	_take_the_others()
	if _gone > 0:
		_gone -= 1
		if _gone == 0:
			_lower(0.0, contact)
			set_kind(Tiles.Kind.PLATFORM)
		return
	var on := holds_him(contact)
	if on:
		if not _was_on:
			cue.emit(&"cloth", {"pitch": 0.5, "volume_db": -12.0})
		var to := depth
		if absf(contact.velocity.x) < STILL:
			to += SINKS / 60.0
		else:
			to = maxf(0.0, to - RISES / 60.0)
		_lower(to, contact)
		if depth >= WAIST:
			_let_go()
	elif depth > 0.0:
		# He jumped out of it, or he is on the shore.
		_lower(maxf(0.0, depth - RISES * 2.0 / 60.0), contact)
	_was_on = on


## Puts the floor `to` deep, and him with it. Going up he goes first, or he would be under it.
func _lower(to: float, contact: Contact) -> void:
	var by := to - depth
	if by == 0.0:
		return
	var aboard := holds_him(contact) and contact.carried.is_valid()
	if by < 0.0 and aboard:
		contact.carried.call(Vector2(0.0, by))
	depth = to
	for i: int in _plank.get_child_count():
		(_plank.get_child(i) as Node2D).position.y = cell_rect(cells[i]).get_center().y + depth \
			- position.y
	if by > 0.0 and aboard:
		contact.carried.call(Vector2(0.0, by))


func _let_go() -> void:
	_gone = LET_GO
	set_kind(Tiles.Kind.EMPTY)
	cue.emit(&"cloth", {"pitch": 0.32, "volume_db": -4.0})


## --- everybody else ---------------------------------------------------------------------

func _take_the_others() -> void:
	var over := surface()
	for foe: Foe in Weight.foes(self):
		var id := foe.get_instance_id()
		if foe.level != level or _taken.has(id):
			continue
		if Weight.foe_on(foe, over.position.y, over.position.x, over.end.x, true):
			_taken[id] = {"foe": foe, "depth": 0.0}
			_plank.add_collision_exception_with(foe)
			cue.emit(&"cloth", {"pitch": 0.45, "volume_db": -8.0})
	for id: int in _taken.keys():
		var row: Dictionary = _taken[id]
		if not is_instance_valid(row["foe"]):
			_taken.erase(id)
			continue
		var foe := row["foe"] as Foe
		row["depth"] = float(row["depth"]) + TAKES / 60.0
		if float(row["depth"]) < WAIST:
			foe.velocity = Vector2.ZERO
			foe.global_position.y = over.position.y + float(row["depth"])
		elif foe.global_position.y > over.end.y + Patrol.BODY.y:
			_plank.remove_collision_exception_with(foe)
			_taken.erase(id)
