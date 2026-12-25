class_name FighterArt
extends PlayerArt
## Dresses a duel Fighter in the prince's figure: the same stick on the same
## rig, in the seat's colour, posed from the fighter's own states.
##
## It used to draw the fighter as its hitboxes -- the body as the hurtbox, the
## sword as the blade rect -- on the argument that a duel is decided by where
## those rectangles are, so the art that shows them teaches the game. The
## argument survives; the rectangles do not. The blade is still drawn exactly
## where the simulation's blade rect is, at the stance's height and out to its
## reach, and the front hand is put on its hilt. What changed is that it is a
## sword held by a figure, not a grey box beside a red one. The body's figure
## is the prince's, which is 22 px tall like the hurtbox and folds to the
## duck and roll heights the fighter's tuning uses.
##
## `--hitboxes` in the user arguments draws the hurtbox and blade rect over the
## figure, which is how the alignment is checked rather than assumed.
##
## Nothing here is read by the simulation, and nothing here may enter a
## snapshot: it is presentation, and the checksum must never see it.

## Seat one keeps the crimson prince; seat two is sea-green, the colour that is
## player two's and nobody else's (docs/art-direction.md).
##
## The body is the seat's whatever look a player chose: the setter below runs
## after a look is put on (dress()) and again when the art binds to its
## fighter, so no outfit can stand in for a team colour. The head is the
## player's: the skin they chose is drawn on either seat, and only a head that
## is itself a side's colour -- the look's crimson, or no look at all -- is
## repainted in the seat's (wear_seat()). So a head is its own team's or no
## team's, never the other's, whatever a wardrobe or a handshake asked for.
static var seat_cloth: Array[Color]:
	get:
		return [Palette.cloth, Palette.water_deep]
static var seat_cloth_dark: Array[Color]:
	get:
		return [Palette.cloth_dark, Palette.water_shade]

## Either side of the apex, in px/s, over which the rise becomes the fall: six
## or seven frames of a held jump.
const APEX_BLEND := 130.0
## The figure's spring at a take-off, and at a landing at terminal speed. The
## prince's two (PlayerArt._on_jumped, _on_landed), a little less: the blade's
## height is what a duellist reads, and a deep bend would move the eye off it.
const TAKE_OFF_STRETCH := 0.14
const LANDING_SQUASH := -0.3
## Half a body, for the point of a sword that has gone through one.
const HALF_BODY := 4.0

static var show_hitboxes := OS.get_cmdline_user_args().has("--hitboxes")

var seat := 0:
	set(value):
		seat = value
		wear_seat(self, value)

## How this fighter died, while they lie there (DuelDeaths). Null is a plain
## topple, and everybody on their feet.
var death: DuelDeath
## What the hazard it died on is doing (DuelDeaths.ground).
var ground := Callable()
## Whether the sword on the floor is drawn there: not while it is in somebody.
var draws_loose := true
## The share of a frame the picture is behind the match, and the way back to
## where the loose sword was. Both nothing at full speed (MatchGlide).
var behind := 0.0
var blade_back := Vector2.ZERO
## The frame of a thrust to draw in place of what the fighter is doing, and its stance;
## 0 for none, which is always but for a thrust heard of late online (LateThrust).
var swing := 0
var swing_stance: int = DuelTuning.Stance.MID

var _fighter: Fighter
## The spark of the last clash: where, in this node's space, and seconds left.
var _spark_at := Vector2.ZERO
var _spark := 0.0
## The roll's dust, the clash's sparks and the dive kick's thud (DuelImpacts),
## and the state last seen, so a landing is told apart from a state that stays.
var _impacts := DuelImpacts.new()
var _seen_state := -1
## The frame of the airborne spell (Fighter.state_frame) a running jump left
## the floor on, or -1 while this spell does not flip; and whether the last
## look was at a take-off, so one take-off is settled once. Kept as the
## adventure's art keeps `_flipping`: see _flip() and _see_take_off().
var _flip_from := -1
var _taking_off := false
## The jump's own weight: when it left the floor and when it came down, and
## where the figure stood last look, so the dust it raised can stay there.
var _watch := JumpWatch.new()
var _stood := Vector2.INF


## Puts seat `which`'s colour on a figure that is already in its look: all of
## the body, and a head that is a side's colour and not a skin
## (StickCostume.team_head). Static and for any PlayerArt, because the
## wardrobe's preview is no fighter and has to show what a duel will draw; one
## rule, so the two cannot come apart (tests/unit/test_wardrobe_screen.gd).
static func wear_seat(art: PlayerArt, which: int) -> void:
	var team := absi(which) % 2
	art.cloth = seat_cloth[team]
	art.cloth_dark = seat_cloth_dark[team]
	var stick := art.costume as StickCostume
	if stick != null and stick.team_head:
		stick.head_lit = art.cloth
		stick.head_shade = art.cloth_dark


## Attaches the art to a fighter, in `look` if one is given (the prince in the
## seat's colours if not). The match may call this, or the scene may carry a
## FighterArt child and set `seat` -- neither changes the simulation: a look is
## a costume and its colours, read by nothing but _draw().
static func dress(fighter: Fighter, which: int, look: CharacterLook = null) -> FighterArt:
	var art := fighter.get_node_or_null("FighterArt") as FighterArt
	if art == null:
		art = FighterArt.new()
		art.name = "FighterArt"
		fighter.add_child(art)
	if look != null:
		look.dress(art)
	# Last, so the seat's colour wins over the look's outfit and its crimson.
	art.seat = which
	return art


