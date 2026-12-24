class_name LooseSwordArt
extends Node2D
## Draws the prince's sword while it is out of his hand: flying, lying on the
## floor, or coming home (PrinceBlade).
##
## A child of the Player set top_level, so it draws in world space wherever
## the blade is, however far from the body that has gone, and is lifted out
## of the grade like the prince (MatchDusk.LIT): a sword that has to be found
## is a sword that must be seen, at dusk as at noon.
##
## It is the sword he wears, drawn as it is in his hand (SwordArt) with its point where
## the rect the simulation resolves has its own, and one thing more, which is the low
## sun's: the blade is a mirror, so it throws a glint. In flight it is hot; lying, a flash
## every half second, so a sword on a busy floor is found by the eye before it is looked
## for; coming home, a streak of light back along its path.

var _player: Player
var _time := 0.0


## Adds the art to `player` once. Null when there is no player.
static func attach(player: Player) -> LooseSwordArt:
	if player == null:
		return null
	var existing := player.get_node_or_null(^"LooseSwordArt") as LooseSwordArt
	if existing != null:
		return existing
	var art := LooseSwordArt.new()
	art.name = "LooseSwordArt"
	art._player = player
	# Deferred: it is attached from PlayerArt._ready(), while the player is
	# still adding its children.
	player.add_child.call_deferred(art)
	return art


func _ready() -> void:
	top_level = true
	z_index = 2
	add_to_group(MatchDusk.LIT)


func _process(delta: float) -> void:
	_time += delta
	global_position = Vector2.ZERO
	queue_redraw()


func _draw() -> void:
	if _player == null:
		return
	var blade := _player.moves.blade
	if blade.is_held():
		return
	var art := _player.get_node(^"PlayerArt") as PlayerArt
	var brush := art.costume.sword_brush()
	var box := blade.rect()
	var mid := roundf(box.get_center().y)
	var dir := float(blade.direction)
	var tip := Vector2(box.end.x if dir > 0.0 else box.position.x, mid)
	var flying := blade.is_flying()
	if _player.sword.home and (flying or blade.mode == PrinceBlade.Mode.RETURNING):
		_draw_chain(art.to_global(art._hand_front), box.get_center(), brush)
	match blade.mode:
		PrinceBlade.Mode.RETURNING:
			var back := blade.velocity.normalized() * -10.0
			draw_line(box.get_center(), box.get_center() + back,
				Palette.with_alpha(Palette.light, 0.5), 1.4)
			dir = -signf(blade.velocity.x) if absf(blade.velocity.x) > 1.0 else dir
			tip = box.get_center() + Vector2(dir * 5.0, 0.0)
		PrinceBlade.Mode.FLYING:
			var trail_x := box.position.x - 14.0 if dir > 0.0 else box.end.x + 8.0
			draw_rect(Rect2(trail_x, mid - 0.5, 6.0, 1.0), Palette.with_alpha(Palette.light, 0.4))
	var length := 9.0 * _player.sword.length
	SwordArt.draw(self, _player.sword.id, tip - Vector2(dir * length, 0.0), Vector2(dir, 0.0),
		Vector2.DOWN, length, brush.heated(flying, false))
	if blade.mode == PrinceBlade.Mode.LOOSE and fmod(_time, 0.5) < 0.08:
		draw_rect(Rect2(tip.x - (1.0 if dir > 0.0 else 0.0), mid - 1.5, 1.0, 3.0), Palette.light)


## What the chain blade comes back on, from his hand to where it is.
func _draw_chain(from: Vector2, to: Vector2, brush: SwordBrush) -> void:
	var links := int(from.distance_to(to) / 3.0)
	for i: int in links:
		var at := from.lerp(to, float(i) / links)
		at.y += sin(PI * float(i) / links) * 3.0
		draw_circle(at, 1.0, brush.ink)
		draw_circle(at, 0.55, brush.metal)
