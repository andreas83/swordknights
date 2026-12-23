class_name LooseHeads
extends RefCounted
## Heads are useful: one lying about in the Adventure can be kicked, and a
## kicked head holds a plate down for two seconds and rocks the guard it hits.
##
## Nobody is told. There is no button and no line of text: walk into one and
## it goes, run into one and it goes further, and a dive kick or a sweep sends
## it across the room. Stepped by Game once a playing frame, before anything in
## the level is met, so a plate sees the head where the prince sees it.
##
## ## May help, is never needed
##
## Heads come off at BRUTAL only (Gore), so a level must never want one. Three
## things keep that true. The proof is told nothing about them. A head does
## nothing at all until it is kicked, so a guard cut down beside a plate leaves
## the plate as he always did. And a head cannot latch a wire (Plate), so it can
## put no level into a state the proof has not walked. What it does to a foe is
## a sweep's blow: an opening, never a wound, and off a shield it only rings.
##
## The flight is Severed's own, worked out again from where the head lies.

## A foot sent `head` off. It still lies where it lay.
signal kicked(head: Severed)

## Frames before a head that has just come off, or just been kicked, can be
## kicked again: a runner dribbles it rather than carrying it on his toes.
const FRESH := 30
const AGAIN := 12
## Slower than this he steps over it: a crawl, or the end of a slide.
const NUDGE_FROM := 30.0
## What walking into one gives it: a share of his speed and a little over, so
## it leaves his foot, and how far it hops.
const TOE_SHARE := 1.35
const TOE_PUSH := 40.0
const TOE_LIFT := 0.9
## What a dive kick or a sweep gives it.
const BOOT := Vector2(250.0, -150.0)
## Slower than this a head rolls against a guard's boot and no more.
const HURTS_FROM := 60.0
## What it keeps, and how it hops, coming back off somebody.
const REBOUND := 0.35
const REBOUND_HOP := 80.0

var _game: Game


func _init(game: Game) -> void:
	_game = game


func step() -> void:
	for head: Severed in _game.blood.remains().pieces():
		if head.part != Severed.Part.HEAD or head.gone:
			continue
		if head.lies_still() and not _held_up(head):
			# The slab it lay on has gone from under it.
			_game.blood.send(head, Vector2.ZERO)
		var kick := _kick_for(head)
		if kick != Vector2.ZERO:
			boot(head, kick)
		elif head.live:
			_meet_foes(head)


## Sends `head` off at `velocity` as a foot does: it will hold a plate, and
## rock whoever it hits.
func boot(head: Severed, velocity: Vector2) -> void:
	kicked.emit(head)
	_game.blood.send(head, velocity)
	head.live = true
	head.weight = Severed.PRESS_FRAMES
	head.add_to_group(Severed.KICKED)
	GameAudio.cue(&"bonk", {"pitch": 1.3, "volume_db": -7.0})


## How the prince's feet send `head` this frame, or zero when they do not.
func _kick_for(head: Severed) -> Vector2:
	var prince := _game.player
	if not prince.is_alive() or head.age() < (AGAIN if head.dry else FRESH):
		return Vector2.ZERO
	var at := head.global_position
	var radius: float = Severed.RADIUS[Severed.Part.HEAD]
	var feet := prince.moves.strike_rect()
	if feet.has_area() and feet.intersects(head.rect()):
		return Vector2(BOOT.x * prince.facing, BOOT.y)
	var speed := absf(prince.velocity.x)
	if speed < NUDGE_FROM or not prince.is_grounded():
		return Vector2.ZERO
	if absf(at.y + radius - prince.position.y) > 4.0:
		return Vector2.ZERO
	var way := signf(prince.velocity.x)
	var ahead := (at.x - prince.position.x) * way
	if ahead < -1.0 or ahead > Tuning.BODY_WIDTH * 0.5 + radius:
		return Vector2.ZERO
	return Vector2(way * (speed * TOE_SHARE + TOE_PUSH), -speed * TOE_LIFT)


func _held_up(head: Severed) -> bool:
	var radius: float = Severed.RADIUS[Severed.Part.HEAD]
	var kind := _game.level.kind_at_world(head.global_position + Vector2(0.0, radius + 1.0))
	return kind == Tiles.Kind.SOLID or kind == Tiles.Kind.PLATFORM


## A kicked head against the foes. The first it reaches takes it, and it comes
## back off him and is only a head again.
func _meet_foes(head: Severed) -> void:
	var speed := head.velocity()
	if absf(speed.x) < HURTS_FROM:
		return
	for foe: Foe in Weight.foes(_game.entities()):
		if not head.rect().intersects(foe.hurt_rect()):
			continue
		var from_x := head.global_position.x - signf(speed.x) * Tuning.TILE
		if foe.strike(Foe.Blow.SWEEP, from_x) == Foe.Outcome.NONE:
			continue
		_game.ways.opened(foe, KillWays.Way.HEAD)
		head.live = false
		_game.blood.send(head, Vector2(-speed.x * REBOUND, -REBOUND_HOP))
		GameAudio.cue(&"bonk")
		_game.impact(foe.impact_point(), Flow.HURT_FRAMES, 1.2, 0.4)
		return
