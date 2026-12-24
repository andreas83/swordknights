class_name PlayerArt
extends Node2D
## Poses the prince and puts the pose on a rig: a figure posed from the state
## machine rather than from a sprite sheet. What is drawn on the rig is its
## costume's (scripts/player/stick_costume.gd).
##
## There are no image assets on purpose, so the figure is flat Palette colour
## with hard edges — the concept art's language. The whole thing is 22 px tall
## on a 180 px viewport, which is the constraint that decides every number
## below: at that size a silhouette reads, an outline reads, and interior
## detail does not.
##
## ## How it is built
##
## `_posture()` turns (state, state_time) into a **pose**: a flat dictionary of
## named quantities — lean, sink, stride, the arms' angles and so on. The pose
## never contains coordinates. `_rig()` turns a pose into the handful of
## points the drawing needs (hip, waist, chest, shoulder, head, hands, feet),
## applying squash, lean, sink and the mirror for `facing` exactly once. The
## costume then strokes that rig and knows nothing about state.
##
## Adding a state means adding one case to `_posture()`. See docs/character.md.
##
## Three things are drawn here and not by the costume, because no figure may
## move them: the sword, which in a duel lies along the rect the simulation
## fights with; the grip on a ledge; and the contact shadow.
##
## ## Coordinates
##
## The parent's origin is at the character's FEET, so everything is drawn in
## negative Y. Poses are written in **forward space**: +x means "the way the
## character is facing", and `_rig()` mirrors it. The light, however, is fixed
## in the world — it comes from the left, the same direction the terrain atlas
## is lit from — so the lit plane is always the world-left side of the body
## regardless of which way the character faces.
##
## ## Secondary motion
##
## Pose is a pure function of (state, state_time, velocity, facing), which
## keeps a replay or a network peer drawing the same frames. What this node
## keeps beside it is small: `landed` / `jumped` kick a damped spring into
## `_squash_impulse()`, a hit burns the figure white for FLASH_TIME, a jump
## remembers whether it left the floor at a run (`_flipping`), and one pose
## eases into the next (PoseBlend). All of it is cosmetic and self-corrects
## within a few frames.

@export var cloth: Color = Palette.cloth
@export var cloth_dark: Color = Palette.cloth_dark
@export var ink: Color = Palette.ink

## What draws the figure on the rig. Never null: a rig with nothing to draw it
## is no figure, so a null is the stick.
var costume: Costume = StickCostume.new():
	set(value):
		costume = value if value != null else StickCostume.new()

## --- proportions -----------------------------------------------------------
##
## Pixels up from the feet at rest. Tall and thin: the head is a fifth of the
## height.

const HIP_Y := -9.0
const WAIST_Y := -12.2
const CHEST_Y := -15.4
const SHOULDER_Y := -17.0

## Half the height the head is given above the shoulder line. The costume
## draws the head; the rig only says where it is.
const HEAD_HH := 2.7
## Half the width of the contact shadow under a figure standing at rest.
const SHADOW_HW := 4.8

## --- secondary motion ------------------------------------------------------

const SQUASH_DECAY := 11.0
const SQUASH_RING := 26.0
const FLASH_TIME := 0.14 ## How long a hit burns the whole figure white.

## --- strokes ---------------------------------------------------------------

const SWOOSHES: Array[Player.State] = [Player.State.ATTACK, Player.State.AIR_SLASH]
## The states the end of a stroke is still seen in, on the way back to the guard.
const AFTER_A_STROKE: Array[Player.State] = [
	Player.State.IDLE, Player.State.WALK, Player.State.RUN, Player.State.CROUCH,
]
## How much of the stroke hangs in the air behind the blade, in seconds, and how finely
## it is posed.
const TRAIL := 0.075
const TRAIL_STEP := TRAIL / 20.0
## Less of an arc than this is a splinter and not a trail.
const SWOOSH_LEAST := 0.03
## The camera stands a little above him, so what turns past his near side is drawn lower.
const NEAR_SIDE := 0.3
## The last line above the floor a blade is drawn to.
const FLOOR_LINE := -0.4

## Where the blade's point is this frame, in this node's local space, and how
## hot the swing is. PlayerFx reads these for the trail, so the trail cannot
## drift away from the sword it is following.
var blade_tip := Vector2.ZERO
var blade_hot: float = 0.0
## FURY: the blade burns, in the hand and at rest (KillWays).
var furious := false
## What this body is missing. Only a dead duellist's ever is (DuelRemains).
var lost := Severed.Part.NONE

