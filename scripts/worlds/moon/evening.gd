class_name Evening
extends Mechanism
## Where it is day out on the plain, and for how long: one stretch of ground between two
## shores of rock, and the edge of the light going over it at the pace of somebody in a hurry.
##
## The Moon turns so slowly that a man can keep up with the evening. `is=night` comes from
## behind and what it has passed is dark; `is=morning` goes ahead, and what it has not reached
## is dark; `is=day` is both, a strip of light and he in the middle of it. Floors that are
## only there while they are lit ask this (Daylit).
##
## It begins as he sets foot on the stretch, and never before. If he stands on rock in the dark
## and can go neither way, the Moon turns once more: after a while the light is where he is,
## and goes on from there. So the dark itself harms nobody. What does is a floor that he was
## still standing on.
##
## `;! mark = evening is=night to=62`, one cell, at the foot of the shore he starts from; `to` is
## the column of the shore it ends at.

## Units a second. He runs at 88.
const PACE := 64.0
## How far behind him the night starts, and how far before him the morning.
const NIGHT_BEHIND := 100.0
const MORNING_AHEAD := 128.0
const TURNS_AFTER := 1.6
const EVER := 1.0e6

## From where to where it is light, in world units.
var day := Vector2(-EVER, EVER)
var under_way := false
var done := false

var _dark := 0.0


func _setup() -> void:
	_lie_in_wait()


func start_x() -> float:
	return cells[0].x * TILE


func end_x() -> float:
	return float(params.get("to", cells[0].x)) * TILE


func has_night() -> bool:
	return String(params.get("is", "night")) != "morning"


func has_morning() -> bool:
	return String(params.get("is", "night")) != "night"


func is_lit(x: float) -> bool:
	return x > day.x and x < day.y


## How it is seen from the shore: nothing has begun.
func _lie_in_wait() -> void:
	under_way = false
	done = false
	day = Vector2(-EVER, start_x() + MORNING_AHEAD if has_morning() else EVER)


func _begin(at: float) -> void:
	under_way = true
	done = false
	_dark = 0.0
	day = Vector2(at - NIGHT_BEHIND if has_night() else -EVER,
		at + MORNING_AHEAD if has_morning() else EVER)


func meet(contact: Contact) -> void:
	var x := contact.feet.x
	if not under_way:
		if x > start_x() + 6.0 and x < end_x() and contact.alive and not done:
			_begin(x)
		return
	if x < start_x() - 4.0 and contact.grounded:
		_lie_in_wait()
		return
	if has_night() and day.x > -EVER:
		day.x = minf(day.x + PACE / 60.0, end_x())
	if has_morning():
		day.y += PACE / 60.0
		if day.y >= end_x():
			day.y = EVER
	if x >= end_x():
		done = done or day.x >= end_x() or not has_night()
	elif contact.grounded and not is_lit(x):
		_dark += 1.0 / 60.0
		if _dark > TURNS_AFTER:
			_begin(x)
	else:
		_dark = 0.0


## The stretch `x` is on, among everything placed in `level`; null where it is always day.
static func over(of: Level, x: float, among: Node) -> Evening:
	for node: Node in among.get_children():
		var evening := node as Evening
		if evening != null and evening.level == of and not evening.is_queued_for_deletion() \
				and x >= evening.start_x() and x < evening.end_x():
			return evening
	return null
