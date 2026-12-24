extends GutTest
## The strokes of the sword (PrinceStrokes, StrokePoses): many to look at and one to fight
## with.
##
## Held here: every stroke is drawn across the front, inside the rect that wounds, while it
## wounds, and not before; no two look alike; what a press is follows from what he was
## doing, and a press after a press is never the same stroke again; and none of it changes
## the rect. The guard's second cut is held to the first one's clock and reach, and to being
## told from it before half the warning is gone.

const PLAYER_SCENE := preload("res://scenes/player.tscn")
const FRAME := 1.0 / 60.0

var _player: Player
var _art: PlayerArt


func before_each() -> void:
	_player = PLAYER_SCENE.instantiate() as Player
	add_child_autofree(_player)
	_player.set_physics_process(false)
	_player.position = Vector2(160.0, 120.0)
	_art = _player.get_node(^"PlayerArt") as PlayerArt


func _state_of(kind: StrokePoses.Kind) -> Player.State:
	return Player.State.AIR_SLASH if kind in StrokePoses.AIR else Player.State.ATTACK


## The point of the sword `t` seconds into a stroke, from his feet.
func _tip(kind: StrokePoses.Kind, t: float) -> Vector2:
	_player.strokes.kind = kind
	var pose := _art._stroke_pose(_state_of(kind), t)
	_art._rig(pose)
	return _art._sword_line(pose, float(pose["blade"]) + float(pose["spin"]))[1]


## What the eye tells a figure by at this size: the point, the free hand, a foot, the head.
func _outline(kind: StrokePoses.Kind, t: float) -> PackedVector2Array:
	var tip := _tip(kind, t)
	return PackedVector2Array([tip, _art._hand_back, _art._foot_front, _art._head])


func test_every_stroke_is_seen_where_it_wounds() -> void:
	for name: String in StrokePoses.Kind:
		var kind: StrokePoses.Kind = StrokePoses.Kind[name]
		_player._set_crouched(kind in StrokePoses.LOWS)
		_player.state = _state_of(kind)
		var seen := false
		var early := false
		for frame: int in 15:
			_player.state_time = frame * FRAME
			var rect := _player.attack_rect()
			rect.position -= _player.position
			var tip := _tip(kind, frame * FRAME)
			if rect.has_area():
				seen = seen or (tip.x > rect.position.x + rect.size.x * 0.75
					and tip.y > rect.position.y and tip.y < rect.end.y)
			elif frame < 4:
				early = early or tip.x > Tuning.BODY_WIDTH * 0.5 + Tuning.ATTACK_REACH * 0.6
		assert_true(seen, "%s: the point crosses the live rect" % name)
		assert_false(early, "%s: and is not out in front before it" % name)


func test_no_two_strokes_look_alike() -> void:
	var kinds := StrokePoses.Kind.values()
	for i: int in kinds.size():
		for j: int in range(i + 1, kinds.size()):
			if (kinds[i] in StrokePoses.AIR) != (kinds[j] in StrokePoses.AIR):
				continue
			var apart := 0.0
			for frame: int in range(2, 12):
				var one := _outline(kinds[i], frame * FRAME)
				var other := _outline(kinds[j], frame * FRAME)
				for part: int in one.size():
					apart = maxf(apart, one[part].distance_to(other[part]))
			assert_gt(apart, 7.0, "%s and %s" % [StrokePoses.Kind.keys()[i],
				StrokePoses.Kind.keys()[j]])


func test_the_fight_does_not_know_which_stroke_it_is() -> void:
	for frame: int in 15:
		var rects := {}
		_player.state = Player.State.ATTACK
		_player.state_time = frame * FRAME
		for kind: int in StrokePoses.Kind.values():
			_player.strokes.kind = kind as StrokePoses.Kind
			rects[_player.attack_rect()] = true
		assert_eq(rects.size(), 1, "one rect on frame %d" % frame)


func test_a_blade_at_rest_is_wound_up_behind_him_and_not_through_the_front() -> void:
	var rest := {"blade": 2.42}
	var wound := StrokePoses.at(StrokePoses.Kind.CUT, 0.0)
	for i: int in 11:
		var angle := float(PoseBlend.eased(rest, wound, i / 10.0, true)["blade"])
		assert_lt(cos(angle), 0.0, "behind him at %d tenths" % i)


## --- which stroke a press is ------------------------------------------------

func _press(from := Player.State.IDLE, wait := 0.3) -> StrokePoses.Kind:
	_player.strokes.step(wait)
	_player.state = from
	_player._enter(Player.State.ATTACK)
	return _player.strokes.kind


func test_a_press_after_a_press_is_the_next_stroke() -> void:
	var phrase: Array[StrokePoses.Kind] = [_press(Player.State.IDLE, 9.0)]
	for i: int in 11:
		phrase.append(_press())
		assert_ne(phrase[i + 1], phrase[i], "press %d is another stroke" % (i + 2))
	assert_eq(phrase.slice(0, 3), [StrokePoses.Kind.CUT, StrokePoses.Kind.BACKHAND,
		StrokePoses.Kind.TURN] as Array[StrokePoses.Kind], "down, back up, and round")