## --- the body ---------------------------------------------------------------

func _bind() -> bool:
	_fighter = get_parent() as Fighter
	if _fighter == null:
		return false
	z_index = 1
	seat = seat
	# `died` is the one fighter signal that rings through a replay, because the
	# match's bookkeeping hangs on it. The flash does not: a figure that flashed
	# once per correction would be telling the player about the network.
	_fighter.died.connect(func(_v: int, _k: int) -> void:
		if not _fighter.replaying:
			_impacts.death_burst(Vector2.ZERO)
			_on_died())
	_fighter.disarmed.connect(func(_v: int, _b: int) -> void: _on_hurt(0))
	_fighter.clashed.connect(func(_at: Vector2) -> void: _on_clashed())
	_fighter.knocked_down.connect(func(_v: int) -> void:
		_kick(-0.3)
		_impacts.hit_burst(Vector2.ZERO))
	_fighter.caught.connect(func(_by: int, _from: int) -> void: _kick(-0.22))
	return true


func _has_body() -> bool:
	return _fighter != null


func _body_facing() -> int:
	return _fighter.facing


func _speed_share() -> float:
	return absf(_fighter.velocity.x) / _fighter.tuning.run_speed


func _skip_frame() -> bool:
	return false


## The blade is the read. Whenever it is up it is drawn over the body, and so
## is a blade just caught, which is held up before the face to be seen.
func _blade_in_front() -> bool:
	return _blade_shown() or _fighter.state == Fighter.State.CATCH or DuelExecution.is_at_it(_fighter)


func _show_grip() -> bool:
	return false


func _grounded() -> bool:
	if _fighter.state == Fighter.State.DEAD:
		return death == null or not death.aloft()
	return _fighter.grounded


func _kick(amount: float) -> void:
	_impulse = amount
	_impulse_t = 0.0


## Blades met: a parry or a clash. The figure rocks, and the spark is struck
## where this fighter's blade is -- at the shins for a LOW parry -- so the height
## that turned the thrust is the height that lights up.
func _on_clashed() -> void:
	_kick(0.16)
	_spark_at = blade_tip
	_spark = SPARK_TIME
	_impacts.clash_spray(blade_tip)


## --- poses ------------------------------------------------------------------

func _posture() -> Dictionary:
	var f := _fighter
	var t := age()
	if swing > 0:
		return _lunge()
	match f.state:
		Fighter.State.IDLE, Fighter.State.DUCKING:
			return _ducked_pose() if _is_ducked() else _guard()
		Fighter.State.RUNNING:
			return _ducked_pose() if _is_ducked() else _run(t)
		Fighter.State.JUMPING:
			return _flip(_in_the_air())
		Fighter.State.THRUSTING:
			return _lunge()
		Fighter.State.ROLLING, Fighter.State.RISING:
			if f.state == Fighter.State.RISING and f.posture() == DuelTuning.DUCKED:
				return _ducked_pose()
			return _roll_pose()
		Fighter.State.DIVEKICK:
			return _dive_pose()
		Fighter.State.DISARMED:
			return _reel(t)
		Fighter.State.SWEEP:
			return _sweep()
		Fighter.State.POUND:
			return _pound()
		Fighter.State.DOWNED:
			return _downed()
		Fighter.State.SNATCH:
			return _snatch()
		Fighter.State.CATCH:
			return _catch()
		Fighter.State.EXECUTE:
			return _pose(ExecutionPoses.stroke(f.stance, t * 60.0,
				f.tuning.execute_blow(f.stance), f.tuning.execute_frames))
		Fighter.State.REVERSAL:
			return _pose(ExecutionPoses.stroke(f.stance, t * 60.0,
				f.tuning.reversal_blow, f.tuning.reversal_frames))
		Fighter.State.SEIZED:
			return _pose(ExecutionPoses.held(f.stance, t * 60.0, f.escape_spent))
		Fighter.State.POMMEL:
			return _pose(TrickPoses.unscrew(t * 60.0, f.tuning))
		Fighter.State.STAGGER:
			return _pose(TrickPoses.struck(t * 60.0, float(f.tuning.stagger_frames)))
		Fighter.State.SQUASHED:
			return TrickPoses.trodden(_ducked_pose(), t * 60.0, float(f.tuning.squash_frames))
		Fighter.State.DEAD:
			return _dead(t)
	return _guard()


## Seconds into the state, between two frames of a slowed match included.
func age() -> float:
	return maxf(0.0, float(_fighter.state_frame) - behind) / 60.0


func _dead(t: float) -> Dictionary:
	var how := death.pose(t, lost) if death != null else {}
	return super._dead(t) if how.is_empty() else _pose(how)


## Puts the figure where its death has it; `glide` where it has nothing to say.
func lay_out(glide: Vector2) -> void:
	if death == null or _fighter.state != Fighter.State.DEAD:
		return
	var at := death.place(age(), float(ground.call(death)) if ground.is_valid() else INF)
	position = at - _fighter.position if at.is_finite() else glide


