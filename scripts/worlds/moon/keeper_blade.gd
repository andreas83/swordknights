class_name KeeperBlade
extends FoeProjectile
## The Keeper's blade, thrown: at chest height across the court, out of the picture, and in
## again on the other side a second later. Whoever is down is under it. A parry turns it, and
## then it is his no longer.

signal came_home()

const SPEED := 235.0
const HIGH := 18.0
const AWAY_TIME := 1.0

## Counting while it is out of the picture; negative while it is in it.
var away := -1.0
var been_round := false


static func make(feet: Vector2, side: int) -> KeeperBlade:
	var out := KeeperBlade.new()
	out.position = feet + Vector2(side * 14.0, -HIGH)
	out.velocity = Vector2(side * SPEED, 0.0)
	out.size = Vector2(16.0, 4.0)
	out.life = 30.0
	return out


func is_away() -> bool:
	return away >= 0.0


func danger() -> FoeDanger:
	return null if is_away() else super()


func way() -> int:
	return int(signf(velocity.x))


func _physics_process(delta: float) -> void:
	if is_spent():
		return
	queue_redraw()
	if is_away():
		away += delta
		if away >= AWAY_TIME * Assist.warning_scale():
			away = -1.0
			been_round = true
		return
	position.x += velocity.x * delta
	life -= delta
	if life <= 0.0:
		spend()
		return
	var wide := level.world_size().x if level != null else 1024.0
	if (position.x > wide + 20.0 and velocity.x > 0.0) or (position.x < -20.0 and velocity.x < 0.0):
		if reflected:
			spend()
			return
		position.x = -20.0 if velocity.x > 0.0 else wide + 20.0
		away = 0.0
	elif been_round and not reflected and is_instance_valid(source) \
			and (source.global_position.x - position.x) * velocity.x < 0.0 \
			and absf(source.global_position.x - position.x) < 30.0:
		came_home.emit()
		spend()


func _draw() -> void:
	if is_away():
		return
	# It turns as it goes, end over end.
	var turn := Vector2.from_angle(position.x * 0.075 * signf(velocity.x))
	draw_line(-turn * 11.0, turn * 11.0, Palette.ink, 5.0)
	draw_line(-turn * 10.0, turn * 10.0, Palette.paper, 2.4)
	draw_line(-turn * 5.0 + turn.orthogonal() * 4.0, -turn * 5.0 - turn.orthogonal() * 4.0,
		Palette.paper, 1.6)