## --- idle -----------------------------------------------------------------
##
## The fidgets and bits the prince plays when left alone are IdleArt
## (scripts/player/idle_art.gd), a child of this node: it lays its pose over
## `_idle()` and draws its props over the figure. Null on any other body;
## nobody idles in a duel.
var idle_art: IdleArt

var _player: Player
var _time: float = 0.0

var _impulse: float = 0.0 ## Signed: negative squashes, positive stretches.
var _impulse_t: float = 1.0
var _flash: float = 0.0 ## How white the figure burns after a hit.
var _arc := PackedVector2Array() ## Hilt and point, a pair a step, of the stroke `_arc_of`.
var _arc_of := Vector3i.ZERO
## Whether this airborne spell began as a running jump, so an acrobatic figure
## flips through it (Acrobatics). Cosmetic, like the squash spring.
var _flipping := false
var _blend := PoseBlend.new() ## Eases poses between states; see pose_blend.gd.

# Scratch, filled by _rig() and read by the costume and the helpers below.
var _f: float = 1.0 ## facing as a float, the mirror multiplier
var _foot_y: float = 0.0
var _hip := Vector2.ZERO
var _waist := Vector2.ZERO
var _chest := Vector2.ZERO
var _shoulder := Vector2.ZERO
var _head := Vector2.ZERO
var _hand_front := Vector2.ZERO
var _hand_back := Vector2.ZERO
var _foot_front := Vector2.ZERO
var _foot_back := Vector2.ZERO
var _knee_front := Vector2.ZERO
var _knee_back := Vector2.ZERO
var _shadow_hw: float = 0.0


func _ready() -> void:
	_bind()


## --- the body this figure is drawn for -------------------------------------
##
## Everything this class reads from the character it dresses goes through the
## seven methods below, so another kind of character can wear the same figure.
## FighterArt overrides them to dress a duel Fighter; for the prince they read
## the Player exactly as this file always did.

## Finds the character and listens to it. False if there is nothing to dress.
func _bind() -> bool:
	_player = get_parent() as Player
	if _player == null:
		return false
	_player.landed.connect(_on_landed)
	_player.jumped.connect(_on_jumped)
	_player.hurt.connect(_on_hurt)
	_player.died.connect(_on_died)
	PlayerFx.attach(_player)
	LooseSwordArt.attach(_player) # --- the duel's moves --- the blade out of hand
	idle_art = IdleArt.attach(self, _player)
	return true


func _has_body() -> bool:
	return _player != null


func _body_facing() -> int:
	return _player.facing


## How fast the run cycle turns over, as a share of top speed.
func _speed_share() -> float:
	return absf(_player.velocity.x) / Tuning.RUN_SPEED


## True on frames the figure is not drawn at all: the invulnerability flicker.
func _skip_frame() -> bool:
	return _player.invulnerable > 0.0 and int(_time * 20.0) % 2 == 0


## Whether the blade is drawn in front of the body rather than behind it.
func _blade_in_front() -> bool:
	match _player.state:
		Player.State.PLUNGE_LAND, Player.State.PARRY, Player.State.BACKSTEP, \
		Player.State.THROW:
			return true
		_:
			return _player.is_striking()


func _show_grip() -> bool:
	return _player.is_hanging()


func _process(delta: float) -> void:
	_time += delta
	_impulse_t += delta
	_flash = maxf(0.0, _flash - delta / FLASH_TIME)
	_blend.tick(delta)
	if _player != null and _player.state != Player.State.JUMP \
			and _player.state != Player.State.FALL:
		_flipping = false
	queue_redraw()


func _on_landed(impact_speed: float) -> void:
	_impulse = -0.34 * Tuning.impact_weight(impact_speed)
	_impulse_t = 0.0


func _on_jumped() -> void:
	_impulse = 0.18
	_impulse_t = 0.0
	_flipping = _speed_share() >= Acrobatics.FLIP_FROM


func _on_hurt(_remaining_health: int) -> void:
	_flash = 1.0


func _on_died() -> void:
	_flash = 1.0


## Every plane of the figure goes through here, so a hit flash is exactly the
## character's own silhouette rather than a rectangle laid over it.
func _c(base: Color) -> Color:
	if _flash <= 0.0:
		return base
	return base.lerp(Palette.paper, _flash * 0.85)


## A damped ring, so a landing settles rather than snapping back.
func _squash_impulse() -> float:
	if _impulse_t > 0.7:
		return 0.0
	return _impulse * exp(-_impulse_t * SQUASH_DECAY) * cos(_impulse_t * SQUASH_RING)


## --- drawing ---------------------------------------------------------------

