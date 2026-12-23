class_name TeaBreak
extends Node2D
## Two fighters who both do nothing for thirty seconds are brought tea.
##
## A table is let down between them on two ropes, with two cups. It stays until
## one of them moves, and then it is over with the tea.
##
## **It is read off the match and never writes to it.** The match does not know
## the table is there: nobody can stand on it, and it is in no snapshot and no
## checksum. Online each side reads the same two still fighters, so both see it.
## The computer does not stand about, so against it there is no tea.

const PATIENCE := 30 * 60
const LOWER_TIME := 2.6
const SPILL_TIME := 1.1
const ROPE := 190.0
const STILL := 0.5
## How far from the middle the floor is looked for, and how far up and down.
const ASIDE := 6
const REACH := 3

var served := false
## Where the table stands, by the middle of its feet.
var spot := Vector2.INF

var _since := 0
var _was := PackedVector2Array([Vector2.INF, Vector2.INF])
var _doing := PackedInt32Array([-1, -1])
var _down := 0.0
var _spill := -1.0
var _time := 0.0
var _served_at := 0.0


func reset() -> void:
	served = false
	spot = Vector2.INF
	_spill = -1.0
	_down = 0.0
	_was = PackedVector2Array([Vector2.INF, Vector2.INF])
	queue_redraw()


## Once a frame, after the match was stepped.
func follow(fight: DuelMatch, delta: float) -> void:
	_time += delta
	if _spill >= 0.0:
		_spill += delta
		if _spill > SPILL_TIME:
			reset()
		queue_redraw()
	if _stirred(fight):
		_since = fight.frame
		if spot.is_finite() and _spill < 0.0:
			_spill = 0.0
			GameAudio.cue(&"disarm", {"pitch": 1.6, "volume_db": -6.0})
		return
	if not spot.is_finite():
		if fight.frame - _since >= PATIENCE:
			spot = _floor_between(fight)
			_since = fight.frame
			if spot.is_finite():
				GameAudio.cue(&"chain", {"pitch": 1.4, "volume_db": -8.0})
		return
	if _spill >= 0.0:
		return
	_down = minf(1.0, _down + delta / LOWER_TIME)
	if _down >= 1.0 and not served:
		served = true
		_served_at = _time
		GameAudio.cue(&"land_soft", {"volume_db": -6.0})
		Deeds.record(Deeds.TEA)
	queue_redraw()


## Either of them did anything at all, or there is no fight to be bored in.
func _stirred(fight: DuelMatch) -> bool:
	var stirred := fight.phase != DuelMatch.Phase.FIGHTING
	for slot: int in 2:
		var at := fight.fighter_position(slot)
		var fighter := fight.seats[slot].node as Fighter
		var doing := fighter.state if fighter != null else -1
		if not fight.is_fighter_alive(slot) or doing != _doing[slot] \
				or not at.distance_to(_was[slot]) <= STILL:
			stirred = true
			_was[slot] = at
			_doing[slot] = doing
	return stirred


func _floor_between(fight: DuelMatch) -> Vector2:
	var a := fight.fighter_position(0)
	var b := fight.fighter_position(1)
	var tile := float(ZoneStrip.TILE)
	var column := floori((a.x + b.x) * 0.5 / tile)
	var row := floori((maxf(a.y, b.y) - 2.0) / tile)
	for off: int in ASIDE * 2 + 1:
		var x := column + (off + 1) / 2 * (1 if off % 2 == 1 else -1)
		for up: int in REACH * 2 + 1:
			var y := row + (up + 1) / 2 * (1 if up % 2 == 1 else -1)
			if fight.strip.is_solid(x, y + 1) and not fight.strip.is_solid(x, y) \
					and not fight.strip.is_solid(x, y - 1):
				return Vector2((x + 0.5) * tile, (y + 1) * tile)
	return Vector2.INF


func _draw() -> void:
	if not spot.is_finite():
		return
	var eased := 1.0 - (1.0 - _down) * (1.0 - _down)
	var at := (spot - Vector2(0.0, ROPE * (1.0 - eased))).round()
	var tipped := maxf(0.0, _spill)
	if _spill < 0.0:
		# Let go once it stands, and drawn up again.
		var gone := clampf((_time - _served_at) * 2.0, 0.0, 1.0) if served else 0.0
		for side: float in [-8.0, 8.0]:
			draw_line(at + Vector2(side, -9.0 - ROPE * gone), at + Vector2(side, -9.0 - ROPE),
				Palette.light_soft, 1.0)
	# Over on its side, and on the floor: its half width is its height then.
	var over := minf(1.0, tipped * 5.0) * PI * 0.5
	draw_set_transform(at - Vector2(0.0, 10.0 * sin(over)), over)
	draw_rect(Rect2(-10.0, -9.0, 20.0, 2.0), Palette.light)
	draw_rect(Rect2(-10.0, -7.0, 20.0, 1.0), Palette.shadow_warm)
	for leg: float in [-8.0, 6.0]:
		draw_rect(Rect2(leg, -6.0, 2.0, 6.0), Palette.shadow_warm)
	draw_set_transform(Vector2.ZERO)
	for side: float in [-1.0, 1.0]:
		var fly := Vector2(side * 46.0 * tipped, -95.0 * tipped + 190.0 * tipped * tipped)
		_draw_cup(at + Vector2(side * 5.0, -9.0) + fly, side, tipped)
	if served and _spill < 0.0:
		UiFont.draw_text(self, "TEA.", at + Vector2(0.0, -34.0), UiFont.Cut.MICRO,
			Palette.paper, UiFont.Align.CENTER, 0.9)


func _draw_cup(at: Vector2, side: float, tipped: float) -> void:
	draw_set_transform(at.round(), side * tipped * 9.0)
	draw_rect(Rect2(-2.0, -3.0, 4.0, 3.0), Palette.paper)
	draw_rect(Rect2(2.0 if side > 0.0 else -3.0, -2.0, 1.0, 1.0), Palette.paper)
	draw_set_transform(Vector2.ZERO)
	if tipped > 0.0:
		return
	for i: int in 3:
		var up := fposmod(_time * 5.0 + i * 3.0, 9.0)
		draw_rect(Rect2((at + Vector2(sin(up + i) * 1.2, -4.0 - up)).round(), Vector2.ONE),
			Palette.with_alpha(Palette.paper, 0.7 * (1.0 - up / 9.0)))