func test_he_opens_by_turns_with_the_edge_and_the_point() -> void:
	assert_eq(_press(Player.State.IDLE, 9.0), StrokePoses.Kind.CUT)
	assert_eq(_press(Player.State.IDLE, 9.0), StrokePoses.Kind.THRUST)
	assert_eq(_press(Player.State.IDLE, 9.0), StrokePoses.Kind.CUT)


func test_what_he_was_doing_makes_the_stroke() -> void:
	assert_eq(_press(Player.State.PARRY, 9.0), StrokePoses.Kind.RIPOSTE)
	for from: Array in [[Player.State.ROLL, StrokePoses.Kind.RISE],
			[Player.State.BACKSTEP, StrokePoses.Kind.THRUST]]:
		_player.strokes.step(9.0)
		_player.state = from[0]
		_player._enter(Player.State.IDLE)
		assert_eq(_press(Player.State.IDLE, 0.05), from[1])
	_player.velocity.x = Tuning.RUN_SPEED
	assert_eq(_press(Player.State.RUN, 9.0), StrokePoses.Kind.PASS)
	_player.velocity.x = 0.0
	_player._set_crouched(true)
	assert_eq(_press(Player.State.CROUCH, 9.0), StrokePoses.Kind.LOW)
	assert_eq(_press(Player.State.CROUCH), StrokePoses.Kind.LOW_BACK)


func test_he_cuts_at_who_is_there() -> void:
	var cat := Caracal.new()
	add_child_autofree(cat)
	cat.set_physics_process(false)
	cat.position = _player.position + Vector2(20.0, 0.0)
	assert_eq(_press(Player.State.IDLE, 9.0), StrokePoses.Kind.CHOP, "somebody at his feet")
	cat.position.y -= 30.0
	assert_eq(_press(Player.State.IDLE, 9.0), StrokePoses.Kind.RISE, "somebody over his head")
	cat.position.x -= 60.0
	assert_ne(_press(Player.State.IDLE, 9.0), StrokePoses.Kind.RISE, "but not behind him")


func test_in_the_air_it_depends_on_how_he_got_there() -> void:
	_player.strokes.step(9.0)
	_player.state = Player.State.JUMP
	_player._enter(Player.State.AIR_SLASH)
	assert_eq(_player.strokes.kind, StrokePoses.Kind.AIR_CLEAVE, "straight up")
	_player.strokes.step(9.0)
	_player.state = Player.State.JUMP
	_player.velocity.x = Tuning.RUN_SPEED
	_player._enter(Player.State.AIR_SLASH)
	assert_eq(_player.strokes.kind, StrokePoses.Kind.AIR_WHEEL, "at a run")


func test_he_stands_in_guard_after_it_and_then_lowers_the_blade() -> void:
	_press(Player.State.IDLE, 9.0)
	_player._enter(Player.State.IDLE)
	_player.strokes.clock = Tuning.ATTACK_TIME * 2.5
	var pose := _art._posture()
	assert_almost_eq(float(pose["blade"]), float(StrokePoses.GUARD["blade"]), 0.01, "on guard")
	assert_eq(float(pose["blade_hot"]), 0.0, "and it is not a cut")
	_player.strokes.clock = Tuning.ATTACK_TIME * StrokePoses.LOWERED_BY
	assert_almost_eq(float(_art._posture()["blade"]), 2.42, 0.01, "then at rest")


## --- the guard's second cut -------------------------------------------------

func test_a_guard_has_two_cuts_with_one_warning() -> void:
	var guard := Patrol.new()
	add_child_autofree(guard)
	guard.set_physics_process(false)
	var art := guard.get_node(^"Art") as PatrolArt
	var seen: Array[Dictionary] = []
	for turn: int in 2:
		guard._enter(Patrol.State.WINDUP)
		assert_eq(guard.cuts_across(), turn == 1, "over his head first, then the other")
		guard.state_time = Patrol.WINDUP_TIME * 0.5
		var look := {"pose": art._posture()}
		art._rig(look["pose"])
		look["hand"] = art._hand_front
		var frames := 0
		guard.state_time = 0.0
		while guard.state == Patrol.State.WINDUP:
			guard.tick(FRAME, true)
			frames += 1
		look["frames"] = frames
		look["rect"] = guard.strike_rect()
		seen.append(look)
		guard._enter(Patrol.State.WALK)
	assert_eq(seen[0]["frames"], seen[1]["frames"], "as long a raise")
	assert_eq(seen[0]["rect"], seen[1]["rect"], "and as far a cut")
	assert_eq(float(seen[0]["pose"]["burn"]), float(seen[1]["pose"]["burn"]), "the same eye")
	assert_eq(float(seen[0]["pose"]["glint"]), float(seen[1]["pose"]["glint"]), "the same star")
	assert_gt((seen[1]["hand"] as Vector2).y - (seen[0]["hand"] as Vector2).y, 6.0,
		"and half way through it the hand is plainly low and not high")