func _is_ducked() -> bool:
	return _fighter.is_free() and _fighter.posture() == DuelTuning.DUCKED


## The guard at each height, as a pose. The stance is the whole game, so each
## height has a body of its own and not only a blade at another height: a
## player has to know which guard they are in from the corner of an eye, on a
## phone, while the other fighter is the thing being watched.
##
## MID is the square stance the guard always had. HIGH stands the fighter back
## on the heels with the free hand in front of the chest. LOW is the one that
## had to be unmistakable, and the one that was not: the old LOW was MID with
## the blade seven pixels lower, which at phone scale is a blade at the knee of
## the same figure, and the duck -- folded, with the same blade at the same
## knee -- was the only other picture with a low blade in it. So LOW stands
## taller than either (no squash at all), plants the feet wide, looks down the
## blade, and throws the free arm up and back, the fencer's counterweight: a
## silhouette no other state has. The blade itself is drawn pointing down at
## the other's shins (_blade_line()), the duck carries none (_ducked_pose()),
## and docs/fighter-poses.png shows the three heights and the duck side by
## side. A table, so a pose viewer can read the heights as data.
const GUARDS := {
	DuelTuning.Stance.HIGH: {
		"squash": 0.99,
		"lean": 0.3,
		"stance": 1.3,
		"knee": -0.4,
		"shadow_spread": 0.6,
		"arm_b": 0.5, "arm_b_len": 4.6,
	},
	DuelTuning.Stance.MID: {
		"squash": 0.98,
		"lean": 0.9,
		"stance": 1.5,
		"knee": -0.6,
		"shadow_spread": 0.8,
		"arm_b": 1.65, "arm_b_len": 5.4,
	},
	DuelTuning.Stance.LOW: {
		"squash": 1.0,
		"lean": 0.2,
		"stance": 2.6,
		"knee": -1.0,
		"shadow_spread": 1.6,
		"arm_b": -2.7, "arm_b_len": 6.8,
	},
}

## How far the blade's point drops (positive) or climbs from its hilt, as a
## share of the band's height, at each stance: HIGH points up, MID is level,
## LOW points down. The line stays inside the simulation's blade rect at every
## height, so what is drawn is still what parries.
const BLADE_SLOPE := {
	DuelTuning.Stance.HIGH: -0.75,
	DuelTuning.Stance.MID: 0.0,
	DuelTuning.Stance.LOW: 0.75,
}

## How long the spark of two blades meeting burns, in seconds, and how wide
## it bursts, in px. Presentation: a clock of this node's, never the match's.
const SPARK_TIME := 0.22
const SPARK_SIZE := 5.0


## The fighter's guard at the stance it holds (GUARDS), breathing.
func _guard() -> Dictionary:
	var breath := sin(_time * 2.4)
	var guard: Dictionary = GUARDS.get(_fighter.stance, GUARDS[DuelTuning.Stance.MID])
	var pose := guard.duplicate()
	pose["squash"] = float(guard["squash"]) + breath * 0.012
	pose["bob"] = breath * 0.2
	return _pose(pose)


## Up out of a roll: unfolding from the crouch to the guard over the recovery
## frames, the sword arm still low. The hurtbox is already standing height --
## that is the price of the roll -- so the figure is drawn standing, a little
## bowed, and the blade is not drawn up because it is not up.
## The fighter's duck folds the body down to its duck height, head and all
## intact, which is the prince's crouch at the fighter's own numbers.
##
## The sword is pulled in, point up behind the shoulder, and not drawn along
## the blade rect: a duck parries nothing (it is the matrix's fourth column,
## which every LOW thrust kills), and a blade drawn low and forward from a
## crouch was the LOW guard's picture on a smaller body -- the two read as one
## state at phone scale. _blade_local() hides the rect while ducked.
func _ducked_pose() -> Dictionary:
	var tuning := _fighter.tuning
	return _pose({
		"sink": tuning.body_height - tuning.duck_height,
		"lean": 1.2,
		"stance": 1.6,
		"knee": -1.2,
		"shadow_spread": 2.0,
		"arm_a": 0.6, "arm_a_len": 4.0,
		"arm_b": 1.3, "arm_b_len": 4.8,
		"blade": -2.2, "blade_len": 8.0,
	})


## The jump's stretch turning into the drop's reach across the top of the arc,
## by the vertical speed: a pure function of the state, so a replay draws it the
## same. The two poses used to change places on the one frame the speed did.
func _in_the_air() -> Dictionary:
	var t := smoothstep(-APEX_BLEND, APEX_BLEND, _fighter.velocity.y)
	var up := _jump()
	var down := _drop()
	var out := down if t >= 0.5 else up
	for key: String in up:
		# A blade angle of INF is "no blade", which has no halfway.
		if is_finite(float(up[key])) and is_finite(float(down[key])):
			out[key] = lerpf(float(up[key]), float(down[key]), t)
	return out


## Coming down: legs reaching for the floor, cloth streaming up.
func _drop() -> Dictionary:
	return _pose({
		"squash": 1.04,
		"lean": 1.0,
		"stride": 1.2,
		"knee": 1.6,
		"stance": 0.9,
		"arm_b": 1.0, "arm_b_len": 6.0,
	})


