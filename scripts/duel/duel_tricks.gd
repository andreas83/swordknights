class_name DuelTricks
extends RefCounted
## Two moves nobody is told about: the pommel, and the head hop.
##
## Neither stands in the controls, the hints or the store's text. They are found by
## doing what a hand does anyway -- THROW with the stick down, coming down on
## somebody -- or by having them done to you: the computer knows the first one.
##
## Static, and reads nothing but the two fighters, as DuelCombat is and for its
## reason. DuelCombat.resolve() calls it after the blades, the feet and the
## executions, so whoever is cut down on a frame plays no trick on it.
##
## THE POMMEL. Down + THROW, once a life: unscrew it and throw it at their face.
## Nobody is hurt; they stand there for half a second (Fighter.State.STAGGER). What
## it costs is the unscrewing, planted, with no blade up. It flies level at head
## height, so a duck goes under it and a blade held HIGH turns it.
##
## IT IS NOT A PROJECTILE. Where it is follows from the thrower's own state: he is
## planted, it leaves his hand on one frame and goes the same distance on every
## frame after. So nothing of it is in the snapshot but the frame it met something
## (Fighter.pommel_met) and that it is gone (Fighter.pommel_spent), and a thrower
## who dies takes it with him.
##
## THE HEAD HOP. Feet that come down through the top of somebody's head push off
## it: a jump for the one, a crouch for the other (Fighter.State.SQUASHED). Only on
## the frame they pass it, so walking through each other in the air is what it was.
## The one below cannot be pressed down again until they have had a moment on their
## feet (Fighter.steady), or two good hops would hold them there for ever.

## How far to either side of the middle of a head feet still land on it: half a
## body and a little.
const HEAD := 6.5
## Height of the flight over the thrower's feet: the middle of a HIGH guard.
const FACE := 18.5
const SIZE := 3.0


static func resolve(a: Fighter, b: Fighter, events: Array[Dictionary]) -> void:
	for pair: Array in [[a, b], [b, a]]:
		var att := pair[0] as Fighter
		var def := pair[1] as Fighter
		if not att.is_alive():
			continue
		_fly(att, def, events)
		if def.is_alive():
			_hop(att, def, events)


## --- the pommel -----------------------------------------------------------------

## Where it is on `frame` of the throw, from the thrower's feet and to his front,
## while nothing has stopped it. INF before it has left the hand and after its range.
static func pommel_at(tuning: DuelTuning, frame: float) -> Vector2:
	var gone := (frame - float(tuning.pommel_release)) * tuning.pommel_speed * DuelRules.DT
	if gone < 0.0 or gone > tuning.pommel_range:
		return Vector2.INF
	return Vector2(tuning.body_width * 0.5 + gone, -FACE)


static func _fly(att: Fighter, def: Fighter, events: Array[Dictionary]) -> void:
	if att.state != Fighter.State.POMMEL or att.pommel_met > 0:
		return
	var to := pommel_at(att.tuning, float(att.state_frame))
	var from := pommel_at(att.tuning, float(att.state_frame - 1))
	if not to.is_finite() or not from.is_finite():
		return
	# The whole of the frame's way, so it cannot step over anything.
	var ends := [att.position.x + from.x * att.facing, att.position.x + to.x * att.facing]
	var left := minf(ends[0], ends[1]) - SIZE * 0.5
	var path := Rect2(left, att.position.y + to.y - SIZE * 0.5,
		absf(to.x - from.x) + SIZE, SIZE)
	var kind := ""
	if def.is_alive() and def.facing == -att.facing and def.blade_rect().intersects(path):
		kind = "tink"
	elif def.is_alive() and def.hurt_rect().intersects(path):
		kind = "bonk"
		def.take_part(Fighter.State.STAGGER, att.position.x, def.stance)
	elif att.world != null and att.world.rect_hits_solid(path):
		kind = "tink"
	if kind.is_empty():
		return
	att.pommel_met = att.state_frame
	events.append({"kind": kind, "by": att.id,
		"at": Vector2(ends[1], att.position.y + to.y)})


## --- the head hop ---------------------------------------------------------------

static func _hop(att: Fighter, def: Fighter, events: Array[Dictionary]) -> void:
	if att.state != Fighter.State.JUMPING or att.grounded or att.velocity.y <= 0.0:
		return
	if not def.grounded or def.is_floored() or DuelExecution.is_at_it(def):
		return
	var head := def.hurt_rect().position.y
	var before := att.position.y - att.velocity.y * DuelRules.DT
	if before > head or att.position.y < head \
			or absf(att.position.x - def.position.x) > HEAD:
		return
	att.take_part(Fighter.State.JUMPING, def.position.x, att.stance)
	if def.steady <= 0 and def.state != Fighter.State.SQUASHED:
		def.take_part(Fighter.State.SQUASHED, att.position.x, def.stance)
	events.append({"kind": "hop", "by": att.id, "at": Vector2(att.position.x, head)})
