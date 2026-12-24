class_name LakeGuard
extends PatrolArt
## A guard at the Lake: pictures of a man in a helmet and a cloak, for PatrolArt's poses.
##
## What a guard says with his body he says here on the same frame, because the picture is
## looked up by the pose that says it. The light that runs up the blade before a cut is
## kept, and is the brightest thing in the wood.

const POINTS: Array[StringName] = [
	&"_hand_front", &"_hand_back", &"_foot_front", &"_foot_back", &"_hip", &"_shoulder", &"_head",
]
const SWORD := preload("res://themes/lake/sword.webp")
## The picture of the sword: its size in units, and where in it the hand is.
const SWORD_SIZE := Vector2(16.8, 4.0)
const SWORD_HAND := Vector2(2.9, 2.0)
## And its point, from the same edge.
const SWORD_TIP := 14.8
const FADE_FROM := 0.82
## A soft light is so many hard ones, one inside the other.
const RINGS := 7

var film := LakeFilm.of("blue")
var index := -1

var _blend := LakeBlend.new()


func _ready() -> void:
	super()
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


func parts() -> Array[Severed.Part]:
	return [Severed.Part.HEAD, Severed.Part.HALF]


func _draw() -> void:
	if only != Severed.Part.NONE:
		_f = loose_facing
		_show(_posed_as(_pose({"arm_a": 1.2, "arm_b": 2.2})), only, true, 1.0)
	if _guard == null:
		return
	var dying := _guard.state == Patrol.State.DYING
	var death := _guard.state_time / Patrol.DEATH_TIME if dying else 0.0
	var pose := _posture()
	index = _posed_as(pose)
	var there := 1.0 - smoothstep(FADE_FROM, 1.0, death)
	if dying:
		_draw_dropped_blade(death)
	else:
		_draw_contact_shadow()
	if _guard.state == Patrol.State.STRIKE and armed:
		_draw_swoosh()
		_rig(pose)
	var hand := Vector2(film.hands[index].x * _f, film.hands[index].y)
	var held := not dying and armed and not _guard.on_strike
	_show(index, lost, false, there)
	if held:
		# The hand that holds it is the one on the near side of him, whatever he does.
		_sabre(hand, float(pose["blade"]), float(pose["blade_hot"]), float(pose["glint"]))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(_f, 1.0))
		film.draw_glove(self, index)
		draw_set_transform(Vector2.ZERO)


func _posed_as(pose: Dictionary) -> int:
	_rig(pose)
	if _guard != null and _guard.state == Patrol.State.WALK and not _guard.on_strike \
			and only == Severed.Part.NONE:
		LakeGait.put(self, _f, LakeGait.Kind.MARCH,
			LakeGait.phase(LakeGait.Kind.MARCH, _guard.position.x, _f), 1.0, true)
	var points := PackedVector2Array()
	for field: StringName in POINTS:
		var at: Vector2 = get(field)
		points.append(Vector2(at.x * _f, at.y))
	return film.nearest(points, 0.0, index)


## The picture without `part`, or, `alone`, that part about its own middle.
func _show(which: int, part: Severed.Part, alone: bool, there: float) -> void:
	var lit := 1.0 + _flash * LakePrince.FLASH
	var tone := Color(lit, lit, lit, there)
	var head := film.heads[which]
	var waist := film.waists[which]
	var up := (head - waist).normalized()
	var line := head - up * 2.6 if part == Severed.Part.HEAD else waist
	var middle := Vector2.ZERO
	if alone:
		middle = head if part == Severed.Part.HEAD else waist.lerp(head, 0.5)
	draw_set_transform(Vector2(-middle.x * _f * head_way, -middle.y), 0.0,
		Vector2(_f * head_way, 1.0))
	match part:
		Severed.Part.HEAD, Severed.Part.HALF:
			film.draw_cut(self, which, line, up if alone else -up, tone)
			if there >= 1.0 and not Gore.is_off():
				# Seen from the side the end of a cut is a line and no disc.
				var cut := Vector2((line.x - middle.x) * _f * head_way, line.y - middle.y)
				var lean := Vector2(up.x * _f * head_way, up.y).angle()
				draw_set_transform(cut, lean, Vector2(0.3, 1.0))
				Severed.stump(self, Vector2.ZERO, 2.2 if part == Severed.Part.HEAD else 3.6)
		_:
			_blend.draw(self, film, which, tone, Engine.get_physics_frames())
	draw_set_transform(Vector2.ZERO)


func _sabre(hand: Vector2, angle: float, hot: float, glint: float) -> void:
	var dir := Vector2(cos(angle) * _f, sin(angle))
	draw_steel(self, hand + dir, hand + dir * (1.0 + BLADE_LEN), maxf(hot, glint) > 0.0)
	if glint <= 0.0:
		return
	# The sun runs up the steel: a long soft light along it, a short one across.
	var t := clampf(glint, 0.0, 1.0)
	var at := hand + dir * (1.0 + (BLADE_LEN - 1.0) * t)
	var much := 0.45 + 0.55 * sin(t * PI * 0.8)
	for ring: int in RINGS:
		var share := 1.0 - float(ring) / RINGS
		var tone := Palette.with_alpha(Palette.paper, 0.22)
		draw_set_transform(at, dir.angle(), Vector2(5.0, 0.5) * share * much)
		draw_circle(Vector2.ZERO, 1.0, tone)
		draw_set_transform(at, dir.angle(), Vector2(0.35, 2.6) * share * much)
		draw_circle(Vector2.ZERO, 1.0, tone)
	draw_set_transform(Vector2.ZERO)


## The picture of a sword, laid on `on` so that its point is at `tip` and the hand that holds
## it a unit and a bit behind `hilt`.
static func draw_steel(on: CanvasItem, hilt: Vector2, tip: Vector2, hot: bool) -> void:
	var line := tip - hilt
	var long := (line.length() + 1.1) / (SWORD_TIP - SWORD_HAND.x)
	on.draw_set_transform(hilt - line.normalized() * 1.1, line.angle(), Vector2(long, 1.0))
	on.draw_texture_rect(SWORD, Rect2(-SWORD_HAND, SWORD_SIZE), false,
		Color(1.6, 1.6, 1.6) if hot else Color(0.95, 0.97, 1.0))
	on.draw_set_transform(Vector2.ZERO)


func _paint_swoosh(outer: PackedVector2Array, inner: PackedVector2Array) -> void:
	Costume.ribbon(self, outer, inner, Palette.with_alpha(Palette.steel, 0.2), 1.0)
	Costume.ribbon(self, outer, inner, Palette.with_alpha(Palette.paper, 0.2), 0.3)