## The body behind a thrust at each height, at its furthest. The blade is the same rect three
## times over, so the three are told apart by who is holding it: up on the toes behind a HIGH
## one, square and long behind a MID one, down over the front knee behind a LOW one. Drawing
## only, as the guards are (GUARDS).
const LUNGES := {
	DuelTuning.Stance.HIGH: {"squash": 1.03, "sink": 0.0, "lean": 4.6, "hips": 1.4,
		"stride": 2.8, "stance": 1.1, "knee": -0.2, "arm_b": 2.2, "arm_b_len": 6.4},
	DuelTuning.Stance.MID: {"squash": 0.97, "sink": 1.6, "lean": 4.6, "hips": 1.8,
		"stride": 4.6, "stance": 1.5, "knee": -1.0, "arm_b": 2.8, "arm_b_len": 6.8},
	DuelTuning.Stance.LOW: {"squash": 0.95, "sink": 3.4, "lean": 4.2, "hips": 1.0,
		"stride": 5.4, "stance": 1.8, "knee": -1.6, "arm_b": -2.7, "arm_b_len": 6.8},
}


## The thrust. Everything goes forward at once on the live frames -- front foot, hips,
## shoulders, head, the free arm flung out behind -- and comes back over the recovery, so the
## commitment is visible: a fighter still leaning in is a fighter that missed. It comes back
## late and then quickly, the body first and the point falling away under it.
func _lunge() -> Dictionary:
	var tuning := _fighter.tuning
	var frame := swing if swing > 0 else _fighter.state_frame
	var live := frame <= tuning.thrust_active
	var back := 0.0 if live else float(frame - tuning.thrust_active) \
		/ float(maxi(1, tuning.thrust_frames - tuning.thrust_active))
	var reach := 1.0 - smoothstep(0.0, 1.0, back)
	var far: Dictionary = LUNGES.get(_drawn_stance(), LUNGES[DuelTuning.Stance.MID])
	# Recovery: the blade is no longer up, so _draw_weapon() falls back to an angle of the
	# pose -- point lowered and forward, the arm still out. A fighter who missed has to be
	# SEEN to be open, and an empty hand would hide it.
	var pose := {"shadow_spread": 1.2, "head_push": 0.8 * reach,
		"arm_a": lerpf(0.75, 0.25, reach), "arm_a_len": lerpf(5.6, 7.0, reach),
		"blade": 0.2 + 0.75 * sin(back * PI * 0.5), "blade_len": 9.0}
	var guard: Dictionary = GUARDS.get(_drawn_stance(), GUARDS[DuelTuning.Stance.MID])
	for field: String in far:
		var rest := float(guard.get(field, 0.0))
		pose[field] = lerp_angle(rest, float(far[field]), reach) if field == "arm_b" \
			else lerpf(rest, float(far[field]), reach)
	return _pose(pose)


## A forward roll: head tucked, going over the shoulder.
##
## Folding the figure down to the roll's 7 px does not work: the head keeps its
## size by design, so a deep sink pushes the hips below the feet and the figure
## sinks through the floor. Pitching it forward does what a roll does -- the
## head goes forward and down, the back comes up -- and keeps everything above
## the ground and low, inside the roll's hurtbox height.
## The adventure's roll, drawn on the duel's clock. The tuck and the rise are
## the adventure's (MovePoses.roll), stretched over the frames the fighter
## spends in each, so the turn finishes exactly as the duel's roll ends. Only
## the drawing is the adventure's: the duel's timing and its 7 px hitbox are
## its own (DuelTuning), because the combat matrix is built on them.
func _roll_pose() -> Dictionary:
	var f := _fighter
	var tuning := f.tuning
	var t := 0.0
	if f.state == Fighter.State.ROLLING:
		t = float(f.state_frame) * Tuning.ROLL_TUCK / float(maxi(1, tuning.roll_frames))
	else:
		t = Tuning.ROLL_TUCK + float(f.state_frame) * Tuning.ROLL_RECOVER \
			/ float(maxi(1, tuning.roll_recover))
	return Acrobatics.flourish(_pose(MovePoses.roll(t)), Player.State.ROLL, t, 0.0, false)


## The adventure's running-jump flip (Acrobatics), on the duel's clock.
##
## The owner missed it in the duel, and it was there: read off the vertical
## speed, as the adventure reads it, where a duel jump is twice as quick and a
## tapped one is cut on its fifth frame -- the speed drops by two thirds in
## that frame, and the turn went from a quarter round to nearly done in it. A
## tap is most jumps on a phone, so the flip most jumps made was four frames
## of lean and a blink.
##
## So it is counted in frames from the take-off, and takes as long as the
## shortest hop is in the air (DuelTuning.hop_frames()): a tap turns once over
## and lands upright, and a held jump is round a little past its apex and
## comes down on its feet, as the adventure's is. A jump that lands sooner --
## up onto a ledge -- snaps the last of it, as every cut-off flourish does.
##
## Whether it flips is settled once, at the take-off (_see_take_off()), and no
## longer asked of every frame's speed: a thumb that let go of the stick in the
## air stopped the turn half way round, a standing jump steered forward began
## one in the middle, and a fighter running off a ledge started nearly upside
## down, because a fall from rest reads as the far end of a jump's speeds. The
## count is the fighter's own state_frame, which the snapshot carries, so a
## replay draws the same turn.
func _flip(pose: Dictionary) -> Dictionary:
	if _flip_from < 0:
		return pose
	var whole := float(maxi(1, _fighter.tuning.hop_frames() - 1))
	var gone := float(_fighter.state_frame - _flip_from) / whole
	return Acrobatics.turned(pose, TAU * smoothstep(0.0, 1.0, gone), Player.State.JUMP)