func _draw() -> void:
	if not _has_body():
		return
	# Invulnerability flicker: skip whole frames so the hit reads clearly.
	if _skip_frame():
		return

	var pose := _posture()
	if _player == null:
		pose = _blend.apply(-1, pose)
	else:
		pose = _blend.apply(_player.state, pose, _player.strokes.count, true)
	_draw_swoosh()
	_rig(pose)

	if _grounded():
		_draw_contact_shadow()
	# The far limbs, the body over them, the near arm over the body and the
	# head over everything.
	costume.draw_back(self, pose)
	costume.draw_leg(self, _knee_back, _foot_back, true)
	if lost == Severed.Part.LEG:
		Severed.stump(self, _hip)
	else:
		costume.draw_leg(self, _knee_front, _foot_front, false)
	if lost == Severed.Part.HALF:
		Severed.stump(self, _hip.lerp(_waist, 0.5), 3.4)
		return
	costume.draw_arm(self, _hand_back, true)
	# At rest the blade hangs behind the body; during a swing it comes round
	# in front of everything but the head.
	var swinging := _blade_in_front()
	if costume.has_hands():
		swinging = cos(float(pose["yaw"])) >= 0.0
	if not swinging:
		_draw_weapon(pose)
	costume.draw_body(self, pose)
	if lost == Severed.Part.ARM:
		Severed.stump(self, _shoulder)
	else:
		costume.draw_arm(self, _hand_front, false)
	if swinging:
		_draw_weapon(pose)
	if lost == Severed.Part.HEAD:
		Severed.stump(self, _shoulder + Vector2(0.0, -0.8))
	else:
		costume.draw_head(self, pose)
	if _show_grip() and not costume.has_hands():
		_draw_grip()


func _draw_contact_shadow() -> void:
	var w: float = _shadow_hw * 1.1
	draw_colored_polygon(PackedVector2Array([
		Vector2(-w, -0.4), Vector2(w, -0.4), Vector2(w * 0.8, 1.2), Vector2(-w * 0.8, 1.2),
	]), Palette.with_alpha(Palette.ink, 0.28))


## Where the elbow of the arm ending at `hand` bends: half way, and dropped a
## little, so a raised arm still reads as jointed. A costume bends its arms
## here, so a pose bends every figure's arm the same way.
func _elbow(hand: Vector2) -> Vector2:
	return _shoulder.lerp(hand, 0.5) + Vector2(0.0, 0.8)


## The sword lives in the front hand the whole time — held low along the
## forearm, swung on an arc during ATTACK.
func _draw_weapon(pose: Dictionary) -> void:
	# The blade turns with a flipping body, or the hand would leave it behind.
	var angle: float = float(pose["blade"]) + float(pose["spin"])
	blade_hot = float(pose["blade_hot"])
	if is_inf(angle):
		blade_hot = 0.0
		return
	var sword: Swords = _player.sword if _player != null else null
	var line := _sword_line(pose, angle)
	var hilt := line[0]
	var tip := line[1]
	var length := hilt.distance_to(tip)
	var dir := (tip - hilt) / length
	var side := Vector2(-dir.y, dir.x)
	blade_tip = tip
	if sword == null:
		_draw_steel(hilt, tip, dir, side)
		return
	if costume.draw_sword(self, sword.id, hilt, tip, blade_hot > 0.0):
		return
	SwordArt.draw(self, sword.id, hilt, dir, side * _f, length,
		costume.sword_brush().heated(blade_hot > 0.0, furious))


## Hilt and point of the sword in the hand of the rig as it stands. A body turning about
## its own height (`yaw`) shortens it, and so does the floor, for a stroke that says so.
func _sword_line(pose: Dictionary, angle: float) -> PackedVector2Array:
	var sword: Swords = _player.sword if _player != null else null
	var length: float = float(pose["blade_len"]) * (sword.length if sword != null else 1.0)
	var yaw := float(pose["yaw"])
	var dir := Vector2(cos(angle) * _f * cos(yaw),
		sin(angle) - sin(yaw) * cos(angle) * NEAR_SIDE)
	var hilt := _hand_front + dir.normalized() * 1.2
	var tip := hilt + dir * length
	if float(pose["skim"]) > 0.0 and tip.y > FLOOR_LINE and dir.y > 0.0:
		tip = hilt + dir * maxf((FLOOR_LINE - hilt.y) / dir.y, 3.0)
	if hilt.distance_squared_to(tip) < 4.0:
		tip = hilt + dir.normalized() * 2.0
	return PackedVector2Array([hilt, tip])


