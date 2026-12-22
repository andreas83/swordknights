class_name DuelDeaths
extends RefCounted
## Tells each fallen fighter's figure how it died, and keeps the sword that did
## it in the body until somebody takes it.
##
## Fed by the match's record of its deaths, as the blood (GoreField) and the
## pieces (DuelRemains) are, and told the same way when there was none. It
## reads the match and never writes to it.

var _fight: DuelMatch
var _strip: ZoneStrip


func setup(fight: DuelMatch, strip: ZoneStrip) -> void:
	_fight = fight
	_strip = strip


func take(victim: int, at: Vector2, blow: int, height: int) -> void:
	var art := _art(victim)
	if art == null:
		return
	var fighter := _fight.seats[victim].node as Fighter
	var death := DuelDeath.of(fighter, at, blow, height, _hazard_at(at))
	if death.cause == DuelDeath.Cause.THROWN:
		var record := _thrown(death.killer)
		if record != null and absf(record.position.x - at.x) > 1.0:
			death.sword = record.position
			death.sword.y = at.y - _height(fighter, record.stance)
			if record.is_against_a_wall(death.blow, fighter.tuning, fighter.world):
				death.cause = DuelDeath.Cause.PINNED
	art.death = death
	follow()


func give_back(victim: int) -> void:
	var art := _art(victim)
	if art != null:
		art.death = null
	follow()


## Once a step: is the sword still in them? The record is a sword on the floor
## like any other. It is drawn in the body while it lies where the throw left
## it, and the moment a hand has it the body has not.
func follow() -> void:
	if _fight == null:
		return
	var shown := [true, true]
	for victim: int in _fight.seats.size():
		var art := _art(victim)
		if art == null or art.death == null or not art.death.sword.is_finite():
			continue
		var death := art.death
		var was := death.stuck
		death.stuck = false
		for slot: int in _fight.seats.size():
			var fighter := _fight.seats[slot].node as Fighter
			if fighter != null and fighter.blade.is_loose() \
					and fighter.blade.thrown_by == death.killer \
					and absf(fighter.blade.position.x - death.sword.x) < 0.5:
				death.stuck = true
				shown[slot] = false
		if was and not death.stuck:
			death.freed = art.age()
	for slot: int in _fight.seats.size():
		var art := _art(slot)
		if art != null:
			art.draws_loose = shown[slot]


func _art(slot: int) -> FighterArt:
	if _fight == null or slot < 0 or slot >= _fight.seats.size():
		return null
	return _fight.seats[slot].node.get_node_or_null(^"FighterArt") as FighterArt


func _thrown(by: int) -> DuelBlade:
	for seat: DuelSeat in _fight.seats:
		var fighter := seat.node as Fighter
		if fighter != null and fighter.blade.is_loose() and fighter.blade.thrown_by == by:
			return fighter.blade
	return null


static func _height(fighter: Fighter, stance: int) -> float:
	var band := fighter.tuning.band_of(stance)
	return (band.x + band.y) * 0.5


## What the strip had for whoever died at `at` of nobody's sword.
func _hazard_at(at: Vector2) -> DuelDeath.Cause:
	if _strip.rect_has_kind(_body(at), [Tiles.Kind.SPIKES]):
		return DuelDeath.Cause.SPIKES
	if is_finite(_water_at(at)):
		return DuelDeath.Cause.WATER
	var blade := _blade_at(at)
	if blade.is_empty():
		return DuelDeath.Cause.PLAIN
	return DuelDeath.Cause.SPIKES if int(blade["kind"]) == StripHazards.Kind.SLOT \
		else DuelDeath.Cause.BLADE


static func _body(at: Vector2) -> Rect2:
	return Rect2(at.x - 4.5, at.y - 22.0, 9.0, 22.0)


## The strip's blade over a body at `at`, or {}.
func _blade_at(at: Vector2) -> Dictionary:
	for blade: Dictionary in _strip.hazards.blades:
		if (blade["rect"] as Rect2).intersects(_body(at).grow(2.0)):
			return blade
	return {}


## What the hazard that killed `death` is doing now (DuelDeath.place).
func ground(death: DuelDeath) -> float:
	match death.cause:
		DuelDeath.Cause.WATER:
			return _water_at(death.at)
		DuelDeath.Cause.SPIKES:
			var blade := _blade_at(death.at)
			if not blade.is_empty():
				return 1.0 if StripHazards.is_live(blade, _fight.clock) else 0.0
	return INF


## The water's surface over a body at `at`, or INF where there is none.
func _water_at(at: Vector2) -> float:
	var cell := Vector2i((at / ZoneStrip.TILE).floor())
	if _strip.kind_at(cell.x, cell.y) == Tiles.Kind.WATER:
		while _strip.kind_at(cell.x, cell.y - 1) == Tiles.Kind.WATER:
			cell.y -= 1
		return float(cell.y * ZoneStrip.TILE)
	for flood: Dictionary in _strip.hazards.floods:
		var basin: Rect2 = flood["rect"]
		if basin.grow(2.0).has_point(at) and StripHazards.fill_of(flood, _fight.clock) > 0.05:
			return StripHazards.surface_of(flood, _fight.clock)
	return INF