## Watches for the take-off, and settles there whether this jump flips: at
## Acrobatics.FLIP_FROM of a run along the ground, the adventure's rule.
##
## A watch and not a signal, because the fighter across the strip online is
## never seen to jump: its take-off arrives as state in a correction, already
## in the air. Read off the state, the turn is the same for either seat.
func _see_take_off() -> void:
	if not _has_body():
		return
	var f := _fighter
	var since := _frames_off_the_floor()
	if f.state != Fighter.State.JUMPING:
		_flip_from = -1
	elif since > 0 and not _taking_off:
		_flip_from = -1
		if _speed_share() >= Acrobatics.FLIP_FROM:
			_flip_from = f.state_frame - since + 1
	_taking_off = since > 0


## How many frames ago the fighter jumped, 1 on the frame it left the floor --
## off a coyote frame as much as off the stone -- and 0 once that can no
## longer be read, or if it never jumped.
##
## Read off the rise. For the frames a jump cannot yet be cut
## (DuelTuning.jump_min_hold) its speed is the take-off's less a whole number
## of frames of gravity, and nothing else in the duel moves a fighter upward
## at those speeds: stepping off an edge starts at rest and falls. So any look
## inside those frames finds the same take-off frame, which is what lets a
## display that drops one still see the jump, and a rewind into the middle of
## a jump -- from a frame already falling -- draw the turn it drew before
## instead of beginning another: outside those frames nothing is decided, and
## inside them the answer does not depend on which was seen.
func _frames_off_the_floor() -> int:
	var f := _fighter
	if f.state != Fighter.State.JUMPING or f.velocity.y >= 0.0:
		return 0
	var risen := (f.velocity.y + f.tuning.jump_speed) / (f.tuning.gravity * DuelRules.DT)
	var frames := roundi(risen)
	if frames < 1 or frames > maxi(1, f.tuning.jump_min_hold) or absf(risen - frames) > 0.01:
		return 0
	return frames


## The adventure's dive kick (MovePoses.dive_kick): heel first, and the front
## flip over the kick's first KICK_FLIP_TIME, on the same clock as the duel's
## own frames, since a dive kick has no fixed length in the duel.
func _dive_pose() -> Dictionary:
	var t := float(_fighter.state_frame) / 60.0
	return Acrobatics.flourish(_pose(MovePoses.dive_kick()), Player.State.DIVE_KICK, t, 0.0,
		false)


## The sword is gone: rocked back, hands open.
func _reel(t: float) -> Dictionary:
	var shake := sin(t * 40.0) * maxf(0.0, 0.2 - t) * 4.0
	return _pose({
		"lean": -1.4 + shake,
		"stance": 1.2,
		"arm_a": -0.5, "arm_a_len": 5.8,
		"arm_b": -0.2, "arm_b_len": 5.4,
	})


## One leg scything out along the floor in front.
##
## Only half crouched, on purpose: the sweep keeps the fighter's full-height
## hurtbox, so a figure folded down to duck height would show an empty space
## where a high thrust still kills. The leg goes low; the body stays where it
## can be hit.
func _sweep() -> Dictionary:
	return _pose({
		"sink": 3.0,
		"lean": -0.6,
		"stride": 10.0,
		"knee": -3.0,
		"stance": 0.6,
		"shadow_spread": 2.4,
		"arm_a": 2.0, "arm_a_len": 5.0,
		"arm_b": 2.4, "arm_b_len": 5.0,
	})


## Knocked down and sitting back, knees up, inside the small hurtbox a downed fighter
## has. Not the dead pose: a body laid out flat would reach far past the box,
## and a downed fighter is about to get up -- or be pounded.
func _downed() -> Dictionary:
	return _pose({
		# Folded down, then lifted so the hips stay on the floor rather than
		# in it.
		"sink": 8.0,
		"bob": -3.0,
		"squash": 0.74,
		"lean": -0.4,
		"tilt": -0.35,
		"stance": 0.6,
		"knee": 3.4,
		"arm_a": 2.6, "arm_a_len": 4.6,
		"arm_b": 2.9, "arm_b_len": 4.4,
		"blade": 3.3, "blade_len": 8.0,
		"glint": 0.3,
	})


## Knees driven straight down.
func _pound() -> Dictionary:
	return _pose({
		"squash": 0.86,
		"lean": 0.2,
		"stride": 0.4,
		"knee": 3.8,
		"stance": 0.5,
		"arm_a": -1.2, "arm_a_len": 5.8,
		"arm_b": -1.4, "arm_b_len": 5.6,
	})


