class_name GameReferee
extends RefCounted
## The referee of the adventure's fights: one foe, or one shot, against the
## prince, by the foe contract (scripts/entities/foe.gd).
##
## Its own file because Game was at the length a file is allowed (.gdlintrc),
## and this is the part of it that grows with the fighting: every new way to
## hit something, and every new thing a hit looks like, is a rule here. Game
## keeps what a level is -- its actors, its phases, its checkpoints -- and the
## one budget every impact is spent from (Game.impact()).
##
## Driven by the interaction pass: Game reads the prince into a Contact once a
## frame and each entity hands itself back through it, so nothing here runs on
## its own, and nothing here knows a foe by its kind.

var _game: Game
## The prince as this frame's pass sees him: Game's own, filled by it.
var _contact: Contact
## Foes the current swing has already reached, by instance id. Cleared when a
## new swing starts. See resolve_foe().
var _struck: Dictionary = {}
## This lie has been prodded: one guard in a troop is thorough.
var _prodded := false
## What the danger being resolved belongs to, by its registered kind: the cause
## of death, should it come to that (Obituaries).
var culprit := ""
## Whose danger that is, or null for a shot's: a cut turned aside opens him (KillWays).
var _fighting: Foe


func _init(game: Game, contact: Contact) -> void:
	_game = game
	_contact = contact


## A new swing, kick or sweep: every foe can be reached again.
func begin_swing() -> void:
	_struck.clear()


## One foe against the prince, through the foe contract. A dying foe is
## scenery and is skipped entirely; one that is alive hurts only through its
## dangers, and walking into it is free.
##
## The body and the blade are this frame's, as the pass began. Everything
## else is read from the prince as it is now, because a foe met earlier in
## the same pass may have changed it: a plunge that found one guard has
## already sprung him back, so the next is met by a falling prince, not a
## plunging one.
##
## A swing reaches a given foe once. The sword's rect is live for about eight
## frames and this runs on every one; a hit knocks a guard back about two
## pixels a frame, which does not clear a fourteen-pixel blade, so without
## `_struck` the next live frame hit him again and one swing took both hearts.
func resolve_foe(foe: Foe) -> void:
	var body := _contact.body
	foe.target_rect = body if _game.player.is_alive() else Rect2()
	_resolve_feigning(foe, body)
	foe.target_off_stone = _game.player.is_alive() and Owl.off_the_stone(_game.player)
	foe.target_armed = _game.player.moves.armed()
	if not foe.is_alive():
		return
	var id := foe.get_instance_id()
	_resolve_thrown(foe) # --- the duel's moves ---
	if _resolve_feet(foe, id): # --- the duel's moves ---
		return
	if _contact.has_blade() and not _struck.has(id) \
			and _contact.blade.intersects(foe.hurt_rect()):
		_struck[id] = true
		var plunging := _game.player.is_plunging()
		var blow := Foe.Blow.PLUNGE if plunging else Foe.Blow.SWORD
		var outcome := _game.ways.land(foe, blow, _game.player.global_position.x)
		if outcome == Foe.Outcome.BLOCKED and not plunging and _game.player.sword.breaks \
				and foe is Bastion:
			(foe as Bastion).break_shield()
			outcome = Foe.Outcome.STAGGERED
		if plunging:
			_plunge_hit(foe, outcome)
		else:
			_sword_hit(foe, outcome)
		return
	# A falling player lands on the foe instead of taking the hit.
	var stomping := (
		body.intersects(foe.bounds())
		and _game.player.velocity.y > 40.0
		and body.position.y + body.size.y - foe.bounds().position.y < 10.0
	)
	if stomping:
		var outcome := _game.ways.land(foe, Foe.Blow.STOMP, _game.player.global_position.x)
		if outcome != Foe.Outcome.NONE:
			_stomp_hit(foe, outcome)
			return
	if foe.is_dangerous() and not foe.on_strike:
		culprit = foe.post.get_slice("@", 0)
		for danger: FoeDanger in foe.dangers():
			_fighting = foe
			if resolve_danger(danger, body):
				break
		_fighting = null