## What the blade has just been through, behind the figure: the last TRAIL of the stroke,
## posed and rigged a fraction of a frame at a time. A trail joined from the points the
## frames happened to land on was a slab with two corners, because a cut is over in four of
## them; this one is the arc, whatever the frame rate.
##
## The arc is kept while the stroke lasts and only its new end is posed, four or five steps
## a frame: posing all of it every time cost a millisecond, and this runs on phones.
func _draw_swoosh() -> void:
	if _player == null or not _player.moves.armed() or not _player.state in SWOOSHES:
		return
	var now := _player.state_time
	var start := StrokePoses.LIVE_FROM * Tuning.ATTACK_TIME * 0.8
	var from := maxf(start, now - TRAIL)
	var to := minf(now, StrokePoses.LIVE_TO * Tuning.ATTACK_TIME)
	if to - from < SWOOSH_LEAST:
		return
	var which := Vector3i(_player.strokes.count, _player.state * 100
		+ _player.strokes.shown(_player.state), _player.facing)
	if which != _arc_of or _arc.size() * 0.5 * TRAIL_STEP > to - start + TRAIL_STEP * 2.0:
		_arc_of = which
		_arc.clear()
	while start + _arc.size() * 0.5 * TRAIL_STEP <= to:
		_arc.append_array(_sword_at(start + _arc.size() * 0.5 * TRAIL_STEP))
	# It thins as it dies, or the last of it is a wedge standing beside the blade.
	var left := minf(1.0, pow((to - from) / (TRAIL * 0.8), 2.0))
	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	@warning_ignore("integer_division")
	var steps := _arc.size() / 2
	for i: int in range(ceili((from - start) / TRAIL_STEP), steps + 1):
		var t := minf(start + i * TRAIL_STEP, to)
		var line := _sword_at(to) if i == steps else _arc.slice(i * 2, i * 2 + 2)
		var fresh := clampf((t - from) / (to - from), 0.0, 1.0)
		var moved := -_player.velocity * (now - t)
		outer.append(line[1] + moved)
		inner.append(line[1] + moved
			- (line[1] - line[0]) * lerpf(0.08, 0.72, fresh * fresh) * left)
	if _player.strokes.shown(_player.state) in StrokePoses.POINTS:
		_straighten(outer, inner)
	costume.draw_swoosh(self, outer, inner)


## Hilt and point of the sword `t` seconds into the stroke he is in. Leaves the rig there.
func _sword_at(t: float) -> PackedVector2Array:
	var pose := _stroke_pose(_player.state, t)
	_rig(pose)
	return _sword_line(pose, float(pose["blade"]) + float(pose["spin"]))


## A thrust goes along its own blade, so what it leaves is no band but a line drawn out
## behind the point, as long as the way the point has come.
func _straighten(outer: PackedVector2Array, inner: PackedVector2Array) -> void:
	var last := outer.size() - 1
	var point := outer[last]
	var way := (point - inner[last]).normalized()
	var come := maxf(0.0, (point - outer[0]).dot(way))
	for i: int in last + 1:
		var fresh := float(i) / last
		var at := point - way * come * (1.0 - fresh)
		var half := way.orthogonal() * 1.3 * sin(fresh * PI * 0.8)
		outer[i] = at + half
		inner[i] = at - half


func _draw_steel(hilt: Vector2, tip: Vector2, dir: Vector2, side: Vector2) -> void:
	draw_colored_polygon(PackedVector2Array([
		hilt + side * 0.9, tip + side * 0.25, tip - side * 0.25, hilt - side * 0.9,
	]), Palette.light if furious else Palette.steel)
	draw_colored_polygon(PackedVector2Array([
		hilt + side * 0.9, tip + side * 0.25,
		tip, hilt + side * 0.1,
	]), Palette.light_soft if blade_hot > 0.0 or furious else Palette.steel_dark)
	# Crossguard.
	draw_colored_polygon(PackedVector2Array([
		hilt + side * 2.0 - dir * 0.5, hilt + side * 2.0 + dir * 0.5,
		hilt - side * 2.0 + dir * 0.5, hilt - side * 2.0 - dir * 0.5,
	]), Palette.light_warm)


## Knuckles on the ledge. Two hard blocks above the head are the whole read
## for a hang: nothing else in the game has them.
func _draw_grip() -> void:
	for hand: Vector2 in [_hand_front, _hand_back]:
		draw_rect(Rect2(hand.x - 1.4, hand.y - 1.3, 2.8, 2.3), _c(ink))
		draw_rect(Rect2(hand.x - 1.4, hand.y - 1.3, 2.8, 0.9), Palette.shadow_warm)


## --- the rig ---------------------------------------------------------------