## Both hands out in front of the chest, open, weight forward onto the front
## foot: the snatch. The hands sit inside the simulation's catch rect -- from
## the face down to the bottom of MID and a few pixels past the body -- so a
## blade seen arriving at them is a blade that will be caught. Over the
## recovery they sag and the body settles back, and a fighter still standing
## there with empty hands half-raised is SEEN to have snatched at nothing, as a
## missed thrust is.
func _snatch() -> Dictionary:
	var tuning := _fighter.tuning
	var frame := _fighter.state_frame
	var back := 0.0 if frame <= tuning.catch_window else float(frame - tuning.catch_window) \
		/ float(maxi(1, tuning.snatch_frames - tuning.catch_window))
	var reach := 1.0 - clampf(back, 0.0, 1.0)
	return _pose({
		"squash": 0.97,
		"lean": lerpf(0.2, 1.6, reach),
		"stride": lerpf(0.8, 2.2, reach),
		"stance": 1.5,
		"knee": -0.9,
		"shadow_spread": 1.2,
		"head_push": 0.4 * reach,
		"arm_a": lerpf(1.25, 0.2, reach), "arm_a_len": 6.6,
		"arm_b": lerpf(1.5, 0.35, reach), "arm_b_len": 6.2,
	})


## The catch: the blade pulled in and stood up point-first before the face, the
## body rocked back on its heels by the weight of it arriving, the edge flashing
## on the first frames. Held for catch_settle frames, which is exactly how long
## the simulation keeps the new blade out of play -- so the pose is the window.
func _catch() -> Dictionary:
	var tuning := _fighter.tuning
	var settle := float(_fighter.state_frame) / float(maxi(1, tuning.catch_settle))
	var jolt := 1.0 - clampf(settle, 0.0, 1.0)
	return _pose({
		"squash": 1.0 - 0.04 * jolt,
		"lean": lerpf(0.4, -1.2, jolt),
		"stance": 1.6,
		"knee": -0.7,
		"shadow_spread": 1.0,
		# The front hand where the blade was taken: up by the face for a HIGH
		# catch, before the chest for a MID one. The held stance is the height.
		"arm_a": -1.05 if _fighter.stance == DuelTuning.Stance.HIGH else -0.55,
		"arm_a_len": 5.0,
		"arm_b": 0.6, "arm_b_len": 4.8,
		"blade": -1.3, "blade_len": 9.0,
		"blade_hot": 1.0 if _fighter.state_frame <= 2 else 0.0,
	})


## --- the blade --------------------------------------------------------------

## Whether the sword is drawn at its full reach.
func _thrust_is_out() -> bool:
	return swing <= _fighter.tuning.thrust_active if swing > 0 else _fighter.is_attacking()


func _drawn_stance() -> int:
	return swing_stance if swing > 0 else _fighter.stance


## The simulation's blade rect in this node's space, or an empty rect; and the one it
## had, while a thrust heard of late is drawn.
func _blade_local() -> Rect2:
	if _is_ducked():
		return Rect2()
	var rect := _fighter.blade_rect()
	if swing > 0:
		var tuning := _fighter.tuning
		rect = tuning.blade_rect(_fighter.position, _fighter.facing, swing_stance,
			tuning.blade_reach) if _thrust_is_out() else Rect2()
	if rect.size == Vector2.ZERO:
		return rect
	return Rect2(rect.position - _fighter.position, rect.size)


func _blade_shown() -> bool:
	return _blade_local().size != Vector2.ZERO


## Puts the front hand on the hilt of the blade that is actually there.
func _rig(pose: Dictionary) -> void:
	super._rig(pose)
	var blade := _blade_local()
	if blade.size == Vector2.ZERO:
		return
	_hand_front = _hilt(blade)


func _hilt(blade: Rect2) -> Vector2:
	return _blade_line(blade)[0]


## Hilt and point of the held blade, inside its rect: from the body's edge to
## the reach, level at MID, climbing at HIGH and dropping at LOW by
## BLADE_SLOPE of the band. A pixel in from the rect's top and bottom, so the
## slant never pokes out of what the simulation parries with.
func _blade_line(blade: Rect2) -> PackedVector2Array:
	var near := blade.position.x if _fighter.facing > 0 else blade.end.x
	var far := blade.end.x if _fighter.facing > 0 else blade.position.x
	var mid := blade.position.y + blade.size.y * 0.5
	var slope := float(BLADE_SLOPE.get(_drawn_stance(), 0.0))
	var drop := maxf(0.0, blade.size.y * 0.5 - 1.0) * slope
	return PackedVector2Array([Vector2(near, mid - drop), Vector2(far, mid + drop)])