## --- playing dead --- A foe who is taken in has nobody to fight, and a body
## on the floor to be curious about until one of them has been.
func _resolve_feigning(foe: Foe, body: Rect2) -> void:
	foe.lying_rect = Rect2()
	if not PrinceFeign.is_feigning(_game.player):
		_prodded = false
		return
	if not foe.is_fooled():
		return
	foe.target_rect = Rect2()
	_prodded = _prodded or foe.is_prodding()
	if not _prodded:
		foe.lying_rect = body


## One danger against the prince's body. True when it touched him, whatever
## came of it: a foe hurts once a frame.
func resolve_danger(danger: FoeDanger, body: Rect2) -> bool:
	if not body.intersects(danger.rect):
		return false
	if danger.can_be_parried() and _game.player.deflect(danger.from_x) and danger.parried():
		_on_parried(danger)
		if _fighting != null:
			_game.ways.opened(_fighting, KillWays.Way.RIPOSTE)
			_game.rules.parried(_fighting)
	elif danger.evadable and _game.player.evades(danger.from_x):
		# The backstep: the cut goes by in front of him. Nothing happens
		# to either of them -- the guard's own cut is its sound, and the
		# missing hit is the read. No riposte, no reel: see Player.evades().
		pass
	elif danger.rollable and _game.player.moves.rolling_under():
		# --- the duel's moves --- the roll: under it, from either side.
		pass
	elif danger.damage <= 0:
		# A shove: thrown back and staggered, no heart and no grace, so a
		# shield is a wall even to a prince who was just hit (FoeDanger).
		var shoved := danger.push != Vector2.ZERO \
			and _game.player.shove(danger.push, danger.from_x, danger.stagger)
		if shoved and danger.takes.is_valid() and _game.player.moves.armed():
			danger.takes.call(_game.player.moves.blade)
		danger.landed(shoved)
	else:
		danger.landed(_game.harm(danger.damage, danger.from_x))
	return true


## A foe's projectile in flight. Until a parry turns it, a danger to the
## prince; after, the prince's, and the first foe it meets takes it as a blow.
func resolve_shot(shot: FoeProjectile) -> void:
	if shot.is_spent():
		return
	if not shot.reflected:
		var danger := shot.danger()
		if danger != null and _game.player.is_alive():
			culprit = "shot"
			resolve_danger(danger, _contact.body)
		return
	for node: Node in _game.entities().get_children():
		var foe := node as Foe
		if foe == null or not foe.is_alive() or not shot.rect().intersects(foe.hurt_rect()):
			continue
		var outcome := _game.ways.land(foe, Foe.Blow.SHOT, shot.global_position.x - shot.velocity.x)
		outcome = _game.rules.returned(foe, outcome, shot.global_position.x - shot.velocity.x)
		_sword_hit(foe, outcome)
		shot.spend()
		return


## --- the duel's moves ---------------------------------------------------------
##
## The thrown sword in flight against one foe: the first it reaches takes it
## as Blow.THROWN from the side it flew in from, and it falls there. Presented
## as a sword's blow, because it is one -- a wound, or the clang off a shield.
func _resolve_thrown(foe: Foe) -> void:
	var blade := _game.player.moves.blade
	if blade.met == foe.get_instance_id():
		return
	if not blade.is_flying() or not blade.rect().intersects(foe.hurt_rect()):
		return
	var outcome := _game.ways.land(foe, Foe.Blow.THROWN, blade.strike_from_x())
	if outcome == Foe.Outcome.NONE:
		return
	blade.met = foe.get_instance_id()
	_game.player.moves.blade_struck()
	_sword_hit(foe, outcome)


## The feet against one foe: a dive kick's heel or a sweep's leg, once a kick
## per foe. True when they reached it, which takes the frame from the foe's
## dangers as a sword's blow does. A dive kick springs the prince back off
## whatever it reached, a wall included.
func _resolve_feet(foe: Foe, id: int) -> bool:
	var feet := _game.player.moves.strike_rect()
	if not feet.has_area() or _struck.has(id) or not feet.intersects(foe.hurt_rect()):
		return false
	_struck[id] = true
	var outcome := foe.strike(_game.player.moves.strike_blow(), _game.player.global_position.x)
	match outcome:
		Foe.Outcome.NONE:
			return false
		Foe.Outcome.BLOCKED:
			_on_blocked(foe)
		_:
			# The duel's knock-down voice: a body hit, not a blade in it.
			_game.ways.opened(foe, KillWays.Way.KICK)
			_game.rules.kicked(foe)
			GameAudio.cue(&"guard_hit", {"pitch": 0.85, "volume_db": -2.0})
			_game.impact(foe.impact_point(), Flow.HURT_FRAMES, 1.4, 0.5)
	_game.player.moves.rebound()
	return true