## Turns a pose into points. Everything that depends on `facing`, `squash`,
## `lean` or `sink` happens exactly once, here.
func _rig(pose: Dictionary) -> void:
	_f = float(_body_facing())

	var squash: float = clampf(float(pose["squash"]) + _squash_impulse(), 0.55, 1.3)
	var width: float = clampf(1.0 / squash, 0.82, 1.28)
	var sink: float = float(pose["sink"])
	var bob: float = float(pose["bob"])
	var lean: float = float(pose["lean"])
	var tilt: float = float(pose["tilt"])

	_foot_y = float(pose["dangle"])
	# A figure pressed down, or planted wide, sits wider on the floor.
	_shadow_hw = (SHADOW_HW + float(pose["shadow_spread"])) * width

	# `sink` folds the body down without shrinking the head, which is what a
	# crouch or a dead hang actually does; `squash` scales the whole column.
	var hip_y := HIP_Y * squash + sink + bob
	var shoulder_y := SHOULDER_Y * squash + sink + bob
	_hip = _place(0.0, hip_y, lean, 0.25, tilt)
	_waist = _place(0.0, WAIST_Y * squash + sink + bob, lean, 0.45, tilt)
	_chest = _place(0.0, CHEST_Y * squash + sink + bob, lean, 0.8, tilt)
	_shoulder = _place(0.0, shoulder_y, lean, 1.0, tilt)

	# The head keeps its own size whatever the body does: at five pixels tall
	# it is the one part of the figure that must never deform.
	_head = _place(float(pose["head_push"]), shoulder_y - HEAD_HH * 0.85, lean, 1.15, tilt)

	_rig_limbs(pose, squash, tilt, lean)
	_shift_hips(float(pose["hips"]))
	_turn_round(float(pose["yaw"]))
	Acrobatics.turn(self, float(pose["spin"]))


func _rig_limbs(pose: Dictionary, squash: float, tilt: float, lean: float) -> void:
	var stride: float = float(pose["stride"])
	var stance: float = float(pose["stance"])
	var knee: float = float(pose["knee"])

	_foot_front = _place(stride + stance * 0.9, _foot_y, lean, 0.0, tilt)
	_foot_back = _place(-stride - stance * 0.9, _foot_y - maxf(0.0, -stride) * 0.25,
		lean, 0.0, tilt)
	_knee_front = _place(stride * 0.75 + 0.6, lerpf(_hip.y, _foot_y, 0.5) - knee,
		lean, 0.12, tilt)
	_knee_back = _place(-stride * 0.55 + 0.3, lerpf(_hip.y, _foot_y, 0.52), lean, 0.12, tilt)

	_hand_front = _hand(float(pose["arm_a"]), float(pose["arm_a_len"]), squash)
	_hand_back = _hand(float(pose["arm_b"]), float(pose["arm_b_len"]), squash)


## The weight carried over one foot or the other: the hips lead a lunge and hang back in a
## wind-up, and the legs and the small of the back go with them.
func _shift_hips(by: float) -> void:
	if is_zero_approx(by):
		return
	_hip.x += by * _f
	_waist.x += by * 0.7 * _f
	_chest.x += by * 0.25 * _f
	_knee_front.x += by * 0.5 * _f
	_knee_back.x += by * 0.5 * _f


## The whole rig turned about its own height, as a dancer turns: seen from the side that is
## every point drawn in towards the middle and out again on the other side.
func _turn_round(yaw: float) -> void:
	if is_zero_approx(yaw):
		return
	for field: StringName in Acrobatics.RIG_POINTS:
		var at: Vector2 = get(field)
		var off := (at.x - _waist.x) * cos(yaw)
		var deep := -(at.x - _waist.x) * _f * sin(yaw) * NEAR_SIDE * 0.4
		set(field, Vector2(_waist.x + off, at.y + deep))


func _hand(angle: float, length: float, squash: float) -> Vector2:
	return _shoulder + Vector2(cos(angle) * length * _f, sin(angle) * length * squash)


## Places a forward-space point in local space, leaning it by `weight` (0 at
## the feet, 1 at the shoulders) and tilting the whole figure about the feet.
func _place(forward: float, y: float, lean: float, weight: float, tilt: float) -> Vector2:
	var p := Vector2((forward + lean * weight) * _f, y)
	if is_zero_approx(tilt):
		return p
	return p.rotated(tilt * _f)


func _grounded() -> bool:
	match _player.state:
		Player.State.IDLE, Player.State.WALK, Player.State.RUN, Player.State.TURN, \
		Player.State.CROUCH, Player.State.LAND, Player.State.ATTACK, \
		Player.State.PLUNGE_LAND, Player.State.PARRY, Player.State.BACKSTEP, \
		Player.State.ROLL, Player.State.KICK_LAND, Player.State.SWEEP, Player.State.PICKUP, \
		Player.State.CRAWL, Player.State.FEIGN:
			return true
		_:
			return _player.is_grounded()