## The sword the simulation is holding up, drawn along its own rect: from the
## hilt at the body's edge to the tip at the reach, at the stance's height. When
## the blade is held but not up -- a roll, a dive, a recovery -- it is the
## prince's sword, carried along the pose's angle. When it is not held at all,
## it is not drawn here; _draw() draws it where it lies.
func _draw_weapon(pose: Dictionary) -> void:
	var blade := _blade_local()
	if blade.size == Vector2.ZERO:
		if _fighter.is_armed():
			super._draw_weapon(pose)
		else:
			blade_hot = 0.0
		return

	var line := _blade_line(blade)
	var hilt := line[0]
	var tip := line[1]
	var dir := (tip - hilt).normalized()
	var side := Vector2(-dir.y, dir.x)
	var thick := clampf(blade.size.y * 0.5, 1.0, 1.8)
	var hot := _thrust_is_out()
	blade_tip = tip
	blade_hot = 1.0 if hot else 0.0

	var shoulder := tip - dir * 2.4
	draw_colored_polygon(PackedVector2Array([
		hilt - side * thick * 0.5, shoulder - side * thick * 0.5, tip,
		shoulder + side * thick * 0.5, hilt + side * thick * 0.5,
	]), Palette.steel)
	# The edge the sun catches: the top of the blade, gold on a live thrust,
	# and pale on a held guard, so the line reads against a night sky too.
	var edge := -side if side.y > 0.0 else side
	var lit := Palette.light_soft if hot else Palette.with_alpha(Palette.paper, 0.55)
	draw_colored_polygon(PackedVector2Array([
		hilt + edge * thick * 0.5, shoulder + edge * thick * 0.5,
		shoulder + edge * (thick * 0.5 - 0.6), hilt + edge * (thick * 0.5 - 0.6),
	]), lit)
	# Crossguard, square to the blade, so the stance's height reads even at rest.
	var cross := side * 2.2
	draw_colored_polygon(PackedVector2Array([
		hilt + cross - dir * 0.7, hilt + cross + dir * 0.7,
		hilt - cross + dir * 0.7, hilt - cross - dir * 0.7,
	]), Palette.light_warm)


## --- drawing ----------------------------------------------------------------

func _draw() -> void:
	if not _has_body():
		return
	super._draw()
	_impacts.draw(self)
	_draw_spark()
	_draw_open_hands()
	_draw_glint()
	_draw_trick()
	_draw_loose()
	_draw_stuck()
	if show_hitboxes:
		_draw_hitboxes()


func _process(delta: float) -> void:
	super._process(delta)
	if _fighter != null and _fighter.state != Fighter.State.DEAD:
		lost = Severed.Part.NONE # back on their feet, and on both of them
		death = null
	_spark = maxf(0.0, _spark - delta)
	_impacts.step(delta)
	_see_take_off()
	_see_jump()
	_see_landings()
	_see_thrust()


## Where the tip was last frame, while a thrust is being made, so each frame's
## movement of the blade can be drawn as a stroke. Presentation only.
var _tip_last := Vector2.ZERO
var _tip_live := false


func _see_thrust() -> void:
	if not _has_body() or _fighter.replaying:
		_tip_live = false
		return
	if _fighter.state != Fighter.State.THRUSTING and swing == 0:
		_tip_live = false
		return
	if _tip_live and _tip_last.distance_to(blade_tip) > 0.05:
		_impacts.trail(_tip_last, blade_tip)
	_tip_last = blade_tip
	_tip_live = true


## Gives a jump its weight: a stretch and a puff behind as it leaves the floor,
## bent knees and dust as it comes down.
func _see_jump() -> void:
	if not _has_body():
		return
	if _stood.is_finite():
		_impacts.carry(_fighter.position - _stood)
	_stood = _fighter.position
	match _watch.look(_fighter):
		JumpWatch.Beat.TOOK_OFF:
			_kick(TAKE_OFF_STRETCH)
			_impacts.take_off(Vector2.ZERO, _fighter.facing)
		JumpWatch.Beat.LANDED:
			_kick(LANDING_SQUASH * _watch.weight)
			_impacts.jump_landing(Vector2.ZERO, _watch.weight)


## Watches the body's state for the two landings that throw up dust, and calls
## for it once, on the frame the state changes. Presentation only: a rolled-back
## or replayed frame is not shown again, because nothing reads this back.
func _see_landings() -> void:
	if not _has_body():
		return
	var now := int(_fighter.state)
	if _seen_state != -1 and not _fighter.replaying:
		if _seen_state == Fighter.State.ROLLING and now == Fighter.State.RISING:
			_impacts.roll_landing(Vector2.ZERO)
		elif _seen_state == Fighter.State.DIVEKICK and _fighter.grounded:
			_impacts.dive_impact(Vector2.ZERO)
	_seen_state = now


## A four-pointed star of light where the blades met, bursting and fading over
## SPARK_TIME. Drawn over the figure: it is the read, not scenery.
func _draw_spark() -> void:
	if _spark <= 0.0:
		return
	var age := 1.0 - _spark / SPARK_TIME
	var size := SPARK_SIZE * (0.5 + age * 0.7)
	var alpha := clampf(1.2 - age, 0.0, 1.0)
	var hot := Palette.with_alpha(Palette.light_soft, alpha)
	var core := Palette.with_alpha(Palette.paper, alpha)
	for ray: Vector2 in [Vector2(1, 0), Vector2(0, 1), Vector2(0.7, 0.7), Vector2(0.7, -0.7)]:
		var straight := absf(ray.x) < 0.01 or absf(ray.y) < 0.01
		var length := size if straight else size * 0.6
		draw_line(_spark_at - ray * length, _spark_at + ray * length, hot, 1.0)
	draw_circle(_spark_at, 1.3 * (1.0 - age * 0.5), core)