## A swing, an air slash or a sent-back shot met a foe.
func _sword_hit(foe: Foe, outcome: Foe.Outcome) -> void:
	match outcome:
		Foe.Outcome.NONE:
			pass
		Foe.Outcome.BLOCKED:
			_on_blocked(foe)
		_:
			GameAudio.cue(foe.wound_voice())
			# --- feel/flow (additive) ---
			_game.impact(foe.global_position, Flow.HIT_FRAMES, 1.9, 0.55)


## A falling prince landed on one. Heavier than the sword: the whole body is
## behind this one. He bounces either way; a foe that turned it takes no
## wound and makes the clang instead.
func _stomp_hit(foe: Foe, outcome: Foe.Outcome) -> void:
	if outcome == Foe.Outcome.BLOCKED:
		_on_blocked(foe)
	else:
		GameAudio.cue(foe.wound_voice(), {"pitch": 0.9})
		# --- feel/flow (additive) ---
		_game.impact(foe.global_position, Flow.STOMP_FRAMES, 2.6, 0.8)
	_game.player.velocity.y = -Realm.jump_speed * Tuning.STOMP_BOUNCE


## A plunge found a foe: the whole fall is behind this one, so it is the
## heaviest beat in the adventure -- the hitstop ceiling, the hardest shake
## short of a death, a full-weight settle, sparks at his helm -- and the prince
## springs back off him. The low wound sound under a stone thump, because the
## body arrived with the blade. A foe the plunge passed through (NONE) is not
## sprung from.
func _plunge_hit(foe: Foe, outcome: Foe.Outcome) -> void:
	match outcome:
		Foe.Outcome.NONE:
			return
		Foe.Outcome.BLOCKED:
			_on_blocked(foe)
		_:
			GameAudio.cue(foe.wound_voice(), {"pitch": 0.8})
			GameAudio.cue("land_hard", {"volume_db": -6.0})
			_game.impact(foe.impact_point(), Flow.PLUNGE_FRAMES, 2.8, 1.0)
	_game.player.rebound()


## Steel turned steel. A bright clang rather than the dull wound sound, a held
## frame on the contact, sparks where the blades met, and almost no camera: a
## parry is the prince standing his ground, and a frame that lurches says the
## opposite.
func _on_parried(danger: FoeDanger) -> void:
	GameAudio.cue("sword_hit", {"pitch": 1.35})
	var at := Vector2(
		(_game.player.global_position.x + danger.from_x) * 0.5, danger.rect.position.y)
	_game.impact(at, Flow.PARRY_FRAMES, 0.8, 0.7)


## The prince's blow was turned by the foe -- a shield, a guard up. The same
## clang a parry makes, a shade lower, and the smallest held beat: something
## resisted him, but nothing gave.
func _on_blocked(foe: Foe) -> void:
	GameAudio.cue("sword_hit", {"pitch": 1.1})
	_game.impact(foe.impact_point(), Flow.HURT_FRAMES, 0.6, 0.4)


## A plunge that met stone. The landing already thumps, dusts and settles at
## full weight; on top of it the point bites -- a low ring of steel, a shake
## and sparks at the point. No hitstop: that is for things that resist you,
## and the floor was simply there (docs/feel.md).
func plunge_landed() -> void:
	GameAudio.cue("sword_hit", {"pitch": 0.62, "volume_db": -3.0})
	_game.camera.shake(2.2, 0.22)
	var fx := PlayerFx.attach(_game.player)
	if fx != null and fx.is_inside_tree():
		fx.sword_hit(_game.player.global_position + Vector2(_game.player.facing * 2.0, 0.0), 0.45)
