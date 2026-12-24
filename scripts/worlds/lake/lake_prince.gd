class_name LakePrince
extends Costume
## The prince at the Lake: a picture of a man in a monk's brown habit, for whatever PlayerArt
## has posed. Only his step is his own (LakeGait).
##
## The rig is asked for once more without its flip and its pirouette. A flip turns the
## picture; a pirouette was filmed, because a man seen from behind is no picture turned.
##
## The hand in the picture is where his glove really came to be, a unit or so from the rig's.
## The rig's is moved there before the sword is drawn, so he holds what he swings.

const POINTS: Array[StringName] = [
	&"_hand_front", &"_hand_back", &"_foot_front", &"_foot_back", &"_hip", &"_shoulder", &"_head",
]
## A hit is the light on him for a moment, not paint over him.
const FLASH := 0.55
## How much taller he is with his breath in, and breaths a second.
const BREATH := 0.007
const BREATHS := 0.3
## Seconds until the first step is a whole one, and the speed under which it is not.
const INTO_STEP := 0.09
const FULL_STEP := 24.0

var film := LakeFilm.of("red")
## The picture on show.
var index := -1
## Hearts lost: a mark each, on his coat.
var wounds := 0

var _way := Transform2D.IDENTITY
var _blend := LakeBlend.new()


static func dress(art: PlayerArt) -> LakePrince:
	var costume := LakePrince.new()
	art.costume = costume
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	return costume


func draw_back(art: PlayerArt, pose: Dictionary) -> void:
	super(art, pose)
	var spin := float(pose["spin"])
	var yaw := float(pose["yaw"])
	if spin != 0.0 or yaw != 0.0:
		var still := pose.duplicate()
		still["spin"] = 0.0
		still["yaw"] = 0.0
		art._rig(still)
	_step(art)
	var points := PackedVector2Array()
	for field: StringName in POINTS:
		var at: Vector2 = art.get(field)
		points.append(Vector2(at.x * art._f, at.y))
	var about := art._waist
	if spin != 0.0 or yaw != 0.0:
		art._rig(pose)
	index = film.nearest(points, yaw, index)
	_way = Transform2D(spin * art._f, about) * Transform2D(0.0, -about) \
		* Transform2D(Vector2(art._f, 0.0), Vector2(0.0, 1.0), Vector2.ZERO)
	if art._player != null and art._player.state == Player.State.IDLE:
		_way = _way.scaled(Vector2(1.0, 1.0 + BREATH * sin(art._time * TAU * BREATHS)))
	art._hand_front = _way * film.hands[index]
	art._head = _way * film.heads[index]


## His own step in place of the game's, while his feet are taking him somewhere.
func _step(art: PlayerArt) -> void:
	var him := art._player
	if him == null or not him.state in [Player.State.WALK, Player.State.RUN]:
		return
	var kind := LakeGait.Kind.RUN if him.state == Player.State.RUN else LakeGait.Kind.WALK
	var much := smoothstep(0.0, INTO_STEP, him.state_time) \
		* smoothstep(0.0, FULL_STEP, absf(him.velocity.x))
	LakeGait.put(art, art._f, kind, LakeGait.phase(kind, him.position.x, art._f), much,
		him.strokes.clock > Tuning.ATTACK_TIME * 2.2)


func draw_body(art: PlayerArt, _pose: Dictionary) -> void:
	drawn = drawn.merge(_way * film.rect(index))
	art.draw_set_transform_matrix(_way)
	var lit := 1.0 + art._flash * FLASH
	_blend.draw(art, film, index, Color(lit, lit, lit), Engine.get_physics_frames())
	for i: int in wounds:
		var at := film.waists[index].lerp(film.heads[index], 0.45 - 0.22 * i)
		Severed.stump(art, at + Vector2(0.4 - 0.8 * (i % 2), 0.0), 1.5)
	art.draw_set_transform_matrix(Transform2D.IDENTITY)


func has_hands() -> bool:
	return true


## His head is in the picture. What comes last is his glove, over the sword it holds.
func draw_head(art: PlayerArt, pose: Dictionary) -> void:
	if is_inf(float(pose["blade"])) or cos(float(pose["yaw"])) < 0.0:
		return
	var lit := 1.0 + art._flash * FLASH
	art.draw_set_transform_matrix(_way)
	film.draw_glove(art, index, Color(lit, lit, lit))
	art.draw_set_transform_matrix(Transform2D.IDENTITY)


## The plain sword is a picture as he is. The others are known by their outline, which is
## SwordArt's, and only their steel is this world's.
func draw_sword(art: PlayerArt, id: StringName, hilt: Vector2, tip: Vector2, hot: bool) -> bool:
	if id != Swords.PLAIN or art.furious:
		return false
	LakeGuard.draw_steel(art, hilt, tip, hot)
	return true


## Bare steel in grey light, thin, and no line round it.
func sword_brush() -> SwordBrush:
	var brush := SwordBrush.new()
	brush.steel = Palette.steel_dark.lerp(Palette.steel, 0.5)
	brush.steel_shade = Palette.steel_dark
	brush.shine = Palette.steel
	brush.cut = Palette.steel_ink
	brush.metal = Palette.steel_dark
	brush.metal_shade = Palette.steel_ink
	brush.grip = Palette.ink
	brush.binding = Palette.shadow_deep
	brush.ink = Palette.ink
	brush.casing = 0.0
	brush.girth = 0.6
	return brush


## A spark is a hot thread along its own way, and dust is a breath of it.
func draw_grain(on: CanvasItem, at: Vector2, v: Vector2, size: float, age: float,
		kind: PlayerFx.Kind) -> bool:
	if kind == PlayerFx.Kind.SPARK:
		var tail := at - v * 0.022 * (1.0 - age)
		on.draw_line(tail, at, Palette.with_alpha(Palette.light_warm, 0.45 * (1.0 - age)), 0.5, true)
		on.draw_line(tail.lerp(at, 0.5), at, Palette.with_alpha(Palette.paper, 1.0 - age), 0.25, true)
	else:
		for ring: int in 3:
			on.draw_circle(at, size * (1.0 + age * 1.6) * (1.0 - ring * 0.3),
				Palette.with_alpha(Palette.light_soft, 0.07 * (1.0 - age)))
	return true


## What a lens keeps of a blade that fast: the steel, smeared thin.
func draw_swoosh(art: PlayerArt, outer: PackedVector2Array, inner: PackedVector2Array) -> void:
	ribbon(art, outer, inner, Palette.with_alpha(Palette.steel, 0.16), 1.0)
	ribbon(art, outer, inner, Palette.with_alpha(Palette.paper, 0.22), 0.35)