## Two open palms on the live frames of a snatch, fingers up: the read that the
## hands are ready, and the one thing that tells a snatch from a reel at a
## glance. Gone the frame the window closes, as the catch rect is.
func _draw_open_hands() -> void:
	if not _fighter.hands_open():
		return
	for hand: Vector2 in [_hand_back, _hand_front]:
		draw_rect(Rect2(hand.x - 0.9, hand.y - 2.2, 1.8, 2.8), _c(ink))
		draw_rect(Rect2(hand.x - 0.9, hand.y - 2.2, 1.8, 0.7), Palette.light_soft)


## When to jump, for whoever is under the sword; and a wink at the point while
## there is somebody in reach to be put there, or in the hand that would take
## theirs.
func _draw_glint() -> void:
	if _fighter.state == Fighter.State.EXECUTE:
		var hilt := _hand_front.lerp(blade_tip, 0.1)
		ExecutionPoses.draw_glint(self, hilt, blade_tip, ExecutionPoses.glint_at(
			_fighter.tuning, _fighter.stance, age() * 60.0))
	elif _fighter.prey and _fighter.is_free():
		var at := blade_tip if _blade_shown() else _hand_front
		draw_circle(at, 1.2 + 0.6 * sin(_time * 14.0), Palette.paper)


func _draw_trick() -> void:
	var frame := age() * 60.0
	TrickPoses.draw_pommel(self, _fighter, frame)
	if _fighter.state == Fighter.State.STAGGER:
		TrickPoses.draw_stars(self, _head, frame, float(_fighter.tuning.stagger_frames))


## A sword that is not in a hand: flying, or on the floor. Drawn along the
## loose blade rect the simulation resolves pickups and hits against.
func _draw_loose() -> void:
	var blade := _fighter.blade
	if blade.is_held() or not draws_loose:
		return
	var rect := blade.rect(_fighter.tuning)
	var local := Rect2(rect.position - _fighter.position - position + blade_back, rect.size)
	var flying := blade.mode == DuelBlade.Mode.FLYING
	var mid := local.position.y + local.size.y * 0.5
	draw_rect(Rect2(local.position.x, mid - 0.7, local.size.x, 1.4),
		Palette.paper if flying else Palette.steel)
	draw_rect(Rect2(local.position.x, mid - 0.7, local.size.x, 0.5), Palette.steel_dark)
	var guard_x := local.position.x + local.size.x * (0.2 if blade.velocity.x >= 0.0 else 0.8)
	draw_rect(Rect2(guard_x - 0.6, mid - 1.8, 1.2, 3.6), Palette.light_warm)


## The sword that killed them, still in them: level through a body on a wall,
## its point in the stone, or upright out of one on its back, and quivering.
func _draw_stuck() -> void:
	if _fighter.state != Fighter.State.DEAD or death == null or not death.stuck:
		return
	var t := age()
	var long := _fighter.tuning.blade_length
	var shake := exp(-t * 4.0) * sin(t * 70.0) * 0.14
	if death.cause == DuelDeath.Cause.PINNED:
		var tip := Vector2(HALF_BODY * death.blow, death.sword.y - death.at.y)
		_draw_sword(tip, Vector2(-death.blow, 0.0).rotated(shake), long + 2.0)
	else:
		# Level while it has them in the air, upright once they are on their back.
		var down := smoothstep(0.0, DuelDeath.THROWN_FOR, t)
		var flying := Vector2(HALF_BODY * death.blow, death.sword.y - death.at.y)
		var lying := Vector2(DuelDeath.CHEST * death.blow, -1.5)
		var angle := lerpf(0.0, 1.39, down) * death.blow + shake * down
		_draw_sword(flying.lerp(lying, down), Vector2(-death.blow, 0.0).rotated(angle), long)


## A sword from its point to its pommel, along `dir`.
func _draw_sword(tip: Vector2, dir: Vector2, long: float) -> void:
	var side := Vector2(-dir.y, dir.x)
	var hilt := tip + dir * (long - 3.0)
	draw_line(tip, hilt, Palette.steel, 1.6)
	draw_line(tip + side * 0.4, hilt + side * 0.4, Palette.paper, 0.6)
	draw_line(hilt, tip + dir * long, Palette.shadow_warm, 1.4)
	draw_line(hilt - side * 2.0, hilt + side * 2.0, Palette.light_warm, 1.2)


func _draw_hitboxes() -> void:
	var origin := _fighter.position
	var body := _fighter.hurt_rect()
	if body.size != Vector2.ZERO:
		draw_rect(Rect2(body.position - origin, body.size), Palette.paper, false, 0.5)
	var blade := _fighter.blade_rect()
	if blade.size != Vector2.ZERO:
		draw_rect(Rect2(blade.position - origin, blade.size), Palette.light, false, 0.5)
	var strike := _fighter.strike_rect()
	if strike.size != Vector2.ZERO:
		draw_rect(Rect2(strike.position - origin, strike.size), Palette.water, false, 0.5)
	var hands := _fighter.catch_rect()
	if hands.size != Vector2.ZERO:
		draw_rect(Rect2(hands.position - origin, hands.size), Palette.light_warm, false, 0.5)