## --- the pose vocabulary ---------------------------------------------------

## Every field a pose can set, with the value it takes when a state does not
## care. Everything is in forward space and in pixels, except the angles
## (radians, 0 = straight forward, +ve = downward) and the unitless scales.
func _pose(over: Dictionary) -> Dictionary:
	var p := {
		"squash": 1.0,      # vertical scale; width compensates
		"sink": 0.0,        # fold the body down without shrinking the head
		"bob": 0.0,         # whole-body vertical offset
		"lean": 0.0,        # forward offset at the shoulders
		"tilt": 0.0,        # rotation about the feet, radians
		"dangle": 0.0,      # how far below the origin the feet hang
		"shadow_spread": 0.0, # the contact shadow's extra half width
		"face": 1.0,        # which way the eye looks; negative = behind
		"head_push": 0.0,   # head offset along forward
		"glint": 1.0,       # the eye: open above zero, a shut slit at it
		"stride": 0.0,      # front foot forward, back foot back
		"stance": 1.0,      # how far apart the feet plant
		"knee": 0.0,        # front knee lift
		"arm_a": 1.35,      # front arm angle
		"arm_b": 1.45,      # back arm angle
		"arm_a_len": 6.2,
		"arm_b_len": 5.8,
		"blade": INF,       # sword angle; INF hides it
		"blade_len": 9.0,
		"blade_hot": 0.0,   # the gleam along the edge, during a swing
		"spin": 0.0,        # a flip: the whole body turned about the waist
		"yaw": 0.0,         # a pirouette: the whole body turned about its height
		"hips": 0.0,        # the weight: hips forward of the feet, or behind them
		"skim": 0.0,        # above zero, the blade stops at the floor
	}
	for key: String in over:
		p[key] = over[key]
	return p


func _posture() -> Dictionary:
	var state := _player.state
	if state == Player.State.ATTACK or state == Player.State.AIR_SLASH:
		return _stroke_pose(state, _player.state_time)
	var pose := _state_pose()
	if state in AFTER_A_STROKE and _idling():
		pose = StrokePoses.over(pose, _player.strokes.kind, _player.strokes.clock,
			state == Player.State.IDLE)
	# --- the duel's moves --- an empty hand: no blade, the hand open.
	if not _player.moves.armed():
		pose = MovePoses.unarmed(pose)
	return Acrobatics.flourish(pose, state, _player.state_time,
		_player.velocity.y, _flipping)


## Whether he is only standing there: a bit of business has his arms to itself.
func _idling() -> bool:
	return idle_art == null or idle_art.bit == IdleArt.Bit.NONE


## The stroke he is in the middle of, `t` seconds into it. The wheel is the one the whole
## body turns with, and only while it is in the air.
func _stroke_pose(state: Player.State, t: float) -> Dictionary:
	var kind := _player.strokes.shown(state)
	var stroke := StrokePoses.at(kind, t)
	if state == Player.State.ATTACK and kind in StrokePoses.AIR:
		stroke = StrokePoses.landed(stroke, t)
	var pose := _pose(stroke)
	if state == Player.State.AIR_SLASH and kind == StrokePoses.Kind.AIR_WHEEL:
		pose = Acrobatics.flourish(pose, state, t, _player.velocity.y, _flipping)
	return pose if _player.moves.armed() else MovePoses.unarmed(pose)


func _state_pose() -> Dictionary:
	var t := _player.state_time
	match _player.state:
		Player.State.WALK:
			return _walk(t)
		Player.State.RUN:
			return _run(t)
		Player.State.TURN:
			return _turn(t)
		Player.State.CROUCH:
			return _crouch()
		Player.State.JUMP:
			return _jump()
		Player.State.FALL:
			return _fall()
		Player.State.LAND:
			return _land()
		Player.State.HANG:
			return _hang()
		Player.State.CLIMB_UP:
			return _mantle(t)
		Player.State.LADDER:
			return _ladder(t)
		Player.State.PLUNGE:
			return _pose(SwordPoses.plunge())
		Player.State.PLUNGE_LAND:
			return _pose(SwordPoses.plunge_land(t))
		Player.State.PARRY:
			return _pose(SwordPoses.parry(t / _player.sword.parry))
		Player.State.BACKSTEP:
			return _pose(SwordPoses.backstep(t))
		Player.State.ROLL, Player.State.DIVE_KICK, Player.State.KICK_LAND, \
		Player.State.THROW, Player.State.SWEEP, Player.State.PICKUP, Player.State.CRAWL:
			return _pose(MovePoses.for_state(_player.state, t))
		Player.State.HURT:
			return _hurt(t)
		Player.State.DEAD, Player.State.FEIGN:
			return _dead(t)
		_:
			return _idle()


## Barely moving, but never still: the figure breathes.
func _idle() -> Dictionary:
	var breath := sin(_time * 2.0)
	var rest := _pose({
		"squash": 1.0 + breath * 0.012,
		"bob": breath * 0.22,
		"lean": 0.5,
		"stance": 0.8,
		"arm_a": 1.42, "arm_b": 1.5,
		"blade": 2.42, "blade_len": 9.0,
	})
	return rest if idle_art == null else idle_art.pose(rest)


func _walk(t: float) -> Dictionary:
	var c := sin(t * 11.0)
	return _pose({
		"lean": 1.2,
		"bob": -absf(c) * 0.5,
		"stride": c * 2.2,
		"knee": maxf(0.0, c) * 1.5,
		"stance": 0.7,
		"arm_a": 1.32 - c * 0.38, "arm_a_len": 5.8, "arm_b": 1.44 + c * 0.38,
		"blade": 2.42, "blade_len": 9.0,
	})


## The run cycle. The stride is the readable thing: the body leans into it
## and the arms swing against the legs.
func _run(t: float) -> Dictionary:
	var speed := _speed_share()
	var c := sin(t * lerpf(13.0, 19.0, clampf(speed, 0.0, 1.0)))
	return _pose({
		"lean": 3.1,
		"bob": -absf(c) * 0.9 - 0.3,
		"stride": c * 3.7,
		"knee": maxf(0.0, c) * 2.8,
		"stance": 0.4,
		"shadow_spread": 0.5,
		"arm_a": 1.2 - c * 0.62, "arm_a_len": 5.6, "arm_b": 1.55 + c * 0.6,
		"blade": 2.52, "blade_len": 9.0,
	})


## Turning around: the heel digs in, the body leans back against the way it
## was going, and the eye is already looking the new way.
func _turn(t: float) -> Dictionary:
	var phase := clampf(t / Tuning.TURN_TIME, 0.0, 1.0)
	return _pose({
		"squash": 0.97,
		"lean": -2.6,
		"stride": -2.6,
		"stance": 1.7,
		"knee": 0.5,
		"shadow_spread": 1.4,
		"face": lerpf(0.4, -1.0, smoothstep(0.0, 0.7, phase)),
		"arm_a": 2.2, "arm_b": 2.5,
		"blade": 2.75, "blade_len": 9.0,
	})


## Folded down, head low over the knees.
func _crouch() -> Dictionary:
	return _pose({
		"sink": Tuning.BODY_HEIGHT - Tuning.CROUCH_HEIGHT,
		"lean": 0.9,
		"stance": 1.4,
		"knee": -1.2,
		"shadow_spread": 2.0,
		"arm_a": 1.1, "arm_a_len": 5.2, "arm_b": 1.3, "arm_b_len": 4.8,
		"blade": 2.3, "blade_len": 7.5,
	})


## Stretched, legs tucked under.
func _jump() -> Dictionary:
	return _pose({
		"squash": 1.09,
		"lean": 1.8,
		"stride": 2.4,
		"knee": 3.4,
		"stance": 0.6,
		"arm_a": -0.35, "arm_a_len": 6.4, "arm_b": 1.9,
		"blade": 2.62, "blade_len": 9.0,
	})


## Reaching: arms up, legs trailing. The grab probe fires from here, so the
## pose has to look like it is asking for a ledge.
func _fall() -> Dictionary:
	return _pose({
		"squash": 1.05,
		"lean": 0.4,
		"stride": -1.8,
		"knee": 1.6,
		"stance": 1.1,
		"arm_a": -0.95, "arm_a_len": 6.6, "arm_b": -0.45, "arm_b_len": 6.2,
		"blade": 2.72, "blade_len": 9.0,
	})


## Absorbing: knees out, head dropped. The depth of the squash comes from
## `landed`, so it already scales with last_impact.
func _land() -> Dictionary:
	return _pose({
		"squash": 0.86,
		"sink": 1.6,
		"lean": 1.0,
		"stance": 1.8,
		"knee": -1.2,
		"shadow_spread": 2.6,
		"arm_a": 1.9, "arm_b": 2.1,
		"blade": 2.3, "blade_len": 9.0,
	})


## Hanging from the hands: the body drops below the ledge, the arms go
## vertical, and the legs dangle past the origin. The silhouette is a narrow
## column under a bar — nothing else in the game looks like it.
func _hang() -> Dictionary:
	var swing := sin(_time * 2.4)
	return _pose({
		"squash": 1.04,
		"sink": 6.6,
		"shadow_spread": -1.5,
		"lean": 1.2,
		"dangle": 3.6,
		"stance": 0.5,
		"stride": swing * 0.9,
		"knee": 1.0 + swing * 0.4,
		"arm_a": -1.12, "arm_a_len": 7.8, "arm_b": -2.02, "arm_b_len": 7.6,
		"glint": 0.8,
	})


## The mantle: drive a knee onto the ledge, then stand up over it. Two poses
## with the climb's own progress between them, so the arc reads as effort.
func _mantle(t: float) -> Dictionary:
	var phase := smoothstep(0.0, 1.0, clampf(t / Tuning.CLIMB_UP_TIME, 0.0, 1.0))
	return _pose({
		"squash": lerpf(1.02, 0.95, phase),
		"sink": lerpf(5.0, -0.4, phase),
		"lean": lerpf(4.6, 1.6, phase),
		"stride": lerpf(3.4, 1.0, phase),
		"stance": 0.9,
		"knee": lerpf(4.4, 1.2, phase),
		"arm_a": lerpf(-1.15, 0.5, phase), "arm_a_len": 6.8,
		"arm_b": lerpf(-0.8, 1.2, phase), "arm_b_len": 6.4,
	})


## Facing the rungs, so the eye is nearly edge on; hands and feet alternate.
func _ladder(t: float) -> Dictionary:
	var c := sin(t * 8.0)
	return _pose({
		"lean": 0.6,
		"stance": 0.6,
		"stride": c * 1.5,
		"knee": absf(c) * 1.4,
		"face": 0.3,
		"glint": 0.35,
		"arm_a": -1.35 - c * 0.4, "arm_a_len": 6.4,
		"arm_b": -1.35 + c * 0.4, "arm_b_len": 6.4,
	})


## Thrown back and off balance, head knocked away from the blow.
func _hurt(t: float) -> Dictionary:
	var recover := smoothstep(0.0, 0.3, t)
	return _pose({
		"squash": 1.03,
		"tilt": lerpf(-0.3, -0.12, recover),
		"lean": -3.4,
		"stride": -2.2,
		"stance": 1.4,
		"knee": 1.2,
		"face": 0.7,
		"glint": 0.0,
		"arm_a": 2.5, "arm_b": 2.9,
		"blade": 2.95, "blade_len": 9.0,
	})


## Toppled.
func _dead(t: float) -> Dictionary:
	# FighterArt draws a duellist through this pose too, with no Player behind
	# it: a duel has no falls to die of.
	if _player != null and _player.is_fallen():
		return _dead_of_fall(t)
	var fall := smoothstep(0.0, 0.45, t)
	return _pose({
		"squash": lerpf(1.0, 0.92, fall),
		"tilt": lerpf(-0.25, -1.26, fall),
		"sink": lerpf(0.0, 2.6, fall),
		"lean": -2.0,
		"stride": -2.8,
		"stance": 2.0,
		"knee": -1.0,
		"shadow_spread": lerpf(0.0, 2.2, fall),
		"glint": 0.0,
		"arm_a": 2.6, "arm_b": 3.0,
		"blade": 2.9, "blade_len": 9.0,
	})


## Dead from a fall (Tuning.FATAL_FALL_TILES): folded at the knees on the
## frame he hits, then pitched forward onto his face in a fifth of a second,
## arms flung out ahead and the blade knocked flat beyond them. The wound's
## death goes over backwards off a knockback hop; this one goes down where it
## landed, forwards, with no hop -- so the two causes never share a silhouette,
## and the 300 ms the death beat holds (docs/feel.md) is enough to read which
## one it was.
func _dead_of_fall(t: float) -> Dictionary:
	var down := smoothstep(0.0, 0.2, t)
	return _pose({
		"squash": lerpf(0.74, 0.9, down),
		"tilt": lerpf(0.3, 1.36, down),
		"sink": lerpf(3.0, 2.0, down),
		"lean": 1.0,
		"stride": -0.6,
		"stance": 1.6,
		"knee": 0.4,
		"shadow_spread": 2.4,
		"glint": 0.0,
		"arm_a": lerpf(-0.6, 0.12, down), "arm_b": lerpf(-0.3, 0.34, down),
		"arm_a_len": 6.6, "arm_b_len": 6.2,
		"blade": 0.1, "blade_len": 9.0,
	})
